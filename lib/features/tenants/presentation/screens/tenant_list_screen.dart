// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/design_system/design_system.dart';
import '../../domain/entities/tenant.dart';
import '../providers/property_tenants_provider.dart';
import '../widgets/tenant_ui_helpers.dart';

class TenantListScreen extends ConsumerStatefulWidget {
  final String propertyId;
  final String propertyName;

  const TenantListScreen({
    super.key,
    required this.propertyId,
    required this.propertyName,
  });

  @override
  ConsumerState<TenantListScreen> createState() => _TenantListScreenState();
}

class _TenantListScreenState extends ConsumerState<TenantListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final value = _searchController.text.trim().toLowerCase();
    if (value == _searchQuery) {
      return;
    }
    setState(() => _searchQuery = value);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  String get _normalizedPropertyId => widget.propertyId.trim();

  Future<void> _refreshTenants() async {
    if (_normalizedPropertyId.isEmpty) return;
    ref.invalidate(propertyTenantsProvider(_normalizedPropertyId));
    try {
      await ref.read(propertyTenantsProvider(_normalizedPropertyId).future);
    } catch (_) {
      // Error state is handled by watching propertyTenantsProvider.
    }
  }

  Future<void> _addTenant() async {
    if (_isNavigating) return;
    setState(() => _isNavigating = true);
    try {
      final result = await context.push<Tenant>(RouteNames.addTenant);
      if (!mounted) {
        return;
      }
      if (result != null && _normalizedPropertyId.isNotEmpty) {
        ref.invalidate(propertyTenantsProvider(_normalizedPropertyId));
      }
    } finally {
      if (mounted) {
        setState(() => _isNavigating = false);
      }
    }
  }

  Future<void> _openTenantDetails(Tenant tenant) async {
    if (_isNavigating) return;
    final tenantId = tenant.id.trim();
    if (tenantId.isEmpty) return;

    setState(() => _isNavigating = true);
    try {
      final result = await context.push<bool>(
        RouteNames.tenantDetails.replaceFirst(':tenantId', tenantId),
      );
      if (!mounted) {
        return;
      }
      if (result == true && _normalizedPropertyId.isNotEmpty) {
        ref.invalidate(propertyTenantsProvider(_normalizedPropertyId));
      }
    } finally {
      if (mounted) {
        setState(() => _isNavigating = false);
      }
    }
  }

  List<Tenant> _filterAndSort(List<Tenant> tenants) {
    final normalizedQuery = _searchQuery.replaceAll(RegExp(r'[\s-]'), '');
    final filtered = _searchQuery.isEmpty
        ? List<Tenant>.from(tenants)
        : tenants.where((tenant) {
            final name = tenant.name.toLowerCase();
            final phone = tenant.phone.toLowerCase().replaceAll(
              RegExp(r'[\s-]'),
              '',
            );
            final email = tenant.email?.toLowerCase().trim() ?? '';
            final nid =
                tenant.nidNumber?.toLowerCase().replaceAll(
                  RegExp(r'[\s-]'),
                  '',
                ) ??
                '';

            return name.contains(_searchQuery) ||
                phone.contains(normalizedQuery) ||
                email.contains(_searchQuery) ||
                nid.contains(normalizedQuery);
          }).toList();

    filtered.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return List<Tenant>.unmodifiable(filtered);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final propertyTitle = widget.propertyName.trim().isNotEmpty
        ? widget.propertyName.trim()
        : 'Property';
    final tenantsAsync = ref.watch(
      propertyTenantsProvider(_normalizedPropertyId),
    );

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: Text('$propertyTitle Residents')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isNavigating ? null : _addTenant,
        icon: const Icon(Iconsax.user_add),
        label: const Text(
          'Add Tenant',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: tenantsAsync.when(
          loading: () =>
              const GrihoLoadingView(message: 'Loading residents...'),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GrihoStatusState(
                icon: Iconsax.warning_2,
                title: 'Unable to load residents',
                subtitle: error.toString(),
                actionLabel: 'Retry',
                onAction: _refreshTenants,
              ),
            ),
          ),
          data: (tenants) {
            final activeTenants = List<Tenant>.unmodifiable(
              tenants.where((tenant) => tenant.status == TenantStatus.active),
            );
            final filteredTenants = _filterAndSort(activeTenants);

            return RefreshIndicator(
              onRefresh: _refreshTenants,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Iconsax.buildings_2,
                            size: 24,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                propertyTitle,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Active Tenancy Directory',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: GrihoColors.emerald.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Iconsax.people,
                                size: 14,
                                color: GrihoColors.emerald,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${activeTenants.length} Active',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: GrihoColors.emerald,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText:
                          'Search active residents by name, phone, NID...',
                      prefixIcon: const Icon(
                        Iconsax.search_normal_1,
                        size: 19,
                        color: GrihoColors.emerald,
                      ),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              onPressed: _searchController.clear,
                              icon: const Icon(Iconsax.close_circle, size: 19),
                            ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _searchQuery.isEmpty
                            ? 'Active Residents (${activeTenants.length})'
                            : 'Matching Results (${filteredTenants.length})',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        TextButton(
                          onPressed: _searchController.clear,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                          ),
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (activeTenants.isEmpty)
                    GrihoStatusState(
                      icon: Iconsax.people,
                      title: 'No Active Residents',
                      subtitle:
                          'There are currently no active residents occupying units in this property.',
                      actionLabel: 'Add Resident',
                      onAction: _isNavigating ? null : _addTenant,
                    )
                  else if (filteredTenants.isEmpty)
                    GrihoStatusState(
                      icon: Iconsax.search_normal_1,
                      title: 'No matching residents found',
                      subtitle:
                          'No resident matches "$_searchQuery" in this building.',
                    )
                  else
                    for (final tenant in filteredTenants)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TenantListCard(
                          tenant: tenant,
                          onTap: () => _openTenantDetails(tenant),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
