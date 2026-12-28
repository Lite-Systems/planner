import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../providers/expenses_provider.dart';
import '../../../providers/income_provider.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wallet_provider.dart';
import '../../settings/payment_methods_screen.dart';
import '../../shell/app_sections.dart';
import 'cash_flow_chart.dart';
import 'exchange_rates.dart';

/// The totals, exchange rates and cash flow above both Money lists.
class MoneySummary extends StatelessWidget {
  const MoneySummary({super.key});

  @override
  Widget build(BuildContext context) {
    final (hidden, expenses) = context.select<SettingsProvider, (bool, bool)>(
      (s) => (s.hideAmounts, s.isExpensesEnabled),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Totals(),
          if (!hidden) ...[
            const ExchangeRates(),
            CashFlowChart(
              expensesEnabled: expenses,
              foldable: AppLayout.of(context).isCompact,
            ),
          ],
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = constraints.maxWidth >= 700
          ? 4
          : constraints.maxWidth >= 280 * scale
          ? 2
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(
            width: width,
            child: Consumer2<WalletProvider, SettingsProvider>(
              builder: (context, wallet, settings, _) => _Total(
                id: 'wallet',
                title: 'wallet'.tr(),
                amount: wallet.paymentMethods.fold(
                  0,
                  (sum, m) => sum + wallet.balanceFor(m, settings: settings),
                ),
                settings: settings,
                onTap: () => Navigator.of(context).push(
                  NoAnimationPageRoute(
                    builder: (_) => const PaymentMethodsScreen(),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: width,
            child: Consumer2<ProjectProvider, SettingsProvider>(
              builder: (context, projects, settings, _) {
                var pending = 0.0;
                for (final project in projects.projects) {
                  for (final task in projects.getTasks(project.id)) {
                    if (!task.isArchived && !task.isPaid) {
                      pending += settings.convert(task.cost, task.currency);
                    }
                  }
                }
                return _Total(
                  id: 'pending',
                  title: 'pendingPayment'.tr(),
                  amount: pending,
                  settings: settings,
                  onTap: () =>
                      AppShellScope.read(context)?.goTo(AppSection.projects),
                );
              },
            ),
          ),
          SizedBox(
            width: width,
            child: Consumer2<IncomeProvider, SettingsProvider>(
              builder: (_, income, settings, _) => _Total(
                id: 'income',
                title: 'totalIncome'.tr(),
                amount: _income(income, settings),
                settings: settings,
              ),
            ),
          ),
          SizedBox(
            width: width,
            child:
                Consumer3<IncomeProvider, ExpensesProvider, SettingsProvider>(
                  builder: (_, income, expenses, settings, _) => _Total(
                    id: 'balance',
                    title: 'netBalance'.tr(),
                    amount:
                        _income(income, settings) -
                        expenses.expenses.fold<double>(
                          0,
                          (sum, e) =>
                              sum + settings.convert(e.amount, e.currency),
                        ),
                    settings: settings,
                  ),
                ),
          ),
        ],
      );
    },
  );

  static double _income(IncomeProvider income, SettingsProvider settings) =>
      income.incomes.fold(
        0,
        (sum, e) => sum + settings.convert(e.amount, e.currency),
      );
}

/// One total. It opens a page only when it has somewhere to go.
class _Total extends StatelessWidget {
  const _Total({
    required this.id,
    required this.title,
    required this.amount,
    required this.settings,
    this.onTap,
  });

  final String id;
  final String title;
  final double amount;
  final SettingsProvider settings;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = AppText.amount(
      context,
      amount < 0 ? AppColors.danger : AppColors.label.resolveFrom(context),
    ).copyWith(fontSize: 19);
    final content = Container(
      key: ValueKey('money-total-$id'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: AppCard.container(context, radius: AppRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.bodySecondary(context),
                ),
              ),
              if (onTap != null)
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 13,
                  color: AppColors.secondaryLabel(context),
                ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              settings.formatMoney(amount),
              textDirection: TextDirection.ltr,
              style: style,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: content,
    );
  }
}
