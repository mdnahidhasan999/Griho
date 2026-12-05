// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';

typedef WorkJsonMap = Map<String, dynamic>;
typedef WorkDocSnapshot = DocumentSnapshot<WorkJsonMap>;

/// A pending "work" invitation (manager / caretaker / electrician) addressed to
/// the signed-in user — independent of which console (role) they are in now.
class WorkInvitation {
  const WorkInvitation({required this.doc, required this.role});

  final WorkDocSnapshot doc;

  /// manager | caretaker | electrician
  final String role;

  WorkJsonMap get data => doc.data() ?? const <String, dynamic>{};

  String get normalizedRole => role.trim().toLowerCase();

  bool get isManager => normalizedRole == 'manager';

  String get propertyName {
    final name = (data['propertyName'] ?? '').toString().trim();
    return name.isEmpty ? 'Property' : name;
  }

  String get ownerName {
    final name = (data['ownerName'] ?? '').toString().trim();
    return name.isEmpty ? 'Owner' : name;
  }

  String get collection =>
      isManager ? 'managerInvitations' : 'staffInvitations';

  static String roleLabel(String role) {
    switch (role.trim().toLowerCase()) {
      case 'manager':
        return 'Property Manager';
      case 'caretaker':
        return 'Caretaker';
      case 'electrician':
        return 'Electrician';
      default:
        final trimmed = role.trim();
        return trimmed.isEmpty ? 'Role' : trimmed;
    }
  }
}

int _createdAtMillis(dynamic value) {
  if (value is Timestamp) {
    return value.millisecondsSinceEpoch;
  }
  if (value is DateTime) {
    return value.millisecondsSinceEpoch;
  }
  if (value is int) {
    return value;
  }
  return 0;
}

Future<List<WorkInvitation>> fetchPendingWorkInvitations(
  dynamic profile,
) async {
  if (profile == null) {
    return const <WorkInvitation>[];
  }

  final db = FirebaseFirestore.instance;
  final uid = (profile.uid ?? '').toString().trim();
  final phone = (profile.phoneNumber ?? '').toString().trim();
  final publicId = (profile.publicId ?? '').toString().trim();
  final email = (profile.email ?? '').toString().trim().toLowerCase();

  if (uid.isEmpty && phone.isEmpty && publicId.isEmpty && email.isEmpty) {
    return const <WorkInvitation>[];
  }

  final found = <String, WorkInvitation>{};

  Future<void> run(
    String collection,
    String field,
    String value, {
    bool lowerCaseMatch = false,
  }) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }
    try {
      final snap = await db
          .collection(collection)
          .where(field, isEqualTo: trimmed)
          .where('status', isEqualTo: 'pending')
          .limit(20)
          .get();

      for (final d in snap.docs) {
        final data = d.data();
        final accessStatus = (data['accessStatus'] ?? 'active')
            .toString()
            .trim()
            .toLowerCase();
        if (accessStatus == 'revoked') {
          continue;
        }
        if (lowerCaseMatch) {
          final docVal = (data[field] ?? '').toString().trim().toLowerCase();
          if (docVal != trimmed.toLowerCase()) {
            continue;
          }
        }
        final rawRole = collection == 'managerInvitations'
            ? 'manager'
            : (data['staffRole'] ?? data['role'] ?? 'caretaker').toString();
        final normalizedRole = rawRole.trim().toLowerCase();
        if (normalizedRole != 'manager' &&
            normalizedRole != 'caretaker' &&
            normalizedRole != 'electrician') {
          continue;
        }
        found['$collection/${d.id}'] = WorkInvitation(
          doc: d,
          role: normalizedRole,
        );
      }
    } catch (_) {}
  }

  final jobs = <Future<void>>[];
  for (final c in const ['managerInvitations', 'staffInvitations']) {
    jobs.add(
      run(c, c == 'managerInvitations' ? 'managerUserId' : 'staffUserId', uid),
    );
    jobs.add(run(c, 'phone', phone));
    jobs.add(run(c, 'targetGrihoId', publicId));
    jobs.add(run(c, 'targetEmail', email, lowerCaseMatch: true));
  }
  await Future.wait(jobs);

  final list = found.values.toList()
    ..sort(
      (a, b) => _createdAtMillis(
        b.data['createdAt'],
      ).compareTo(_createdAtMillis(a.data['createdAt'])),
    );
  return list;
}

/// Cached per authenticated profile; refreshed only when explicitly invalidated.
final pendingWorkInvitationsProvider = FutureProvider<List<WorkInvitation>>((
  ref,
) async {
  final profile = await ref.watch(currentUserProfileProvider.future);
  if (profile == null) {
    return const <WorkInvitation>[];
  }
  return fetchPendingWorkInvitations(profile);
});
