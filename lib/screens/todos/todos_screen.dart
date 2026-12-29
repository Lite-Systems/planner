import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:planner/core/services/pdf_service.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/task_grouping.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_form.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/screens/home/widgets/day_items.dart';
import 'package:planner/screens/home/widgets/task_details.dart';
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
  ProjectTask? _selected;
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

  /// Wide pages show details beside the list and the calendar. The board needs
  /// the width for its columns.
  bool _showsPane(BuildContext context) =>
      _view != _TodoView.board && AppLayout.of(context).isExpanded;

  void _openTask(ProjectTask task) {
    if (_showsPane(context)) {
      setState(() => _selected = task);
    } else {
      showTaskDetails(context, task);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Both compare by content, so other changes in the provider do not rebuild
    // the page. Rows count their own running timers.
    final all = context.select<ProjectProvider, List<ProjectTask>>(
      (p) => [for (final project in p.projects) ...p.activeTasks(project.id)],
    );
    final projectNames = context.select<ProjectProvider, Map<String, String>>(
      (p) => {for (final project in p.projects) project.id: project.name},
    );
    final shown = [
      for (final task in all)
        if (_matchesStatus(task) &&
            taskMatchesQuery(
              task,
              _searchController.text,
              projectNames[task.projectId] ?? '',
            ))
          task,
    ];
    final selected = all.where((t) => t.id == _selected?.id).firstOrNull;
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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final page = _page(context, shown);
            if (!_showsPane(context)) return page;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: page),
                TaskDetailsPane(
                  task: selected,
                  width: TaskDetailsPane.widthFor(constraints.maxWidth),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _page(BuildContext context, List<ProjectTask> tasks) {
    final maxWidth = _view == _TodoView.list
        ? 880.0
        : AppLayout.maxContentWidth;
    final search = _searchField(context);
    final views = _viewControl(context);
    return Column(
      children: [
        AppLayout.constrain(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppLayout.of(context).isCompact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      search,
                      const SizedBox(height: AppSpacing.md),
                      views,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: search),
                      const SizedBox(width: AppSpacing.md),
                      views,
                    ],
                  ),
          ),
          maxWidth: maxWidth,
        ),
        if (_view == _TodoView.board)
          const SizedBox(height: AppSpacing.md)
        else
          AppLayout.constrain(_statusChips(), maxWidth: maxWidth),
        Expanded(
          child: AppLayout.constrain(
            _tasksView(context, tasks),
            maxWidth: maxWidth,
          ),
        ),
      ],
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

  Widget _viewControl(BuildContext context) => AppSegmented<_TodoView>(
    groupValue: _view,
    onValueChanged: (view) => setState(() => _view = view),
    children: {
      for (final (view, label) in const [
        (_TodoView.list, 'viewList'),
        (_TodoView.board, 'viewBoard'),
        (_TodoView.calendar, 'viewCalendar'),
      ])
        view: Container(
          key: ValueKey('todo-view-${view.name}'),
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label.tr(),
              style: AppText.body(context).copyWith(
                fontWeight: _view == view ? FontWeight.w700 : null,
                color: _view == view ? null : AppColors.secondaryLabel(context),
              ),
            ),
          ),
        ),
    },
  );

  Widget _statusChips() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Wrap(
        spacing: AppSpacing.sm,
        children: [
          for (final (status, label) in const [
            ('all', 'allStatuses'),
            ('toDo', 'toDo'),
            ('inProgress', 'inProgress'),
            ('done', 'done'),
          ])
            AppFilterChip(
              key: ValueKey('todo-status-$status'),
              label: label.tr(),
              selected: _statusFilter == status,
              onTap: () => setState(() => _statusFilter = status),
            ),
        ],
      ),
    ),
  );

  Widget _tasksView(BuildContext context, List<ProjectTask> tasks) {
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
      _TodoView.list => _taskList(tasks),
      _TodoView.board => TaskBoard(
        tasks: tasks,
        onOpen: _openTask,
        onMove: context.read<ProjectProvider>().setTaskStatus,
      ),
      _TodoView.calendar => TaskCalendar(
        tasks: tasks,
        query: _searchController.text.trim(),
        taskBuilder: _taskRow,
      ),
    };
  }

  Widget _taskRow(ProjectTask task) => Padding(
    key: ValueKey('todo-${task.id}'),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: DayTaskRow(
      task: task,
      selected: task.id == _selected?.id && _showsPane(context),
      showDueDate: true,
      showProgress: true,
      onOpen: () => _openTask(task),
    ),
  );

  Widget _taskList(List<ProjectTask> tasks) {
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
        return _taskRow(row as ProjectTask);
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
