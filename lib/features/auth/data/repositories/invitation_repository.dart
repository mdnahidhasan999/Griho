// noinspection SpellCheckingInspection
import '../../domain/entities/invitation.dart';
import '../../domain/repositories/invitation_repository.dart';
import '../datasources/invitation_datasource.dart';
import '../models/invitation_model.dart';

class InvitationRepositoryImpl implements InvitationRepository {
  final InvitationDataSource _dataSource;

  InvitationRepositoryImpl({InvitationDataSource? dataSource})
    : _dataSource = dataSource ?? InvitationDataSource();

  @override
  Future<void> createInvitation(Invitation invitation) {
    return _dataSource.createInvitation(InvitationModel.fromEntity(invitation));
  }

  @override
  Future<Invitation?> getInvitationById(String invitationId) {
    return _dataSource.getInvitationById(invitationId.trim());
  }

  @override
  Future<Invitation?> getPendingInvitationByCode(String invitationCode) {
    return _dataSource.getPendingInvitationByCode(invitationCode.trim());
  }

  @override
  Future<List<Invitation>> getPendingInvitationsForUser({
    required String userId,
    required String phoneNumber,
  }) async {
    final models = await _dataSource.getPendingInvitationsForUser(
      userId: userId.trim(),
      phoneNumber: phoneNumber.trim(),
    );

    final invitations = List<Invitation>.from(models)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return invitations;
  }

  @override
  Future<void> updateInvitation(Invitation invitation) {
    return _dataSource.updateInvitation(InvitationModel.fromEntity(invitation));
  }
}
