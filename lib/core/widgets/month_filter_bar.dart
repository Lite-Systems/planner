import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';

/// Horizontal "All, December 2026, ..." chips shared by income and expenses.
class MonthFilterBar extends StatelessWidget {
  const MonthFilterBar({
    super.key,
    required this.months,
    required this.selected,
    required this.onSelected,
    this.gradient = AppColors.expenseGradient,
  });

  final List<DateTime> months;

  /// Null means every month.
  final DateTime? selected;
  final ValueChanged<DateTime?> onSelected;
  final List<Color> gradient;

  /// Distinct months of [dates], latest first.
  static List<DateTime> monthsOf(Iterable<DateTime> dates) =>
      {for (final d in dates) DateTime(d.year, d.month)}.toList()
        ..sort((a, b) => b.compareTo(a));

  @override
  Widget build(BuildContext context) {
    if (months.isEmpty) return const SizedBox.shrink();
    final isDark = AppColors.isDark(context);
    return Container(
      height: 38 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: months.length + 1,
        itemBuilder: (context, index) {
          final month = index == 0 ? null : months[index - 1];
          final isSelected = month == selected;
          return Semantics(
            button: true,
            selected: isSelected,
            child: AppClickable(
              onTap: () => onSelected(month),
              child: Container(
                key: ValueKey(
                  month == null
                      ? 'month-all'
                      : 'month-${month.year}-${month.month}',
                ),
                margin: const EdgeInsetsDirectional.only(end: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? LinearGradient(colors: gradient)
                      : null,
                  color: isSelected
                      ? null
                      : (isDark
                            ? AppColors.cardDark
                            : AppColors.elevatedBackground(context)),
                  borderRadius: BorderRadius.circular(40),
                  border: Border.all(
                    color: isSelected
                        ? CupertinoColors.transparent
                        : AppColors.separator(context),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  month == null
                      ? 'all'.tr()
                      : DateFormat.yMMMM(
                          context.locale.toString(),
                        ).format(month),
                  style: TextStyle(
                    color: isSelected
                        ? CupertinoColors.white
                        : CupertinoColors.label.resolveFrom(context),
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
