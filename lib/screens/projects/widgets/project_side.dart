import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/project_colors.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project.dart';
import '../../../models/project_member.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import 'project_members_sheet.dart';

/// What a project is about, how its work compares with the estimates, and who
/// works on it.
class ProjectSide extends StatelessWidget {
  const ProjectSide({
    super.key,
    required this.project,
    required this.tasks,
    required this.members,
  });

  final Project project;
  final List<ProjectTask> tasks;
  final List<ProjectMember> members;

  @override
  Widget build(BuildContext context) {
    final description = project.description.trim();
    final timed = tasksAgainstEstimate(tasks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 32,
      children: [
        if (description.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heading(context, 'description'),
              const SizedBox(height: 8),
              Text(
                description,
                style: AppText.body(context).copyWith(height: 1.5),
              ),
            ],
          ),
        if (timed.isNotEmpty)
          _TimeAgainstEstimate(projectId: project.id, tasks: timed),
        _Members(projectId: project.id, members: members),
      ],
    );
  }
}

Widget _heading(BuildContext context, String title) => Semantics(
  header: true,
  child: Text(title.tr(), style: AppText.cardTitle(context)),
);

/// The tasks that have both an estimate and recorded time, those that used the
/// most of their estimate first.
List<ProjectTask> tasksAgainstEstimate(List<ProjectTask> tasks) {
  double used(ProjectTask task) => task.timeSpentInSeconds / task.estimatedTime;
  return [
    for (final task in tasks)
      if (task.estimatedTime > 0 &&
          (task.timeSpentInSeconds >= 60 || task.isTimerRunning))
        task,
  ]..sort((a, b) => used(b).compareTo(used(a)));
}

class _TimeAgainstEstimate extends StatefulWidget {
  const _TimeAgainstEstimate({required this.projectId, required this.tasks});

  final String projectId;

  /// From [tasksAgainstEstimate].
  final List<ProjectTask> tasks;

  @override
  State<_TimeAgainstEstimate> createState() => _TimeAgainstEstimateState();
}

class _TimeAgainstEstimateState extends State<_TimeAgainstEstimate> {
  static const _folded = 6;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final color = ProjectColors.hue(
      context,
      context.select<ProjectProvider, int>(
        (p) => p.projectColor(widget.projectId),
      ),
    );
    final tasks = widget.tasks;
    // Folding away a single row would save nothing.
    final fold = !_expanded && tasks.length > _folded + 1;
    // Each bar is as long as its estimate, next to the longest one.
    final longest = tasks.map((task) => task.estimatedTime).reduce(math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(context, 'timeAgainstEstimate'),
        const SizedBox(height: 4),
        for (final task in fold ? tasks.take(_folded) : tasks)
          Padding(
            key: ValueKey('estimate-${task.id}'),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TaskSeconds(
              task: task,
              builder: (context, seconds) => _row(
                context,
                task,
                seconds,
                color,
                math.max(0.12, task.estimatedTime / longest),
              ),
            ),
          ),
        if (fold)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CupertinoButton(
              key: const ValueKey('show-all-estimates'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => setState(() => _expanded = true),
              child: Text(
                'showAllCount'.tr(args: ['${tasks.length}']),
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    ProjectTask task,
    int seconds,
    Color color,
    double length,
  ) {
    final small = AppText.note(context);
    final hours = seconds / 3600;
    final over = hours > task.estimatedTime;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                task.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: small,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              formatHoursMinutes(seconds),
              textDirection: TextDirection.ltr,
              style: small.copyWith(
                color: over ? AppColors.danger(context) : null,
                fontWeight: over ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              ' / ${formatHours(task.estimatedTime)}',
              style: small.copyWith(color: AppColors.secondaryLabel(context)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: length,
            child: AppProgressBar(
              value: hours / task.estimatedTime,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _Members extends StatelessWidget {
  const _Members({required this.projectId, required this.members});

  final String projectId;
  final List<ProjectMember> members;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _heading(context, 'members')),
            CupertinoButton(
              key: const ValueKey('project-members'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => ProjectMembersSheet.show(context, projectId),
              child: Text(
                'manageMembers'.tr(),
                semanticsLabel: '${'manageMembers'.tr()}: ${'members'.tr()}',
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
              ),
            ),
          ],
        ),
        if (members.isEmpty)
          Text('noMembers'.tr(), style: AppText.bodySecondary(context)),
        for (final member in members)
          Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: member == members.last
                ? null
                : BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.separator(context)),
                    ),
                  ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(member.color).withValues(alpha: 0.2),
                  ),
                  child: Text(
                    member.initials,
                    textScaler: TextScaler.noScaling,
                    style: AppText.caption(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.label.resolveFrom(context),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(member.name, style: AppText.body(context)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
