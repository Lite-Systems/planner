import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/project_colors.dart';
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

/// An end date, with its year only where it could be taken for another one.
String endDateText(BuildContext context, DateTime date) {
  final locale = context.locale.toString();
  final now = DateTime.now();
  final near = date.difference(now).inDays.abs() < 180;
  return (near || date.year == now.year
          ? DateFormat.MMMd(locale)
          : DateFormat.yMMMd(locale))
      .format(date);
}

/// A project with its cover, progress, end date and unpaid amount. It listens
/// to its own totals only, so a change in one project leaves the other cards
/// alone. It fills the height it is given, to line up with its neighbours.
class ProjectCard extends StatelessWidget {
  const ProjectCard({
    super.key,
    required this.project,
    required this.width,
    required this.onTap,
  });

  final Project project;

  /// How wide it is laid out, to decode its photo at that size.
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    final summary = context.select<ProjectProvider, ProjectSummary>(
      (p) => summarizeTasks(p.getTasks(project.id), settings.convert),
    );
    final color = context.select<ProjectProvider, int>(
      (p) => p.projectColor(project.id),
    );
    final customer = project.customer?.trim() ?? '';
    final about = customer.isEmpty ? project.description.trim() : customer;
    final small = AppText.note(context);
    final muted = small.copyWith(color: AppColors.secondaryLabel(context));

    final end = _end(context, summary, muted);
    final payment = summary.unpaid > 0
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  // Isolated, so Arabic keeps its order.
                  text: '\u2066${settings.formatMoney(summary.unpaid)}\u2069 ',
                  style: small,
                ),
                TextSpan(text: 'unpaid'.tr(), style: muted),
              ],
            ),
          )
        : Text(
            // Empty where nothing has a price, to keep the line.
            summary.cost > 0 ? 'paid'.tr() : '',
            style: small.copyWith(color: AppColors.success(context)),
          );

    return CupertinoButton(
      key: ValueKey('project-${project.id}'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: AppCard.container(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProjectBanner(
              project: project,
              width: width,
              height: AppDensity.space(
                context,
                width < 300 ? 104 : 84,
                compact: width < 300 ? 72 : 60,
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  AppDensity.space(context, 16, compact: 10),
                  18,
                  AppDensity.space(context, 18, compact: 12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      project.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardTitle(
                        context,
                      ).copyWith(fontSize: 17, height: 1.35),
                    ),
                    if (about.isNotEmpty)
                      Text(
                        about,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    const Spacer(),
                    SizedBox(height: AppDensity.space(context, 16, compact: 8)),
                    AppProgressBar(
                      value: summary.progress,
                      color: ProjectColors.hue(context, color),
                    ),
                    SizedBox(height: AppDensity.space(context, 10, compact: 6)),
                    Text(
                      summary.total == 0
                          ? 'noTasksYet'.tr()
                          : 'doneOfTotal'.tr(
                              args: ['${summary.done}', '${summary.total}'],
                            ),
                      style: summary.total == 0 ? muted : small,
                    ),
                    const SizedBox(height: 4),
                    // Decided by the width alone, so that the bars of a row of
                    // cards stay level.
                    if (width >= MediaQuery.textScalerOf(context).scale(300))
                      Row(
                        spacing: 12,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: end),
                          Flexible(child: payment),
                        ],
                      )
                    else ...[
                      end,
                      const SizedBox(height: 4),
                      payment,
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The end date, or what has become of the project.
  Widget _end(BuildContext context, ProjectSummary summary, TextStyle muted) {
    final overdue = isProjectOverdue(project, summary, DateTime.now());
    final finished = summary.total > 0 && summary.progress >= 1;
    final date = project.endDate == null
        ? null
        : endDateText(context, project.endDate!);
    final (icon, text, style) = switch (null) {
      _ when project.status == 'archived' => (
        CupertinoIcons.archivebox,
        'archived'.tr(),
        muted,
      ),
      _ when finished => (
        CupertinoIcons.checkmark_alt,
        'done'.tr(),
        muted.copyWith(color: AppColors.success(context)),
      ),
      _ when overdue => (
        CupertinoIcons.exclamationmark_circle,
        '${'overdue'.tr()}: $date',
        muted.copyWith(
          color: AppColors.danger(context),
          fontWeight: FontWeight.w600,
        ),
      ),
      _ => (CupertinoIcons.calendar, date ?? 'noEndDate'.tr(), muted),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: style.color),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: style)),
      ],
    );
  }
}
