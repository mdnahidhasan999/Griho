// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef _JsonMap = Map<String, dynamic>;
typedef _DocSnap = DocumentSnapshot<_JsonMap>;

class AuditLoggerService {
  AuditLoggerService._();

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static String? _cachedActorUid;
  static String? _cachedActorName;
  static String? _cachedActorGrihoId;
  static final Map<String, String> _propertyNameCache = <String, String>{};

  static void clearCache() {
    _cachedActorUid = null;
    _cachedActorName = null;
    _cachedActorGrihoId = null;
    _propertyNameCache.clear();
  }

  static String _fallbackActorName(String role) => switch (role) {
    'owner' => 'Property Owner',
    'manager' => 'Manager',
    'caretaker' => 'Caretaker',
    'electrician' => 'Electrician',
    _ => 'User',
  };

  /// যেকোনো গুরুত্বপূর্ণ অপারেশনের অডিট লগ রেকর্ড করার মেথড
  static Future<void> log({
    required String ownerId,
    required String propertyId,
    String? propertyName,
    required String
    category, // 'rent', 'billing', 'payment', 'tenant', 'manager', 'maintenance'
    required String actionTitle,
    required String details,
    Map<String, dynamic>? metadata,
    String? actorRole, // 'owner' | 'manager' | 'caretaker' | 'electrician'
  }) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final normalizedOwnerId = ownerId.trim();
      final normalizedPropId = propertyId.trim();

      if (currentUser == null ||
          normalizedOwnerId.isEmpty ||
          normalizedPropId.isEmpty) {
        return;
      }

      final actorUid = currentUser.uid;
      final isOwner = actorUid == normalizedOwnerId;
      final rawRole = actorRole?.trim().toLowerCase() ?? '';
      final resolvedRole = rawRole.isNotEmpty
          ? rawRole
          : (isOwner ? 'owner' : 'manager');

      final fallbackName = _fallbackActorName(resolvedRole);
      var resolvedPropertyName = (propertyName ?? '').trim();

      if (resolvedPropertyName.isNotEmpty) {
        _propertyNameCache[normalizedPropId] = resolvedPropertyName;
      } else if (_propertyNameCache.containsKey(normalizedPropId)) {
        resolvedPropertyName = _propertyNameCache[normalizedPropId]!;
      }

      final needsActorFetch = _cachedActorUid != actorUid;
      // Only owner/manager have read permission on /properties/{propertyId}.
      final canReadProperty =
          resolvedRole == 'owner' || resolvedRole == 'manager';
      final needsPropertyFetch =
          resolvedPropertyName.isEmpty && canReadProperty;

      if (needsActorFetch || needsPropertyFetch) {
        final Future<_DocSnap?> actorFuture = needsActorFetch
            ? _firestore
                  .collection('users')
                  .doc(actorUid)
                  .get()
                  .then<_DocSnap?>((doc) => doc)
                  .catchError((_) => null)
            : Future<_DocSnap?>.value(null);

        final Future<_DocSnap?> propertyFuture = needsPropertyFetch
            ? _firestore
                  .collection('properties')
                  .doc(normalizedPropId)
                  .get()
                  .then<_DocSnap?>((doc) => doc)
                  .catchError((_) => null)
            : Future<_DocSnap?>.value(null);

        final results = await Future.wait<_DocSnap?>([
          actorFuture,
          propertyFuture,
        ]);

        final userDoc = results[0];
        if (needsActorFetch && userDoc != null && userDoc.exists) {
          final data = userDoc.data() ?? const <String, dynamic>{};
          final fetchedName = (data['name'] ?? '').toString().trim();
          _cachedActorUid = actorUid;
          _cachedActorName = fetchedName.isNotEmpty
              ? fetchedName
              : fallbackName;
          _cachedActorGrihoId = (data['publicId'] ?? '').toString().trim();
        }

        final propDoc = results[1];
        if (needsPropertyFetch && propDoc != null && propDoc.exists) {
          final fetchedName = (propDoc.data()?['name'] ?? '').toString().trim();
          if (fetchedName.isNotEmpty) {
            resolvedPropertyName = fetchedName;
            _propertyNameCache[normalizedPropId] = fetchedName;
          }
        }
      }

      final actorName =
          (_cachedActorUid == actorUid &&
              (_cachedActorName?.isNotEmpty ?? false))
          ? _cachedActorName!
          : fallbackName;
      final actorGrihoId = _cachedActorUid == actorUid
          ? (_cachedActorGrihoId ?? '')
          : '';

      await _firestore.collection('activityLogs').add({
        'ownerId': normalizedOwnerId,
        'propertyId': normalizedPropId,
        'propertyName': resolvedPropertyName.isEmpty
            ? 'Assigned Building'
            : resolvedPropertyName,
        'actorUid': actorUid,
        'actorName': actorName,
        'actorGrihoId': actorGrihoId,
        'actorRole': resolvedRole,
        'category': category.trim().toLowerCase(),
        'actionTitle': actionTitle.trim(),
        'details': details.trim(),
        'metadata': metadata ?? const <String, dynamic>{},
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // লগিং কোনো কারণে ফেইল করলে যেন মূল অপারেশন আটকে না যায়
    }
  }
}
