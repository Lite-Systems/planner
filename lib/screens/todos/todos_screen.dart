import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planner/core/services/pdf_service.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/screens/projects/screens/add_task_screen.dart';
import 'package:planner/screens/projects/widgets/task_card.dart';
import 'package:planner/screens/todos/widgets/task_board.dart';
import 'package:planner/screens/todos/widgets/task_calendar.dart';
import 'package:provider/provider.dart';

enum _TodoView { list, board, calendar }

class TodosScreen extends StatefulWidget {
  const TodosScreen({super.key});

  @override
  State<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends State<TodosScreen> {
  final _searchController = TextEditingController();
  final _collapsed = {TaskGroup.done};
  _TodoView _view = _TodoView.list;
  String _statusFilter = 'all';
  bool _generatingReport = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// The board already splits tasks by status, so it ignores that filter.
  bool get _filtersByStatus =>
      _view != _TodoView.board && _statusFilter != 'all';

  bool get _hasFilters =>
      _filtersByStatus || _searchController.text.trim().isNotEmpty;

  void _clearFilters() => setState(() {
    _searchController.clear();
    _statusFilter = 'all';
  });

  bool _matchesStatus(ProjectTask task) =>
      !_filtersByStatus || taskStatusKey(task) == _statusFilter;

  void _openTask(ProjectTask task) => Navigator.of(context).push(
    NoAnimationPageRoute(
      builder: (_) => AddTaskScreen(task: task, projectId: task.projectId),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('allTasks'.tr()),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              padding: EdgeInsets.zero,
              child: _generatingReport
                  ? const CupertinoActivityIndicator()
                  : const FaIcon(FontAwesomeIcons.filePdf, size: 19),
              onPressed: () => _openWeeklyReportSheet(context),
            ),
            const AppPrivacyButton(),
          ],
        ),
      ),
      child: SafeArea(
        child: Consumer<ProjectProvider>(
          builder: (context, provider, _) {
            final projectNames = {
              for (final p in provider.projects) p.id: p.name,
            };
            final tasks = provider.projects
                .expand((p) => provider.activeTasks(p.id))
                .where(
                  (t) => taskMatchesQuery(
                    t,
                    _searchController.text,
                    projectNames[t.projectId] ?? '',
                  ),
                )
                .toList();
            final maxWidth = _view == _TodoView.list
                ? 880.0
                : AppLayout.maxContentWidth;
            return Column(
              children: [
                AppLayout.constrain(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      children: [
                        Expanded(child: _searchField(context)),
                        const SizedBox(width: 10),
                        _viewControl(context),
                      ],
                    ),
                  ),
                  maxWidth: maxWidth,
                ),
                if (_view == _TodoView.board)
                  const SizedBox(height: 12)
                else
                  AppLayout.constrain(
                    _statusControl(context),
                    maxWidth: maxWidth,
                  ),
                Expanded(
                  child: AppLayout.constrain(
                    _tasksView(
                      context,
                      provider,
                      tasks.where(_matchesStatus).toList(),
                      projectNames,
                    ),
                    maxWidth: maxWidth,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _searchField(BuildContext context) => CupertinoSearchTextField(
    key: const ValueKey('todo-search'),
    controller: _searchController,
    placeholder: 'searchTodos'.tr(),
    style: AppText.body(context),
    backgroundColor: AppColors.cardBackground(context),
    borderRadius: BorderRadius.circular(AppRadius.md),
    onChanged: (_) => setState(() {}),
  );

  Widget _viewControl(BuildContext context) =>
      CupertinoSlidingSegmentedControl<_TodoView>(
        backgroundColor: AppColors.elevatedBackground(context),
        thumbColor: AppColors.cardBackground(context),
        groupValue: _view,
        children: {
          for (final (view, icon, label) in const [
            (_TodoView.list, CupertinoIcons.list_bullet, 'viewList'),
            (_TodoView.board, CupertinoIcons.rectangle_split_3x1, 'viewBoard'),
            (_TodoView.calendar, CupertinoIcons.calendar, 'viewCalendar'),
          ])
            view: Icon(
              icon,
              key: ValueKey('todo-view-${view.name}'),
              size: 18,
              color: _view == view
                  ? AppColors.primaryText(context)
                  : AppColors.secondaryLabel(context),
              semanticLabel: label.tr(),
            ),
        },
        onValueChanged: (view) {
          if (view != null) setState(() => _view = view);
        },
      );

  Widget _statusControl(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<String>(
        backgroundColor: AppColors.elevatedBackground(context),
        thumbColor: AppColors.cardBackground(context),
        groupValue: _statusFilter,
        children: {
          'all': Text('allStatuses'.tr()),
          'toDo': Text('toDo'.tr()),
          'inProgress': Text('inProgress'.tr()),
          'done': Text('done'.tr()),
        },
        onValueChanged: (value) {
          if (value == null) return;
          setState(() => _statusFilter = value);
        },
      ),
    ),
  );

  Widget _tasksView(
    BuildContext context,
    ProjectProvider provider,
    List<ProjectTask> tasks,
    Map<String, String> projectNames,
  ) {
    if (tasks.isEmpty) {
      return SingleChildScrollView(
        child: AppEmptyState(
          icon: _hasFilters
              ? CupertinoIcons.search
              : CupertinoIcons.checkmark_square,
          title: (_hasFilters ? 'noMatchingTasks' : 'noTodos').tr(),
          ctaLabel: _hasFilters ? 'clearFilters'.tr() : null,
          onCta: _hasFilters ? _clearFilters : null,
        ),
      );
    }
    return switch (_view) {
      _TodoView.list => _taskList(context, provider, tasks, projectNames),
      _TodoView.board => TaskBoard(
        tasks: tasks,
        projectNames: projectNames,
        onOpen: _openTask,
        onMove: provider.setTaskStatus,
      ),
      _TodoView.calendar => TaskCalendar(
        tasks: tasks,
        query: _searchController.text.trim(),
        taskBuilder: (task) => _taskRow(context, provider, task, projectNames),
      ),
    };
  }

  Widget _taskRow(
    BuildContext context,
    ProjectProvider provider,
    ProjectTask task,
    Map<String, String> projectNames,
  ) => Column(
    key: ValueKey('todo-${task.id}'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Text(
          projectNames[task.projectId] ?? '',
          style: AppText.caption(context),
        ),
      ),
      TaskCard(
        task: task,
        onTap: () => _openTask(task),
        onToggleDone: () =>
            provider.setTaskStatus(task, task.isDone ? 'toDo' : 'done'),
      ),
    ],
  );

  Widget _taskList(
    BuildContext context,
    ProjectProvider provider,
    List<ProjectTask> tasks,
    Map<String, String> projectNames,
  ) {
    final groups = groupTasks(tasks, DateTime.now());
    // A filter that hides its own results behind a closed header looks broken.
    bool isOpen(TaskGroup group) => _hasFilters || !_collapsed.contains(group);
    final rows = <Object>[
      for (final MapEntry(key: group, value: items) in groups.entries) ...[
        (group, items.length),
        if (isOpen(group)) ...items,
      ],
    ];
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row is (TaskGroup, int)) {
          return _GroupHeader(
            key: ValueKey('todo-group-${row.$1.name}'),
            group: row.$1,
            count: row.$2,
            open: isOpen(row.$1),
            onTap: _hasFilters
                ? null
                : () => setState(() {
                    if (!_collapsed.remove(row.$1)) _collapsed.add(row.$1);
                  }),
          );
        }
        return _taskRow(context, provider, row as ProjectTask, projectNames);
      },
    );
  }

  /// Entry point for the printable weekly schedule: the user first picks the
  /// week, then "Print" (system print dialog) or "Share" (share sheet).
  void _openWeeklyReportSheet(BuildContext context) {
    showCupertinoModalPopup(
      useRootNavigator: false,
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text('weeklyTasksReport'.tr()),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _pickWeekAndExport(context, DateTime.now());
            },
            child: Text('thisWeek'.tr()),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _pickWeekAndExport(
                context,
                DateTime.now().subtract(const Duration(days: 7)),
              );
            },
            child: Text('lastWeek'.tr()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: Text('cancel'.tr()),
        ),
      ),
    );
  }

  void _pickWeekAndExport(BuildContext context, DateTime weekAnchor) {
    final monday = PdfService.weekStartOf(weekAnchor);
    final entries = _completedTasksOfWeek(context, monday);
    if (entries.isEmpty) {
      showCupertinoDialog(
        useRootNavigator: false,
        context: context,
        builder: (dialogContext) => CupertinoAlertDialog(
          title: Text('weeklySchedule'.tr()),
          content: Text('noCompletedTasksOfWeek'.tr()),
          actions: [
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: Navigator.of(dialogContext).pop,
              child: Text('ok'.tr()),
            ),
          ],
        ),
      );
      return;
    }
    showCupertinoModalPopup(
      useRootNavigator: false,
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text('weeklySchedule'.tr()),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _exportWeeklyTasks(context, entries, monday, print: true);
            },
            child: Text('printAction'.tr()),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(sheetContext);
              _exportWeeklyTasks(context, entries, monday, print: false);
            },
            child: Text('share'.tr()),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: Text('cancel'.tr()),
        ),
      ),
    );
  }

  /// All tasks completed inside `[monday, monday + 7)`, prepared as report
  /// entries with their project names.
  List<WeeklyTaskEntry> _completedTasksOfWeek(
    BuildContext context,
    DateTime monday,
  ) {
    final provider = Provider.of<ProjectProvider>(context, listen: false);
    final projectNames = {for (final p in provider.projects) p.id: p.name};
    final nextMonday = monday.add(const Duration(days: 7));
    return provider.projects
        .expand((p) => provider.activeTasks(p.id))
        .where((t) => t.isDone)
        .where((t) {
          final doneOn = t.timerEndAt ?? t.endDate ?? t.startDate;
          return !doneOn.isBefore(monday) && doneOn.isBefore(nextMonday);
        })
        .map(
          (t) => WeeklyTaskEntry(
            task: t,
            projectName: projectNames[t.projectId] ?? '',
          ),
        )
        .toList();
  }

  Future<void> _exportWeeklyTasks(
    BuildContext context,
    List<WeeklyTaskEntry> entries,
    DateTime monday, {
    required bool print,
  }) async {
    final navigator = Navigator.of(context);
    void setGenerating(bool value) {
      if (!navigator.mounted) return;
      if (mounted) {
        setState(() => _generatingReport = value);
      }
    }

    final pdfService = PdfService();
    setGenerating(true);
    try {
      if (print) {
        await pdfService.printWeeklyTasksReport(
          entries: entries,
          weekStart: monday,
          locale: context.locale,
          onGenerating: setGenerating,
        );
      } else {
        await pdfService.shareWeeklyTasksReport(
          entries: entries,
          weekStart: monday,
          locale: context.locale,
          onGenerating: setGenerating,
        );
      }
    } finally {
      setGenerating(false);
    }
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    super.key,
    required this.group,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final TaskGroup group;
  final int count;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (group) {
      TaskGroup.overdue => ('overdue', AppColors.danger),
      TaskGroup.today => ('today', AppColors.primary),
      TaskGroup.upcoming => ('upcoming', AppColors.info),
      TaskGroup.noDueDate => ('noDueDate', AppColors.secondaryLabel(context)),
      TaskGroup.done => ('done', AppColors.success),
    };
    return Semantics(
      header: true,
      expanded: open,
      child: CupertinoButton(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        minimumSize: const Size(44, 44),
        onPressed: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.cardTitle(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: AppBadge(label: '$count', color: color),
            ),
            if (onTap != null)
              Icon(
                open ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
                size: 14,
                color: AppColors.secondaryLabel(context),
              ),
          ],
        ),
      ),
    );
  }
}
