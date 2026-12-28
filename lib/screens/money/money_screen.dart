import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/kept_pages.dart';
import '../../providers/settings_provider.dart';
import '../expenses/expense_categories_screen.dart';
import '../expenses/expenses_screen.dart';
import '../income/income_categories_screen.dart';
import '../income/income_screen.dart';
import '../settings/payment_methods_screen.dart';
import '../shell/app_sections.dart';
import 'widgets/money_summary.dart';

/// Totals, then income and expenses as tabs. Income stands alone when the
/// expenses module is off.
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key, required this.tab, required this.onTab});

  final MoneyTab tab;
  final ValueChanged<MoneyTab> onTab;

  @override
  Widget build(BuildContext context) {
    final expensesEnabled = context.select<SettingsProvider, bool>(
      (s) => s.isExpensesEnabled,
    );
    final current = expensesEnabled ? tab : MoneyTab.income;
    void push(Widget page) =>
        Navigator.of(context).push(NoAnimationPageRoute(builder: (_) => page));

    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('money'.tr()),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HeaderButton(
              buttonKey: const ValueKey('money-categories'),
              icon: CupertinoIcons.tag,
              label:
                  (current == MoneyTab.income
                          ? 'incomeCategories'
                          : 'expenseCategories')
                      .tr(),
              onTap: () => push(
                current == MoneyTab.income
                    ? const IncomeCategoriesScreen()
                    : const ExpenseCategoriesScreen(),
              ),
            ),
            _HeaderButton(
              buttonKey: const ValueKey('money-wallets'),
              icon: CupertinoIcons.creditcard,
              label: 'paymentMethods'.tr(),
              onTap: () => push(const PaymentMethodsScreen()),
            ),
            const AppPrivacyButton(),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            if (expensesEnabled)
              AppLayout.constrain(
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: CupertinoSlidingSegmentedControl<MoneyTab>(
                    groupValue: current,
                    backgroundColor: AppColors.elevatedBackground(context),
                    thumbColor: AppColors.backgroundColor(context),
                    onValueChanged: (value) {
                      if (value != null) onTab(value);
                    },
                    children: {
                      for (final value in MoneyTab.values)
                        value: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            value.name.tr(),
                            key: ValueKey('money-tab-${value.name}'),
                          ),
                        ),
                    },
                  ),
                ),
                maxWidth: AppLayout.maxContentWidth,
              ),
            Expanded(
              child: KeptPages(
                index: current.index,
                builders: [
                  (_) => const IncomeScreen(header: MoneySummary()),
                  if (expensesEnabled)
                    (_) => const ExpensesScreen(header: MoneySummary()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: CupertinoButton(
      key: buttonKey,
      minimumSize: const Size(44, 44),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Icon(icon, size: 22, semanticLabel: label),
    ),
  );
}
