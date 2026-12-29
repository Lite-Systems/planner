import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/monthly_totals.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../providers/expenses_provider.dart';
import '../../../providers/income_provider.dart';
import '../../../providers/settings_provider.dart';

/// Income and expenses of the last six months, in the app currency: as bars,
/// and as a table on request. Renders nothing until one of those months has a
/// transaction.
class CashFlowChart extends StatefulWidget {
  const CashFlowChart({
    super.key,
    required this.expensesEnabled,
    this.padding = EdgeInsets.zero,
  });

  final bool expensesEnabled;

  /// Around the section, and gone with it when there is nothing to show.
  final EdgeInsetsGeometry padding;

  @override
  State<CashFlowChart> createState() => _CashFlowChartState();
}

class _CashFlowChartState extends State<CashFlowChart> {
  bool _table = false;

  bool get expensesEnabled => widget.expensesEnabled;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final income = context.watch<IncomeProvider>().incomes;
    final expenses = context.watch<ExpensesProvider>().expenses;
    final months = monthlyTotals(
      incomes: income,
      expenses: expensesEnabled ? expenses : const [],
      now: DateTime.now(),
      convert: settings.convert,
    );
    final highest = months.fold(
      0.0,
      (high, m) => math.max(high, math.max(m.income, m.expense)),
    );
    if (highest <= 0) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: Column(
        key: const ValueKey('money-cash-flow'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          const SizedBox(height: 14),
          _chart(context, months, highest, settings),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              expanded: _table,
              child: AppTextButton(
                key: const ValueKey('cash-flow-table'),
                label: 'showAsTable'.tr(),
                icon: _table
                    ? CupertinoIcons.chevron_up
                    : CupertinoIcons.chevron_down,
                onPressed: () => setState(() => _table = !_table),
              ),
            ),
          ),
          if (_table) _monthTable(context, months, settings),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 16,
    runSpacing: 8,
    children: [
      Semantics(
        header: true,
        child: Text(
          (expensesEnabled ? 'cashFlowTitle' : 'cashFlowIncomeOnly').tr(),
          style: AppText.cardTitle(context),
        ),
      ),
      if (expensesEnabled)
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _legend(context, 'income'.tr(), AppColors.chartIncome(context)),
            _legend(context, 'expenses'.tr(), AppColors.chartExpense(context)),
          ],
        ),
    ],
  );

  Widget _monthTable(
    BuildContext context,
    List<MonthTotals> months,
    SettingsProvider settings,
  ) {
    final locale = context.locale.toString();
    final heading = AppText.bodySecondary(context);
    final figures = AppText.note(
      context,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    Widget cell(Widget child, {bool first = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Align(
        alignment: first
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        // Shrinks before it is cut off, on a phone with large text.
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    return Table(
      columnWidths: const {0: FlexColumnWidth(0.7)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(color: AppColors.separator(context)),
      ),
      children: [
        TableRow(
          children: [
            for (final (index, title) in [
              'month',
              'income',
              if (expensesEnabled) ...['expenses', 'net'],
            ].indexed)
              cell(Text(title.tr(), style: heading), first: index == 0),
          ],
        ),
        for (final m in months.reversed)
          TableRow(
            children: [
              cell(
                Text(
                  DateFormat.MMM(locale).format(m.month),
                  style: AppText.note(context),
                ),
                first: true,
              ),
              for (final value in [
                m.income,
                if (expensesEnabled) ...[m.expense, m.net],
              ])
                cell(
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 8),
                    child: Text(
                      settings.formatMoney(value),
                      textDirection: ui.TextDirection.ltr,
                      style: value < 0
                          ? figures.copyWith(color: AppColors.danger(context))
                          : figures,
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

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
      Text(label, style: AppText.bodySecondary(context)),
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
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final compact = AppLayout.of(context).isCompact;

    BarChartRodData rod(double value, Color color) => BarChartRodData(
      toY: value,
      color: color,
      width: compact ? 17 : 23,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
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
              maxY: highest,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(
                border: Border(
                  bottom: BorderSide(color: AppColors.separator(context)),
                ),
              ),
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                leftTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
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
                        // The last bars are the month going on now.
                        style: shown[value.toInt()] == months.last
                            ? AppText.bodySecondary(context).copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.label.resolveFrom(context),
                              )
                            : AppText.bodySecondary(context),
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
                        fontWeight: FontWeight.w600,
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
                      rod(shown[i].income, AppColors.chartIncome(context)),
                      if (expensesEnabled)
                        rod(shown[i].expense, AppColors.chartExpense(context)),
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
