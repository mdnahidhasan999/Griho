// noinspection SpellCheckingInspection
import '../../../tenants/domain/entities/repositories/tenancy_history_repository.dart';
import '../../../tenants/domain/entities/tenancy_billing_target.dart';
import '../../../tenants/domain/entities/tenancy_history.dart';
import '../../../tenants/domain/entities/tenant.dart';

class TenancyBillingTargetResolver {
  static const int _historyFetchBatchSize = 15;

  final TenancyHistoryRepository _repository;

  const TenancyBillingTargetResolver({required this._repository});

  Future<List<TenancyBillingTarget>> resolve({
    required String ownerId,
    required String propertyId,
    required DateTime billingPeriodStart,
    required DateTime billingPeriodEnd,
    required List<Tenant> currentTenants,
    required List<({String unitId, String floorId})> units,
  }) async {
    final normalizedOwnerId = ownerId.trim();
    final normalizedPropertyId = propertyId.trim();

    if (normalizedOwnerId.isEmpty) {
      throw ArgumentError('Owner ID is required.');
    }
    if (normalizedPropertyId.isEmpty) {
      throw ArgumentError('Property ID is required.');
    }

    final periodStart = _dateOnly(billingPeriodStart);
    final periodEndExclusive = _dateOnly(billingPeriodEnd);

    if (!periodEndExclusive.isAfter(periodStart)) {
      throw ArgumentError(
        'Billing period end must be after billing period start.',
      );
    }

    final billingEndInclusive = _previousDay(periodEndExclusive);

    final floorByUnitId = <String, String>{};
    final validUnits = <({String unitId, String floorId})>[];

    for (final unit in units) {
      final unitId = unit.unitId.trim();
      final floorId = unit.floorId.trim();

      if (unitId.isEmpty || floorId.isEmpty) {
        continue;
      }

      if (floorByUnitId.containsKey(unitId)) {
        continue;
      }

      floorByUnitId[unitId] = floorId;
      validUnits.add((unitId: unitId, floorId: floorId));
    }

    final targets = <TenancyBillingTarget>[];

    // 1. Fetch historical ended tenancies for all valid units in bounded batches.
    if (validUnits.isNotEmpty) {
      final historyLists = await _fetchHistoriesInBatches(
        units: validUnits,
        ownerId: normalizedOwnerId,
      );

      for (var i = 0; i < validUnits.length; i++) {
        final unit = validUnits[i];
        final histories = historyLists[i];

        for (final history in histories) {
          if (history.propertyId.trim() != normalizedPropertyId) {
            continue;
          }

          final historyUnitId = history.unitId.trim();
          final historyTenantId = history.tenantId.trim();
          if (historyUnitId != unit.unitId || historyTenantId.isEmpty) {
            continue;
          }

          final overlap = _resolveOverlap(
            tenancyStart: history.startedAt,
            tenancyEnd: history.endedAt,
            billingStart: periodStart,
            billingEndInclusive: billingEndInclusive,
          );

          if (overlap == null) {
            continue;
          }

          targets.add(
            TenancyBillingTarget(
              floorId: unit.floorId,
              unitId: historyUnitId,
              tenantId: historyTenantId,
              tenantUserId: _normalizeOptionalId(history.tenantUserId),
              tenancyHistoryId: _normalizeOptionalId(history.id),
              tenancyStart: overlap.$1,
              tenancyEnd: overlap.$2,
            ),
          );
        }
      }
    }

    // 2. Resolve current active tenancies.
    for (final tenant in currentTenants) {
      if (tenant.status != TenantStatus.active) {
        continue;
      }
      if (tenant.ownerId.trim() != normalizedOwnerId ||
          tenant.propertyId.trim() != normalizedPropertyId) {
        continue;
      }

      final tenantId = tenant.id.trim();
      final unitId = tenant.unitId.trim();
      if (tenantId.isEmpty || unitId.isEmpty) {
        continue;
      }

      final floorId = floorByUnitId[unitId];
      if (floorId == null || floorId.isEmpty) {
        continue;
      }

      final tenancyStartedAt = tenant.tenancyStartedAt;
      if (tenancyStartedAt == null) {
        continue;
      }

      final tenancyStart = _dateOnly(tenancyStartedAt);
      final overlapStart = tenancyStart.isAfter(periodStart)
          ? tenancyStart
          : periodStart;

      if (overlapStart.isAfter(billingEndInclusive)) {
        continue;
      }

      targets.add(
        TenancyBillingTarget(
          floorId: floorId,
          unitId: unitId,
          tenantId: tenantId,
          tenantUserId: _normalizeOptionalId(tenant.userId),
          tenancyHistoryId: null,
          tenancyStart: overlapStart,
          tenancyEnd: billingEndInclusive,
        ),
      );
    }

    // 3. Deduplicate and sort deterministically.
    final uniqueTargets = <String, TenancyBillingTarget>{};
    for (final target in targets) {
      final key = _targetKey(target);
      final existing = uniqueTargets[key];
      if (existing == null) {
        uniqueTargets[key] = target;
      } else if (existing.tenantUserId == null && target.tenantUserId != null) {
        uniqueTargets[key] = target;
      }
    }

    final result = uniqueTargets.values.toList()
      ..sort((a, b) {
        final unitComparison = a.unitId.compareTo(b.unitId);
        if (unitComparison != 0) {
          return unitComparison;
        }

        final startComparison = a.tenancyStart.compareTo(b.tenancyStart);
        if (startComparison != 0) {
          return startComparison;
        }

        final endComparison = a.tenancyEnd.compareTo(b.tenancyEnd);
        if (endComparison != 0) {
          return endComparison;
        }

        final tenantComparison = a.tenantId.compareTo(b.tenantId);
        if (tenantComparison != 0) {
          return tenantComparison;
        }

        return (a.tenancyHistoryId ?? '').compareTo(b.tenancyHistoryId ?? '');
      });

    return result;
  }

  Future<List<List<TenancyHistory>>> _fetchHistoriesInBatches({
    required List<({String unitId, String floorId})> units,
    required String ownerId,
  }) async {
    final results = <List<TenancyHistory>>[];

    for (var start = 0; start < units.length; start += _historyFetchBatchSize) {
      final end = (start + _historyFetchBatchSize) > units.length
          ? units.length
          : start + _historyFetchBatchSize;
      final batch = units.sublist(start, end);

      final batchResults = await Future.wait<List<TenancyHistory>>(
        batch.map(
          (unit) => _repository.getHistoryByUnitId(
            unitId: unit.unitId,
            ownerId: ownerId,
          ),
        ),
      );
      results.addAll(batchResults);
    }

    return results;
  }

  (DateTime, DateTime)? _resolveOverlap({
    required DateTime tenancyStart,
    required DateTime tenancyEnd,
    required DateTime billingStart,
    required DateTime billingEndInclusive,
  }) {
    final normalizedTenancyStart = _dateOnly(tenancyStart);
    final normalizedTenancyEnd = _dateOnly(tenancyEnd);

    if (normalizedTenancyEnd.isBefore(normalizedTenancyStart)) {
      return null;
    }

    final overlapStart = normalizedTenancyStart.isAfter(billingStart)
        ? normalizedTenancyStart
        : billingStart;

    final overlapEnd = normalizedTenancyEnd.isBefore(billingEndInclusive)
        ? normalizedTenancyEnd
        : billingEndInclusive;

    if (overlapStart.isAfter(overlapEnd)) {
      return null;
    }

    return (overlapStart, overlapEnd);
  }

  String _targetKey(TenancyBillingTarget target) {
    return [
      target.unitId,
      target.tenantId,
      _formatDateKey(target.tenancyStart),
      _formatDateKey(target.tenancyEnd),
    ].join('_');
  }

  String _formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  DateTime _previousDay(DateTime date) =>
      DateTime(date.year, date.month, date.day - 1);

  String? _normalizeOptionalId(String? value) {
    if (value == null) {
      return null;
    }
    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }
}
