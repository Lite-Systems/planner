import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/morning_brief.dart';
import '../../../core/utils/task_grouping.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../models/project.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/settings_provider.dart';
import 'dashboard_style.dart';

/// Today's brief on the dashboard. Takes no space on days the user did not
/// choose, or once dismissed for the day.
class MorningBriefCard extends StatefulWidget {
  const MorningBriefCard({
    super.key,
    required this.onOpenProject,
    required this.onSeeAll,
    this.clock = DateTime.now,
  });

  final ValueChanged<Project> onOpenProject;
  final VoidCallback onSeeAll;
  final DateTime Function() clock;

  @override
  State<MorningBriefCard> createState() => _MorningBriefCardState();
}

class _MorningBriefCardState extends State<MorningBriefCard> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The day may have changed while the app was in the background.
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Consumer2<ProjectProvider, SettingsProvider>(
        builder: (context, projects, settings, _) {
          final now = widget.clock();
          if (!settings.areSettingsLoaded || !settings.showsMorningBrief(now)) {
            return const SizedBox.shrink();
          }
          final byId = {
            for (final project in projects.projects) project.id: project,
          };
          final brief = buildMorningBrief(
            tasks: byId.keys.expand(projects.getTasks),
            now: now,
          );
          final unpaid = brief.awaitingPayment.fold<double>(
            0,
            (sum, task) => sum + settings.convert(task.cost, task.currency),
          );
          final facts = [
            if (brief.runningTimers.isNotEmpty)
              (
                CupertinoIcons.timer,
                DashboardStyle.orange,
                'activeTimers'.tr(),
                '${brief.runningTimers.length}',
              ),
            if (brief.awaitingPayment.isNotEmpty)
              (
                CupertinoIcons.money_dollar_circle,
                DashboardStyle.emerald,
                'morningBriefAwaitingPayment'.tr(),
                settings.formatMoney(unpaid),
              ),
          ];
          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxl),
            child: DashboardPanel(
              key: const ValueKey('morning-brief'),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(context, settings, brief, now),
                  if (brief.agenda.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                      child: Text(
                        'morningBriefEmpty'.tr(),
                        style: DashboardStyle.text(
                          context,
                          color: DashboardStyle.muted(context),
                        ),
                      ),
                    ),
                  for (final task in brief.agenda.take(3))
                    _taskRow(context, task, byId[task.projectId]!, now),
                  if (facts.isNotEmpty) ...[
                    const AppDivider(indent: 14),
                    for (final (icon, color, label, value) in facts)
                      _factRow(context, icon, color, label, value),
                  ],
                ],
              ),
            ),
          );
        },
      );

  Widget _header(
    BuildContext context,
    SettingsProvider settings,
    MorningBrief brief,
    DateTime now,
  ) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
    child: Row(
      children: [
        const AppIconTile(
          icon: CupertinoIcons.sun_max_fill,
          color: DashboardStyle.amber,
          size: 30,
          iconSize: 15,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'morningBrief'.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardStyle.text(
              context,
              size: 16,
              weight: FontWeight.w800,
            ),
          ),
        ),
        if (brief.agenda.isNotEmpty)
          CupertinoButton(
            key: const ValueKey('morning-brief-view-all'),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(44, 44),
            onPressed: widget.onSeeAll,
            child: Text(
              brief.agenda.length > 3
                  ? '${'viewAll'.tr()} (${brief.agenda.length})'
                  : 'viewAll'.tr(),
              style: DashboardStyle.text(
                context,
                size: 12,
                weight: FontWeight.w700,
                color: DashboardStyle.orange,
              ),
            ),
          ),
        CupertinoButton(
          key: const ValueKey('morning-brief-dismiss'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () => settings.dismissMorningBrief(now),
          child: Icon(
            CupertinoIcons.xmark,
            size: 15,
            color: DashboardStyle.muted(context),
            semanticLabel: 'morningBriefDismiss'.tr(),
          ),
        ),
      ],
    ),
  );

  Widget _taskRow(
    BuildContext context,
    ProjectTask task,
    Project project,
    DateTime now,
  ) {
    final overdue = isTaskOverdue(task, now);
    final meeting = task.type == 'meeting';
    final status = overdue
        ? 'overdue'.tr()
        : meeting
        // Isolated so the time keeps its order inside Arabic text.
        ? '\u2066${DateFormat('HH:mm', 'en').format(task.startDate)}\u2069'
        : 'morningBriefDueToday'.tr();
    return DashboardHover(
      builder: (context, hovered) => CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        onPressed: () => widget.onOpenProject(project),
        child: Row(
          children: [
            AppIconTile(
              icon: overdue
                  ? CupertinoIcons.exclamationmark_circle
                  : meeting
                  ? CupertinoIcons.person_2_fill
                  : CupertinoIcons.checkmark_circle,
              color: overdue
                  ? AppColors.danger
                  : meeting
                  ? DashboardStyle.indigo
                  : DashboardStyle.orange,
              size: 36,
              iconSize: 16,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardStyle.text(
                      context,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$status • ${project.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardStyle.text(
                      context,
                      size: 11,
                      color: overdue
                          ? AppColors.danger
                          : DashboardStyle.muted(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _factRow(
    BuildContext context,
    IconData icon,
    Color color,
    String label,
    String value,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    child: Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardStyle.text(
              context,
              size: 12,
              color: DashboardStyle.muted(context),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: DashboardStyle.text(context, weight: FontWeight.w800),
        ),
      ],
    ),
  );
}
