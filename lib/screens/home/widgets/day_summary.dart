import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/day_plan.dart';
import '../../../core/utils/task_grouping.dart';

/// How much of the day's work is open, late and finished.
class DaySummary extends StatelessWidget {
  const DaySummary({super.key, required this.plan});

  final DayPlan plan;

  @override
  Widget build(BuildContext context) {
    final front = plan.now;
    bool late(DateTime? due) =>
        plan.isToday && due != null && due.isBefore(plan.day);
    final lateInFront = front.where((t) => late(taskDueDate(t))).length;
    final overdue = plan.overdue.length + lateInFront;
    final open =
        plan.tasks.length +
        front.length -
        lateInFront +
        plan.meetings.where((t) => !t.isDone).length;
    final done =
        plan.finished.length + plan.meetings.where((t) => t.isDone).length;
    final items = [
      (
        'open',
        'summaryOpen',
        open,
        CupertinoIcons.circle,
        AppColors.primaryText(context),
      ),
      if (plan.isToday)
        (
          'overdue',
          'summaryLate',
          overdue,
          CupertinoIcons.exclamationmark_circle,
          overdue > 0
              ? AppColors.danger(context)
              : AppColors.secondaryLabel(context),
        ),
      (
        'done',
        'summaryDone',
        done,
        CupertinoIcons.checkmark_circle,
        AppColors.success(context),
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        key: const ValueKey('day-summary'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          for (final (name, label, count, icon, color) in items)
            Expanded(
              child: MergeSemantics(
                child: Container(
                  key: ValueKey('summary-$name'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: AppCard.container(context, radius: AppRadius.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Icon(icon, size: 14, color: color),
                          Flexible(
                            child: Text(
                              '$count',
                              style: AppText.heading(context).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          label.tr(),
                          maxLines: 1,
                          style: AppText.caption(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
