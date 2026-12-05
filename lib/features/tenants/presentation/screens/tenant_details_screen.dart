// noinspection SpellCheckingInspection
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../properties/presentation/providers/property_provider.dart';
import '../../../units/domain/entities/unit.dart';
import '../../../units/presentation/providers/property_units_provider.dart';
import '../../../units/presentation/providers/unit_provider.dart';
import '../../domain/entities/tenancy_history.dart';
import '../../domain/entities/tenant.dart';
import '../controllers/tenant_controller.dart';
import '../providers/owner_tenants_provider.dart';
import '../providers/property_tenants_provider.dart';
import '../providers/tenancy_history_provider.dart';
import '../widgets/tenant_ui_helpers.dart';
import 'start_new_tenancy_screen.dart';

class TenantDetailsScreen extends ConsumerStatefulWidget {
  final String tenantId;

  const TenantDetailsScreen({super.key, required this.tenantId});

  @override
  ConsumerState<TenantDetailsScreen> createState() =>
      _TenantDetailsScreenState();
}

class _TenantDetailsScreenState extends ConsumerState<TenantDetailsScreen> {
  Tenant? _tenant;
  Map<String, dynamic>? _linkedUserProfile;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTenant();
  }

  Future<void> _loadTenant() async {
    final normalizedTenantId = widget.tenantId.trim();
    if (normalizedTenantId.isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Invalid resident identifier.';
      });
      return;
    }

    if (!_isLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final getTenant = ref.read(getTenantProvider);
      final tenant = await getTenant(normalizedTenantId);

      Map<String, dynamic>? linkedProfile;
      final linkedUid = tenant?.userId?.trim() ?? '';

      if (tenant != null &&
          tenant.status == TenantStatus.active &&
          linkedUid.isNotEmpty) {
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(linkedUid)
              .get();
          if (userDoc.exists) {
            linkedProfile = userDoc.data();
          }
        } catch (_) {
          linkedProfile = null;
        }
      }

      if (!mounted) return;

      setState(() {
        _tenant = tenant;
        _linkedUserProfile = linkedProfile;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  ImageProvider? _buildImageProvider(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final clean = url.trim();
    if (clean.startsWith('data:image')) {
      final commaIndex = clean.indexOf(',');
      if (commaIndex == -1) return null;
      try {
        final rawBase64 = clean.substring(commaIndex + 1).trim();
        if (rawBase64.isEmpty) return null;
        final Uint8List bytes = base64Decode(rawBase64);
        return MemoryImage(bytes);
      } catch (_) {
        return null;
      }
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return NetworkImage(clean);
    }
    return null;
  }

  void _copyValue(String value, String label) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    Clipboard.setData(ClipboardData(text: trimmed));
    GrihoFeedback.showSuccess(context, '$label copied.');
  }

  Future<void> _viewFullImage(String title, ImageProvider provider) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(
                      Iconsax.close_circle,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image(image: provider, fit: BoxFit.contain),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _formatOptionalDob(dynamic raw) {
    DateTime? date;
    if (raw is Timestamp) {
      date = raw.toDate();
    } else if (raw is String && raw.trim().isNotEmpty) {
      date = DateTime.tryParse(raw.trim());
    }
    if (date == null) return null;
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm/${date.year}';
  }

  Future<void> _endTenancy() async {
    if (ref.read(tenantControllerProvider).isLoading) return;
    final tenant = _tenant;
    if (tenant == null || tenant.status != TenantStatus.active) return;

    final shouldEndTenancy = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('End Current Tenancy?'),
          content: Text(
            'Are you sure you want to end the active tenancy of "${tenant.name}"?\n\n'
            'The resident will be marked as inactive and the assigned unit will immediately become vacant and available.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('End Tenancy'),
            ),
          ],
        );
      },
    );

    if (shouldEndTenancy != true || !mounted) return;

    final normalizedTenantId = tenant.id.trim();
    final normalizedPropertyId = tenant.propertyId.trim();
    final normalizedUnitId = tenant.unitId.trim();

    final endedTenant = await ref
        .read(tenantControllerProvider.notifier)
        .endTenancy(normalizedTenantId);

    if (!mounted) return;

    if (endedTenant == null) {
      final state = ref.read(tenantControllerProvider);
      GrihoFeedback.showError(
        context,
        state.error?.toString().replaceFirst('Bad state: ', '') ??
            'Unable to end tenancy agreement.',
      );
      return;
    }

    setState(() {
      _tenant = endedTenant;
      _linkedUserProfile = null;
    });

    ref.invalidate(ownerTenantsProvider);
    ref.invalidate(propertyTenantsProvider(normalizedPropertyId));
    ref.invalidate(propertyUnitsProvider(normalizedPropertyId));
    ref.invalidate(propertyByIdProvider(normalizedPropertyId));
    ref.invalidate(unitByIdProvider(normalizedUnitId));
    ref.invalidate(
      tenantHistoryProvider((
        tenantId: normalizedTenantId,
        ownerId: tenant.ownerId.trim(),
      )),
    );

    GrihoFeedback.showSuccess(context, 'Tenancy agreement ended successfully.');
  }

  Future<void> _startNewTenancy() async {
    final tenant = _tenant;
    if (tenant == null ||
        tenant.status != TenantStatus.inactive ||
        tenant.accountStatus != TenantAccountStatus.registered) {
      return;
    }

    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => StartNewTenancyScreen(tenant: tenant)),
    );

    if (!mounted || result != true) return;
    await _loadTenant();
    if (!mounted || _tenant == null) return;

    final current = _tenant!;
    ref.invalidate(ownerTenantsProvider);
    ref.invalidate(propertyTenantsProvider(current.propertyId.trim()));
    ref.invalidate(propertyUnitsProvider(current.propertyId.trim()));
    ref.invalidate(unitByIdProvider(current.unitId.trim()));
  }

  Future<void> _deleteTenant() async {
    if (ref.read(tenantControllerProvider).isLoading) return;
    final tenant = _tenant;
    if (tenant == null) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Resident Record?'),
          content: Text(
            'Are you sure you want to permanently delete "${tenant.name}"?\n\n'
            'This action cannot be undone and will detach all associated history.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !mounted) return;

    final normalizedTenantId = tenant.id.trim();
    final normalizedPropertyId = tenant.propertyId.trim();

    final success = await ref
        .read(tenantControllerProvider.notifier)
        .deleteTenant(normalizedTenantId);

    if (!mounted) return;

    if (!success) {
      final state = ref.read(tenantControllerProvider);
      GrihoFeedback.showError(
        context,
        state.error?.toString().replaceFirst('Bad state: ', '') ??
            'Unable to delete resident record.',
      );
      return;
    }

    ref.invalidate(ownerTenantsProvider);
    ref.invalidate(propertyTenantsProvider(normalizedPropertyId));
    ref.invalidate(propertyUnitsProvider(normalizedPropertyId));

    GrihoFeedback.showSuccess(context, 'Resident record deleted.');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Resident Details')),
        body: const GrihoLoadingView(message: 'Loading resident details...'),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Resident Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GrihoStatusState(
              icon: Iconsax.warning_2,
              title: 'Unable to load resident',
              subtitle: _errorMessage!,
              actionLabel: 'Retry',
              onAction: _loadTenant,
            ),
          ),
        ),
      );
    }

    final tenant = _tenant;
    if (tenant == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Resident Details')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: GrihoStatusState(
              icon: Iconsax.user_remove,
              title: 'Resident Not Found',
              subtitle: 'Resident information could not be found.',
            ),
          ),
        ),
      );
    }

    final tenantState = ref.watch(tenantControllerProvider);
    final propertyAsync = ref.watch(
      propertyByIdProvider(tenant.propertyId.trim()),
    );
    final unitAsync = ref.watch(unitByIdProvider(tenant.unitId.trim()));
    final historyAsync = ref.watch(
      tenantHistoryProvider((
        tenantId: tenant.id.trim(),
        ownerId: tenant.ownerId.trim(),
      )),
    );

    final isActive = tenant.status == TenantStatus.active;
    final canStartNewTenancy =
        tenant.status == TenantStatus.inactive &&
        tenant.accountStatus == TenantAccountStatus.registered;

    final userProfile = _linkedUserProfile;
    final avatarProvider = _buildImageProvider(
      userProfile?['photoUrl'] as String?,
    );
    final nidFrontProvider = _buildImageProvider(
      userProfile?['nidFrontUrl'] as String?,
    );
    final nidBackProvider = _buildImageProvider(
      userProfile?['nidBackUrl'] as String?,
    );

    final profileNid = (userProfile?['nidNumber'] as String?)?.trim();
    final rawNid = profileNid != null && profileNid.isNotEmpty
        ? profileNid
        : (tenant.nidNumber?.trim() ?? '');

    final profileEmail = (userProfile?['email'] as String?)?.trim();
    final rawEmail = profileEmail != null && profileEmail.isNotEmpty
        ? profileEmail
        : (tenant.email?.trim() ?? '');

    final dobText = _formatOptionalDob(userProfile?['dateOfBirth']);
    final occupation = (userProfile?['occupation'] as String?)?.trim();
    final gender = (userProfile?['gender'] as String?)?.trim();
    final maritalStatus = (userProfile?['maritalStatus'] as String?)?.trim();

    final propertyLabel = propertyAsync.when(
      loading: () => 'Loading property...',
      error: (_, _) => 'Property unavailable',
      data: (p) => p != null ? '${p.name} (${p.propertyCode})' : 'Not assigned',
    );

    final unitLabel = unitAsync.when(
      loading: () => 'Loading unit...',
      error: (_, _) => 'Unit unavailable',
      data: (Unit? u) => formatUnitDisplay(u),
    );

    final personalChips = <(IconData, String, String)>[
      if (dobText != null) (Iconsax.calendar_1, 'Date of Birth', dobText),
      if (occupation != null && occupation.isNotEmpty)
        (Iconsax.briefcase, 'Occupation', occupation),
      if (gender != null && gender.isNotEmpty) (Iconsax.user, 'Gender', gender),
      if (maritalStatus != null && maritalStatus.isNotEmpty)
        (Iconsax.heart, 'Marital Status', maritalStatus),
    ];

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Resident Details'),
        actions: [
          IconButton(
            tooltip: 'Edit Resident',
            onPressed: tenantState.isLoading
                ? null
                : () async {
                    final previousPropertyId = tenant.propertyId.trim();
                    final previousUnitId = tenant.unitId.trim();

                    final result = await context.push<Tenant>(
                      RouteNames.editTenant.replaceFirst(
                        ':tenantId',
                        tenant.id.trim(),
                      ),
                      extra: tenant,
                    );

                    if (!context.mounted || result == null) return;

                    setState(() => _tenant = result);

                    final updatedPropertyId = result.propertyId.trim();
                    final updatedUnitId = result.unitId.trim();

                    ref.invalidate(ownerTenantsProvider);
                    ref.invalidate(propertyTenantsProvider(updatedPropertyId));
                    ref.invalidate(propertyByIdProvider(updatedPropertyId));
                    ref.invalidate(unitByIdProvider(updatedUnitId));

                    if (previousPropertyId != updatedPropertyId) {
                      ref.invalidate(
                        propertyTenantsProvider(previousPropertyId),
                      );
                      ref.invalidate(propertyByIdProvider(previousPropertyId));
                    }
                    if (previousUnitId != updatedUnitId) {
                      ref.invalidate(unitByIdProvider(previousUnitId));
                    }

                    ref.invalidate(
                      tenantHistoryProvider((
                        tenantId: result.id.trim(),
                        ownerId: result.ownerId.trim(),
                      )),
                    );
                  },
            icon: const Icon(Iconsax.edit_2),
          ),
          IconButton(
            tooltip: 'Delete Resident',
            onPressed: tenantState.isLoading ? null : _deleteTenant,
            icon: const Icon(Iconsax.trash),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: GrihoColors.emerald,
        onRefresh: () async {
          await _loadTenant();
          if (mounted && _tenant != null) {
            ref.invalidate(
              tenantHistoryProvider((
                tenantId: _tenant!.id.trim(),
                ownerId: _tenant!.ownerId.trim(),
              )),
            );
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
          children: [
            _TenantHeroCard(
              tenant: tenant,
              avatarProvider: avatarProvider,
              propertyLabel: propertyLabel,
              unitLabel: unitLabel,
              onTapAvatar: avatarProvider == null
                  ? null
                  : () => _viewFullImage(tenant.name, avatarProvider),
            ),
            if (canStartNewTenancy) ...[
              const SizedBox(height: 16),
              GrihoPrimaryButton(
                label: 'Assign Unit & Start New Tenancy',
                icon: Iconsax.add_circle,
                isLoading: tenantState.isLoading,
                onPressed: tenantState.isLoading ? null : _startNewTenancy,
              ),
            ],
            const SizedBox(height: 22),
            const _SectionLabel(title: 'Contact & Identity'),
            const SizedBox(height: 8),
            _CleanCard(
              child: Column(
                children: [
                  _IconInfoRow(
                    icon: Iconsax.call,
                    label: 'Phone Number',
                    value: tenant.phone,
                    onCopy: () => _copyValue(tenant.phone, 'Phone number'),
                  ),
                  const _SubtleDivider(),
                  _IconInfoRow(
                    icon: Iconsax.sms,
                    label: 'Email Address',
                    value: rawEmail.isNotEmpty ? rawEmail : 'Not linked',
                    isMuted: rawEmail.isEmpty,
                    onCopy: rawEmail.isEmpty
                        ? null
                        : () => _copyValue(rawEmail, 'Email'),
                  ),
                  const _SubtleDivider(),
                  _IconInfoRow(
                    icon: Iconsax.card,
                    label: 'National ID (NID)',
                    value: rawNid.isNotEmpty ? rawNid : 'Not provided',
                    isMuted: rawNid.isEmpty,
                    onCopy: rawNid.isEmpty
                        ? null
                        : () => _copyValue(rawNid, 'NID number'),
                  ),
                ],
              ),
            ),
            if (personalChips.isNotEmpty) ...[
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: personalChips.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.35,
                ),
                itemBuilder: (context, index) {
                  final (icon, label, val) = personalChips[index];
                  return _MiniDetailTile(icon: icon, label: label, value: val);
                },
              ),
            ],
            if (isActive &&
                tenant.accountStatus == TenantAccountStatus.registered) ...[
              const SizedBox(height: 22),
              _SectionLabel(
                title: 'NID Documents',
                trailing: nidFrontProvider != null || nidBackProvider != null
                    ? 'Tap to zoom'
                    : 'Not uploaded',
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _NidPreviewCard(
                      label: 'Front Side',
                      imageProvider: nidFrontProvider,
                      onTap: nidFrontProvider == null
                          ? null
                          : () => _viewFullImage(
                              'NID Front Side',
                              nidFrontProvider,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _NidPreviewCard(
                      label: 'Back Side',
                      imageProvider: nidBackProvider,
                      onTap: nidBackProvider == null
                          ? null
                          : () => _viewFullImage(
                              'NID Back Side',
                              nidBackProvider,
                            ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            historyAsync.when(
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel(title: 'Tenancy History'),
                  SizedBox(height: 8),
                  LinearProgressIndicator(),
                ],
              ),
              error: (_, _) => const SizedBox.shrink(),
              data: (histories) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel(
                    title: 'Tenancy History',
                    trailing: histories.isNotEmpty
                        ? '${histories.length} past'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  if (histories.isEmpty)
                    _CleanCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Iconsax.clock,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No previous tenancy history recorded yet.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < histories.length; i++)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: i == histories.length - 1 ? 0 : 10,
                        ),
                        child: _TenancyHistoryCard(history: histories[i]),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _SectionLabel(title: 'Account & Record'),
            const SizedBox(height: 8),
            _CleanCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _CompactMetaRow(
                    label: 'Griho Account',
                    value:
                        tenant.accountStatus == TenantAccountStatus.registered
                        ? 'Registered User'
                        : 'Not Registered',
                    highlight:
                        tenant.accountStatus == TenantAccountStatus.registered,
                  ),
                  const SizedBox(height: 10),
                  _CompactMetaRow(
                    label: 'Onboarding',
                    value: _confirmationStatusLabel(tenant.confirmationStatus),
                  ),
                  const SizedBox(height: 10),
                  _CompactMetaRow(
                    label: 'Created',
                    value: formatTenantDate(
                      tenant.createdAt,
                      includeTime: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _CompactMetaRow(
                    label: 'Last Updated',
                    value: formatTenantDate(
                      tenant.updatedAt,
                      includeTime: true,
                    ),
                  ),
                ],
              ),
            ),
            if (isActive) ...[
              const SizedBox(height: 26),
              Material(
                color: isDark
                    ? GrihoColors.error.withValues(alpha: 0.14)
                    : GrihoColors.error.withValues(alpha: 0.07),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: GrihoColors.error.withValues(alpha: 0.35),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: tenantState.isLoading ? null : _endTenancy,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: GrihoColors.error.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Iconsax.logout,
                            size: 18,
                            color: GrihoColors.error,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'End Tenancy Agreement',
                                style: TextStyle(
                                  color: GrihoColors.error,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Mark resident inactive & release unit',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (tenantState.isLoading)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: GrihoColors.error,
                            ),
                          )
                        else
                          const Icon(
                            Iconsax.arrow_right_3,
                            size: 16,
                            color: GrihoColors.error,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _confirmationStatusLabel(TenantConfirmationStatus status) {
    switch (status) {
      case TenantConfirmationStatus.pending:
        return 'Pending Acceptance';
      case TenantConfirmationStatus.confirmed:
        return 'Confirmed & Verified';
      case TenantConfirmationStatus.rejected:
        return 'Declined Invitation';
    }
  }
}

// ============================================================================
// UI COMPONENTS
// ============================================================================

class _SectionLabel extends StatelessWidget {
  final String title;
  final String? trailing;

  const _SectionLabel({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class _CleanCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _CleanCard({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? GrihoColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? theme.colorScheme.outlineVariant
              : GrihoColors.softMint.withValues(alpha: 0.85),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: GrihoColors.deepTeal.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );
  }
}

class _SubtleDivider extends StatelessWidget {
  const _SubtleDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 48,
      color: Theme.of(
        context,
      ).colorScheme.outlineVariant.withValues(alpha: 0.6),
    );
  }
}

class _TenantHeroCard extends StatelessWidget {
  final Tenant tenant;
  final ImageProvider? avatarProvider;
  final String propertyLabel;
  final String unitLabel;
  final VoidCallback? onTapAvatar;

  const _TenantHeroCard({
    required this.tenant,
    required this.avatarProvider,
    required this.propertyLabel,
    required this.unitLabel,
    this.onTapAvatar,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isActive = tenant.status == TenantStatus.active;
    final isRegistered = tenant.accountStatus == TenantAccountStatus.registered;

    return _CleanCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onTapAvatar,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: isActive
                          ? GrihoColors.emerald.withValues(alpha: 0.14)
                          : theme.colorScheme.surfaceContainerHighest,
                      backgroundImage: avatarProvider,
                      child: avatarProvider == null
                          ? Text(
                              _initial(tenant.name),
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: isActive
                                    ? GrihoColors.emerald
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            )
                          : null,
                    ),
                    if (avatarProvider != null)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: isDark ? GrihoColors.darkCard : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: const Icon(
                            Iconsax.maximize_2,
                            size: 11,
                            color: GrihoColors.emerald,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tenant.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _StatusPill(
                          label: isActive ? 'Active' : 'Inactive',
                          color: isActive
                              ? GrihoColors.emerald
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        _StatusPill(
                          label: isRegistered ? 'Registered' : 'Unregistered',
                          color: isRegistered
                              ? Colors.blueAccent
                              : GrihoColors.warning,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(
            height: 1,
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _AllocationBox(
                  icon: Iconsax.buildings_2,
                  label: 'Property',
                  value: propertyLabel,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AllocationBox(
                  icon: Iconsax.home_2,
                  label: 'Unit',
                  value: unitLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _AllocationBox extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _AllocationBox({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.45,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: GrihoColors.emerald),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IconInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isMuted;
  final VoidCallback? onCopy;

  const _IconInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isMuted = false,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.55,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 16,
              color: isMuted
                  ? theme.colorScheme.onSurfaceVariant
                  : GrihoColors.emerald,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isMuted
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Copy $label',
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: Icon(
                Iconsax.copy,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniDetailTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MiniDetailTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CleanCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: GrihoColors.emerald),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NidPreviewCard extends StatelessWidget {
  final String label;
  final ImageProvider? imageProvider;
  final VoidCallback? onTap;

  const _NidPreviewCard({
    required this.label,
    required this.imageProvider,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CleanCard(
      padding: const EdgeInsets.all(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 104,
                width: double.infinity,
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                child: imageProvider != null
                    ? Image(image: imageProvider!, fit: BoxFit.cover)
                    : Center(
                        child: Icon(
                          Iconsax.gallery_slash,
                          size: 24,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TenancyHistoryCard extends StatelessWidget {
  final TenancyHistory history;

  const _TenancyHistoryCard({required this.history});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CleanCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  history.propertyName.trim().isNotEmpty
                      ? history.propertyName.trim()
                      : 'Previous Property',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Unit ${history.unitNumber}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: GrihoColors.emerald,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${formatTenantDate(history.startedAt)} – ${formatTenantDate(history.endedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (history.monthlyRent != null) ...[
            const SizedBox(height: 4),
            Text(
              'Rent: ৳ ${history.monthlyRent!.toStringAsFixed(0)} / month',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompactMetaRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _CompactMetaRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: highlight ? GrihoColors.emerald : null,
            ),
          ),
        ),
      ],
    );
  }
}
