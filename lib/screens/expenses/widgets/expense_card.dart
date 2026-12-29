import 'package:planner/core/utils/app_colors.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:provider/provider.dart';
import '../../../models/expense.dart';
import '../../../models/expense_category.dart';
import '../../../models/payment_method.dart';
import 'package:planner/screens/expenses/expense_categories_screen.dart';

class ExpenseCard extends StatelessWidget {
  final Expense expense;
  final ExpenseCategory? category;
  final PaymentMethod? paymentMethod;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const ExpenseCard({
    super.key,
    required this.expense,
    this.category,
    this.paymentMethod,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // Only amount-affecting settings should rebuild this card.
    context.select<SettingsProvider, (bool, String)>(
      (s) => (s.hideAmounts, s.currency),
    );
    final settings = context.read<SettingsProvider>();
    final categoryColor = category != null
        ? Color(category!.color)
        : AppColors.uncategorized;
    final dateStr = DateFormat.MMMd(
      context.locale.toString(),
    ).format(expense.date);
    final isFromTask = expense.taskId != null;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          decoration: AppCard.container(context, radius: AppRadius.lg),
          child: Row(
            children: [
              // Category icon
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  category != null
                      ? ExpenseCategoriesScreen.iconForCode(category!.icon)
                      : CupertinoIcons.tag,
                  color: categoryColor,
                  size: 20,
                ),
              ),
              // Details
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              expense.title,
                              style: AppText.body(
                                context,
                              ).copyWith(fontWeight: FontWeight.w600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isFromTask)
                            Container(
                              margin: const EdgeInsetsDirectional.only(
                                start: 6,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.xs,
                                ),
                              ),
                              child: Text(
                                'task'.tr(),
                                style: AppText.caption(context).copyWith(
                                  color: AppColors.primaryText(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              category?.name ?? 'other'.tr(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '• $dateStr',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Amount
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      settings.formatMoney(expense.amount, expense.currency),
                      style: AppText.amount(
                        context,
                        AppColors.label.resolveFrom(context),
                      ),
                    ),
                    if (onDelete != null)
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        onPressed: onDelete,
                        child: Icon(
                          CupertinoIcons.delete,
                          size: 16,
                          color: CupertinoColors.destructiveRed,
                          semanticLabel: 'delete'.tr(),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
