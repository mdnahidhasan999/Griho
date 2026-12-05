// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../properties/presentation/providers/property_provider.dart';
import '../../../units/presentation/providers/unit_provider.dart';
import '../../domain/entities/rent_rate.dart';
import '../providers/rent_rate_provider.dart';
import '../widgets/rent_ui_helpers.dart';

class RentRateHistoryScreen extends ConsumerWidget {
  final String unitId;

  const RentRateHistoryScreen({super.key, required this.unitId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final normalizedUnitId = unitId.trim();

    if (normalizedUnitId.isEmpty) {
      return Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(title: const Text('Rent Rate History')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: GrihoStatusState(
              icon: Iconsax.home_2,
              title: 'Unit Not Found',
              subtitle: 'Unit information could not be found.',
            ),
          ),
        ),
      );
    }

    final unitAsync = ref.watch(unitByIdProvider(normalizedUnitId));

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(title: const Text('Rent Rate History')),
      body: unitAsync.when(
        loading: () => const GrihoLoadingView(message: 'Loading unit info...'),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: GrihoStatusState(
              icon: Iconsax.warning_2,
              title: 'Unable to load unit',
              subtitle: error.toString(),
              actionLabel: 'Retry',
              onAction: () =>
                  ref.invalidate(unitByIdProvider(normalizedUnitId)),
            ),
          ),
        ),
        data: (unit) {
          if (unit == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: GrihoStatusState(
                  icon: Iconsax.home_2,
                  title: 'Unit Not Found',
                  subtitle: 'Unit information could not be found.',
                ),
              ),
            );
          }

          final normalizedPropertyId = unit.propertyId.trim();
          if (normalizedPropertyId.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: GrihoStatusState(
                  icon: Iconsax.buildings_2,
                  title: 'Property Not Found',
                  subtitle: 'Property information could not be found.',
                ),
              ),
            );
          }

          final propertyAsync = ref.watch(
            propertyByIdProvider(normalizedPropertyId),
          );

          return propertyAsync.when(
            loading: () =>
                const GrihoLoadingView(message: 'Loading property info...'),
            error: (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GrihoStatusState(
                  icon: Iconsax.warning_2,
                  title: 'Unable to load property',
                  subtitle: error.toString(),
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(
                    propertyByIdProvider(normalizedPropertyId),
                  ),
                ),
              ),
            ),
            data: (property) {
              if (property == null) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: GrihoStatusState(
                      icon: Iconsax.buildings_2,
                      title: 'Property Not Found',
                      subtitle: 'Property information could not be found.',
                    ),
                  ),
                );
              }

              final historyProvider = unitRentRateHistoryProvider((
                unitId: unit.id,
                ownerId: property.ownerId,
              ));

              final historyAsync = ref.watch(historyProvider);

              return historyAsync.when(
                loading: () =>
                    const GrihoLoadingView(message: 'Loading rate history...'),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: GrihoStatusState(
                      icon: Iconsax.warning_2,
                      title: 'Unable to load rate history',
                      subtitle: error.toString(),
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(historyProvider),
                    ),
                  ),
                ),
                data: (history) {
                  final sortedHistory = [
                    ...history,
                  ]..sort((a, b) => b.effectiveFrom.compareTo(a.effectiveFrom));

                  return _HistoryBody(
                    unitNumber: unit.unitNumber,
                    floorNumber: unit.floorNumber,
                    propertyName: property.name,
                    history: sortedHistory,
                    onRefresh: () async {
                      ref.invalidate(unitByIdProvider(normalizedUnitId));
                      ref.invalidate(
                        propertyByIdProvider(normalizedPropertyId),
                      );
                      ref.invalidate(historyProvider);
                      await ref.read(historyProvider.future);
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _HistoryBody extends StatelessWidget {
  final String unitNumber;
  final int floorNumber;
  final String propertyName;
  final List<RentRate> history;
  final Future<void> Function() onRefresh;

  const _HistoryBody({
    required this.unitNumber,
    required this.floorNumber,
    required this.propertyName,
    required this.history,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GrihoStatusState(
            icon: Iconsax.clock,
            title: 'No Rent History Recorded',
            subtitle:
                'There are no historical rent rate snapshots for Unit $unitNumber yet.',
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          _UnitOverviewCard(
            unitNumber: unitNumber,
            floorNumber: floorNumber,
            propertyName: propertyName,
            recordCount: history.length,
          ),
          const SizedBox(height: 20),
          Text(
            'Timeline & Rate Revisions',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < history.length; i++) ...[
            _RentRateCard(rate: history[i]),
            if (i != history.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _UnitOverviewCard extends StatelessWidget {
  final String unitNumber;
  final int floorNumber;
  final String propertyName;
  final int recordCount;

  const _UnitOverviewCard({
    required this.unitNumber,
    required this.floorNumber,
    required this.propertyName,
    required this.recordCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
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
                  'Unit $unitNumber',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$propertyName • Floor $floorNumber',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '$recordCount ${recordCount == 1 ? 'Record' : 'Records'}',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RentRateCard extends StatelessWidget {
  final RentRate rate;

  const _RentRateCard({required this.rate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCurrent = rate.effectiveTo == null;
    final inclusiveEnd = rate.effectiveTo == null
        ? null
        : DateTime(
            rate.effectiveTo!.year,
            rate.effectiveTo!.month,
            rate.effectiveTo!.day,
          ).subtract(const Duration(days: 1));

    return Container(
      decoration: BoxDecoration(
        color: isCurrent
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.25)
            : theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrent
              ? theme.colorScheme.primary.withValues(alpha: 0.6)
              : theme.colorScheme.outlineVariant,
          width: isCurrent ? 1.5 : 1.0,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '৳ ${formatRentAmount(rate.amount)}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: isCurrent
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurface,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? GrihoColors.emerald.withValues(alpha: 0.14)
                      : theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isCurrent ? 'Current Active' : 'Historical',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isCurrent
                        ? GrihoColors.emerald
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),
          _DetailRow(
            icon: Iconsax.calendar_1,
            label: 'Effective Range',
            value: inclusiveEnd == null
                ? '${formatRentDate(rate.effectiveFrom)} → Ongoing'
                : '${formatRentDate(rate.effectiveFrom)} → ${formatRentDate(inclusiveEnd)}',
          ),
          const SizedBox(height: 6),
          _DetailRow(
            icon: Iconsax.layer,
            label: 'Adjustment Scope',
            value: rentRateSourceLabel(rate.source, detailed: true),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
