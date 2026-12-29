import 'dart:math' as math;

import 'package:planner/core/widgets/app_search_field.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:planner/core/widgets/app_sheet.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils, Tooltip;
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
import 'package:planner/screens/shell/add_sheet.dart';
import 'package:planner/screens/todos/widgets/open_work.dart';
import 'package:planner/screens/todos/widgets/task_board.dart';
import 'package:planner/screens/todos/widgets/task_calendar.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/app_alert.dart';

enum _TodoView { list, board, calendar }

/// Every task as a list, a board or a month. A chosen task's details, the
/// chosen day or the open work stand beside them where there is room.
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

  /// Rows are a little wider than the page, so that their boxes and buttons
  /// line up with the text around them.
  static const _rowInset = 10.0;

  late DateTime _day;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    _showDay(DateUtils.dateOnly(DateTime.now()));
  }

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

  static List<ProjectTask> _allTasks(ProjectProvider provider) => [
    for (final project in provider.projects)
      ...provider.activeTasks(project.id),
  ];

  static Map<String, String> _projectNames(ProjectProvider provider) => {
    for (final project in provider.projects) project.id: project.name,
  };

  List<ProjectTask> _filtered(
    List<ProjectTask> tasks,
    Map<String, String> projectNames,
  ) => [
    for (final task in tasks)
      if ((!_filtersByStatus || taskStatusKey(task) == _statusFilter) &&
          taskMatchesQuery(
            task,
            _searchController.text,
            projectNames[task.projectId] ?? '',
          ))
        task,
  ];

  void _setView(_TodoView view) => setState(() {
    if (view == _TodoView.calendar) {
      _showDay(DateUtils.dateOnly(DateTime.now()));
    }
    _view = view;
    // The board has no room for details, and each day starts with its list.
    _selected = null;
    _showNearestMatch();
  });

  void _showDay(DateTime day) {
    _day = day;
    _month = DateTime(day.year, day.month);
  }

  void _chooseDay(DateTime day) => setState(() {
    _showDay(day);
    _selected = null;
  });

  /// A search result in another month would otherwise look like no result.
  void _showNearestMatch() {
    if (_view != _TodoView.calendar || _searchController.text.trim().isEmpty) {
      return;
    }
    final provider = context.read<ProjectProvider>();
    final days = _filtered(
      _allTasks(provider),
      _projectNames(provider),
    ).map(taskCalendarDay).toList();
    if (days.isEmpty || days.contains(_day)) return;
    Duration distance(DateTime d) => d.difference(_day).abs();
    _showDay(days.reduce((a, b) => distance(b) < distance(a) ? b : a));
  }

  void _openTask(ProjectTask task, {required bool split}) {
    if (split) {
      setState(() => _selected = task);
    } else {
      showTaskDetails(context, task);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Both compare by content, so other changes in the provider do not rebuild
    // the page. Rows count their own running timers.
    final all = context.select<ProjectProvider, List<ProjectTask>>(_allTasks);
    final projectNames = context.select<ProjectProvider, Map<String, String>>(
      _projectNames,
    );
    final shown = _filtered(all, projectNames);
    final selected = all.where((t) => t.id == _selected?.id).firstOrNull;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = AppColumns(constraints.maxWidth);
        // The board needs the whole width for its columns.
        final split = columns.split && _view != _TodoView.board;
        return CupertinoPageScaffold(
          navigationBar: AppNavigationBar(
            large: true,
            inset: columns.gutter,
            middle: Text('tasks'.tr()),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [_reportButton(), const AppPrivacyButton()],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: _view == _TodoView.board
                ? _board(shown, columns)
                : !split
                ? _main(shown, columns, selected: null, split: false)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _main(
                          shown,
                          columns,
                          selected: selected,
                          split: true,
                        ),
                      ),
                      SizedBox(
                        width: columns.side,
                        child: _side(all, shown, selected, columns.gutter),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _reportButton() {
    final label = 'weeklyTasksReport'.tr();
    return Tooltip(
      message: label,
      // The button has the label.
      excludeFromSemantics: true,
      child: CupertinoButton(
        key: const ValueKey('weekly-report'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => _openWeeklyReportSheet(context),
        child: _generatingReport
            ? const CupertinoActivityIndicator()
            : FaIcon(FontAwesomeIcons.filePdf, size: 19, semanticLabel: label),
      ),
    );
  }

  /// The task's details; or the chosen day, or the work left, in their place.
  Widget _side(
    List<ProjectTask> all,
    List<ProjectTask> shown,
    ProjectTask? selected,
    double gutter,
  ) {
    final calendar = _view == _TodoView.calendar;
    return SingleChildScrollView(
      // Each task and day starts at its top.
      key: PageStorageKey(
        'todo-side-${selected?.id ?? (calendar ? _day : '')}',
      ),
      primary: false,
      padding: selected == null && calendar
          ? EdgeInsetsDirectional.fromSTEB(
              math.max(0, AppColumns.sideInset - _rowInset),
              8,
              gutter - _rowInset,
              40,
            )
          : EdgeInsetsDirectional.fromSTEB(AppColumns.sideInset, 8, gutter, 40),
      child: selected != null
          ? TaskDetailsCard(
              task: selected,
              onClose: () => setState(() => _selected = null),
            )
          : calendar
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _dayTasks(shown, split: true),
            )
          : OpenWork(tasks: all),
    );
  }

  /// The tools scroll with the tasks, so short windows and large text still
  /// leave room for the list.
  Widget _main(
    List<ProjectTask> tasks,
    AppColumns columns, {
    required ProjectTask? selected,
    required bool split,
  }) {
    final start = columns.gutter;
    final end = split ? columns.gap : columns.gutter;
    final calendar = _view == _TodoView.calendar;
    Widget block(Widget child, {double bottom = 0}) => SliverPadding(
      padding: EdgeInsetsDirectional.fromSTEB(start, 0, end, bottom),
      sliver: SliverToBoxAdapter(child: child),
    );
    final rowPadding = EdgeInsetsDirectional.only(
      start: start - _rowInset,
      end: end - _rowInset,
    );
    return CustomScrollView(
      key: PageStorageKey('todo-scroll-${_view.name}'),
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
        block(_tools()),
        if (tasks.isEmpty && !(calendar && !_hasFilters))
          block(_empty())
        else if (calendar) ...[
          block(
            TaskCalendar(
              tasks: tasks,
              day: _day,
              month: _month,
              onDay: _chooseDay,
              onMonth: (month) => setState(() => _month = month),
            ),
            bottom: split ? 40 : 28,
          ),
          if (!split)
            SliverPadding(
              padding: rowPadding,
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _dayTasks(tasks, split: false),
                ),
              ),
            ),
        ] else
          _taskList(tasks, rowPadding, selected: selected, split: split),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  Widget _board(List<ProjectTask> tasks, AppColumns columns) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(columns.gutter, 8, columns.gutter, 20),
        child: _tools(),
      ),
      Expanded(
        child: tasks.isEmpty
            ? SingleChildScrollView(child: _empty())
            : TaskBoard(
                tasks: tasks,
                gutter: columns.gutter,
                onOpen: (task) => _openTask(task, split: false),
                onMove: (task, status) =>
                    changeTaskStatus(context, task, status),
              ),
      ),
    ],
  );

  /// The view, the search and the status, on fewer lines where they fit.
  Widget _tools() => LayoutBuilder(
    builder: (context, constraints) {
      final views = _viewControl(context);
      final search = AppSearchField(
        key: const ValueKey('todo-search'),
        controller: _searchController,
        placeholder: 'searchTodos'.tr(),
        onChanged: (_) => setState(_showNearestMatch),
      );
      final oneLine =
          constraints.maxWidth >= MediaQuery.textScalerOf(context).scale(520);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (oneLine)
            Row(
              children: [
                views,
                const SizedBox(width: 16),
                Expanded(child: search),
              ],
            )
          else ...[
            views,
            const SizedBox(height: 12),
            search,
          ],
          if (_view != _TodoView.board) ...[
            const SizedBox(height: 8),
            _statusChips(),
          ],
        ],
      );
    },
  );

  Widget _viewControl(BuildContext context) => AppSegmented<_TodoView>(
    groupValue: _view,
    onValueChanged: _setView,
    children: {
      for (final (view, label) in const [
        (_TodoView.list, 'viewList'),
        (_TodoView.board, 'viewBoard'),
        (_TodoView.calendar, 'viewCalendar'),
      ])
        view: AppSegmentLabel(
          label.tr(),
          key: ValueKey('todo-view-${view.name}'),
          selected: _view == view,
        ),
    },
  );

  Widget _statusChips() => Wrap(
    spacing: AppSpacing.xs,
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
  );

  Widget _empty() => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: AppEmptyState(
      icon: _hasFilters
          ? CupertinoIcons.search
          : CupertinoIcons.checkmark_square,
      title: (_hasFilters ? 'noMatchingTasks' : 'noTodos').tr(),
      ctaLabel: _hasFilters ? 'clearFilters'.tr() : null,
      onCta: _hasFilters ? _clearFilters : null,
    ),
  );

  Widget _taskRow(
    ProjectTask task, {
    required bool split,
    bool selected = false,
    bool showDueDate = false,
  }) => DayTaskRow(
    key: ValueKey('todo-${task.id}'),
    task: task,
    selected: selected,
    showDueDate: showDueDate,
    showTime: true,
    showStatus: true,
    onOpen: () => _openTask(task, split: split),
  );

  Widget _taskList(
    List<ProjectTask> tasks,
    EdgeInsetsGeometry padding, {
    required ProjectTask? selected,
    required bool split,
  }) {
    final groups = groupTasks(tasks, DateTime.now());
    // A filter that hides its own results behind a closed header looks broken.
    bool isOpen(TaskGroup group) => _hasFilters || !_collapsed.contains(group);
    final rows = <(TaskGroup, ProjectTask?)>[
      for (final MapEntry(key: group, value: items) in groups.entries) ...[
        (group, null),
        if (isOpen(group))
          for (final task in items) (group, task),
      ],
    ];
    return SliverPadding(
      padding: padding,
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final (group, task) = rows[index];
          if (task != null) {
            return _taskRow(
              task,
              split: split,
              selected: task.id == selected?.id,
              // The heading already says it.
              showDueDate: group != TaskGroup.today,
            );
          }
          return _GroupHeader(
            key: ValueKey('todo-group-${group.name}'),
            group: group,
            count: groups[group]!.length,
            open: isOpen(group),
            onTap: _hasFilters
                ? null
                : () => setState(() {
                    if (!_collapsed.remove(group)) _collapsed.add(group);
                  }),
          );
        },
      ),
    );
  }

  /// The chosen day of the calendar with its tasks.
  List<Widget> _dayTasks(List<ProjectTask> tasks, {required bool split}) {
    final own = groupTasks(
      tasks.where((task) => taskCalendarDay(task) == _day),
      DateTime.now(),
    ).values.expand((items) => items).toList();
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _rowInset),
      child: child,
    );
    return [
      inset(
        Semantics(
          header: true,
          child: Text(
            DateFormat.MMMMEEEEd(context.locale.toString()).format(_day),
            key: const ValueKey('calendar-chosen-day'),
            style: AppText.cardTitle(context),
          ),
        ),
      ),
      const SizedBox(height: 6),
      for (final task in own) _taskRow(task, split: split),
      if (own.isEmpty) ...[
        inset(Text('noTasksOnDay'.tr(), style: AppText.bodySecondary(context))),
        if (!_day.isBefore(DateUtils.dateOnly(DateTime.now())))
          inset(
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _addForDay(),
            ),
          ),
      ],
    ];
  }

  Widget _addForDay() {
    final color = AppColors.primaryText(context);
    return CupertinoButton(
      key: const ValueKey('calendar-add'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: () => addEntry(context, AddKind.task, dueDate: _day),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(CupertinoIcons.add, size: 17, color: color),
          Flexible(
            child: Text(
              'addTask'.tr(),
              style: AppText.body(
                context,
              ).copyWith(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }

  /// Entry point for the printable weekly schedule: the user first picks the
  /// week, then "Print" (system print dialog) or "Share" (share sheet).
  void _openWeeklyReportSheet(BuildContext context) => showAppActions(
    context,
    title: 'weeklyTasksReport'.tr(),
    actions: [
      for (final (label, daysAgo) in [('thisWeek', 0), ('lastWeek', 7)])
        (
          label: label.tr(),
          icon: null,
          danger: false,
          onTap: () => _pickWeekAndExport(
            context,
            DateTime.now().subtract(Duration(days: daysAgo)),
          ),
        ),
    ],
  );

  void _pickWeekAndExport(BuildContext context, DateTime weekAnchor) {
    final monday = PdfService.weekStartOf(weekAnchor);
    final entries = _completedTasksOfWeek(context, monday);
    if (entries.isEmpty) {
      showCupertinoDialog(
        useRootNavigator: false,
        context: context,
        builder: (dialogContext) => AppAlert(
          title: Text('weeklySchedule'.tr()),
          content: Text('noCompletedTasksOfWeek'.tr()),
          actions: [
            AppAlertAction(
              onPressed: Navigator.of(dialogContext).pop,
              child: Text('ok'.tr()),
            ),
          ],
        ),
      );
      return;
    }
    showAppActions(
      context,
      title: 'weeklySchedule'.tr(),
      actions: [
        for (final (label, icon, print) in [
          ('printAction', CupertinoIcons.printer, true),
          ('share', CupertinoIcons.share, false),
        ])
          (
            label: label.tr(),
            icon: Icon(icon),
            danger: false,
            onTap: () =>
                _exportWeeklyTasks(context, entries, monday, print: print),
          ),
      ],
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
    final overdue = group == TaskGroup.overdue;
    return Semantics(
      expanded: open,
      child: CupertinoButton(
        padding: const EdgeInsets.fromLTRB(10, 20, 10, 0),
        minimumSize: const Size(44, 44),
        onPressed: onTap,
        child: Row(
          children: [
            Expanded(
              child: CountedHeading(
                title: group.name.tr(),
                count: count,
                color: overdue ? AppColors.danger(context) : null,
              ),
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
