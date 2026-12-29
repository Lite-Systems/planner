import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/project_colors.dart';
import '../../../models/project.dart';
import '../../../providers/project_provider.dart';
import 'project_card.dart' show endDateText;

const _days = 30;

/// Active projects that end within [_days] days of [today], soonest first.
List<Project> projectsEndingSoon(List<Project> projects, DateTime today) => [
  for (final project in projects)
    if (project.status != 'archived' &&
        project.endDate != null &&
        _daysLeft(project, today) >= 0 &&
        _daysLeft(project, today) <= _days)
      project,
]..sort((a, b) => a.endDate!.compareTo(b.endDate!));

int _daysLeft(Project project, DateTime today) {
  // In UTC, where a change of clocks never makes a day shorter.
  DateTime day(DateTime date) => DateTime.utc(date.year, date.month, date.day);
  return day(project.endDate!).difference(day(today)).inDays;
}

/// Where a project stands on the line: its [dot], and the side its name is on.
/// A null [below] means neither side had room for the name.
typedef DeadlineSpot = ({double dot, bool? below, double nameWidth});

/// Places a dot for each of [daysLeft], which must be sorted, on a line
/// [width] wide. Names go below it, or above it where the one before is in the
/// way, and never cover each other.
List<DeadlineSpot> placeDeadlines(
  List<int> daysLeft, {
  required double width,
  required double nameWidth,
}) {
  // The last name still needs room of its own.
  final scale = math.max(0.0, width - nameWidth);
  var lastDot = -double.infinity;
  var freeBelow = 0.0;
  var freeAbove = 0.0;
  return [
    for (final days in daysLeft)
      () {
        // Projects that end on one day stand beside each other.
        final dot = math.min(
          math.max(days / _days * scale, lastDot + 16),
          width - 12,
        );
        lastDot = dot;
        final room = math.min(nameWidth, width - dot);
        final fits = room > nameWidth * 0.6;
        final below = !fits
            ? null
            : dot >= freeBelow
            ? true
            : dot >= freeAbove
            ? false
            : null;
        if (below == true) freeBelow = dot + room + 12;
        if (below == false) freeAbove = dot + room + 12;
        return (dot: dot, below: below, nameWidth: room);
      }(),
  ];
}

/// The end dates of the coming month on one line. Hidden when there are none.
class DeadlineLine extends StatelessWidget {
  const DeadlineLine({
    super.key,
    required this.projects,
    required this.today,
    required this.onOpen,
  });

  /// From [projectsEndingSoon].
  final List<Project> projects;
  final DateTime today;
  final ValueChanged<Project> onOpen;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // A name, its date and the space to the line.
    final lane = scaler.scale(42) + 14;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('endingIn30Days'.tr(), style: AppText.cardTitle(context)),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final spots = placeDeadlines(
              [for (final project in projects) _daysLeft(project, today)],
              width: width,
              nameWidth: scaler.scale(160),
            );
            final above = spots.any((spot) => spot.below == false);
            final line = above ? lane : 6.0;
            return SizedBox(
              height: line + lane,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: line - 1,
                    child: Container(
                      height: 2,
                      color: AppColors.separator(context),
                    ),
                  ),
                  for (final (i, project) in projects.indexed)
                    _Stop(
                      project: project,
                      spot: spots[i],
                      line: line,
                      lane: lane,
                      onOpen: () => onOpen(project),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.project,
    required this.spot,
    required this.line,
    required this.lane,
    required this.onOpen,
  });

  final Project project;
  final DeadlineSpot spot;

  /// Where the line is, from the top.
  final double line;

  /// The height of a name, its date and the space to the line.
  final double lane;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final color = context.select<ProjectProvider, int>(
      (p) => p.projectColor(project.id),
    );
    final date = endDateText(context, project.endDate!);
    final below = spot.below ?? true;
    final named = spot.below != null;
    final dot = Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ProjectColors.hue(context, color),
      ),
    );
    final name = Padding(
      padding: EdgeInsets.only(top: below ? 6 : 0, bottom: below ? 0 : 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            project.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(
              context,
            ).copyWith(fontWeight: FontWeight.w600, height: 1.35),
          ),
          Text(
            date,
            maxLines: 1,
            style: AppText.bodySecondary(context).copyWith(height: 1.4),
          ),
        ],
      ),
    );
    return PositionedDirectional(
      start: spot.dot,
      top: below ? line - 6 : null,
      bottom: below ? null : lane - 6,
      child: Tooltip(
        message: '${project.name}, $date',
        child: CupertinoButton(
          key: ValueKey('deadline-${project.id}'),
          padding: EdgeInsets.zero,
          minimumSize: Size(named ? 44 : 12, 44),
          alignment: AlignmentDirectional.topStart.resolve(
            Directionality.of(context),
          ),
          onPressed: onOpen,
          child: SizedBox(
            width: named ? spot.nameWidth : 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [if (!below) name, dot, if (below && named) name],
            ),
          ),
        ),
      ),
    );
  }
}
