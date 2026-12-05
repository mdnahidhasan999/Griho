// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/monthly_bill.dart';

typedef JsonMap = Map<String, dynamic>;
typedef StringMap = Map<String, String>;
typedef DoubleMap = Map<String, double>;
typedef PaymentQueryStream = Stream<QuerySnapshot<JsonMap>>;

enum PaymentMethod { cash, bank, bkash, nagad, other }

enum PaymentReviewStatus { pending, confirmed, rejected }

class PaymentWorkflowDataSource {
  PaymentWorkflowDataSource({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const double _amountTolerance = 0.001;

  CollectionReference<JsonMap> get _payments =>
      _firestore.collection('paymentTransactions');

  CollectionReference<JsonMap> get _managerAccess =>
      _firestore.collection('managerAccess');

  CollectionReference<JsonMap> _billCollection(String collectionName) {
    if (collectionName != 'monthlyBills' && collectionName != 'monthlyRents') {
      throw ArgumentError('Unsupported bill collection.');
    }
    return _firestore.collection(collectionName);
  }

  String _normalizeBillCollection(Object? value) {
    if (value == null) {
      return 'monthlyBills';
    }
    if (value is! String) {
      throw StateError('Invalid bill collection data.');
    }
    final normalized = value.trim();
    if (normalized.isEmpty) {
      return 'monthlyBills';
    }
    if (normalized != 'monthlyBills' && normalized != 'monthlyRents') {
      throw ArgumentError('Unsupported bill collection.');
    }
    return normalized;
  }

  String get _currentUid {
    final user = _auth.currentUser;
    if (user == null || user.uid.trim().isEmpty) {
      throw StateError('Please sign in before continuing.');
    }
    return user.uid.trim();
  }

  Future<bool> _canReviewPropertyPayment({
    required Transaction transaction,
    required String uid,
    required String ownerId,
    required String propertyId,
  }) async {
    if (uid == ownerId) {
      return true;
    }
    if (propertyId.isEmpty) {
      return false;
    }
    final accessDoc = await transaction.get(
      _managerAccess.doc('${uid}_$propertyId'),
    );
    final status = (accessDoc.data()?['status'] as String?)
        ?.trim()
        .toLowerCase();
    return accessDoc.exists && status == 'active';
  }

  double _readAmount(JsonMap data, String field, {double? defaultValue}) {
    final value = data[field];
    if (value == null && defaultValue != null) {
      return defaultValue;
    }
    if (value is! num) {
      throw StateError('Invalid bill amount data: $field.');
    }
    final amount = value.toDouble();
    if (!amount.isFinite) {
      throw StateError('Invalid bill amount data: $field.');
    }
    return amount;
  }

  double _normalizeCurrency(double value) {
    if (value.abs() <= 0.0005) {
      return 0.0;
    }
    return (value * 10000).roundToDouble() / 10000;
  }

  double _computeRemainingPending(double pendingAmount, double paymentAmount) {
    final remaining = pendingAmount - paymentAmount;
    if (remaining <= _amountTolerance) {
      return 0.0;
    }
    return _normalizeCurrency(remaining);
  }

  bool _isClosedBill(JsonMap bill) {
    final status = bill['status'];
    return status == MonthlyBillStatus.paid.name ||
        status == MonthlyBillStatus.cancelled.name;
  }

  void _validatePaymentAmount({
    required double billAmount,
    required double paidAmount,
    required double pendingAmount,
    required double requestedAmount,
  }) {
    if (billAmount <= 0 ||
        paidAmount < 0 ||
        pendingAmount < 0 ||
        paidAmount + pendingAmount > billAmount + _amountTolerance) {
      throw StateError('Bill amount data is invalid.');
    }

    if (!requestedAmount.isFinite || requestedAmount <= 0) {
      throw ArgumentError('Payment amount must be greater than zero.');
    }

    final remaining = billAmount - paidAmount - pendingAmount;
    if (remaining <= 0 || requestedAmount > remaining + _amountTolerance) {
      throw StateError('Payment exceeds the remaining payable balance.');
    }
  }

  void _validatePaymentOwnership({
    required JsonMap bill,
    required JsonMap payment,
  }) {
    if (bill['ownerId'] != payment['ownerId'] ||
        bill['tenantUserId'] != payment['tenantUserId'] ||
        bill['tenantId'] != payment['tenantId'] ||
        bill['propertyId'] != payment['propertyId'] ||
        bill['unitId'] != payment['unitId']) {
      throw StateError('Payment does not match the bill.');
    }
  }

  String? _cleanOptional(String? value) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    return normalized;
  }

  String _requiredTrimmedString(Object? value, String errorMessage) {
    if (value is! String) {
      throw StateError(errorMessage);
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw StateError(errorMessage);
    }
    return trimmed;
  }

  // ------------------------------------------------------------
  // SUBMIT SINGLE PAYMENT
  // ------------------------------------------------------------
  Future<String> submitPayment({
    required String billId,
    required double amount,
    required PaymentMethod method,
    String billCollection = 'monthlyBills',
    String? reference,
    String? note,
    String? batchId,
    String? proofUrl,
  }) async {
    final normalizedBillId = billId.trim();
    if (normalizedBillId.isEmpty) {
      throw ArgumentError('Bill ID is required.');
    }

    final result = await submitPayments(
      amountsByBillId: {normalizedBillId: amount},
      collectionsByBillId: {normalizedBillId: billCollection},
      method: method,
      reference: reference,
      note: note,
      batchId: batchId,
      proofUrl: proofUrl,
    );

    final paymentId = result[normalizedBillId];
    if (paymentId == null) {
      throw StateError('Unable to create payment record.');
    }
    return paymentId;
  }

  // ------------------------------------------------------------
  // SUBMIT MULTIPLE PAYMENTS (SINGLE ATOMIC TRANSACTION, NO DOUBLE BILL READS)
  // ------------------------------------------------------------
  Future<StringMap> submitPayments({
    required DoubleMap amountsByBillId,
    required StringMap collectionsByBillId,
    required PaymentMethod method,
    String? reference,
    String? note,
    String? batchId,
    String? proofUrl,
  }) async {
    final uid = _currentUid;

    if (amountsByBillId.isEmpty) {
      throw ArgumentError('Select at least one bill.');
    }

    if (amountsByBillId.length != collectionsByBillId.length ||
        amountsByBillId.keys
            .toSet()
            .difference(collectionsByBillId.keys.toSet())
            .isNotEmpty) {
      throw ArgumentError('Every selected bill must have a collection name.');
    }

    final normalizedBatchId = _cleanOptional(batchId) ?? _payments.doc().id;

    String grihoId = '—';
    String tenantName = 'Resident';
    final userDoc = await _firestore.collection('users').doc(uid).get();
    final uData = userDoc.data();
    if (userDoc.exists && uData != null) {
      grihoId =
          _cleanOptional(uData['publicId']?.toString()) ??
          _cleanOptional(uData['phoneNumber']?.toString()) ??
          '—';
      tenantName = _cleanOptional(uData['name']?.toString()) ?? 'Resident';
    }

    final entries = <_PreparedPaymentItem>[];
    final seenBillTargets = <String>{};

    for (final entry in amountsByBillId.entries) {
      final normalizedBillId = entry.key.trim();
      if (normalizedBillId.isEmpty) {
        throw ArgumentError('Bill ID is required.');
      }

      final requestedAmount = entry.value;
      if (!requestedAmount.isFinite || requestedAmount <= 0) {
        throw ArgumentError('Payment amount must be greater than zero.');
      }

      final normalizedCollection = _normalizeBillCollection(
        collectionsByBillId[entry.key],
      );

      final targetKey = '$normalizedCollection/$normalizedBillId';
      if (!seenBillTargets.add(targetKey)) {
        throw ArgumentError(
          'Duplicate bill selected in the same payment batch: $normalizedBillId.',
        );
      }

      entries.add(
        _PreparedPaymentItem(
          billId: normalizedBillId,
          collectionName: normalizedCollection,
          billRef: _billCollection(normalizedCollection).doc(normalizedBillId),
          paymentRef: _payments.doc(),
          requestedAmount: requestedAmount,
        ),
      );
    }

    final cleanedRef = _cleanOptional(reference);
    final cleanedNote = _cleanOptional(note);
    final cleanedProof = _cleanOptional(proofUrl);

    return _firestore.runTransaction<StringMap>((transaction) async {
      // 1. Read every target bill once inside the transaction.
      final billSnapshots = <DocumentSnapshot<JsonMap>>[];
      for (final item in entries) {
        billSnapshots.add(await transaction.get(item.billRef));
      }

      // 2. Validate bills and collect unique property/unit IDs.
      final validatedBills = <JsonMap>[];
      final uniquePropertyIds = <String>{};
      final uniqueUnitIds = <String>{};

      for (var i = 0; i < entries.length; i++) {
        final item = entries[i];
        final snap = billSnapshots[i];

        if (!snap.exists || snap.data() == null) {
          throw StateError('Bill ${item.billId} no longer exists.');
        }

        final bill = snap.data()!;
        if (bill['tenantUserId'] != uid) {
          throw StateError('You cannot submit payment for this bill.');
        }

        if (_isClosedBill(bill)) {
          throw StateError('This bill cannot receive payments.');
        }

        final billAmount = _readAmount(bill, 'amount');
        final paidAmount = _readAmount(bill, 'paidAmount', defaultValue: 0);
        final pendingAmount = _readAmount(
          bill,
          'pendingPaymentAmount',
          defaultValue: 0,
        );

        _validatePaymentAmount(
          billAmount: billAmount,
          paidAmount: paidAmount,
          pendingAmount: pendingAmount,
          requestedAmount: item.requestedAmount,
        );

        _requiredTrimmedString(
          bill['ownerId'],
          'Bill ownership data is invalid.',
        );
        final propertyId = _requiredTrimmedString(
          bill['propertyId'],
          'Bill ownership data is invalid.',
        );
        final unitId = _requiredTrimmedString(
          bill['unitId'],
          'Bill ownership data is invalid.',
        );
        _requiredTrimmedString(
          bill['tenantId'],
          'Bill ownership data is invalid.',
        );

        uniquePropertyIds.add(propertyId);
        uniqueUnitIds.add(unitId);

        validatedBills.add(bill);
      }

      // 3. Read unique property & unit names inside the transaction (before writes).
      final propertyNameCache = <String, String>{};
      for (final propertyId in uniquePropertyIds) {
        final propDoc = await transaction.get(
          _firestore.collection('properties').doc(propertyId),
        );
        propertyNameCache[propertyId] =
            _cleanOptional(propDoc.data()?['name']?.toString()) ?? 'Property';
      }

      final unitNameCache = <String, String>{};
      for (final unitId in uniqueUnitIds) {
        final unitDoc = await transaction.get(
          _firestore.collection('units').doc(unitId),
        );
        final unitData = unitDoc.data();
        final explicitName = _cleanOptional(unitData?['name']?.toString());
        final unitNumber = _cleanOptional(unitData?['unitNumber']?.toString());
        unitNameCache[unitId] =
            explicitName ?? (unitNumber != null ? 'Unit $unitNumber' : 'Unit');
      }

      // 4. Perform all writes atomically.
      final createdPayments = <String, String>{};

      for (var i = 0; i < entries.length; i++) {
        final item = entries[i];
        final bill = validatedBills[i];
        final pendingAmount = _readAmount(
          bill,
          'pendingPaymentAmount',
          defaultValue: 0,
        );

        final propertyId = (bill['propertyId'] as String).trim();
        final unitId = (bill['unitId'] as String).trim();
        final billType = item.collectionName == 'monthlyRents'
            ? 'rent'
            : (_cleanOptional(bill['type']?.toString()) ?? 'utility');

        transaction.update(item.billRef, {
          'pendingPaymentAmount': _normalizeCurrency(
            pendingAmount + item.requestedAmount,
          ),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        transaction.set(item.paymentRef, {
          'batchId': normalizedBatchId,
          'billId': item.billId,
          'billType': billType,
          'billTitle': bill['title'],
          'billingPeriodStart': bill['billingPeriodStart'],
          'ownerId': bill['ownerId'],
          'propertyId': propertyId,
          'propertyName': propertyNameCache[propertyId] ?? 'Property',
          'unitId': unitId,
          'unitName': unitNameCache[unitId] ?? 'Unit',
          'tenantId': bill['tenantId'],
          'tenantName': tenantName,
          'grihoId': grihoId,
          'tenantUserId': uid,
          'amount': item.requestedAmount,
          'billCollection': item.collectionName,
          'method': method.name,
          'reference': cleanedRef,
          'note': cleanedNote,
          'proofUrl': cleanedProof,
          'status': PaymentReviewStatus.pending.name,
          'reservationApplied': true,
          'rejectionReason': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'reviewedAt': null,
          'reviewedBy': null,
        });

        createdPayments[item.billId] = item.paymentRef.id;
      }

      return createdPayments;
    });
  }

  // ------------------------------------------------------------
  // CONFIRM PAYMENT (OWNER OR ACTIVE MANAGER - ATOMIC AUTH CHECK)
  // ------------------------------------------------------------
  Future<void> confirmPayment({required String paymentId}) async {
    final uid = _currentUid;
    final normalizedPaymentId = paymentId.trim();

    if (normalizedPaymentId.isEmpty) {
      throw ArgumentError('Payment ID is required.');
    }

    final paymentRef = _payments.doc(normalizedPaymentId);

    await _firestore.runTransaction((transaction) async {
      final paymentSnapshot = await transaction.get(paymentRef);
      if (!paymentSnapshot.exists || paymentSnapshot.data() == null) {
        throw StateError('Payment request not found.');
      }

      final payment = paymentSnapshot.data()!;
      final ownerId = _requiredTrimmedString(
        payment['ownerId'],
        'Payment request data is invalid.',
      );
      final propertyId = _requiredTrimmedString(
        payment['propertyId'],
        'Payment request data is invalid.',
      );

      final authorized = await _canReviewPropertyPayment(
        transaction: transaction,
        uid: uid,
        ownerId: ownerId,
        propertyId: propertyId,
      );

      if (!authorized) {
        throw StateError(
          'Only the property owner or an active manager can confirm payment.',
        );
      }

      if (payment['status'] != PaymentReviewStatus.pending.name) {
        throw StateError('This payment has already been reviewed.');
      }

      final billId = _requiredTrimmedString(
        payment['billId'],
        'Payment request data is invalid.',
      );
      final paymentAmountValue = payment['amount'];

      if (paymentAmountValue is! num) {
        throw StateError('Payment request data is invalid.');
      }

      final paymentAmount = paymentAmountValue.toDouble();
      if (!paymentAmount.isFinite || paymentAmount <= 0) {
        throw StateError('Payment amount is invalid.');
      }

      final billCollection = _normalizeBillCollection(
        payment['billCollection'],
      );

      final billRef = _billCollection(billCollection).doc(billId);
      final billSnapshot = await transaction.get(billRef);

      if (!billSnapshot.exists || billSnapshot.data() == null) {
        throw StateError('Associated bill not found.');
      }

      final bill = billSnapshot.data()!;
      _validatePaymentOwnership(bill: bill, payment: payment);

      if (_isClosedBill(bill)) {
        throw StateError('This bill cannot receive this payment.');
      }

      if (payment['reservationApplied'] != true) {
        throw StateError('Payment reservation is missing.');
      }

      final billAmount = _readAmount(bill, 'amount');
      final paidAmount = _readAmount(bill, 'paidAmount', defaultValue: 0);
      final pendingAmount = _readAmount(
        bill,
        'pendingPaymentAmount',
        defaultValue: 0,
      );

      if (pendingAmount + _amountTolerance < paymentAmount) {
        throw StateError('Payment reservation data is invalid.');
      }

      if (paidAmount + paymentAmount > billAmount + _amountTolerance) {
        throw StateError('Payment exceeds the remaining bill balance.');
      }

      final newPaidAmount = _normalizeCurrency(paidAmount + paymentAmount);
      final newPendingAmount = _computeRemainingPending(
        pendingAmount,
        paymentAmount,
      );

      final fullyPaid = newPaidAmount >= billAmount - _amountTolerance;

      transaction.update(billRef, {
        'paidAmount': fullyPaid ? billAmount : newPaidAmount,
        'pendingPaymentAmount': newPendingAmount,
        'status': fullyPaid
            ? MonthlyBillStatus.paid.name
            : MonthlyBillStatus.partiallyPaid.name,
        'updatedAt': FieldValue.serverTimestamp(),
        'lastPaymentId': normalizedPaymentId,
      });

      transaction.update(paymentRef, {
        'status': PaymentReviewStatus.confirmed.name,
        'reviewedBy': uid,
        'reservationApplied': false,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ------------------------------------------------------------
  // REJECT PAYMENT (OWNER OR ACTIVE MANAGER - ATOMIC AUTH CHECK)
  // ------------------------------------------------------------
  Future<void> rejectPayment({
    required String paymentId,
    required String reason,
  }) async {
    final uid = _currentUid;
    final normalizedPaymentId = paymentId.trim();
    final normalizedReason = reason.trim();

    if (normalizedPaymentId.isEmpty) {
      throw ArgumentError('Payment ID is required.');
    }
    if (normalizedReason.isEmpty) {
      throw ArgumentError('Please provide a rejection reason.');
    }

    final paymentRef = _payments.doc(normalizedPaymentId);

    await _firestore.runTransaction((transaction) async {
      final paymentSnapshot = await transaction.get(paymentRef);
      if (!paymentSnapshot.exists || paymentSnapshot.data() == null) {
        throw StateError('Payment request not found.');
      }

      final payment = paymentSnapshot.data()!;
      final ownerId = _requiredTrimmedString(
        payment['ownerId'],
        'Payment request data is invalid.',
      );
      final propertyId = _requiredTrimmedString(
        payment['propertyId'],
        'Payment request data is invalid.',
      );

      final authorized = await _canReviewPropertyPayment(
        transaction: transaction,
        uid: uid,
        ownerId: ownerId,
        propertyId: propertyId,
      );

      if (!authorized) {
        throw StateError(
          'Only the property owner or an active manager can reject payment.',
        );
      }

      if (payment['status'] != PaymentReviewStatus.pending.name) {
        throw StateError('This payment has already been reviewed.');
      }

      final billId = _requiredTrimmedString(
        payment['billId'],
        'Payment request data is invalid.',
      );
      final paymentAmountValue = payment['amount'];

      if (paymentAmountValue is! num) {
        throw StateError('Payment request data is invalid.');
      }

      final paymentAmount = paymentAmountValue.toDouble();
      if (!paymentAmount.isFinite || paymentAmount <= 0) {
        throw StateError('Payment amount is invalid.');
      }

      final billCollection = _normalizeBillCollection(
        payment['billCollection'],
      );

      final billRef = _billCollection(billCollection).doc(billId);
      final billSnapshot = await transaction.get(billRef);

      if (!billSnapshot.exists || billSnapshot.data() == null) {
        throw StateError('Associated bill not found.');
      }

      final bill = billSnapshot.data()!;
      _validatePaymentOwnership(bill: bill, payment: payment);

      if (payment['reservationApplied'] == true) {
        final pendingAmount = _readAmount(
          bill,
          'pendingPaymentAmount',
          defaultValue: 0,
        );

        if (pendingAmount + _amountTolerance < paymentAmount) {
          throw StateError('Payment reservation data is invalid.');
        }

        final newPendingAmount = _computeRemainingPending(
          pendingAmount,
          paymentAmount,
        );

        transaction.update(billRef, {
          'pendingPaymentAmount': newPendingAmount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      transaction.update(paymentRef, {
        'status': PaymentReviewStatus.rejected.name,
        'rejectionReason': normalizedReason,
        'reviewedBy': uid,
        'reservationApplied': false,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ------------------------------------------------------------
  // BOUNDED STREAMS
  // ------------------------------------------------------------
  PaymentQueryStream watchTenantPayments() {
    final uid = _currentUid;
    return _payments
        .where('tenantUserId', isEqualTo: uid)
        .limit(150)
        .snapshots();
  }

  PaymentQueryStream watchOwnerPayments({
    required String ownerId,
    bool pendingOnly = false,
  }) {
    _currentUid;
    final normalizedOwnerId = ownerId.trim();

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    Query<JsonMap> query = _payments.where(
      'ownerId',
      isEqualTo: normalizedOwnerId,
    );

    if (pendingOnly) {
      query = query.where(
        'status',
        isEqualTo: PaymentReviewStatus.pending.name,
      );
    }

    return query.limit(pendingOnly ? 100 : 200).snapshots();
  }

  PaymentQueryStream watchManagedPropertyPayments({
    required List<String> propertyIds,
    bool pendingOnly = false,
  }) {
    _currentUid;
    final scopedIds = propertyIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .take(10)
        .toList();

    if (scopedIds.isEmpty) {
      return const Stream.empty();
    }

    Query<JsonMap> query = _payments.where('propertyId', whereIn: scopedIds);

    if (pendingOnly) {
      query = query.where(
        'status',
        isEqualTo: PaymentReviewStatus.pending.name,
      );
    }

    return query.limit(pendingOnly ? 100 : 200).snapshots();
  }
}

class _PreparedPaymentItem {
  final String billId;
  final String collectionName;
  final DocumentReference<JsonMap> billRef;
  final DocumentReference<JsonMap> paymentRef;
  final double requestedAmount;

  const _PreparedPaymentItem({
    required this.billId,
    required this.collectionName,
    required this.billRef,
    required this.paymentRef,
    required this.requestedAmount,
  });
}
