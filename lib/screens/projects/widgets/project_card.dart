import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/project_summary.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../models/project.dart';
import '../../../providers/project_provider.dart';
import 'project_cover.dart';

/// Whether an unfinished, active project has passed its end date.
bool isProjectOverdue(Project project, ProjectSummary summary, DateTime now) =>
    project.endDate != null &&
    project.status != 'archived' &&
    summary.progress < 1 &&
    project.endDate!.isBefore(DateTime(now.year, now.month, now.day));

/// A project with its progress and unpaid amount. It listens to its own totals
/// only, so a change in one project leaves the other cards alone.
class ProjectCard extends StatelessWidget {
  const ProjectCard({
    super.key,
    required this.project,
    required this.onTap,
    this.selected = false,
    this.showDate = true,
  });

  final Project project;
  final VoidCallback onTap;
  final bool selected;

  /// Off where the date already stands beside the card.
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final summary = context.select<ProjectProvider, ProjectSummary>(
      (p) => summarizeTasks(p.getTasks(project.id), settings.convert),
    );
    final archived = project.status == 'archived';
    final finished = summary.total > 0 && summary.progress >= 1;
    final overdue = isProjectOverdue(project, summary, DateTime.now());
    final customer = project.customer?.trim() ?? '';
    final date = project.endDate == null
        ? null
        : DateFormat.yMMMd(context.locale.toString()).format(project.endDate!);

    return CupertinoButton(
      key: ValueKey('project-${project.id}'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            width: 1.5,
            color: selected
                ? AppColors.primaryText(context)
                : AppColors.cardBackground(context),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProjectCover(project: project, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.cardTitle(
                          context,
                        ).copyWith(fontWeight: FontWeight.w700, height: 1.3),
                      ),
                      for (final text in [customer, project.description.trim()])
                        if (text.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.bodySecondary(context),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (summary.total == 0)
              Text('noTasksYet'.tr(), style: AppText.bodySecondary(context))
            else ...[
              AppProgressBar(value: summary.progress),
              const SizedBox(height: 8),
              Text(
                'doneOfTotal'.tr(args: ['${summary.done}', '${summary.total}']),
                style: AppText.bodySecondary(context),
              ),
            ],
            if (archived ||
                finished ||
                overdue ||
                summary.unpaid > 0 ||
                (showDate && date != null)) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (archived)
                    AppBadge(
                      label: 'archived'.tr(),
                      color: AppColors.secondaryLabel(context),
                    )
                  else if (finished)
                    AppBadge(
                      icon: CupertinoIcons.checkmark,
                      label: 'done'.tr(),
                      color: AppColors.success,
                    ),
                  if (overdue)
                    AppBadge(
                      icon: CupertinoIcons.exclamationmark_circle,
                      label: showDate
                          ? '${'overdue'.tr()}: $date'
                          : 'overdue'.tr(),
                      color: AppColors.danger,
                    )
                  else if (showDate && date != null)
                    AppBadge(
                      icon: CupertinoIcons.calendar,
                      label: '${'dueOn'.tr()}: $date',
                      color: AppColors.secondaryLabel(context),
                    ),
                  if (summary.unpaid > 0)
                    AppBadge(
                      icon: CupertinoIcons.clock,
                      label:
                          '${'unpaid'.tr()}: '
                          '\u2066${settings.formatMoney(summary.unpaid)}\u2069',
                      color: AppColors.warning,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
