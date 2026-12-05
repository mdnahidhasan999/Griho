// noinspection SpellCheckingInspection
import 'invitation_role.dart';
import 'invitation_status.dart';

class Invitation {
  final String id;
  final String propertyId;
  final String invitedByUserId;
  final String? targetUserId;
  final String? targetPhoneNumber;
  final InvitationRole role;
  final String invitationCode;
  final InvitationStatus status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final DateTime? respondedAt;

  const Invitation({
    required this.id,
    required this.propertyId,
    required this.invitedByUserId,
    this.targetUserId,
    this.targetPhoneNumber,
    required this.role,
    required this.invitationCode,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.respondedAt,
  });

  bool get isPending => status == InvitationStatus.pending;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  bool get isActionable => isPending && !isExpired;

  Invitation copyWith({
    String? id,
    String? propertyId,
    String? invitedByUserId,
    String? targetUserId,
    String? targetPhoneNumber,
    InvitationRole? role,
    String? invitationCode,
    InvitationStatus? status,
    DateTime? createdAt,
    DateTime? expiresAt,
    DateTime? respondedAt,
  }) {
    return Invitation(
      id: id ?? this.id,
      propertyId: propertyId ?? this.propertyId,
      invitedByUserId: invitedByUserId ?? this.invitedByUserId,
      targetUserId: targetUserId ?? this.targetUserId,
      targetPhoneNumber: targetPhoneNumber ?? this.targetPhoneNumber,
      role: role ?? this.role,
      invitationCode: invitationCode ?? this.invitationCode,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      respondedAt: respondedAt ?? this.respondedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Invitation &&
        other.id == id &&
        other.propertyId == propertyId &&
        other.invitedByUserId == invitedByUserId &&
        other.targetUserId == targetUserId &&
        other.targetPhoneNumber == targetPhoneNumber &&
        other.role == role &&
        other.invitationCode == invitationCode &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.expiresAt == expiresAt &&
        other.respondedAt == respondedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    propertyId,
    invitedByUserId,
    targetUserId,
    targetPhoneNumber,
    role,
    invitationCode,
    status,
    createdAt,
    expiresAt,
    respondedAt,
  );

  @override
  String toString() {
    return 'Invitation(id: $id, propertyId: $propertyId, role: ${role.name}, '
        'status: ${status.name}, expiresAt: $expiresAt)';
  }
}
