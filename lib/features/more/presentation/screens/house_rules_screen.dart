// noinspection SpellCheckingInspection
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

/// Default house rules for property owners (selectable with one tap).
const List<String> _presetHouseRules = [
  'Monthly rent must be paid on or before the 5th of each month.',
  'At least 1 month advance notice is required before vacating the unit.',
  'The main building gate remains locked after 11:00 PM.',
  'Loud music, parties, or disturbances are not allowed after 10:00 PM.',
  'Subletting is strictly prohibited without prior written approval from the owner.',
  'Stairs, rooftop, and common areas must be kept clean and tidy.',
  'Water, gas, and electricity must not be wasted.',
  'Nails, heavy fixtures, or major alterations on walls are not allowed without permission.',
  'Accurate NID / identity details of the tenant and household members must be provided.',
  'Garbage must be disposed of only in designated bins, never in common areas.',
  'Late-night visitors after 11:00 PM should be reported to the owner or caretaker.',
  'Pets are allowed only with prior approval from the property owner.',
  'Laundry or items should not be left unattended on the rooftop for long periods.',
  'Vehicles or bikes must be parked strictly within designated parking spaces.',
  'Security deposit refunds are subject to terms after adjusting unpaid dues or damages.',
];

DateTime? _parseRulesDateTime(dynamic raw) {
  if (raw is Timestamp) {
    return raw.toDate();
  }
  if (raw is DateTime) {
    return raw;
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw);
  }
  return null;
}

// ============================================================================
// 1. OWNER HOUSE RULES SCREEN (ADD / SELECT / EDIT RULES)
// ============================================================================

class OwnerHouseRulesScreen extends ConsumerStatefulWidget {
  const OwnerHouseRulesScreen({super.key});

  @override
  ConsumerState<OwnerHouseRulesScreen> createState() =>
      _OwnerHouseRulesScreenState();
}

class _OwnerHouseRulesScreenState extends ConsumerState<OwnerHouseRulesScreen> {
  final _customRuleController = TextEditingController();
  final List<String> _selectedRules = [];

  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadedForUid;
  int _loadSerial = 0;
  ProviderSubscription<AsyncValue<AppUser?>>? _profileSub;

  @override
  void initState() {
    super.initState();
    _profileSub = ref.listenManual<AsyncValue<AppUser?>>(
      currentUserProfileProvider,
      (_, next) {
        final uid = next.value?.uid.trim() ?? '';
        if (uid.isNotEmpty && uid != _loadedForUid && !_isSaving) {
          _loadRules(uid: uid);
        }
      },
    );

    final initialProfile = ref.read(currentUserProfileProvider).value;
    final initialUid = initialProfile?.uid.trim() ?? '';
    if (initialUid.isNotEmpty) {
      _loadRules(uid: initialUid);
    } else {
      final profileAsync = ref.read(currentUserProfileProvider);
      if (!profileAsync.isLoading) {
        _isLoading = false;
      }
    }
  }

  @override
  void dispose() {
    _profileSub?.close();
    _customRuleController.dispose();
    super.dispose();
  }

  Future<void> _loadRules({String? uid}) async {
    final serial = ++_loadSerial;
    final currentProfile = ref.read(currentUserProfileProvider).value;
    final targetUid = (uid ?? currentProfile?.uid ?? '').trim();

    if (targetUid.isEmpty) {
      if (mounted && serial == _loadSerial) {
        setState(() => _isLoading = false);
      }
      return;
    }

    if (mounted && serial == _loadSerial) {
      setState(() => _isLoading = true);
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('house_rules')
          .doc(targetUid)
          .get();

      if (!mounted || serial != _loadSerial) return;

      final data = doc.data();
      final rawRules = data?['rules'];
      final loaded = rawRules is List
          ? rawRules
                .whereType<String>()
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList()
          : <String>[];

      setState(() {
        _loadedForUid = targetUid;
        _selectedRules
          ..clear()
          ..addAll(loaded);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || serial != _loadSerial) return;
      setState(() => _isLoading = false);
      GrihoFeedback.showError(context, 'Unable to load house rules: $e');
    }
  }

  void _togglePresetRule(String rule) {
    if (_isSaving || !mounted) return;
    final trimmed = rule.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      if (_selectedRules.contains(trimmed)) {
        _selectedRules.remove(trimmed);
      } else {
        _selectedRules.add(trimmed);
      }
    });
  }

  void _addCustomRule() {
    if (_isSaving || !mounted) return;
    final text = _customRuleController.text.trim();
    if (text.isEmpty) return;

    final alreadyExists = _selectedRules.any(
      (r) => r.trim().toLowerCase() == text.toLowerCase(),
    );
    if (alreadyExists) {
      GrihoFeedback.showInfo(context, 'This rule is already added.');
      return;
    }

    setState(() {
      _selectedRules.add(text);
      _customRuleController.clear();
    });
  }

  void _removeRule(String rule) {
    if (_isSaving || !mounted) return;
    setState(() => _selectedRules.remove(rule));
  }

  Future<void> _saveRules() async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();

    final profile = ref.read(currentUserProfileProvider).value;
    final ownerId = profile?.uid.trim() ?? '';
    if (profile == null || ownerId.isEmpty) {
      GrihoFeedback.showError(context, 'Owner profile not found.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final cleanRules = _selectedRules
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();

      await FirebaseFirestore.instance
          .collection('house_rules')
          .doc(ownerId)
          .set({
            'ownerId': ownerId,
            'ownerName': profile.name,
            'rules': cleanRules,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      if (!mounted) return;
      GrihoFeedback.showSuccess(
        context,
        'House rules saved! Tenants can now view these rules.',
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      GrihoFeedback.showError(context, 'Unable to save rules: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final customRules = _selectedRules
        .where((r) => !_presetHouseRules.contains(r))
        .toList();

    final showInitialLoader =
        _isLoading || (profileAsync.isLoading && profileAsync.value == null);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: const Text('House Rules & Policies')),
      body: showInitialLoader
          ? const GrihoLoadingView(message: 'Loading house rules...')
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Iconsax.document_text_1,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Rules you select or add here will be visible to residents in their portal once their tenancy is active.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 1. Quick Select Preset Rules
                  GrihoSectionCard(
                    title: '1. Quick Select Rules',
                    subtitle: 'Tap to select standard house rules',
                    icon: Iconsax.task_square,
                    children: [
                      for (final rule in _presetHouseRules) ...[
                        Material(
                          color: Colors.transparent,
                          clipBehavior: Clip.antiAlias,
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: GrihoColors.emerald,
                            value: _selectedRules.contains(rule),
                            title: Text(
                              rule,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.35,
                              ),
                            ),
                            onChanged: _isSaving
                                ? null
                                : (_) => _togglePresetRule(rule),
                          ),
                        ),
                        if (rule != _presetHouseRules.last)
                          const Divider(height: 1),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 2. Add Custom Rules
                  GrihoSectionCard(
                    title: '2. Custom Rules',
                    subtitle: 'Add your own building or unit rules',
                    icon: Iconsax.edit_2,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _customRuleController,
                              enabled: !_isSaving,
                              maxLines: 2,
                              minLines: 1,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _addCustomRule(),
                              decoration: const InputDecoration(
                                labelText: 'Write a custom rule',
                                hintText:
                                    'e.g. Separate monthly fee for bike parking...',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: _isSaving ? null : _addCustomRule,
                              child: const Icon(Iconsax.add),
                            ),
                          ),
                        ],
                      ),
                      if (customRules.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        for (var i = 0; i < customRules.length; i++) ...[
                          Material(
                            color: Colors.transparent,
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Iconsax.tick_circle,
                                color: GrihoColors.emerald,
                                size: 20,
                              ),
                              title: Text(
                                customRules[i],
                                style: theme.textTheme.bodyMedium,
                              ),
                              trailing: IconButton(
                                tooltip: 'Remove',
                                icon: Icon(
                                  Iconsax.trash,
                                  size: 18,
                                  color: theme.colorScheme.error,
                                ),
                                onPressed: _isSaving
                                    ? null
                                    : () => _removeRule(customRules[i]),
                              ),
                            ),
                          ),
                          if (i != customRules.length - 1)
                            const Divider(height: 1),
                        ],
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  GrihoPrimaryButton(
                    label: _isSaving
                        ? 'Saving Rules...'
                        : 'Save Rules (${_selectedRules.length} selected)',
                    icon: Iconsax.tick_circle,
                    isLoading: _isSaving,
                    onPressed: _saveRules,
                  ),
                ],
              ),
            ),
    );
  }
}

// ============================================================================
// 2. TENANT HOUSE RULES SCREEN (READ-ONLY VIEW OF LANDLORD'S RULES)
// ============================================================================

class TenantHouseRulesScreen extends ConsumerStatefulWidget {
  const TenantHouseRulesScreen({super.key, this.ownerId, this.propertyName});

  final String? ownerId;
  final String? propertyName;

  @override
  ConsumerState<TenantHouseRulesScreen> createState() =>
      _TenantHouseRulesScreenState();
}

class _TenantHouseRulesScreenState
    extends ConsumerState<TenantHouseRulesScreen> {
  bool _isLoading = true;
  String? _error;
  String _ownerName = '';
  DateTime? _updatedAt;
  List<String> _rules = const [];
  int _requestSerial = 0;

  @override
  void initState() {
    super.initState();
    _loadTenantRules();
  }

  Future<void> _loadTenantRules() async {
    final serial = ++_requestSerial;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final db = FirebaseFirestore.instance;
      var targetOwnerId = widget.ownerId?.trim() ?? '';

      // If ownerId wasn't passed directly (e.g. opened from Profile), find active tenancy.
      if (targetOwnerId.isEmpty) {
        final profile = ref.read(currentUserProfileProvider).value;
        final uid = profile?.uid.trim() ?? '';
        if (profile == null || uid.isEmpty) {
          if (!mounted || serial != _requestSerial) return;
          setState(() {
            _isLoading = false;
            _error = 'User profile not found.';
          });
          return;
        }

        final tenantSnap = await db
            .collection('tenants')
            .where('userId', isEqualTo: uid)
            .where('status', isEqualTo: 'active')
            .limit(1)
            .get();

        if (!mounted || serial != _requestSerial) return;

        if (tenantSnap.docs.isEmpty) {
          setState(() {
            _rules = const [];
            _ownerName = '';
            _updatedAt = null;
            _isLoading = false;
          });
          return;
        }

        targetOwnerId = (tenantSnap.docs.first.data()['ownerId'] ?? '')
            .toString()
            .trim();
      }

      if (targetOwnerId.isEmpty) {
        if (!mounted || serial != _requestSerial) return;
        setState(() {
          _rules = const [];
          _ownerName = '';
          _updatedAt = null;
          _isLoading = false;
        });
        return;
      }

      final rulesDoc = await db
          .collection('house_rules')
          .doc(targetOwnerId)
          .get();

      if (!mounted || serial != _requestSerial) return;

      final rulesData = rulesDoc.data();
      final rawRules = rulesData?['rules'];
      final updatedAt = _parseRulesDateTime(rulesData?['updatedAt']);

      final loadedRules = rawRules is List
          ? rawRules
                .whereType<String>()
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList()
          : <String>[];

      setState(() {
        _ownerName = (rulesData?['ownerName'] ?? '').toString().trim();
        _updatedAt = updatedAt;
        _rules = loadedRules;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || serial != _requestSerial) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    return '$dd/$mm/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final propertyName = widget.propertyName?.trim() ?? '';
    final ruleCountLabel = _rules.length == 1
        ? '1 Rule'
        : '${_rules.length} Rules';

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: const Text('House Rules')),
      body: _isLoading
          ? const GrihoLoadingView(message: 'Loading house rules...')
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GrihoStatusState(
                  icon: Iconsax.warning_2,
                  title: 'Unable to load house rules',
                  subtitle: _error!,
                  actionLabel: 'Retry',
                  onAction: _loadTenantRules,
                ),
              ),
            )
          : _rules.isEmpty
          ? RefreshIndicator(
              onRefresh: _loadTenantRules,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 80),
                  GrihoStatusState(
                    icon: Iconsax.document_text_1,
                    title: 'No house rules added yet',
                    subtitle:
                        'Your landlord has not published any house rules for your tenancy yet.',
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadTenantRules,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: [
                  // Hero Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        colors: [GrihoColors.deepTeal, Color(0xFF064C50)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: GrihoColors.deepTeal.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Iconsax.shield_tick,
                                size: 22,
                                color: GrihoColors.softMint,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'House Rules & Guidelines',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _ownerName.isNotEmpty
                                        ? 'Owner: $_ownerName'
                                        : 'Published by Property Owner',
                                    style: const TextStyle(
                                      color: GrihoColors.mintWhisper,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: GrihoColors.emerald.withValues(
                                  alpha: 0.3,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: GrihoColors.softMint.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                              ),
                              child: Text(
                                ruleCountLabel,
                                style: const TextStyle(
                                  color: GrihoColors.mintWhisper,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (propertyName.isNotEmpty || _updatedAt != null) ...[
                          const SizedBox(height: 14),
                          Divider(
                            color: Colors.white.withValues(alpha: 0.14),
                            height: 1,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (propertyName.isNotEmpty)
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Iconsax.buildings_2,
                                        size: 14,
                                        color: GrihoColors.softMint,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          propertyName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: GrihoColors.mintWhisper,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_updatedAt != null)
                                Text(
                                  'Updated: ${_formatDate(_updatedAt!)}',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.72),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Rules List Cards
                  for (var i = 0; i < _rules.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: GrihoColors.emerald.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: GrihoColors.emerald,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              _rules[i],
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.45,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Iconsax.info_circle,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Please follow these house rules to maintain a comfortable and peaceful living environment for all residents.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
