import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/core/widgets/app_pickers.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/screens/home/widgets/day_items.dart';

/// Kanban view of the To-Do module: dropping a card on another column, or
/// choosing one from the card's "Move to", changes the task's status.
class TaskBoard extends StatefulWidget {
  const TaskBoard({
    super.key,
    required this.tasks,
    required this.gutter,
    required this.onOpen,
    required this.onMove,
  });

  final List<ProjectTask> tasks;

  /// The page's space at its sides, which the columns scroll through.
  final double gutter;
  final ValueChanged<ProjectTask> onOpen;
  final void Function(ProjectTask task, String status) onMove;

  static const statuses = ['toDo', 'inProgress', 'done'];

  @override
  State<TaskBoard> createState() => _TaskBoardState();
}

class _TaskBoardState extends State<TaskBoard> {
  static const _minColumnWidth = 190.0;
  static const _gap = 16.0;

  final _columnsKey = GlobalKey();
  final _columnKeys = {
    for (final status in TaskBoard.statuses) status: GlobalKey(),
  };
  EdgeDraggingAutoScroller? _scroller;

  /// Where the finger is while it carries a card.
  Offset? _pointer;

  /// The column that a card would drop into now.
  final _target = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    _target.dispose();
    super.dispose();
  }

  /// The column under the finger. Not a [DragTarget], which finds nothing
  /// while the board scrolls to a column by itself.
  String? _columnAtPointer() {
    final pointer = _pointer;
    final columns = _columnsKey.currentContext;
    if (pointer == null || columns == null) return null;
    bool covers(BuildContext? context) {
      final box = context?.findRenderObject() as RenderBox?;
      return box != null && box.size.contains(box.globalToLocal(pointer));
    }

    if (!covers(Scrollable.of(columns).context)) return null;
    for (final MapEntry(key: status, value: key) in _columnKeys.entries) {
      if (covers(key.currentContext)) return status;
    }
    return null;
  }

  /// Brings off-screen columns into view while a card is held near the edge.
  void _onDragUpdate(ProjectTask task, DragUpdateDetails details) {
    final columns = _columnsKey.currentContext;
    if (columns == null) return;
    _pointer = details.globalPosition;
    final scrollable = Scrollable.of(columns);
    if (_scroller?.scrollable != scrollable) {
      _scroller?.stopAutoScroll();
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: 20,
        onScrollViewScrolled: () => _follow(task),
      );
    }
    _follow(task);
  }

  void _follow(ProjectTask task) {
    final pointer = _pointer;
    if (pointer == null) return;
    final column = _columnAtPointer();
    _target.value = column == taskStatusKey(task) ? null : column;
    _scroller?.startAutoScrollIfNecessary(
      Rect.fromCenter(center: pointer, width: 96, height: 1),
    );
  }

  void _onDragEnd(ProjectTask task) {
    final column = _columnAtPointer();
    _pointer = null;
    _target.value = null;
    _scroller?.stopAutoScroll();
    _scroller = null;
    if (column != null && column != taskStatusKey(task)) {
      widget.onMove(task, column);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - widget.gutter * 2;
        final fitted = (available - _gap * 2) / 3;
        // Phones show most of one column and the edge of the next.
        final width =
            fitted >= MediaQuery.textScalerOf(context).scale(_minColumnWidth)
            ? fitted
            : math.min(300.0, available * 0.86);
        return SingleChildScrollView(
          key: const ValueKey('task-board'),
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(widget.gutter, 0, widget.gutter, 20),
          child: Row(
            key: _columnsKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              for (final status in TaskBoard.statuses)
                SizedBox(
                  key: _columnKeys[status],
                  width: width,
                  child: _BoardColumn(
                    key: ValueKey('board-$status'),
                    status: status,
                    target: _target,
                    tasks: groupTasks(
                      widget.tasks.where((t) => taskStatusKey(t) == status),
                      now,
                    ).values.expand((items) => items).toList(),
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
    super.key,
    required this.status,
    required this.target,
    required this.tasks,
    required this.onOpen,
    required this.onMove,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final String status;

  /// The column that a carried card would drop into.
  final ValueListenable<String?> target;
  final List<ProjectTask> tasks;
  final ValueChanged<ProjectTask> onOpen;
  final void Function(ProjectTask task, String status) onMove;
  final void Function(ProjectTask task, DragUpdateDetails details) onDragUpdate;
  final ValueChanged<ProjectTask> onDragEnd;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: target,
      builder: (context, target, child) => AnimatedContainer(
        duration: AppMotion.of(context, const Duration(milliseconds: 150)),
        decoration: BoxDecoration(
          color: target == status
              ? AppColors.selected(context)
              : AppColors.cardBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            width: 2,
            color: AppColors.primary(
              context,
            ).withValues(alpha: target == status ? 1 : 0),
          ),
        ),
        child: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      status.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardTitle(context),
                    ),
                  ),
                ),
                Text(
                  '${tasks.length}',
                  style: AppText.body(
                    context,
                  ).copyWith(color: AppColors.secondaryLabel(context)),
                ),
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
                        style: AppText.bodySecondary(context),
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
    );
  }

  Widget _draggable(BuildContext context, ProjectTask task) {
    final card = _BoardCard(
      task: task,
      onTap: () => onOpen(task),
      onMove: () => _chooseStatus(context, task),
    );
    final feedback = Opacity(
      opacity: 0.92,
      child: SizedBox(width: 220, child: _BoardCard(task: task)),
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
        onDragUpdate: (details) => onDragUpdate(task, details),
        onDragEnd: (_) => onDragEnd(task),
        child: card,
      ),
      _ => LongPressDraggable<ProjectTask>(
        key: key,
        data: task,
        dragAnchorStrategy: _centerAnchor,
        feedback: feedback,
        childWhenDragging: placeholder,
        onDragUpdate: (details) => onDragUpdate(task, details),
        onDragEnd: (_) => onDragEnd(task),
        child: card,
      ),
    };
  }

  Future<void> _chooseStatus(BuildContext context, ProjectTask task) async {
    final chosen = await showAppPicker<String>(
      context: context,
      title: 'moveTo'.tr(),
      options: TaskBoard.statuses,
      current: status,
      label: (value) => value.tr(),
    );
    if (chosen is String && chosen != status) onMove(task, chosen);
  }

  /// Keeps the pointer on the narrower card that follows it.
  static Offset _centerAnchor(
    Draggable<Object> draggable,
    BuildContext context,
    Offset position,
  ) => const Offset(110, 24);
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.task, this.onTap, this.onMove});

  final ProjectTask task;
  final VoidCallback? onTap;
  final VoidCallback? onMove;

  @override
  Widget build(BuildContext context) {
    final due = taskDueText(context, task);
    final small = AppText.bodySecondary(context);
    final action = small.copyWith(
      fontWeight: FontWeight.w600,
      color: AppColors.primaryText(context),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.backgroundColor(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CupertinoButton(
            padding: EdgeInsets.fromLTRB(
              12,
              AppDensity.space(context, 12, compact: 6),
              12,
              AppDensity.space(context, 2, compact: 0),
            ),
            minimumSize: Size(44, AppDensity.space(context, 48, compact: 44)),
            onPressed: onTap,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TaskRowText(task: task, showFigures: true),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: 12,
              bottom: AppDensity.space(context, 4, compact: 0),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    due ?? '',
                    style: isTaskOverdue(task, DateTime.now())
                        ? small.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColors.danger(context),
                          )
                        : small,
                  ),
                ),
                CupertinoButton(
                  key: ValueKey('board-move-${task.id}'),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(44, 44),
                  onPressed: onMove,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Text(
                        'moveTo'.tr(),
                        semanticsLabel: '${'moveTo'.tr()}: ${task.name}',
                        style: action,
                      ),
                      Icon(
                        CupertinoIcons.chevron_down,
                        size: 12,
                        color: action.color,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
