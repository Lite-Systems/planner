import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_layout.dart';
import '../../core/widgets/app_form.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/app_ui.dart';
import '../../providers/settings_provider.dart';
import '../expenses/expense_records.dart';
import '../income/income_records.dart';
import '../shell/add_sheet.dart';
import '../shell/app_search.dart';
import '../shell/app_sections.dart';
import 'widgets/awaiting_payment.dart';
import 'widgets/cash_flow_chart.dart';
import 'widgets/exchange_rates.dart';
import 'widgets/money_summary.dart';
import 'widgets/money_wallets.dart';

/// This month's balance, the last six months, then the income or expense
/// records. Unpaid work, wallets and rates stand beside them where there is
/// room. Income stands alone when the expenses module is off.
class MoneyScreen extends StatefulWidget {
  const MoneyScreen({super.key, required this.tab, required this.onTab});

  final MoneyTab tab;
  final ValueChanged<MoneyTab> onTab;

  @override
  State<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends State<MoneyScreen> {
  static const _gap = 32.0;

  /// The lists seen so far. Both stay in the page, so that search, filters and
  /// the place on the page survive switching between them.
  final _visited = <MoneyTab>{};

  @override
  Widget build(BuildContext context) {
    final (hidden, expensesEnabled) = context
        .select<SettingsProvider, (bool, bool)>(
          (s) => (s.hideAmounts, s.isExpensesEnabled),
        );
    final current = expensesEnabled ? widget.tab : MoneyTab.income;
    _visited.add(current);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = AppColumns(constraints.maxWidth);
        final gutter = columns.gutter;
        final main = _main(
          current: current,
          hidden: hidden,
          expensesEnabled: expensesEnabled,
          split: columns.split,
          sides: EdgeInsetsDirectional.only(
            start: gutter,
            end: columns.split ? columns.gap : gutter,
          ),
        );
        return CupertinoPageScaffold(
          navigationBar: AppNavigationBar(
            large: true,
            inset: gutter,
            middle: Text('money'.tr()),
            trailing: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [AppSearchButton(), AppPrivacyButton()],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: columns.split
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: main),
                      SizedBox(
                        width: columns.side,
                        child: SingleChildScrollView(
                          key: const PageStorageKey('money-side'),
                          primary: false,
                          padding: EdgeInsetsDirectional.fromSTEB(
                            AppColumns.sideInset,
                            8,
                            gutter,
                            40,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const AwaitingPayment(
                                padding: EdgeInsets.only(bottom: _gap),
                              ),
                              const MoneyWallets(),
                              if (!hidden) ...[
                                const SizedBox(height: _gap),
                                const ExchangeRates(),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : main,
          ),
        );
      },
    );
  }

  Widget _main({
    required MoneyTab current,
    required bool hidden,
    required bool expensesEnabled,
    required bool split,
    required EdgeInsetsDirectional sides,
  }) {
    Widget block(Widget child, {double top = 0}) => SliverPadding(
      padding: sides.add(EdgeInsets.only(top: top)),
      sliver: SliverToBoxAdapter(child: child),
    );
    return CustomScrollView(
      key: const PageStorageKey('money-scroll'),
      slivers: [
        block(MoneySummary(expensesEnabled: expensesEnabled), top: 8),
        if (!hidden)
          block(
            CashFlowChart(
              expensesEnabled: expensesEnabled,
              padding: const EdgeInsets.only(top: _gap),
            ),
          ),
        if (!split) ...[
          block(const AwaitingPayment(padding: EdgeInsets.only(top: _gap))),
          block(const MoneyWallets(compact: true), top: 20),
        ],
        block(_switch(current, expensesEnabled), top: split ? _gap : 20),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
        for (final tab in MoneyTab.values)
          if (_visited.contains(tab))
            SliverOffstage(
              key: ValueKey('money-list-${tab.name}'),
              offstage: tab != current,
              sliver: switch (tab) {
                MoneyTab.income => IncomeRecords(padding: sides, folds: !split),
                MoneyTab.expenses => ExpenseRecords(
                  padding: sides,
                  folds: !split,
                ),
              },
            ),
        if (!split && !hidden) block(const ExchangeRates(), top: _gap),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );
  }

  Widget _switch(MoneyTab current, bool expensesEnabled) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: expensesEnabled
              ? AppSegmented<MoneyTab>(
                  groupValue: current,
                  onValueChanged: widget.onTab,
                  children: {
                    for (final value in MoneyTab.values)
                      value: AppSegmentLabel(
                        value.name.tr(),
                        key: ValueKey('money-tab-${value.name}'),
                        selected: value == current,
                      ),
                  },
                )
              : SectionHeading(title: 'income'.tr()),
        ),
      ),
      const SizedBox(width: 12),
      AppTextButton(
        key: const ValueKey('money-add'),
        label: 'add'.tr(),
        icon: CupertinoIcons.add,
        onPressed: () => addEntry(
          context,
          current == MoneyTab.income ? AddKind.income : AddKind.expense,
        ),
      ),
    ],
  );
}
