import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/category_icons.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_search_field.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/month_filter_bar.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wallet_provider.dart';
import 'category_breakdown.dart';

/// What [MoneyRecords] shows of an income or an expense.
typedef MoneyRecord = ({
  String id,
  String title,
  String? note,
  double amount,
  String currency,
  DateTime date,
  String categoryId,
  String? walletId,
  bool fromTask,
});

typedef MoneyCategory = ({String id, String name, int icon});

/// The words that differ between income and expenses, as translation keys.
typedef MoneyRecordLabels = ({
  String total,
  String empty,
  String noMatches,
  String add,
  String delete,
});

/// Income or expenses: search, months, the total by category, then the
/// records. A sliver, so that it scrolls with the page around it.
class MoneyRecords extends StatefulWidget {
  const MoneyRecords({
    super.key,
    required this.keyPrefix,
    required this.records,
    required this.categories,
    required this.currency,
    required this.barColor,
    required this.emptyIcon,
    required this.labels,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    this.amountColor,
    this.padding = EdgeInsetsDirectional.zero,
    this.folds = false,
  });

  /// Tells the keys of the two lists apart.
  final String keyPrefix;
  final List<MoneyRecord> records;
  final List<MoneyCategory> categories;

  /// Of the totals. Each record shows the currency it was saved with.
  final String currency;
  final Color barColor;
  final Color? amountColor;
  final IconData emptyIcon;
  final MoneyRecordLabels labels;
  final VoidCallback onAdd;
  final ValueChanged<String> onEdit;
  final ValueChanged<String> onDelete;

  /// The page's gutters. The months scroll under them.
  final EdgeInsetsDirectional padding;

  /// Starts with the latest records only, for pages that go on under them.
  final bool folds;

  @override
  State<MoneyRecords> createState() => _MoneyRecordsState();
}

class _MoneyRecordsState extends State<MoneyRecords> {
  static const _folded = 10;

  final _search = TextEditingController();
  DateTime? _month;
  String? _categoryId;
  bool _expanded = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _search.clear();
    _month = null;
    _categoryId = null;
  });

  /// The records of the month and search; the categories split these.
  List<MoneyRecord> _matching() {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final record in widget.records)
        if ((_month == null ||
                (record.date.year == _month!.year &&
                    record.date.month == _month!.month)) &&
            (query.isEmpty ||
                record.title.toLowerCase().contains(query) ||
                (record.note?.toLowerCase().contains(query) ?? false)))
          record,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final sides = widget.padding;
    if (widget.records.isEmpty) {
      return SliverPadding(
        padding: sides,
        sliver: SliverToBoxAdapter(
          child: AppEmptyState(
            icon: widget.emptyIcon,
            title: widget.labels.empty.tr(),
            ctaLabel: widget.labels.add.tr(),
            onCta: widget.onAdd,
          ),
        ),
      );
    }
    context.select<SettingsProvider, (bool, double, double)>(
      (s) => (s.hideAmounts, s.usdToEgp, s.usdToSar),
    );
    final settings = context.read<SettingsProvider>();
    // Balances change with every record; names hardly ever do.
    context.select<WalletProvider, String>(
      (w) => w.paymentMethods.map((m) => '${m.id}:${m.name}').join('|'),
    );
    final wallets = {
      for (final wallet in context.read<WalletProvider>().paymentMethods)
        wallet.id: wallet.name,
    };
    double value(MoneyRecord record) =>
        settings.convert(record.amount, record.currency, widget.currency);

    final matching = _matching();
    final totals = <String, double>{};
    for (final record in matching) {
      totals.update(
        record.categoryId,
        (sum) => sum + value(record),
        ifAbsent: () => value(record),
      );
    }
    // Another month may not have the chosen category.
    final category = totals.containsKey(_categoryId) ? _categoryId : null;
    final shown = category == null
        ? matching
        : [
            for (final record in matching)
              if (record.categoryId == category) record,
          ];
    final categories = {for (final c in widget.categories) c.id: c};
    final filtered =
        _month != null || category != null || _search.text.trim().isNotEmpty;
    final fold = widget.folds && !_expanded && shown.length > _folded + 1;
    final rows = fold ? _folded : shown.length;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: _filters(sides)),
        SliverPadding(
          padding: sides,
          sliver: SliverToBoxAdapter(
            child: shown.isEmpty
                ? AppEmptyState(
                    icon: CupertinoIcons.search,
                    title: widget.labels.noMatches.tr(),
                    ctaLabel: 'clearFilters'.tr(),
                    onCta: _clear,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _total(
                        context,
                        shown.fold(0, (sum, record) => sum + value(record)),
                        filtered: filtered,
                      ),
                      CategoryBreakdown(
                        totals: totals,
                        names: {
                          for (final c in categories.values) c.id: c.name,
                        },
                        currency: widget.currency,
                        color: widget.barColor,
                        keyPrefix: widget.keyPrefix,
                        selected: category,
                        onSelected: (id) => setState(() => _categoryId = id),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
          ),
        ),
        SliverPadding(
          padding: sides,
          sliver: SliverList.builder(
            itemCount: rows + (fold ? 1 : 0),
            itemBuilder: (context, index) => index == rows
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppTextButton(
                      key: ValueKey('${widget.keyPrefix}-show-all'),
                      label: 'showAllCount'.tr(args: ['${shown.length}']),
                      onPressed: () => setState(() => _expanded = true),
                    ),
                  )
                : _Row(
                    record: shown[index],
                    keyPrefix: widget.keyPrefix,
                    category: categories[shown[index].categoryId],
                    wallet: wallets[shown[index].walletId],
                    amountColor: widget.amountColor,
                    deleteLabel: widget.labels.delete.tr(),
                    divider: index < rows - 1,
                    onTap: () => widget.onEdit(shown[index].id),
                    onDelete: () => widget.onDelete(shown[index].id),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _filters(EdgeInsetsDirectional sides) => LayoutBuilder(
    builder: (context, constraints) {
      final search = AppSearchField(
        key: ValueKey('${widget.keyPrefix}-search'),
        controller: _search,
        placeholder: 'searchIncome'.tr(),
        onChanged: (_) => setState(() {}),
      );
      Widget months(EdgeInsetsGeometry padding) => MonthFilterBar(
        months: MonthFilterBar.monthsOf(widget.records.map((e) => e.date)),
        selected: _month,
        padding: padding,
        onSelected: (month) => setState(() => _month = month),
      );
      if (constraints.maxWidth - sides.horizontal >= 520) {
        return Row(
          children: [
            SizedBox(
              width: 220 + sides.start,
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: sides.start),
                child: search,
              ),
            ),
            Expanded(
              child: months(
                EdgeInsetsDirectional.only(start: 12, end: sides.end),
              ),
            ),
          ],
        );
      }
      return Column(
        children: [
          Padding(padding: sides, child: search),
          months(sides),
        ],
      );
    },
  );

  Widget _total(BuildContext context, double total, {required bool filtered}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 14,
              children: [
                Flexible(
                  child: Text(
                    widget.labels.total.tr(),
                    style: AppText.cardTitle(context),
                  ),
                ),
                if (filtered)
                  Flexible(
                    child: AppTextButton(
                      label: 'clearFilters'.tr(),
                      onPressed: _clear,
                    ),
                  ),
              ],
            ),
            Text(
              context.read<SettingsProvider>().formatMoney(
                total,
                widget.currency,
              ),
              textDirection: TextDirection.ltr,
              style: AppText.cardTitle(
                context,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.record,
    required this.keyPrefix,
    required this.category,
    required this.wallet,
    required this.amountColor,
    required this.deleteLabel,
    required this.divider,
    required this.onTap,
    required this.onDelete,
  });

  final MoneyRecord record;
  final String keyPrefix;
  final MoneyCategory? category;
  final String? wallet;
  final Color? amountColor;
  final String deleteLabel;
  final bool divider;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final date =
        (record.date.year == DateTime.now().year
                ? DateFormat.MMMd(locale)
                : DateFormat.yMMMd(locale))
            .format(record.date);
    final row = Row(
      children: [
        Expanded(
          child: AppRow(
            minHeight: 62,
            divider: false,
            stacks: true,
            onTap: onTap,
            leading: AppRowIcon(
              category == null
                  ? CupertinoIcons.tag
                  : CategoryIcons.iconForCode(category!.icon),
            ),
            title: record.title,
            subtitle: Wrap(
              spacing: 12,
              children: [
                Text(date),
                if (wallet case final name?) Text(name),
                if (record.fromTask) Text('fromPaidTask'.tr()),
              ],
            ),
            trailing: Text(
              context.read<SettingsProvider>().formatMoney(
                record.amount,
                record.currency,
              ),
              textDirection: TextDirection.ltr,
              style: AppText.amount(
                context,
                amountColor ?? AppColors.label.resolveFrom(context),
              ).copyWith(fontSize: 15),
            ),
          ),
        ),
        CupertinoButton(
          key: ValueKey('delete-$keyPrefix-${record.id}'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: onDelete,
          child: Icon(
            CupertinoIcons.delete,
            color: AppColors.secondaryLabel(context),
            size: 17,
            semanticLabel: '$deleteLabel: ${record.title}',
          ),
        ),
      ],
    );
    return divider
        ? DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.separator(context)),
              ),
            ),
            child: row,
          )
        : row;
  }
}
