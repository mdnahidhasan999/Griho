// noinspection SpellCheckingInspection
import 'package:flutter/material.dart';

import '../../../../core/design_system/design_system.dart';
import '../../domain/entities/billing_rule.dart';
import '../../domain/entities/monthly_bill.dart';

String formatBillingAmount(num? amount) {
  if (amount == null) {
    return '0';
  }
  final doubleValue = amount.toDouble();
  if (!doubleValue.isFinite) {
    return '0';
  }
  if (doubleValue == doubleValue.roundToDouble()) {
    return doubleValue.toStringAsFixed(0);
  }
  return doubleValue.toStringAsFixed(2);
}

String formatBillingMonthYear(DateTime date) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final safeMonth = date.month.clamp(1, 12);
  return '${months[safeMonth - 1]} ${date.year}';
}

String formatBillingShortDate(DateTime date) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day/$month/${local.year}';
}

String billingChargeTypeLabel(BillingChargeType type) => switch (type) {
  BillingChargeType.water => 'Water Bill',
  BillingChargeType.gas => 'Gas Bill',
  BillingChargeType.garbage => 'Garbage Collection',
  BillingChargeType.serviceCharge => 'Service / Maintenance',
  BillingChargeType.electricity => 'Electricity Bill',
  BillingChargeType.other => 'Other Utility',
};

IconData billingChargeTypeIcon(BillingChargeType type) => switch (type) {
  BillingChargeType.water => Iconsax.drop,
  BillingChargeType.gas => Iconsax.flash_1,
  BillingChargeType.garbage => Iconsax.trash,
  BillingChargeType.serviceCharge => Iconsax.broom,
  BillingChargeType.electricity => Iconsax.electricity,
  BillingChargeType.other => Iconsax.receipt_item,
};

String monthlyBillTypeLabel(MonthlyBillType type) => switch (type) {
  MonthlyBillType.rent => 'House Rent',
  MonthlyBillType.water => 'Water Bill',
  MonthlyBillType.gas => 'Gas Bill',
  MonthlyBillType.garbage => 'Garbage Fee',
  MonthlyBillType.serviceCharge => 'Service Charge',
  MonthlyBillType.electricity => 'Electricity Bill',
  MonthlyBillType.other => 'Utility Bill',
};

IconData monthlyBillTypeIcon(MonthlyBillType type) => switch (type) {
  MonthlyBillType.rent => Iconsax.home_2,
  MonthlyBillType.water => Iconsax.drop,
  MonthlyBillType.gas => Iconsax.flash_1,
  MonthlyBillType.garbage => Iconsax.trash,
  MonthlyBillType.serviceCharge => Iconsax.broom,
  MonthlyBillType.electricity => Iconsax.electricity,
  MonthlyBillType.other => Iconsax.receipt_item,
};

String cleanBillingError(Object error) {
  final cleaned = error
      .toString()
      .replaceFirst(
        RegExp(
          r'^(Exception:\s*|ArgumentError:\s*Invalid argument\(s\):\s*|Invalid argument\(s\):\s*|StateError:\s*Bad state:\s*|Bad state:\s*)',
        ),
        '',
      )
      .trim();
  return cleaned.isEmpty ? 'Something went wrong. Please try again.' : cleaned;
}

class BillingStatusChip extends StatelessWidget {
  const BillingStatusChip({super.key, required this.status});

  final MonthlyBillStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      MonthlyBillStatus.paid => ('PAID', GrihoColors.emerald),
      MonthlyBillStatus.partiallyPaid => ('PARTIAL', GrihoColors.warning),
      MonthlyBillStatus.overdue => ('OVERDUE', GrihoColors.error),
      MonthlyBillStatus.cancelled => ('CANCELLED', Colors.blueGrey),
      MonthlyBillStatus.unpaid => ('UNPAID', GrihoColors.warning),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}
