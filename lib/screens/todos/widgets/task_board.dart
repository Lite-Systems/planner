import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/screens/projects/widgets/task_card.dart';

/// Kanban view of the To-Do module: dropping a card on another column moves
/// the task to that status.
class TaskBoard extends StatefulWidget {
  const TaskBoard({
    super.key,
    required this.tasks,
    required this.projectNames,
    required this.onOpen,
    required this.onMove,
  });

  final List<ProjectTask> tasks;
  final Map<String, String> projectNames;
  final ValueChanged<ProjectTask> onOpen;
  final void Function(ProjectTask task, String status) onMove;

  static const statuses = ['toDo', 'inProgress', 'done'];

  @override
  State<TaskBoard> createState() => _TaskBoardState();
}

class _TaskBoardState extends State<TaskBoard> {
  static const _minColumnWidth = 240.0;
  static const _gap = 12.0;

  final _columnsKey = GlobalKey();
  EdgeDraggingAutoScroller? _scroller;
  Rect? _dragRect;

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  /// Brings off-screen columns into view while a card is held near the edge.
  void _onDragUpdate(DragUpdateDetails details) {
    final columns = _columnsKey.currentContext;
    if (columns == null) return;
    _dragRect = Rect.fromCenter(
      center: details.globalPosition,
      width: 96,
      height: 1,
    );
    final scrollable = Scrollable.of(columns);
    if (_scroller?.scrollable != scrollable) {
      _scroller?.stopAutoScroll();
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: 20,
        onScrollViewScrolled: _autoScroll,
      );
    }
    _autoScroll();
  }

  void _autoScroll() {
    final rect = _dragRect;
    if (rect != null) _scroller?.startAutoScrollIfNecessary(rect);
  }

  void _onDragEnd() {
    _dragRect = null;
    _scroller?.stopAutoScroll();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - 32;
        final fitted = (available - _gap * 2) / 3;
        // Phones show most of one column and the edge of the next.
        final width = fitted >= _minColumnWidth
            ? fitted
            : math.min(300.0, available * 0.86);
        return SingleChildScrollView(
          key: const ValueKey('task-board'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            key: _columnsKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              for (final status in TaskBoard.statuses)
                SizedBox(
                  width: width,
                  child: _BoardColumn(
                    status: status,
                    tasks: groupTasks(
                      widget.tasks.where((t) => taskStatusKey(t) == status),
                      now,
                    ).values.expand((items) => items).toList(),
                    projectNames: widget.projectNames,
                    onOpen: widget.onOpen,
                    onMove: widget.onMove,
                    onDragUpdate: _onDragUpdate,
                    onDragEnd: _onDragEnd,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _BoardColumn extends StatelessWidget {
  const _BoardColumn({
    required this.status,
    required this.tasks,
    required this.projectNames,
    required this.onOpen,
    required this.onMove,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final String status;
  final List<ProjectTask> tasks;
  final Map<String, String> projectNames;
  final ValueChanged<ProjectTask> onOpen;
  final void Function(ProjectTask task, String status) onMove;
  final DragUpdateCallback onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final color = taskStatusColor(status);
    return DragTarget<ProjectTask>(
      key: ValueKey('board-$status'),
      onWillAcceptWithDetails: (details) =>
          taskStatusKey(details.data) != status,
      onAcceptWithDetails: (details) => onMove(details.data, status),
      builder: (context, candidates, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: candidates.isEmpty
              ? AppColors.elevatedBackground(context)
              : Color.alphaBlend(
                  color.withValues(alpha: 0.12),
                  AppColors.elevatedBackground(context),
                ),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: candidates.isEmpty ? AppColors.separator(context) : color,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      status.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardTitle(context),
                    ),
                  ),
                  AppBadge(label: '${tasks.length}', color: color),
                ],
              ),
            ),
            Expanded(
              child: tasks.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'boardColumnEmpty'.tr(),
                          textAlign: TextAlign.center,
                          style: AppText.caption(context),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      itemCount: tasks.length,
                      itemBuilder: (context, index) =>
                          _draggable(context, tasks[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _draggable(BuildContext context, ProjectTask task) {
    final card = _BoardCard(
      task: task,
      projectName: projectNames[task.projectId] ?? '',
      onTap: () => onOpen(task),
    );
    final feedback = Builder(
      builder: (_) => Opacity(
        opacity: 0.92,
        child: SizedBox(
          width: 220,
          child: _BoardCard(
            task: task,
            projectName: projectNames[task.projectId] ?? '',
          ),
        ),
      ),
    );
    final placeholder = Opacity(opacity: 0.35, child: card);
    final key = ValueKey('board-task-${task.id}');
    return switch (defaultTargetPlatform) {
      // Only sideways movement starts a drag, so a column still scrolls.
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => Draggable<ProjectTask>(
        key: key,
        data: task,
        affinity: Axis.horizontal,
        dragAnchorStrategy: _centerAnchor,
        feedback: feedback,
        childWhenDragging: placeholder,
        onDragUpdate: onDragUpdate,
        onDragEnd: (_) => onDragEnd(),
        child: card,
      ),
      _ => LongPressDraggable<ProjectTask>(
        key: key,
        data: task,
        dragAnchorStrategy: _centerAnchor,
        feedback: feedback,
        childWhenDragging: placeholder,
        onDragUpdate: onDragUpdate,
        onDragEnd: (_) => onDragEnd(),
        child: card,
      ),
    };
  }

  /// Keeps the pointer on the narrower card that follows it.
  static Offset _centerAnchor(
    Draggable<Object> draggable,
    BuildContext context,
    Offset position,
  ) => const Offset(110, 24);
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.task, required this.projectName, this.onTap});

  final ProjectTask task;
  final String projectName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.separator(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              projectName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption(context),
            ),
            const SizedBox(height: 4),
            Text(
              task.name,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(
                context,
              ).copyWith(fontWeight: FontWeight.w700, height: 1.25),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                buildTypeTag(task.type),
                if (!task.isDone && taskDueDate(task) != null)
                  TaskDueBadge(task: task),
                if (task.isTimerRunning) TaskTimerChip(task: task),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
