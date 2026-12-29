import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../models/income.dart';
import '../../providers/income_provider.dart';
import '../../providers/project_provider.dart';
import '../../core/utils/form_route.dart';
import '../../providers/settings_provider.dart';
import '../money/widgets/money_records.dart';
import 'add_income_screen.dart';
import '../../core/widgets/app_alert.dart';

/// The income list, as a sliver of the Money page.
class IncomeRecords extends StatelessWidget {
  const IncomeRecords({
    super.key,
    this.padding = EdgeInsetsDirectional.zero,
    this.folds = false,
  });

  final EdgeInsetsDirectional padding;
  final bool folds;

  void _confirmDelete(BuildContext context, Income income) {
    final provider = context.read<IncomeProvider>();
    final projects = income.taskId == null
        ? null
        : context.read<ProjectProvider>();
    final task = projects?.projects
        .expand((p) => projects.getTasks(p.id))
        .where((t) => t.id == income.taskId && t.isPaid)
        .firstOrNull;
    showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => AppAlert(
        title: Text('deleteIncome'.tr()),
        content: Text(
          task == null
              ? 'deleteIncomeConfirm'.tr()
              : 'deleteLinkedIncomeConfirm'.tr(namedArgs: {'name': task.name}),
        ),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(dialogContext);
              if (task == null) {
                provider.deleteIncome(income.id);
              } else {
                // Saving a paid task recreates its income, so the task has to
                // become unpaid; that also removes this record.
                projects!.updateTask(task.copyWith(isPaid: false));
              }
            },
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<IncomeProvider>();
    final currency = context.select<SettingsProvider, String>(
      (s) => s.currency,
    );
    Income byId(String id) => provider.incomes.firstWhere((e) => e.id == id);
    return MoneyRecords(
      keyPrefix: 'income',
      padding: padding,
      folds: folds,
      currency: currency,
      barColor: AppColors.chartIncome(context),
      amountColor: AppColors.success(context),
      emptyIcon: CupertinoIcons.arrow_down_left,
      labels: const (
        total: 'totalIncome',
        empty: 'noIncome',
        noMatches: 'noMatchingIncome',
        add: 'addIncome',
        delete: 'deleteIncome',
      ),
      categories: [
        for (final c in provider.categories)
          (id: c.id, name: c.name, icon: c.icon),
      ],
      records: [
        for (final e in provider.incomes)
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
      onAdd: () => openForm<void>(context, const AddIncomeScreen()),
      onEdit: (id) =>
          openForm<void>(context, AddIncomeScreen(income: byId(id))),
      onDelete: (id) => _confirmDelete(context, byId(id)),
    );
  }
}
