import 'package:flutter/foundation.dart' show mergeSort;

import '../../../models/project.dart';

/// Projects shown together on the Projects page, under an optional [heading].
typedef ProjectGroup = ({String? heading, List<Project> projects});

/// Orders [projects] by end date: dated ones first, then those without a date,
/// then archived ones. By name it is one group. Empty groups are left out.
List<ProjectGroup> groupProjects(
  List<Project> projects, {
  required bool byDate,
}) {
  final byName = [...projects];
  mergeSort(
    byName,
    compare: (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
  );
  if (!byDate) {
    return [if (byName.isNotEmpty) (heading: null, projects: byName)];
  }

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
    for (final (heading, group) in [
      (null, dated),
      ('noEndDate', undated),
      ('archived', archived),
    ])
      if (group.isNotEmpty) (heading: heading, projects: group),
  ];
}
