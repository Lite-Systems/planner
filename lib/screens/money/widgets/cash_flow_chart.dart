import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/monthly_totals.dart';
import '../../../providers/expenses_provider.dart';
import '../../../providers/income_provider.dart';
import '../../../providers/settings_provider.dart';

/// Income vs. expenses for the last six months, in the app currency. Renders
/// nothing until one of those months has a transaction.
class CashFlowChart extends StatefulWidget {
  const CashFlowChart({
    super.key,
    required this.expensesEnabled,
    this.foldable = false,
  });

  final bool expensesEnabled;

  /// Starts as one row that opens on tap, so a phone keeps the list in view.
  final bool foldable;

  /// Rounds the axis step to 1, 2 or 5 × 10ⁿ, giving at most five gridlines.
  static double axisStep(double maxValue) {
    if (maxValue <= 0) return 1;
    final raw = maxValue / 4;
    final magnitude = math
        .pow(10, (math.log(raw) / math.ln10).floor())
        .toDouble();
    for (final factor in const [1, 2, 5]) {
      if (raw <= factor * magnitude) return factor * magnitude;
    }
    return 10 * magnitude;
  }

  @override
  State<CashFlowChart> createState() => _CashFlowChartState();
}

class _CashFlowChartState extends State<CashFlowChart> {
  bool _open = false;

  bool get expensesEnabled => widget.expensesEnabled;

  @override
  Widget build(BuildContext context) =>
      Consumer3<IncomeProvider, ExpensesProvider, SettingsProvider>(
        builder: (context, income, expenses, settings, _) {
          final months = monthlyTotals(
            incomes: income.incomes,
            expenses: expensesEnabled ? expenses.expenses : const [],
            now: DateTime.now(),
            convert: settings.convert,
          );
          final highest = months.fold(
            0.0,
            (high, m) => math.max(high, math.max(m.income, m.expense)),
          );
          if (highest <= 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Container(
              key: const ValueKey('money-cash-flow'),
              decoration: AppCard.container(context),
              padding: widget.foldable && !_open
                  ? const EdgeInsets.symmetric(horizontal: 14)
                  : widget.foldable
                  ? const EdgeInsets.fromLTRB(14, 0, 14, 16)
                  : const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.foldable) _foldButton(context),
                  if (!widget.foldable || _open) ...[
                    _header(context),
                    const SizedBox(height: 18),
                    _chart(context, months, highest, settings),
                  ],
                ],
              ),
            ),
          );
        },
      );

  Widget _title(BuildContext context) => Text(
    (expensesEnabled ? 'cashFlowTitle' : 'cashFlowIncomeOnly').tr(),
    style: AppText.body(context).copyWith(fontWeight: FontWeight.w700),
  );

  Widget _foldButton(BuildContext context) => Semantics(
    expanded: _open,
    child: CupertinoButton(
      key: const ValueKey('cash-flow-fold'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      minimumSize: const Size(44, 48),
      onPressed: () => setState(() => _open = !_open),
      child: Row(
        children: [
          Expanded(child: _title(context)),
          const SizedBox(width: 8),
          Icon(
            _open ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
            size: 16,
            color: AppColors.secondaryLabel(context),
          ),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 16,
    runSpacing: 8,
    children: [
      if (!widget.foldable) _title(context),
      if (expensesEnabled)
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _legend(context, 'income'.tr(), AppColors.chartIncome),
            _legend(context, 'expenses'.tr(), AppColors.chartExpense),
          ],
        ),
    ],
  );

  Widget _legend(BuildContext context, String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.xs / 2),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: AppText.caption(context)),
    ],
  );

  Widget _chart(
    BuildContext context,
    List<MonthTotals> months,
    double highest,
    SettingsProvider settings,
  ) {
    final locale = context.locale.toString();
    // fl_chart always draws left to right; Arabic readers expect the reverse.
    final rtl = Directionality.of(context) == ui.TextDirection.rtl;
    final shown = rtl ? months.reversed.toList() : months;
    final step = CashFlowChart.axisStep(highest);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final axisStyle = AppText.caption(context);
    final compact = NumberFormat.compact(locale: 'en');

    BarChartRodData rod(double value, Color color) => BarChartRodData(
      toY: value,
      color: color,
      width: 14,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.xs),
      ),
    );

    final amountTitles = AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        interval: step,
        reservedSize: 40 * scale,
        getTitlesWidget: (value, meta) => SideTitleWidget(
          meta: meta,
          child: Text(compact.format(value), style: axisStyle),
        ),
      ),
    );

    return Semantics(
      label: [
        for (final m in months)
          '${DateFormat.yMMMM(locale).format(m.month)}: '
              '${'income'.tr()} ${settings.formatMoney(m.income)}'
              '${expensesEnabled ? ', ${'expenses'.tr()} ${settings.formatMoney(m.expense)}' : ''}',
      ].join('\n'),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 200 * scale,
          child: BarChart(
            duration: AppMotion.of(context, const Duration(milliseconds: 150)),
            BarChartData(
              minY: 0,
              maxY: (highest / step).ceil() * step,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: AppColors.separator(context), strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                leftTitles: rtl ? const AxisTitles() : amountTitles,
                rightTitles: rtl ? amountTitles : const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28 * scale,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        DateFormat.MMM(
                          locale,
                        ).format(shown[value.toInt()].month),
                        style: axisStyle,
                      ),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => AppColors.elevatedBackground(context),
                  tooltipBorder: BorderSide(
                    color: AppColors.separator(context),
                  ),
                  getTooltipItem: (group, _, _, _) {
                    final m = shown[group.x];
                    return BarTooltipItem(
                      DateFormat.yMMMM(locale).format(m.month),
                      AppText.caption(context).copyWith(
                        color: AppColors.label.resolveFrom(context),
                        fontWeight: FontWeight.w700,
                      ),
                      textDirection: Directionality.of(context),
                      children: [
                        for (final (label, value) in [
                          ('income', m.income),
                          if (expensesEnabled) ('expenses', m.expense),
                          if (expensesEnabled) ('netBalance', m.net),
                        ])
                          TextSpan(
                            text:
                                '\n${label.tr()}: ${settings.formatMoney(value)}',
                            style: AppText.caption(context).copyWith(
                              color: AppColors.label.resolveFrom(context),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              barGroups: [
                for (var i = 0; i < shown.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 2,
                    barRods: [
                      rod(shown[i].income, AppColors.chartIncome),
                      if (expensesEnabled)
                        rod(shown[i].expense, AppColors.chartExpense),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
