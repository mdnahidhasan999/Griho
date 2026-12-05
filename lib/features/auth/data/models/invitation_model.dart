// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/invitation.dart';
import '../../domain/entities/invitation_role.dart';
import '../../domain/entities/invitation_status.dart';

typedef InvitationJsonMap = Map<String, dynamic>;

class InvitationModel extends Invitation {
  const InvitationModel({
    required super.id,
    required super.propertyId,
    required super.invitedByUserId,
    super.targetUserId,
    super.targetPhoneNumber,
    required super.role,
    required super.invitationCode,
    required super.status,
    required super.createdAt,
    required super.expiresAt,
    super.respondedAt,
  });

  factory InvitationModel.fromFirestore(
    DocumentSnapshot<InvitationJsonMap> document,
  ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Invitation document (${document.id}) does not exist.');
    }

    return InvitationModel(
      id: document.id,
      propertyId: _requiredString(data['propertyId'], 'propertyId'),
      invitedByUserId: _requiredString(
        data['invitedByUserId'],
        'invitedByUserId',
      ),
      targetUserId: _optionalString(data['targetUserId']),
      targetPhoneNumber: _optionalString(data['targetPhoneNumber']),
      role: _roleFromString(_requiredString(data['role'], 'role')),
      invitationCode: _requiredString(data['invitationCode'], 'invitationCode'),
      status: _statusFromString(_requiredString(data['status'], 'status')),
      createdAt: _requiredDateTime(data['createdAt'], 'createdAt'),
      expiresAt: _requiredDateTime(data['expiresAt'], 'expiresAt'),
      respondedAt: _optionalDateTime(data['respondedAt'], 'respondedAt'),
    );
  }

  factory InvitationModel.fromEntity(Invitation invitation) {
    return InvitationModel(
      id: invitation.id.trim(),
      propertyId: invitation.propertyId.trim(),
      invitedByUserId: invitation.invitedByUserId.trim(),
      targetUserId: _optionalString(invitation.targetUserId),
      targetPhoneNumber: _optionalString(invitation.targetPhoneNumber),
      role: invitation.role,
      invitationCode: invitation.invitationCode.trim(),
      status: invitation.status,
      createdAt: invitation.createdAt,
      expiresAt: invitation.expiresAt,
      respondedAt: invitation.respondedAt,
    );
  }

  InvitationJsonMap toFirestore() {
    return {
      'propertyId': propertyId.trim(),
      'invitedByUserId': invitedByUserId.trim(),
      'targetUserId': _optionalString(targetUserId),
      'targetPhoneNumber': _optionalString(targetPhoneNumber),
      'role': role.name,
      'invitationCode': invitationCode.trim(),
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
      'respondedAt': respondedAt == null
          ? null
          : Timestamp.fromDate(respondedAt!),
    };
  }

  static String _requiredString(dynamic raw, String fieldName) {
    final value = _optionalString(raw);
    if (value == null) {
      throw StateError('Missing or empty invitation field: $fieldName');
    }
    return value;
  }

  static String? _optionalString(dynamic raw) {
    if (raw == null) return null;
    final text = raw is String ? raw.trim() : raw.toString().trim();
    return text.isEmpty ? null : text;
  }

  static InvitationRole _roleFromString(String value) {
    final normalized = value.trim().toLowerCase();
    return InvitationRole.values.firstWhere(
      (role) => role.name.toLowerCase() == normalized,
      orElse: () => throw StateError('Invalid invitation role: $value'),
    );
  }

  static InvitationStatus _statusFromString(String value) {
    final normalized = value.trim().toLowerCase();
    return InvitationStatus.values.firstWhere(
      (status) => status.name.toLowerCase() == normalized,
      orElse: () => throw StateError('Invalid invitation status: $value'),
    );
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim());
    }
    return null;
  }

  static DateTime _requiredDateTime(dynamic value, String fieldName) {
    final parsed = _parseDateTime(value);
    if (parsed == null) {
      throw StateError('Invalid timestamp value for $fieldName.');
    }
    return parsed;
  }

  static DateTime? _optionalDateTime(dynamic value, String fieldName) {
    if (value == null) {
      return null;
    }

    final parsed = _parseDateTime(value);
    if (parsed == null) {
      throw StateError('Invalid optional timestamp value for $fieldName.');
    }
    return parsed;
  }
}
