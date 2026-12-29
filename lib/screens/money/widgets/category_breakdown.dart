import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../providers/settings_provider.dart';

/// How a total splits over its categories, largest first. Choosing one shows
/// only its records, and choosing it again shows them all.
class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({
    super.key,
    required this.totals,
    required this.names,
    required this.currency,
    required this.color,
    required this.keyPrefix,
    required this.selected,
    required this.onSelected,
  });

  /// Amounts by category id, in [currency].
  final Map<String, double> totals;
  final Map<String, String> names;
  final String currency;
  final Color color;
  final String keyPrefix;
  final String? selected;
  final ValueChanged<String?> onSelected;

  double get total => totals.values.fold(0, (sum, value) => sum + value);

  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  static const _folded = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    final entries = widget.totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final fold = !_expanded && entries.length > _folded + 1;
    final shown = [
      ...entries.take(fold ? _folded : entries.length),
      // The chosen category never folds away.
      if (fold) ...entries.skip(_folded).where((e) => e.key == widget.selected),
    ];
    final total = widget.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in shown)
          _bar(
            context,
            entry.key,
            settings.formatMoney(entry.value, widget.currency),
            // Bars would tell the proportions of amounts that are hidden.
            settings.hideAmounts || total <= 0 ? null : entry.value / total,
          ),
        if (fold)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppTextButton(
              label: 'showAllCount'.tr(args: ['${entries.length}']),
              onPressed: () => setState(() => _expanded = true),
            ),
          ),
      ],
    );
  }

  Widget _bar(BuildContext context, String id, String amount, double? part) {
    final selected = widget.selected == id;
    final style = AppText.body(context).copyWith(
      fontSize: 14,
      fontWeight: selected ? FontWeight.w600 : null,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      selected: selected,
      child: CupertinoButton(
        key: ValueKey('${widget.keyPrefix}-category-$id'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => widget.onSelected(selected ? null : id),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: selected ? AppColors.selected(context) : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Padding(
            // In line with the records under it until it is chosen.
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 10 : 0,
              vertical: 7,
            ),
            child: Column(
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        widget.names[id] ?? 'other'.tr(),
                        style: style,
                      ),
                    ),
                    Text(
                      amount,
                      textDirection: TextDirection.ltr,
                      style: style,
                    ),
                  ],
                ),
                if (part != null) ...[
                  const SizedBox(height: 6),
                  AppProgressBar(value: part, color: widget.color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
