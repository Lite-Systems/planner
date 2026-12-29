import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../providers/expenses_provider.dart';
import '../../../providers/income_provider.dart';

/// This month's net balance, with the income and expenses behind it.
class MoneySummary extends StatelessWidget {
  const MoneySummary({super.key, required this.expensesEnabled});

  final bool expensesEnabled;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final now = DateTime.now();
    bool thisMonth(DateTime date) =>
        date.year == now.year && date.month == now.month;
    final income = context.select<IncomeProvider, double>(
      (p) => p.incomes
          .where((e) => thisMonth(e.date))
          .fold(0, (sum, e) => sum + settings.convert(e.amount, e.currency)),
    );
    // Without the expenses module nothing would explain the difference
    // between income and net balance.
    if (!expensesEnabled) {
      return AppBalance(
        key: const ValueKey('money-total-income'),
        label: 'incomeThisMonth'.tr(),
        amount: settings.formatMoney(income),
      );
    }
    final spent = context.select<ExpensesProvider, double>(
      (p) => p.expenses
          .where((e) => thisMonth(e.date))
          .fold(0, (sum, e) => sum + settings.convert(e.amount, e.currency)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppBalance(
          key: const ValueKey('money-total-balance'),
          label: 'netBalanceMonth'.tr(),
          amount: settings.formatMoney(income - spent),
          negative: income < spent,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 32,
          runSpacing: 6,
          children: [
            for (final (id, amount) in [
              ('income', income),
              ('expenses', spent),
            ])
              Wrap(
                key: ValueKey('money-total-$id'),
                spacing: 7,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    settings.formatMoney(amount),
                    textDirection: TextDirection.ltr,
                    style: AppText.total(
                      context,
                    ).copyWith(fontSize: 19, fontWeight: FontWeight.w500),
                  ),
                  Text(
                    id.tr(),
                    style: AppText.body(
                      context,
                    ).copyWith(color: AppColors.secondaryLabel(context)),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
