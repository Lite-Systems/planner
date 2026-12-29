import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../utils/app_tokens.dart';
import 'app_chips.dart';

/// Horizontal "All, December 2026, ..." chips shared by income and expenses.
class MonthFilterBar extends StatelessWidget {
  const MonthFilterBar({
    super.key,
    required this.months,
    required this.selected,
    required this.onSelected,
    this.padding = AppSpacing.screenH,
  });

  final List<DateTime> months;

  /// Null means every month.
  final DateTime? selected;
  final ValueChanged<DateTime?> onSelected;
  final EdgeInsetsGeometry padding;

  /// Distinct months of [dates], latest first.
  static List<DateTime> monthsOf(Iterable<DateTime> dates) =>
      {for (final d in dates) DateTime(d.year, d.month)}.toList()
        ..sort((a, b) => b.compareTo(a));

  @override
  Widget build(BuildContext context) {
    if (months.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 44 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: months.length + 1,
        itemBuilder: (context, index) {
          final month = index == 0 ? null : months[index - 1];
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
            child: AppFilterChip(
              key: ValueKey(
                month == null
                    ? 'month-all'
                    : 'month-${month.year}-${month.month}',
              ),
              label: month == null
                  ? 'all'.tr()
                  : DateFormat.yMMMM(context.locale.toString()).format(month),
              selected: month == selected,
              onTap: () => onSelected(month),
            ),
          );
        },
      ),
    );
  }
}
