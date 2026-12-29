import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import '../expense_categories_screen.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:provider/provider.dart';
import '../../../models/expense_category.dart';

class ExpenseSummaryChart extends StatefulWidget {
  final Map<String, double> expensesByCategory;
  final List<ExpenseCategory> categories;
  final double total;
  final String currency;

  const ExpenseSummaryChart({
    super.key,
    required this.expensesByCategory,
    required this.categories,
    required this.total,
    this.currency = 'USD',
  });

  @override
  State<ExpenseSummaryChart> createState() => _ExpenseSummaryChartState();
}

class _ExpenseSummaryChartState extends State<ExpenseSummaryChart> {
  int _touchedIndex = -1;

  List<MapEntry<String, double>> get _sortedEntries {
    final entries = widget.expensesByCategory.entries.toList();
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  ExpenseCategory _categoryFor(String id) {
    return widget.categories.firstWhere(
      (c) => c.id == id,
      orElse: () => ExpenseCategory(
        id: id,
        name: id,
        color: AppColors.uncategorized.toARGB32(),
        icon: 0xe8b8,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.expensesByCategory.isEmpty) return const SizedBox.shrink();

    final sortedEntries = _sortedEntries;

    return Column(
      children: [
        // ── Donut Chart + Center Label ────────────────────────────────────
        SizedBox(
          height: 236,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        final none =
                            !event.isInterestedForInteractions ||
                            response == null ||
                            response.touchedSection == null;
                        final index = none
                            ? -1
                            : response.touchedSection!.touchedSectionIndex;
                        if (index == _touchedIndex) return;
                        setState(() => _touchedIndex = index);
                      },
                    ),
                    sections: _buildSections(sortedEntries),
                    centerSpaceRadius: 68,
                    sectionsSpace: 3,
                    startDegreeOffset: -90,
                  ),
                  duration: AppMotion.of(
                    context,
                    const Duration(milliseconds: 150),
                  ),
                ),
              ),
              _buildCenterLabel(sortedEntries),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── Legend ───────────────────────────────────────────────────────
        _buildLegend(sortedEntries),
      ],
    );
  }

  // ── Sections ───────────────────────────────────────────────────────────────

  List<PieChartSectionData> _buildSections(
    List<MapEntry<String, double>> entries,
  ) {
    return List.generate(entries.length, (i) {
      final entry = entries[i];
      final cat = _categoryFor(entry.key);
      final isTouched = i == _touchedIndex;

      return PieChartSectionData(
        color: Color(cat.color),
        value: entry.value,
        // The legend carries the percentages: text on a category colour can be
        // unreadable.
        showTitle: false,
        radius: isTouched ? 50 : 44,
        borderSide: isTouched
            ? BorderSide(
                color: AppColors.label.resolveFrom(context),
                width: 2.5,
              )
            : const BorderSide(width: 0),
        badgeWidget: isTouched ? _buildBadge(cat.color) : null,
        badgePositionPercentageOffset: 1.1,
      );
    });
  }

  Widget _buildBadge(int color) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: Color(color),
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.label.resolveFrom(context),
          width: 2,
        ),
      ),
    );
  }

  // ── Center Label ───────────────────────────────────────────────────────────

  Widget _buildCenterLabel(List<MapEntry<String, double>> entries) {
    // Rebuild the chart only when hide-amounts changes, not on unrelated
    // settings churn (e.g. the twice-per-refresh isFetchingRates flag).
    context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final settings = context.read<SettingsProvider>();
    final bool hasTouched =
        _touchedIndex >= 0 && _touchedIndex < entries.length;
    final entry = hasTouched ? entries[_touchedIndex] : null;
    final cat = entry != null ? _categoryFor(entry.key) : null;
    final pct = (entry != null && widget.total > 0)
        ? (entry.value / widget.total * 100)
        : null;

    return AnimatedSwitcher(
      duration: AppMotion.of(context, const Duration(milliseconds: 200)),
      child: hasTouched && cat != null
          ? Column(
              key: ValueKey('touched_$_touchedIndex'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Color(cat.color).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      ExpenseCategoriesScreen.iconForCode(cat.icon),
                      size: 18,
                      color: Color(cat.color),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  cat.name,
                  style: AppText.bodySecondary(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.label.resolveFrom(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  settings.formatMoney(entry!.value, widget.currency),
                  style: AppText.amount(
                    context,
                    AppColors.label.resolveFrom(context),
                  ),
                ),
                if (pct != null)
                  Text(
                    '${pct.toStringAsFixed(1)}%',
                    style: AppText.caption(context),
                  ),
              ],
            )
          : Column(
              key: const ValueKey('total'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('total'.tr(), style: AppText.caption(context)),
                const SizedBox(height: 2),
                Text(
                  settings.formatMoney(widget.total, widget.currency),
                  style: AppText.heading(context).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
    );
  }

  // ── Legend ─────────────────────────────────────────────────────────────────

  Widget _buildLegend(List<MapEntry<String, double>> entries) {
    context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final settings = context.read<SettingsProvider>();
    return Column(
      children: List.generate(entries.length, (i) {
        final entry = entries[i];
        final cat = _categoryFor(entry.key);
        final pct = widget.total > 0 ? (entry.value / widget.total * 100) : 0.0;
        final isSelected = i == _touchedIndex;
        final barWidth = widget.total > 0 ? (entry.value / widget.total) : 0.0;

        final row = GestureDetector(
          onTap: () => setState(() => _touchedIndex = isSelected ? -1 : i),
          child: AnimatedContainer(
            duration: AppMotion.of(context, const Duration(milliseconds: 200)),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? Color(cat.color).withValues(alpha: 0.08)
                  : AppColors.cardBackground(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isSelected
                    ? Color(cat.color).withValues(alpha: 0.4)
                    : AppColors.separator(context),
                width: isSelected ? 1.5 : 0.8,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Color(cat.color).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Center(
                        child: Icon(
                          ExpenseCategoriesScreen.iconForCode(cat.icon),
                          size: 16,
                          color: Color(cat.color),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                cat.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.bodySecondary(context).copyWith(
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: AppColors.label.resolveFrom(context),
                                ),
                              ),
                              Text(
                                settings.formatMoney(
                                  entry.value,
                                  widget.currency,
                                ),
                                style: AppText.bodySecondary(context).copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.label.resolveFrom(context),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Color(
                                    cat.color,
                                  ).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.xs,
                                  ),
                                ),
                                child: Text(
                                  '${pct.toStringAsFixed(1)}%',
                                  style: AppText.caption(context).copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.label.resolveFrom(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                            child: Stack(
                              children: [
                                Container(
                                  height: 4,
                                  color: Color(
                                    cat.color,
                                  ).withValues(alpha: 0.12),
                                ),
                                AnimatedFractionallySizedBox(
                                  duration: AppMotion.of(
                                    context,
                                    const Duration(milliseconds: 600),
                                  ),
                                  curve: Curves.easeOutCubic,
                                  widthFactor: barWidth.clamp(0.0, 1.0),
                                  child: Container(
                                    height: 4,
                                    color: Color(cat.color),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        return row;
      }),
    );
  }
}
