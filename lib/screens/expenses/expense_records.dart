import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../models/expense.dart';
import '../../providers/expenses_provider.dart';
import '../../core/utils/form_route.dart';
import '../../providers/settings_provider.dart';
import '../money/widgets/money_records.dart';
import 'add_expense_screen.dart';
import '../../core/widgets/app_alert.dart';

/// The expense list, as a sliver of the Money page.
class ExpenseRecords extends StatelessWidget {
  const ExpenseRecords({
    super.key,
    this.padding = EdgeInsetsDirectional.zero,
    this.folds = false,
  });

  final EdgeInsetsDirectional padding;
  final bool folds;

  void _confirmDelete(BuildContext context, Expense expense) {
    final provider = context.read<ExpensesProvider>();
    showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => AppAlert(
        title: Text('deleteExpense'.tr()),
        content: Text('deleteExpenseConfirm'.tr()),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(dialogContext);
              provider.deleteExpense(expense.id);
            },
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpensesProvider>();
    final currency = context.select<SettingsProvider, String>(
      (s) => s.expensesCurrency,
    );
    Expense byId(String id) => provider.expenses.firstWhere((e) => e.id == id);
    return MoneyRecords(
      keyPrefix: 'expense',
      padding: padding,
      folds: folds,
      currency: currency,
      barColor: AppColors.chartExpense(context),
      emptyIcon: CupertinoIcons.arrow_up_right,
      labels: const (
        total: 'totalExpenses',
        empty: 'noExpenses',
        noMatches: 'noMatchingExpenses',
        add: 'addExpense',
        delete: 'deleteExpense',
      ),
      categories: [
        for (final c in provider.categories)
          (id: c.id, name: c.name, icon: c.icon),
      ],
      records: [
        for (final e in provider.expenses)
          (
            id: e.id,
            title: e.title,
            note: e.note,
            amount: e.amount,
            currency: e.currency,
            date: e.date,
            categoryId: e.categoryId,
            walletId: e.paymentMethodId,
            fromTask: e.taskId != null,
          ),
      ],
      onAdd: () => openForm<void>(context, const AddExpenseScreen()),
      onEdit: (id) =>
          openForm<void>(context, AddExpenseScreen(expense: byId(id))),
      onDelete: (id) => _confirmDelete(context, byId(id)),
    );
  }
}
