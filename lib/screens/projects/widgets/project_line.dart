import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/project_summary.dart';
import '../../../core/widgets/timeline_stop.dart';
import '../../../models/project.dart';
import '../../../providers/project_provider.dart';
import 'project_card.dart';

/// A row of the Projects list: a [heading], or a [project] that may stand on
/// the line of end dates.
typedef ProjectLineEntry = ({
  String? heading,
  Project? project,
  bool onLine,
  bool first,
  bool last,
});

/// Orders [projects] by end date: dated ones on a line, then those without a
/// date, then archived ones. By name it is one plain list.
List<ProjectLineEntry> projectLine(
  List<Project> projects, {
  required bool byDate,
}) {
  ProjectLineEntry plain(Project project) => (
    heading: null,
    project: project,
    onLine: false,
    first: false,
    last: false,
  );
  final byName = [...projects];
  mergeSort(
    byName,
    compare: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
  );
  if (!byDate) return byName.map(plain).toList();

  final dated = <Project>[];
  final undated = <Project>[];
  final archived = <Project>[];
  for (final project in byName) {
    (project.status == 'archived'
            ? archived
            : project.endDate == null
            ? undated
            : dated)
        .add(project);
  }
  // Merge sort keeps projects that end together in name order.
  mergeSort(dated, compare: (a, b) => a.endDate!.compareTo(b.endDate!));
  return [
    for (final (i, project) in dated.indexed)
      (
        heading: null,
        project: project,
        onLine: true,
        first: i == 0,
        last: i == dated.length - 1,
      ),
    for (final (heading, group) in [
      ('noEndDate', undated),
      ('archived', archived),
    ])
      if (group.isNotEmpty) ...[
        (
          heading: heading,
          project: null,
          onLine: false,
          first: false,
          last: false,
        ),
        ...group.map(plain),
      ],
  ];
}

/// A project card on the line, with its end date beside it.
class ProjectStop extends StatelessWidget {
  const ProjectStop({
    super.key,
    required this.project,
    required this.child,
    required this.first,
    required this.last,
  });

  final Project project;
  final Widget child;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final date = project.endDate!;
    final now = DateTime.now();
    final overdue = context.select<ProjectProvider, bool>(
      (p) => isProjectOverdue(
        project,
        summarizeTasks(p.getTasks(project.id), (amount, _) => amount),
        now,
      ),
    );
    final red = overdue
        ? AppText.amount(context, AppColors.danger).color
        : null;
    final small = AppText.caption(context).copyWith(color: red, height: 1.3);
    Widget line(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: style),
    );
    return TimelineStop(
      first: first,
      last: last,
      dotColor: red,
      label: Semantics(
        label: '${'dueOn'.tr()}: ${DateFormat.yMMMd(locale).format(date)}',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(
              DateFormat.d(locale).format(date),
              AppText.cardTitle(
                context,
              ).copyWith(fontWeight: FontWeight.w700, height: 1.25, color: red),
            ),
            line(DateFormat.MMM(locale).format(date), small),
            if (date.year != now.year)
              line(DateFormat.y(locale).format(date), small),
          ],
        ),
      ),
      child: child,
    );
  }
}
