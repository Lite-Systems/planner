import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/project_colors.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/task_elapsed.dart';
import '../../../models/project.dart';
import '../../../models/project_task.dart';
import '../../../providers/project_provider.dart';
import '../../projects/widgets/project_mark.dart';

/// The hours that unfinished [tasks] have left of their estimates, by project,
/// the most first. Tasks without an estimate say nothing about the work left.
List<({String projectId, double hours})> openHours(
  Iterable<ProjectTask> tasks,
  DateTime now,
) {
  final byProject = <String, double>{};
  for (final task in tasks) {
    if (task.isDone || task.estimatedTime <= 0) continue;
    final running = task.isTimerRunning && task.lastStartTime != null
        ? now.difference(task.lastStartTime!).inSeconds
        : 0;
    final left =
        task.estimatedTime - (task.timeSpentInSeconds + running) / 3600;
    // Less than this would read as no time at all.
    if (left < 0.05) continue;
    byProject.update(task.projectId, (h) => h + left, ifAbsent: () => left);
  }
  return [
    for (final MapEntry(:key, :value) in byProject.entries)
      (projectId: key, hours: value),
  ]..sort((a, b) => b.hours.compareTo(a.hours));
}

/// How much work each project still has, beside the list of tasks.
class OpenWork extends StatelessWidget {
  const OpenWork({super.key, required this.tasks});

  final List<ProjectTask> tasks;

  @override
  Widget build(BuildContext context) {
    final work = openHours(tasks, DateTime.now());
    final projects = context.select<ProjectProvider, Map<String, Project>>(
      (p) => {for (final project in p.projects) project.id: project},
    );
    final most = work.isEmpty ? 1.0 : math.max(1.0, work.first.hours);
    return Column(
      key: const ValueKey('open-work'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'openWorkByProject'.tr(),
            style: AppText.cardTitle(context),
          ),
        ),
        const SizedBox(height: 6),
        if (work.isEmpty)
          Text('openWorkHint'.tr(), style: AppText.bodySecondary(context)),
        for (final (:projectId, :hours) in work)
          if (projects[projectId] case final project?)
            _ProjectWork(project: project, hours: hours, share: hours / most),
      ],
    );
  }
}

class _ProjectWork extends StatelessWidget {
  const _ProjectWork({
    required this.project,
    required this.hours,
    required this.share,
  });

  final Project project;
  final double hours;

  /// Next to the project with the most work.
  final double share;

  @override
  Widget build(BuildContext context) {
    final color = context.select<ProjectProvider, int>(
      (p) => p.projectColor(project.id),
    );
    return Padding(
      key: ValueKey('open-work-${project.id}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ProjectMark(project: project),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(context),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'hoursLeft'.tr(args: [formatHours(hours)]),
                style: AppText.body(context),
              ),
            ],
          ),
          const SizedBox(height: 7),
          AppProgressBar(
            value: share,
            color: ProjectColors.hue(context, color),
          ),
        ],
      ),
    );
  }
}
