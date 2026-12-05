// noinspection SpellCheckingInspection
import '../../domain/entities/app_user.dart';

enum AuthUserDestination {
  owner,
  tenant,
  manager,
  caretaker,
  electrician,
  roleSelection,
  completeProfile,
}

class AuthRoleResolver {
  AuthRoleResolver._();

  static AuthUserDestination resolve(AppUser user) {
    final phoneNumber = user.phoneNumber?.trim() ?? '';

    if (phoneNumber.isEmpty) {
      return AuthUserDestination.completeProfile;
    }

    final validRoles = <String>{};
    for (final rawRole in user.availableRoles) {
      final normalized = rawRole.trim().toLowerCase();
      if (normalized.isNotEmpty && _destinationForRole(normalized) != null) {
        validRoles.add(normalized);
      }
    }

    if (validRoles.isEmpty) {
      return AuthUserDestination.roleSelection;
    }

    final defaultDashboard = user.defaultDashboard?.trim().toLowerCase();

    if (defaultDashboard != null && validRoles.contains(defaultDashboard)) {
      final destination = _destinationForRole(defaultDashboard);
      if (destination != null) {
        return destination;
      }
    }

    // If the user has only a single valid role, route directly to it even if
    // defaultDashboard was unset or stale.
    if (validRoles.length == 1) {
      final destination = _destinationForRole(validRoles.first);
      if (destination != null) {
        return destination;
      }
    }

    return AuthUserDestination.roleSelection;
  }

  static AuthUserDestination? _destinationForRole(String role) {
    switch (role) {
      case 'owner':
        return AuthUserDestination.owner;
      case 'tenant':
        return AuthUserDestination.tenant;
      case 'manager':
        return AuthUserDestination.manager;
      case 'caretaker':
        return AuthUserDestination.caretaker;
      case 'electrician':
        return AuthUserDestination.electrician;
      default:
        return null;
    }
  }

  static bool canAccessRole(AppUser user, String role) {
    final normalizedRole = role.trim().toLowerCase();

    if (normalizedRole.isEmpty || _destinationForRole(normalizedRole) == null) {
      return false;
    }

    return user.availableRoles.any(
      (availableRole) => availableRole.trim().toLowerCase() == normalizedRole,
    );
  }
}
