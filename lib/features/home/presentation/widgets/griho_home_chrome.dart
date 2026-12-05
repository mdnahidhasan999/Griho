// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

/// Unified AppBar shared across all 5 role home screens.
class GrihoHomeAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const GrihoHomeAppBar({
    super.key,
    required this.consoleLabel,
    this.extraActions = const <Widget>[],
    this.bottom,
  });

  final String consoleLabel;
  final List<Widget> extraActions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0.0));

  String _normalizeRole(String? role) => (role ?? '').trim().toLowerCase();

  String _roleLabel(String? role) {
    final normalized = _normalizeRole(role);
    switch (normalized) {
      case 'owner':
        return 'Property Owner';
      case 'manager':
        return 'Building Manager';
      case 'tenant':
        return 'Resident';
      case 'caretaker':
        return 'Caretaker';
      case 'electrician':
        return 'Electrician';
      default:
        final trimmed = (role ?? '').trim();
        return trimmed.isEmpty ? 'Role' : trimmed;
    }
  }

  String _routeForRole(String? role) {
    switch (_normalizeRole(role)) {
      case 'owner':
        return RouteNames.ownerHome;
      case 'manager':
        return RouteNames.managerHome;
      case 'tenant':
        return RouteNames.tenantHome;
      case 'caretaker':
        return RouteNames.caretakerHome;
      case 'electrician':
        return RouteNames.electricianHome;
      default:
        return RouteNames.roleSelection;
    }
  }

  Future<void> _showQuickRoleSwitcher(
    BuildContext context,
    WidgetRef ref,
    AppUser profile,
  ) async {
    final roles = profile.availableRoles
        .map(_normalizeRole)
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList();
    if (roles.length <= 1) {
      return;
    }

    final currentRole = _normalizeRole(profile.defaultDashboard);
    final uid = profile.uid.trim();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Switch Console'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: roles.map((role) {
              final isCurrent = role == currentRole;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  isCurrent
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isCurrent ? GrihoColors.emerald : null,
                ),
                title: Text(
                  _roleLabel(role),
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
                onTap: () async {
                  Navigator.of(dialogContext).pop();
                  if (isCurrent) {
                    return;
                  }

                  var savedDefault = false;
                  if (uid.isNotEmpty) {
                    try {
                      await ref
                          .read(userProfileRepositoryProvider)
                          .updateDefaultDashboard(uid: uid, role: role);
                      savedDefault = true;
                      ref.invalidate(currentUserProfileProvider);
                    } catch (_) {}
                  }

                  if (!context.mounted) {
                    return;
                  }
                  if (!savedDefault) {
                    GrihoFeedback.showWarning(
                      context,
                      'Switched console for this session.',
                    );
                  }
                  context.go(_routeForRole(role));
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final uniqueRoles =
        profile?.availableRoles
            .map(_normalizeRole)
            .where((r) => r.isNotEmpty)
            .toSet()
            .toList() ??
        const <String>[];
    final hasMultipleRoles = uniqueRoles.length > 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isDark ? Colors.white : GrihoColors.deepTeal;

    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: fgColor,
      iconTheme: IconThemeData(color: fgColor),
      actionsIconTheme: IconThemeData(color: fgColor),
      systemOverlayStyle:
          (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
      centerTitle: false,
      title: GrihoLogo(size: 38, showWordmark: true, subtitle: consoleLabel),
      actions: [
        if (hasMultipleRoles && profile != null)
          IconButton(
            tooltip: 'Switch role',
            icon: const Icon(Iconsax.arrange_square),
            onPressed: () => _showQuickRoleSwitcher(context, ref, profile),
          ),
        ...extraActions,
      ],
      bottom: bottom,
    );
  }
}

/// Unified Top Header (Greeting + Full Name + Copiable Griho ID) shared across all roles.
class GrihoHomeTopHeader extends StatelessWidget {
  const GrihoHomeTopHeader({
    super.key,
    required this.name,
    required this.publicId,
  });

  final String name;
  final String publicId;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) {
      return 'Good morning';
    }
    if (h < 17) {
      return 'Good afternoon';
    }
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final trimmedId = publicId.trim();

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        if (trimmedId.isNotEmpty)
          ActionChip(
            backgroundColor: isDark ? GrihoColors.darkCard : Colors.white,
            side: BorderSide(
              color: isDark
                  ? theme.colorScheme.outlineVariant
                  : GrihoColors.softMint,
            ),
            avatar: const Icon(
              Iconsax.copy,
              size: 15,
              color: GrihoColors.emerald,
            ),
            label: Text(
              trimmedId,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 11,
                color: isDark ? Colors.white : GrihoColors.deepTeal,
              ),
            ),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: trimmedId));
              GrihoFeedback.showSuccess(context, 'Griho ID copied.');
            },
          ),
      ],
    );
  }
}
