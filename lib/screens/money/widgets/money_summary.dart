import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/amount_tiles.dart';
import '../../../providers/expenses_provider.dart';
import '../../../providers/income_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wallet_provider.dart';
import '../../settings/payment_methods_screen.dart';
import 'awaiting_payment.dart';
import 'cash_flow_chart.dart';
import 'exchange_rates.dart';

/// What stands above both Money lists: the totals, finished work that is not
/// paid yet, the cash flow and the exchange rates.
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
          _Totals(expensesEnabled: expenses),
          const AwaitingPayment(),
          if (!hidden) ...[
            CashFlowChart(
              expensesEnabled: expenses,
              foldable: AppLayout.of(context).isCompact,
            ),
            const ExchangeRates(),
          ],
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.expensesEnabled});

  final bool expensesEnabled;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final income = context.select<IncomeProvider, double>(
      (p) => p.incomes.fold(
        0,
        (sum, e) => sum + settings.convert(e.amount, e.currency),
      ),
    );
    final spent = context.select<ExpensesProvider, double>(
      (p) => p.expenses.fold(
        0,
        (sum, e) => sum + settings.convert(e.amount, e.currency),
      ),
    );
    final wallets = context.select<WalletProvider, double>(
      (p) => p.paymentMethods.fold(
        0,
        (sum, m) => sum + p.balanceFor(m, settings: settings),
      ),
    );
    Color? negative(double amount) => amount < 0 ? AppColors.danger : null;
    return AmountTiles(
      keyPrefix: 'money-total',
      tiles: [
        // Without the expenses module nothing would explain the difference
        // between income and net balance.
        if (expensesEnabled)
          AmountTile(
            id: 'balance',
            label: 'netBalance'.tr(),
            amount: settings.formatMoney(income - spent),
            color: negative(income - spent),
          ),
        AmountTile(
          id: 'income',
          label: 'totalIncome'.tr(),
          amount: settings.formatMoney(income),
        ),
        if (expensesEnabled)
          AmountTile(
            id: 'expenses',
            label: 'totalExpenses'.tr(),
            amount: settings.formatMoney(spent),
          ),
        AmountTile(
          id: 'wallet',
          label: 'wallet'.tr(),
          amount: settings.formatMoney(wallets),
          color: negative(wallets),
          onTap: () => Navigator.of(context).push(
            NoAnimationPageRoute(builder: (_) => const PaymentMethodsScreen()),
          ),
        ),
      ],
    );
  }
}
