import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/day_plan.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_navigation_bar.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/project_task.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../assistant/widgets/assistant_home_panel.dart';
import '../money/widgets/awaiting_payment.dart';
import '../shell/add_sheet.dart';
import '../shell/app_search.dart';
import '../shell/app_sections.dart';
import '../todos/todos_screen.dart';
import 'widgets/day_items.dart';
import 'widgets/day_summary.dart';
import 'widgets/sticky_notes_section.dart';
import 'widgets/task_details.dart';
import 'widgets/task_meter.dart';
import 'widgets/week_strip.dart';

/// Today: the task being worked on, then the day's other work. The week,
/// meetings, unpaid work and notes stand beside them where there is room.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.clock = DateTime.now});

  /// Replaced in tests.
  final DateTime Function() clock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _scrollController = ScrollController();

  late DateTime _now = widget.clock();
  late DateTime _day = DateUtils.dateOnly(_now);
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
    final before = _now;
    _now = widget.clock();
    _scheduleMinute();
    if (DateUtils.isSameDay(before, _now)) return;
    // A new day: whoever was looking at today still is.
    setState(() {
      if (DateUtils.isSameDay(_day, before)) {
        _day = DateUtils.dateOnly(_now);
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

  /// A page of its own where the navigation lists it, and one on top of Today
  /// on phones, so that Back returns here.
  void _openTasks() {
    final shell = AppShellScope.read(context);
    if (shell != null && shell.listsTasks) {
      shell.goTo(AppSection.tasks);
    } else {
      _push(const TodosScreen());
    }
  }

  void _openTask(ProjectTask task, {required bool split}) {
    if (split) {
      setState(() => _selected = task);
      return;
    }
    showTaskDetails(context, task);
  }

  @override
  Widget build(BuildContext context) {
    final plan = context.select<ProjectProvider, DayPlan>(
      (p) => buildDayPlan(
        tasks: p.projects.expand((project) => p.getTasks(project.id)),
        day: _day,
        now: _now,
      ),
    );
    final chosen = _chosenTask();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = AppColumns(constraints.maxWidth);
        final gutter = columns.gutter;
        return CupertinoPageScaffold(
          navigationBar: _header(gutter),
          child: SafeArea(
            bottom: false,
            child: columns.split
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _dayView(
                          plan,
                          start: gutter,
                          end: columns.gap,
                          shown: chosen,
                          split: true,
                        ),
                      ),
                      SizedBox(
                        width: columns.side,
                        child: _side(plan, chosen, gutter),
                      ),
                    ],
                  )
                : _dayView(plan, start: gutter, end: gutter),
          ),
        );
      },
    );
  }

  AppNavigationBar _header(double gutter) {
    final today = DateUtils.dateOnly(_now);
    return AppNavigationBar(
      large: true,
      inset: gutter,
      middle: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          DateFormat.MMMMEEEEd(context.locale.toString()).format(_day),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!DateUtils.isSameDay(_day, today))
            CupertinoButton(
              key: const ValueKey('go-today'),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              minimumSize: const Size(44, 44),
              onPressed: () => _showDay(today),
              child: Text('today'.tr()),
            ),
          const AppSearchButton(),
          const AppPrivacyButton(),
        ],
      ),
    );
  }

  /// The task whose details are open, while it exists.
  ProjectTask? _chosenTask() {
    final chosen = _selected;
    if (chosen == null) return null;
    final exists = context.select<ProjectProvider, bool>(
      (p) => p.getTasks(chosen.projectId).any((task) => task.id == chosen.id),
    );
    return exists ? chosen : null;
  }

  Widget _week() =>
      WeekStrip(day: _day, today: DateUtils.dateOnly(_now), onSelect: _showDay);

  Widget _meetings(DayPlan plan, {required bool split}) => DayMeetings(
    meetings: plan.meetings,
    onOpen: (task) => _openTask(task, split: split),
  );

  /// The week, meetings, unpaid work and notes; or the details of the chosen
  /// task in their place.
  Widget _side(DayPlan plan, ProjectTask? shown, double gutter) {
    return SingleChildScrollView(
      // Each task starts at the top of its details.
      key: PageStorageKey('dashboard-side-${shown?.id}'),
      primary: false,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppColumns.sideInset,
        8,
        gutter,
        40,
      ),
      child: shown == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _week(),
                const SizedBox(height: _gap),
                _meetings(plan, split: true),
                const AwaitingPayment(
                  padding: EdgeInsets.only(top: _gap),
                  panel: true,
                ),
                const SizedBox(height: _gap),
                const StickyNotesSection(),
              ],
            )
          : TaskDetailsCard(
              task: shown,
              onClose: () => setState(() => _selected = null),
            ),
    );
  }

  static const _gap = 20.0;

  Widget _dayView(
    DayPlan plan, {
    required double start,
    required double end,
    ProjectTask? shown,
    bool split = false,
  }) {
    void open(ProjectTask task) => _openTask(task, split: split);
    final padding = EdgeInsetsDirectional.only(start: start, end: end);
    Widget block(Widget child, {double top = _gap}) => SliverPadding(
      padding: padding.add(EdgeInsets.only(top: top)),
      sliver: SliverToBoxAdapter(child: child),
    );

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
              padding: padding,
              shownId: shown?.id,
              onOpen: open,
            ),
          ];

    final empty = _emptyTitle(plan);
    return CustomScrollView(
      key: const PageStorageKey('dashboard-scroll'),
      controller: _scrollController,
      slivers: [
        if (!split) block(_week(), top: 0),
        if (!plan.isEmpty)
          block(DaySummary(plan: plan), top: split ? 8 : AppSpacing.md),
        for (final (index, task) in plan.now.indexed)
          block(
            index == 0
                ? TaskMeter(
                    key: ValueKey('now-${task.id}'),
                    task: task,
                    onOpen: () => open(task),
                  )
                : RunningTaskRow(
                    key: ValueKey('now-${task.id}'),
                    task: task,
                    onOpen: () => open(task),
                  ),
            top: index > 0 ? 10 : AppSpacing.md,
          ),
        if (empty != null)
          block(
            DecoratedBox(
              decoration: AppCard.container(context, radius: AppRadius.xl),
              child: AppEmptyState(
                icon: plan.finished.isEmpty
                    ? CupertinoIcons.calendar
                    : CupertinoIcons.checkmark_alt,
                title: empty.tr(),
                ctaLabel: 'addTask'.tr(),
                onCta: plan.day.isBefore(DateUtils.dateOnly(_now))
                    ? null
                    : () => addEntry(context, AddKind.task, dueDate: plan.day),
              ),
            ),
            top: !plan.isEmpty
                ? AppSpacing.md
                : split
                ? 8
                : AppSpacing.md,
          ),
        if (plan.isToday)
          SliverPadding(
            padding: padding,
            sliver: const SliverToBoxAdapter(
              child: AssistantHomePanel(padding: EdgeInsets.only(top: 16)),
            ),
          ),
        if (!split) block(_meetings(plan, split: false)),
        ...section('overdue', plan.overdue, danger: true),
        ...section(plan.isToday ? 'anyTimeToday' : 'dueThisDay', plan.tasks),
        ...section('done', plan.finished),
        SliverPadding(
          padding: padding.add(
            EdgeInsets.only(top: 12, bottom: split ? 40 : 0),
          ),
          sliver: SliverToBoxAdapter(child: _AllTasksButton(onTap: _openTasks)),
        ),
        if (!split) ...[
          SliverPadding(
            padding: padding,
            sliver: const SliverToBoxAdapter(
              child: AwaitingPayment(
                padding: EdgeInsets.only(top: 20),
                panel: true,
              ),
            ),
          ),
          block(const StickyNotesSection()),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ],
    );
  }

  /// What to say in place of the meter when no work is open on the day.
  String? _emptyTitle(DayPlan plan) {
    if (plan.now.isNotEmpty ||
        plan.overdue.isNotEmpty ||
        plan.tasks.isNotEmpty) {
      return null;
    }
    if (plan.finished.isNotEmpty) return plan.isToday ? 'todayAllDone' : null;
    if (plan.meetings.isNotEmpty) {
      return plan.isToday ? 'noTasksToday' : 'noTasksDay';
    }
    return plan.isToday ? 'nothingPlannedToday' : 'nothingPlannedDay';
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
    required this.padding,
    required this.shownId,
    required this.onOpen,
  });

  final String title;
  final List<ProjectTask> tasks;
  final bool danger;
  final EdgeInsetsGeometry padding;
  final String? shownId;
  final ValueChanged<ProjectTask> onOpen;

  @override
  State<_DaySection> createState() => _DaySectionState();
}

class _DaySectionState extends State<_DaySection> {
  static const _folded = 5;
  bool _expanded = false;

  /// The rows by task id. A row whose task did not change is reused, so one
  /// change never rebuilds the whole list. Its words follow [_locale].
  Map<String, DayTaskRow> _rows = const {};
  Locale? _locale;

  DayTaskRow _row(ProjectTask task, {required bool divider}) {
    final selected = task.id == widget.shownId;
    final old = _rows[task.id];
    if (old != null &&
        identical(old.task, task) &&
        old.selected == selected &&
        old.showDueDate == widget.danger &&
        old.divider == divider) {
      return old;
    }
    return DayTaskRow(
      key: ValueKey('task-${task.id}'),
      task: task,
      selected: selected,
      showDueDate: widget.danger,
      divider: divider,
      onOpen: () => widget.onOpen(task),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    // Folding away a single row would save nothing.
    final fold = !_expanded && tasks.length > _folded + 1;
    final rows = fold ? _folded : tasks.length;
    if (_locale != context.locale) {
      _locale = context.locale;
      _rows = const {};
    }
    _rows = {
      for (final (index, task) in tasks.take(rows).indexed)
        task.id: _row(task, divider: fold || index < rows - 1),
    };
    final color = widget.danger ? AppColors.danger(context) : null;
    return SliverPadding(
      padding: widget.padding.add(const EdgeInsets.only(top: 20)),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            sliver: SliverToBoxAdapter(
              child: CountedHeading(
                title: widget.title.tr(),
                count: tasks.length,
                color: color,
              ),
            ),
          ),
          DecoratedSliver(
            decoration: AppCard.container(context, radius: AppRadius.lg),
            sliver: SliverPadding(
              padding: const EdgeInsets.all(6),
              sliver: _list(rows, fold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(int rows, bool fold) {
    final tasks = widget.tasks;
    return SliverList.builder(
      itemCount: rows + (fold ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == rows) {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: CupertinoButton(
              key: ValueKey('show-all-${widget.title}'),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(44, 48),
              onPressed: () => setState(() => _expanded = true),
              child: Text(
                'showAllCount'.tr(args: ['${tasks.length}']),
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
              ),
            ),
          );
        }
        return _rows[tasks[index].id];
      },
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
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: CupertinoButton(
        key: const ValueKey('all-tasks'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 48),
        onPressed: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                'allTasks'.tr(),
                style: AppText.body(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryText(context),
                ),
              ),
            ),
            Flexible(
              child: Text(
                'openTasksCount'.tr(args: ['$open']),
                style: AppText.bodySecondary(context),
              ),
            ),
            Icon(
              CupertinoIcons.chevron_forward,
              size: 15,
              color: AppColors.primaryText(context),
            ),
          ],
        ),
      ),
    );
  }
}
