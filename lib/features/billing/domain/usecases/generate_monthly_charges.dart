// noinspection SpellCheckingInspection
import '../../../rents/domain/entities/generate_monthly_rent_request.dart';
import '../../../rents/domain/entities/monthly_rent.dart';
import '../../../rents/domain/usecases/generate_monthly_rent.dart';
import '../../../tenants/domain/entities/tenancy_billing_target.dart';
import '../entities/billing_rule.dart';
import '../entities/generate_monthly_charges_result.dart';
import 'generate_monthly_bills.dart';

class GenerateMonthlyCharges {
  final GenerateMonthlyRent _generateMonthlyRent;
  final GenerateMonthlyBills _generateMonthlyBills;

  const GenerateMonthlyCharges({
    required this._generateMonthlyRent,
    required this._generateMonthlyBills,
  });

  Future<GenerateMonthlyChargesResult> call({
    required String ownerId,
    required String propertyId,
    required List<TenancyBillingTarget> tenancyTargets,
    required DateTime billingPeriodStart,
    required DateTime billingPeriodEnd,
    required DateTime dueDate,
    bool generateRent = true,
    BillingValueType? onlyBillValueType,
  }) async {
    final normalizedOwnerId = ownerId.trim();
    final normalizedPropertyId = propertyId.trim();

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID cannot be empty.');
    }

    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID cannot be empty.');
    }

    final normalizedPeriodStart = _normalizeMonthStart(billingPeriodStart);
    final normalizedPeriodEnd = _normalizeMonthStart(billingPeriodEnd);

    if (!normalizedPeriodEnd.isAfter(normalizedPeriodStart)) {
      throw ArgumentError(
        'Billing period end must be after billing period start.',
      );
    }

    final normalizedDueDate = _dateOnly(dueDate);

    if (normalizedDueDate.isBefore(normalizedPeriodStart)) {
      throw ArgumentError(
        'Due date cannot be before the billing period starts.',
      );
    }

    if (tenancyTargets.isEmpty) {
      return GenerateMonthlyChargesResult.empty;
    }

    final generatedRents = <MonthlyRent>[];
    final billTargets = <MonthlyBillTarget>[];

    for (final target in tenancyTargets) {
      final floorId = target.floorId.trim();
      final unitId = target.unitId.trim();
      final tenantId = target.tenantId.trim();
      final tenantUserId = _normalizeOptionalId(target.tenantUserId);
      final tenancyHistoryId = _normalizeOptionalId(target.tenancyHistoryId);

      if (generateRent) {
        if (unitId.isEmpty) {
          throw ArgumentError(
            'Unit ID cannot be empty in tenancy billing target.',
          );
        }

        if (tenantId.isEmpty) {
          throw ArgumentError(
            'Tenant ID cannot be empty in tenancy billing target.',
          );
        }

        final rentRequest = GenerateMonthlyRentRequest(
          ownerId: normalizedOwnerId,
          propertyId: normalizedPropertyId,
          unitId: unitId,
          tenantId: tenantId,
          tenantUserId: tenantUserId,
          billingPeriodStart: normalizedPeriodStart,
          billingPeriodEnd: normalizedPeriodEnd,
          dueDate: normalizedDueDate,
          tenancyStart: target.tenancyStart,
          tenancyEnd: target.tenancyEnd,
        );

        final rents = await _generateMonthlyRent(rentRequest);
        generatedRents.addAll(rents);
      }

      billTargets.add(
        MonthlyBillTarget(
          floorId: floorId,
          unitId: unitId,
          tenantId: tenantId,
          tenantUserId: tenantUserId,
          tenancyHistoryId: tenancyHistoryId,
        ),
      );
    }

    final generatedBills = await _generateMonthlyBills(
      ownerId: normalizedOwnerId,
      propertyId: normalizedPropertyId,
      targets: billTargets,
      billingPeriodStart: normalizedPeriodStart,
      billingPeriodEnd: normalizedPeriodEnd,
      dueDate: normalizedDueDate,
      onlyValueType: onlyBillValueType,
    );

    return GenerateMonthlyChargesResult(
      generatedRents: generatedRents,
      generatedBills: generatedBills,
    );
  }

  DateTime _normalizeMonthStart(DateTime date) =>
      DateTime(date.year, date.month, 1);

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String? _normalizeOptionalId(String? value) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    return normalized;
  }
}
