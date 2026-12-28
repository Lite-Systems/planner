import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/day_plan.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/app_sheet.dart';
import '../../models/project_task.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../projects/screens/add_task_screen.dart';
import '../projects/screens/project_detail_screen.dart';
import '../shell/add_sheet.dart';
import '../todos/todos_screen.dart';
import 'widgets/day_items.dart';
import 'widgets/sticky_notes_section.dart';
import 'widgets/task_details.dart';
import 'widgets/week_strip.dart';

/// Today: the day as a line, with meetings at their hour and the current work
/// at "now", followed by the work that has no hour.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  /// Narrower panes open details in a sheet instead.
  static const _splitWidth = 900.0;

  final _scrollController = ScrollController();

  /// Moves the "now" marker each minute without rebuilding the page.
  late final ValueNotifier<DateTime> _now = ValueNotifier(widget.clock());
  late DateTime _day = DateUtils.dateOnly(_now.value);
  Timer? _minute;
  ProjectTask? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMinute();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minute?.cancel();
    _now.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshTime();
  }

  void _scheduleMinute() {
    _minute?.cancel();
    _minute = Timer(
      Duration(seconds: 60 - widget.clock().second),
      _refreshTime,
    );
  }

  void _refreshTime() {
    final before = _now.value;
    _now.value = widget.clock();
    _scheduleMinute();
    if (DateUtils.isSameDay(before, _now.value)) return;
    // A new day: whoever was looking at today still is.
    setState(() {
      if (DateUtils.isSameDay(_day, before)) {
        _day = DateUtils.dateOnly(_now.value);
        _selected = null;
      }
    });
  }

  void _showDay(DateTime day) {
    if (DateUtils.isSameDay(day, _day)) return;
    setState(() {
      _day = DateUtils.dateOnly(day);
      _selected = null;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  Future<void> _push(Widget page) =>
      Navigator.of(context).push(NoAnimationPageRoute(builder: (_) => page));

  void _edit(ProjectTask task) =>
      _push(AddTaskScreen(task: task, projectId: task.projectId));

  void _openProject(String id) {
    final project = context
        .read<ProjectProvider>()
        .projects
        .where((p) => p.id == id)
        .firstOrNull;
    if (project != null) _push(ProjectDetailScreen(project: project));
  }

  void _openTask(ProjectTask task, {required bool split}) {
    if (split) {
      setState(() => _selected = task);
      return;
    }
    showAppSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => TaskDetails(
          taskId: task.id,
          projectId: task.projectId,
          onEdit: (current) {
            Navigator.pop(sheetContext);
            _edit(current);
          },
          onOpenProject: (id) {
            Navigator.pop(sheetContext);
            _openProject(id);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(_now.value);
    final isToday = DateUtils.isSameDay(_day, today);
    final plan = context.select<ProjectProvider, DayPlan>(
      (p) => buildDayPlan(
        tasks: p.projects.expand((project) => p.getTasks(project.id)),
        day: _day,
        now: _now.value,
      ),
    );
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        leading: isToday
            ? null
            : CupertinoButton(
                key: const ValueKey('go-today'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: () => _showDay(today),
                child: Text('today'.tr()),
              ),
        middle: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            DateFormat.MMMMEEEEd(context.locale.toString()).format(_day),
          ),
        ),
        trailing: const AppPrivacyButton(),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            WeekStrip(day: _day, today: today, onSelect: _showDay),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final split = constraints.maxWidth >= _splitWidth;
                  if (!split) return _dayView(plan, constraints.maxWidth);
                  final detailsWidth = (constraints.maxWidth * 0.36).clamp(
                    340.0,
                    440.0,
                  );
                  final shown = _shownTask(plan);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _dayView(
                          plan,
                          constraints.maxWidth - detailsWidth,
                          shown: shown,
                          split: true,
                        ),
                      ),
                      Container(
                        width: detailsWidth,
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground(context),
                          border: BorderDirectional(
                            start: BorderSide(
                              color: AppColors.separator(context),
                            ),
                          ),
                        ),
                        child: shown == null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    'selectTaskForDetails'.tr(),
                                    textAlign: TextAlign.center,
                                    style: AppText.bodySecondary(context),
                                  ),
                                ),
                              )
                            : TaskDetails(
                                key: ValueKey(shown.id),
                                taskId: shown.id,
                                projectId: shown.projectId,
                                onEdit: _edit,
                                onOpenProject: _openProject,
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The chosen task while it exists, otherwise the first one worth opening.
  ProjectTask? _shownTask(DayPlan plan) {
    final chosen = _selected;
    if (chosen != null &&
        context
            .read<ProjectProvider>()
            .getTasks(chosen.projectId)
            .any((task) => task.id == chosen.id)) {
      return chosen;
    }
    return [
      ...plan.now,
      ...plan.meetings,
      ...plan.overdue,
      ...plan.tasks,
      ...plan.finished,
    ].firstOrNull;
  }

  Widget _dayView(
    DayPlan plan,
    double width, {
    ProjectTask? shown,
    bool split = false,
  }) {
    final gutter = width < 600
        ? 16.0
        : ((width - 720) / 2).clamp(28.0, double.infinity);
    void open(ProjectTask task) => _openTask(task, split: split);
    final now = [
      for (final task in plan.now)
        Padding(
          padding: EdgeInsets.only(top: task == plan.now.first ? 0 : 10),
          child: NowCard(
            key: ValueKey('now-${task.id}'),
            task: task,
            onOpen: () => open(task),
          ),
        ),
    ];

    List<Widget> section(
      String title,
      List<ProjectTask> tasks, {
      bool danger = false,
    }) => tasks.isEmpty
        ? const []
        : [
            _DaySection(
              key: ValueKey('section-$title-${plan.day}'),
              title: title,
              tasks: tasks,
              danger: danger,
              gutter: gutter,
              shownId: shown?.id,
              onOpen: open,
            ),
          ];

    return CustomScrollView(
      key: const PageStorageKey('dashboard-scroll'),
      controller: _scrollController,
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
        if (plan.isEmpty)
          SliverToBoxAdapter(
            child: AppEmptyState(
              icon: CupertinoIcons.calendar,
              title:
                  (plan.isToday ? 'nothingPlannedToday' : 'nothingPlannedDay')
                      .tr(),
              ctaLabel: 'addTask'.tr(),
              onCta: plan.day.isBefore(DateUtils.dateOnly(_now.value))
                  ? null
                  : () => addEntry(context, AddKind.task, dueDate: plan.day),
            ),
          )
        else if (plan.meetings.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: _timeline(plan, now, shown, open),
          )
        else if (now.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverList.list(children: now),
          ),
        ...section('overdue', plan.overdue, danger: true),
        ...section(plan.isToday ? 'anyTimeToday' : 'dueThisDay', plan.tasks),
        ...section('done', plan.finished),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 32),
          sliver: SliverList.builder(
            itemCount: 2,
            itemBuilder: (_, index) => index == 0
                ? _AllTasksButton(onTap: () => _push(const TodosScreen()))
                : const StickyNotesSection(),
          ),
        ),
      ],
    );
  }

  Widget _timeline(
    DayPlan plan,
    List<Widget> now,
    ProjectTask? shown,
    ValueChanged<ProjectTask> open,
  ) {
    Widget meeting(int index, {required bool first, required bool last}) {
      final task = plan.meetings[index];
      return TimelineStop(
        key: ValueKey('meeting-${task.id}'),
        time: task.startDate,
        first: first,
        last: last,
        child: MeetingCard(
          task: task,
          selected: task.id == shown?.id,
          onOpen: () => open(task),
        ),
      );
    }

    final count = plan.meetings.length;
    if (!plan.isToday) {
      return SliverList.builder(
        itemCount: count,
        itemBuilder: (_, i) => meeting(i, first: i == 0, last: i == count - 1),
      );
    }
    return ValueListenableBuilder<DateTime>(
      valueListenable: _now,
      builder: (_, time, _) {
        final marker = plan.meetingsStartedBy(time);
        return SliverList.builder(
          itemCount: count + 1,
          itemBuilder: (_, i) => i == marker
              ? TimelineStop(
                  key: const ValueKey('now-marker'),
                  time: time,
                  isNow: true,
                  first: i == 0,
                  last: i == count,
                  child: now.isEmpty
                      ? const NowLine()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: now,
                        ),
                )
              : meeting(
                  i < marker ? i : i - 1,
                  first: i == 0,
                  last: i == count,
                ),
        );
      },
    );
  }
}

/// A titled list of tasks. Long lists start folded, so late work never pushes
/// the day itself out of reach.
class _DaySection extends StatefulWidget {
  const _DaySection({
    super.key,
    required this.title,
    required this.tasks,
    required this.danger,
    required this.gutter,
    required this.shownId,
    required this.onOpen,
  });

  final String title;
  final List<ProjectTask> tasks;
  final bool danger;
  final double gutter;
  final String? shownId;
  final ValueChanged<ProjectTask> onOpen;

  @override
  State<_DaySection> createState() => _DaySectionState();
}

class _DaySectionState extends State<_DaySection> {
  static const _folded = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    // Folding away a single row would save nothing.
    final fold = !_expanded && tasks.length > _folded + 1;
    final rows = fold ? _folded : tasks.length;
    final color = widget.danger
        ? AppText.amount(context, AppColors.danger).color
        : null;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: widget.gutter),
      sliver: SliverList.builder(
        itemCount: rows + (fold ? 2 : 1),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.title.tr(),
                        style: AppText.cardTitle(
                          context,
                        ).copyWith(fontWeight: FontWeight.w700, color: color),
                      ),
                    ),
                  ),
                  Text(
                    '${tasks.length}',
                    style: AppText.bodySecondary(context),
                  ),
                ],
              ),
            );
          }
          if (index > rows) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: CupertinoButton(
                key: ValueKey('show-all-${widget.title}'),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(44, 48),
                onPressed: () => setState(() => _expanded = true),
                child: Text(
                  'showAllCount'.tr(args: ['${tasks.length}']),
                  style: AppText.body(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryText(context),
                  ),
                ),
              ),
            );
          }
          final task = tasks[index - 1];
          return DayTaskRow(
            key: ValueKey('task-${task.id}'),
            task: task,
            selected: task.id == widget.shownId,
            showDueDate: widget.danger,
            onOpen: () => widget.onOpen(task),
          );
        },
      ),
    );
  }
}

/// Opens the full task list, board and calendar. Hidden with its module.
class _AllTasksButton extends StatelessWidget {
  const _AllTasksButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<SettingsProvider, bool>(
      (s) => s.isTodosEnabled,
    );
    if (!enabled) return const SizedBox.shrink();
    final open = context.select<ProjectProvider, int>(
      (p) => p.totalTasksCount - p.completedTasksCount,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: CupertinoButton(
        key: const ValueKey('all-tasks'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        minimumSize: const Size(44, 52),
        color: AppColors.cardBackground(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onPressed: onTap,
        child: Row(
          children: [
            Icon(
              CupertinoIcons.checkmark_square,
              size: 22,
              color: AppColors.primaryText(context),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('allTasks'.tr(), style: AppText.cardTitle(context)),
            ),
            const SizedBox(width: 12),
            Text(
              'openTasksCount'.tr(args: ['$open']),
              style: AppText.bodySecondary(context),
            ),
            const SizedBox(width: 8),
            const CupertinoListTileChevron(),
          ],
        ),
      ),
    );
  }
}
