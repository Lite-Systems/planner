import 'package:planner/core/widgets/app_search_field.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:planner/core/widgets/app_sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'package:planner/core/utils/form_route.dart';

import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/services/agent_service.dart';
import '../../../models/agent_run.dart';
import '../../../providers/project_provider.dart';
import '../../assistant/assistant_actions.dart';
import '../../home/widgets/day_items.dart';
import '../../home/widgets/task_details.dart';
import '../../../models/project.dart';
import '../../../models/project_member.dart';

import 'add_task_screen.dart';
import '../../../core/services/pdf_service.dart';
import '../../../providers/settings_provider.dart';
import '../../../models/project_task.dart';
import '../widgets/project_dialog.dart';
import '../widgets/project_header.dart';
import '../widgets/project_members_sheet.dart';
import '../widgets/project_side.dart';
import '../widgets/voice_task_sheet.dart';
import '../../../core/widgets/app_alert.dart';

class ProjectDetailScreen extends StatefulWidget {
  final Project project;

  const ProjectDetailScreen({super.key, required this.project});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isSelectionMode = false;
  final Set<String> _selectedTaskIds = {};
  String _selectedType = 'all';
  String _selectedStatus = 'all';
  String _selectedMemberId = 'all';
  String _selectedPayment = 'all';
  bool _filtersExpanded = false;

  /// The task whose details take the place of the side column.
  String? _shownTaskId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<ProjectProvider>(
        context,
        listen: false,
      ).loadTasks(widget.project.id);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ProjectDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.id == widget.project.id) return;
    _isSelectionMode = false;
    _selectedTaskIds.clear();
    _shownTaskId = null;
    _searchController.clear();
    _selectedType = 'all';
    _selectedStatus = 'all';
    _selectedMemberId = 'all';
    _selectedPayment = 'all';
    _filtersExpanded = false;
    Provider.of<ProjectProvider>(
      context,
      listen: false,
    ).loadTasks(widget.project.id);
  }

  bool _isGeneratingPdf = false;

  /// Shows/dismisses the modal spinner while the PDF is being rendered on the
  /// background isolate. Dismissed before the print/share UI appears.
  void _setGenerating(bool active) {
    if (!mounted || active == _isGeneratingPdf) return;
    _isGeneratingPdf = active;
    if (active) {
      showCupertinoDialog<void>(
        useRootNavigator: false,
        context: context,
        barrierDismissible: false,
        builder: (_) => const AppAlert(
          content: Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CupertinoActivityIndicator()),
          ),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  /// The project as last saved; [widget.project] keeps the details it had when
  /// the page opened.
  Project _currentProject() =>
      context.read<ProjectProvider>().projects.firstWhere(
        (p) => p.id == widget.project.id,
        orElse: () => widget.project,
      );

  Future<void> _generatePdf(List<ProjectTask> tasks) async {
    final pdfService = PdfService();
    final settingsProvider = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    await pdfService.printProjectInvoice(
      _currentProject(),
      tasks,
      context.locale,
      currency: settingsProvider.currency,
      convert: settingsProvider.convert,
      showHourCost: settingsProvider.showHourCostInPrint,
      showTaskType: settingsProvider.showTaskTypeInPrint,
      showTaskTime: settingsProvider.showTaskTimeInPrint,
      showSubtasks: settingsProvider.showSubtasksInPrint,
      onGenerating: _setGenerating,
    );
  }

  Future<void> _sharePdf(
    List<ProjectTask> tasks, {
    Rect? sharePositionOrigin,
  }) async {
    final pdfService = PdfService();
    final settingsProvider = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    await pdfService.shareProjectInvoice(
      _currentProject(),
      tasks,
      context.locale,
      currency: settingsProvider.currency,
      convert: settingsProvider.convert,
      showHourCost: settingsProvider.showHourCostInPrint,
      showTaskType: settingsProvider.showTaskTypeInPrint,
      showTaskTime: settingsProvider.showTaskTimeInPrint,
      showSubtasks: settingsProvider.showSubtasksInPrint,
      sharePositionOrigin: sharePositionOrigin,
      onGenerating: _setGenerating,
    );
  }

  void _confirmArchive(BuildContext context, {Set<String>? ids}) {
    final provider = Provider.of<ProjectProvider>(context, listen: false);
    final eligible = provider
        .getTasks(widget.project.id)
        .where((t) => t.canArchive)
        .where((t) => ids == null || ids.contains(t.id))
        .length;

    if (eligible == 0) {
      showCupertinoDialog(
        useRootNavigator: false,
        context: context,
        builder: (context) => AppAlert(
          title: Text('archiveTasks'.tr()),
          content: Text('onlyCompletedPaidCanArchive'.tr()),
          actions: [
            AppAlertAction(
              child: Text('ok'.tr()),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
      return;
    }

    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppAlert(
        title: Text('archiveTasks'.tr()),
        content: Text(
          'archiveTasksConfirm'.tr(namedArgs: {'count': '$eligible'}),
        ),
        actions: [
          AppAlertAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(context),
          ),
          AppAlertAction(
            child: Text('archiveAction'.tr()),
            onPressed: () {
              provider.archiveTasks(widget.project.id, ids: ids);
              Navigator.pop(context);
              if (_isSelectionMode) {
                setState(() {
                  _isSelectionMode = false;
                  _selectedTaskIds.clear();
                });
              }
            },
          ),
        ],
      ),
    );
  }

  void _confirmDeleteProject(BuildContext context) {
    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppAlert(
        title: Text('deleteProject'.tr()),
        content: Text('deleteProjectConfirm'.tr()),
        actions: [
          AppAlertAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(context),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            child: Text('delete'.tr()),
            onPressed: () {
              Provider.of<ProjectProvider>(
                context,
                listen: false,
              ).deleteProject(widget.project.id);
              Navigator.pop(context); // Close dialog
              if (Navigator.of(context).canPop()) {
                Navigator.pop(context);
              }
            },
          ),
        ],
      ),
    );
  }

  bool get _hasFilters => _activeFilterCount > 0;

  int get _activeFilterCount =>
      (_searchController.text.trim().isNotEmpty ? 1 : 0) +
      (_selectedType != 'all' ? 1 : 0) +
      (_selectedStatus != 'all' ? 1 : 0) +
      (_selectedMemberId != 'all' ? 1 : 0) +
      (_selectedPayment != 'all' ? 1 : 0);

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedType = 'all';
      _selectedStatus = 'all';
      _selectedMemberId = 'all';
      _selectedPayment = 'all';
    });
  }

  Widget _buildFilters(List<ProjectMember> members) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: AppSearchField(
                key: const ValueKey('project-task-search'),
                controller: _searchController,
                placeholder: 'searchTasks'.tr(),
                onTap: () {
                  if (_filtersExpanded) {
                    setState(() => _filtersExpanded = false);
                  }
                },
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            CupertinoButton(
              key: const ValueKey('project-task-filters'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () {
                FocusScope.of(context).unfocus();
                setState(() => _filtersExpanded = !_filtersExpanded);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: _filtersExpanded || _hasFilters
                      ? AppColors.selected(context)
                      : AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FaIcon(
                      _filtersExpanded
                          ? FontAwesomeIcons.chevronUp
                          : FontAwesomeIcons.sliders,
                      size: 13,
                      color: AppColors.primaryText(context),
                      // Wide windows show the word instead.
                      semanticLabel: AppLayout.of(context).isCompact
                          ? 'filterTasks'.tr()
                          : null,
                    ),
                    if (!AppLayout.of(context).isCompact) ...[
                      const SizedBox(width: 6),
                      Text(
                        'filterTasks'.tr(),
                        style: AppText.caption(context).copyWith(
                          color: AppColors.primaryText(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (_hasFilters) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary(context),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          '$_activeFilterCount',
                          style: AppText.micro(context).copyWith(
                            color: AppColors.onPrimary(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      // AnimatedSize cannot take a zero duration, so it is left out instead.
      if (MediaQuery.disableAnimationsOf(context)) ...[
        if (_filtersExpanded) _buildFilterPanel(members),
      ] else
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topCenter,
          child: _filtersExpanded
              ? _buildFilterPanel(members)
              : const SizedBox.shrink(),
        ),
    ],
  );

  Widget _buildFilterPanel(List<ProjectMember> members) => Container(
    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
    decoration: AppCard.container(context, radius: AppRadius.lg),
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _filterGroup(
          title: 'taskType'.tr(),
          group: 'type',
          selected: _selectedType,
          options: {
            for (final value in [
              'all',
              'newFeature',
              'bug',
              'enhancement',
              'meeting',
            ])
              value: value.tr(),
          },
          onSelected: (value) => setState(() => _selectedType = value),
        ),
        _filterGroup(
          title: 'taskStatus'.tr(),
          group: 'status',
          selected: _selectedStatus,
          options: {
            for (final value in ['all', 'toDo', 'inProgress', 'done'])
              value: value.tr(),
          },
          onSelected: (value) => setState(() => _selectedStatus = value),
        ),
        _filterGroup(
          title: 'sectionPayment'.tr(),
          group: 'payment',
          selected: _selectedPayment,
          options: {
            for (final value in ['all', 'paid', 'unpaid']) value: value.tr(),
          },
          onSelected: (value) => setState(() => _selectedPayment = value),
        ),
        if (members.isNotEmpty)
          _filterGroup(
            title: 'allMembers'.tr(),
            group: 'member',
            selected: _selectedMemberId,
            options: {
              'all': 'allMembers'.tr(),
              for (final member in members) member.id: member.name,
            },
            onSelected: (value) => setState(() => _selectedMemberId = value),
          ),
        if (_hasFilters)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: CupertinoButton(
              key: const ValueKey('project-task-clear-filters'),
              onPressed: _clearFilters,
              child: Text('clearFilters'.tr()),
            ),
          ),
      ],
    ),
  );

  Widget _filterGroup({
    required String title,
    required String group,
    required String selected,
    required Map<String, String> options,
    required ValueChanged<String> onSelected,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.bodySecondary(context)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final option in options.entries)
              AppFilterChip(
                key: ValueKey('task-$group-${option.key}'),
                label: option.value,
                selected: selected == option.key,
                onTap: () => onSelected(option.key),
              ),
          ],
        ),
      ],
    ),
  );

  List<ProjectTask> _selectedTasks() =>
      Provider.of<ProjectProvider>(context, listen: false)
          .getTasks(widget.project.id)
          .where((t) => _selectedTaskIds.contains(t.id))
          .toList();

  void _endSelection() => setState(() {
    _isSelectionMode = false;
    _selectedTaskIds.clear();
  });

  void _shareSelected(BuildContext context) {
    final tasks = _selectedTasks();
    if (tasks.isEmpty) return;
    _sharePdf(tasks, sharePositionOrigin: _shareOrigin(context));
    _endSelection();
  }

  void _printSelected() {
    final tasks = _selectedTasks();
    if (tasks.isEmpty) return;
    _generatePdf(tasks);
    _endSelection();
  }

  void _deleteSelected() {
    if (_selectedTaskIds.isEmpty) return;
    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => AppAlert(
        title: Text('deleteTasks'.tr()),
        content: Text('deleteTasksConfirm'.tr()),
        actions: [
          AppAlertAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(dialogContext),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            child: Text('delete'.tr()),
            onPressed: () {
              final provider = Provider.of<ProjectProvider>(
                context,
                listen: false,
              );
              for (final id in _selectedTaskIds) {
                provider.deleteTask(id, widget.project.id);
              }
              _endSelection();
              Navigator.pop(dialogContext);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = AppColumns(constraints.maxWidth);
        // Short windows and large text need the room for the tasks.
        final pinned =
            columns.split &&
            constraints.maxHeight >= 640 &&
            ProjectHeader.fitsOneLine(
              context,
              constraints.maxWidth - columns.gutter * 2,
            );
        return _page(context, columns, pinned: pinned);
      },
    );
  }

  /// With [pinned], the name and its buttons stay above both columns.
  Widget _page(
    BuildContext context,
    AppColumns columns, {
    required bool pinned,
  }) {
    final compact = AppLayout.of(context).isCompact;
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final project = _currentProject();
        return CupertinoPageScaffold(
          navigationBar: AppNavigationBar(
            inset: columns.gutter,
            middle: Text(
              'projects'.tr(),
              style: AppText.cardTitle(context).copyWith(
                fontWeight: FontWeight.w500,
                color: AppColors.secondaryLabel(context),
              ),
            ),
            trailing: _NavActions(
              compact: compact,
              actions: _isSelectionMode
                  ? [
                      _NavAction(
                        icon: FontAwesomeIcons.trashCan,
                        label: 'deleteTasks'.tr(),
                        destructive: true,
                        onTap: _deleteSelected,
                      ),
                      _NavAction(
                        icon: FontAwesomeIcons.whatsapp,
                        label: 'shareInvoice'.tr(),
                        color: AppColors.success(context),
                        onTap: () => _shareSelected(context),
                      ),
                      _NavAction(
                        icon: FontAwesomeIcons.print,
                        label: 'printInvoice'.tr(),
                        onTap: _printSelected,
                      ),
                      _NavAction(
                        icon: FontAwesomeIcons.boxArchive,
                        label: 'archiveTasks'.tr(),
                        onTap: () {
                          if (_selectedTaskIds.isEmpty) return;
                          _confirmArchive(
                            context,
                            ids: Set<String>.from(_selectedTaskIds),
                          );
                        },
                      ),
                    ]
                  : [
                      // Wide pages list them beside the tasks.
                      if (!columns.split)
                        _NavAction(
                          icon: FontAwesomeIcons.userGroup,
                          label: 'members'.tr(),
                          onTap: () => ProjectMembersSheet.show(
                            context,
                            widget.project.id,
                          ),
                        ),
                      // Wider pages have the button beside the name.
                      if (compact)
                        _NavAction(
                          icon: FontAwesomeIcons.penToSquare,
                          label: 'editProject'.tr(),
                          onTap: () => _editProject(project),
                        ),
                      if (AgentService.isSupported)
                        _NavAction(
                          icon: FontAwesomeIcons.robot,
                          label: 'projectStatusSummary'.tr(),
                          onTap: () => startAssistantRun(
                            context,
                            AgentRunKind.project,
                            projectIds: [project.id],
                          ),
                        ),
                      if (provider.archivableCount(widget.project.id) > 0)
                        _NavAction(
                          icon: FontAwesomeIcons.boxArchive,
                          label: 'archiveTasks'.tr(),
                          onTap: () => _confirmArchive(context),
                        ),
                      _NavAction(
                        icon: FontAwesomeIcons.trashCan,
                        label: 'deleteProject'.tr(),
                        destructive: true,
                        onTap: () => _confirmDeleteProject(context),
                      ),
                    ],
              toggle: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(44, 44),
                child: Text(_isSelectionMode ? 'cancel'.tr() : 'select'.tr()),
                onPressed: () {
                  setState(() {
                    _isSelectionMode = !_isSelectionMode;
                    _selectedTaskIds.clear();
                    _shownTaskId = null;
                  });
                },
              ),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: !columns.split
                ? _main(project, provider, columns)
                : Column(
                    children: [
                      if (pinned)
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            columns.gutter,
                            8,
                            columns.gutter,
                            16,
                          ),
                          child: _header(project),
                        ),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _main(
                                project,
                                provider,
                                columns,
                                showHeader: !pinned,
                              ),
                            ),
                            SizedBox(
                              width: columns.side,
                              child: _side(project, provider, columns.gutter),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  List<ProjectTask> _filtered(List<ProjectTask> tasks) {
    final query = _searchController.text.trim().toLowerCase();
    return tasks.where((t) {
      final status = t.isDone
          ? 'done'
          : (t.status == 'todo' ? 'toDo' : t.status);
      return (query.isEmpty || t.name.toLowerCase().contains(query)) &&
          (_selectedStatus == 'all' || status == _selectedStatus) &&
          (_selectedType == 'all' || t.type == _selectedType) &&
          (_selectedPayment == 'all' ||
              t.isPaid == (_selectedPayment == 'paid')) &&
          (_selectedMemberId == 'all' ||
              t.assigneeIds.contains(_selectedMemberId));
    }).toList();
  }

  void _editProject(Project project) =>
      ProjectDialog.show(context, project: project);

  ProjectHeader _header(Project project) => ProjectHeader(
    project: project,
    onAddTask: _openEditor,
    onVoiceTask: _addByVoice,
    onEdit: () => _editProject(project),
  );

  ProjectSide _about(Project project, ProjectProvider provider) => ProjectSide(
    project: project,
    tasks: provider.activeTasks(project.id),
    members: provider.getMembers(project.id),
  );

  /// What the project is about; or the details of the chosen task.
  Widget _side(Project project, ProjectProvider provider, double gutter) {
    final shown = provider
        .getTasks(project.id)
        .where((task) => task.id == _shownTaskId)
        .firstOrNull;
    return SingleChildScrollView(
      // Each task starts at the top of its details.
      key: PageStorageKey('project-side-${project.id}-${shown?.id}'),
      primary: false,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppColumns.sideInset,
        8,
        gutter,
        40,
      ),
      child: shown == null
          ? _about(project, provider)
          : TaskDetailsCard(
              task: shown,
              linksProject: false,
              onClose: () => setState(() => _shownTaskId = null),
            ),
    );
  }

  /// The name, totals and filters scroll with the tasks, so short windows and
  /// large text still leave room for the list.
  Widget _main(
    Project project,
    ProjectProvider provider,
    AppColumns columns, {
    bool showHeader = true,
  }) {
    final split = columns.split;
    final all = provider.activeTasks(project.id);
    final tasks = _filtered(all);
    final open = tasks.where((task) => !task.isDone).toList();
    final done = tasks.where((task) => task.isDone).toList();
    final rows = <Object>[
      if (open.isNotEmpty) ('openWork', open.length),
      ...open,
      if (done.isNotEmpty) ('done', done.length),
      ...done,
    ];
    final start = columns.gutter;
    final end = split ? columns.gap : columns.gutter;
    Widget inset(Widget child, {double by = 0}) => Padding(
      padding: EdgeInsetsDirectional.only(start: start - by, end: end - by),
      child: child,
    );
    final header = inset(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeader) ...[_header(project), const SizedBox(height: 26)],
          ProjectTotals(
            project: project,
            tasks: all,
            onShare: (origin) => _sharePdf(all, sharePositionOrigin: origin),
            onPrint: () => _generatePdf(all),
          ),
          const SizedBox(height: 26),
          if (all.isNotEmpty) _buildFilters(provider.getMembers(project.id)),
          if (tasks.isEmpty)
            AppEmptyState(
              icon: _hasFilters
                  ? CupertinoIcons.search
                  : CupertinoIcons.list_bullet,
              title: (_hasFilters ? 'noMatchingTasks' : 'noTasksYet').tr(),
              subtitle: _hasFilters ? null : 'emptyTasksSubtitle'.tr(),
              ctaLabel: _hasFilters ? 'clearFilters'.tr() : null,
              onCta: _hasFilters ? _clearFilters : null,
            ),
        ],
      ),
    );
    return ListView.builder(
      // Another project starts from its own top.
      key: ValueKey(project.id),
      controller: _scrollController,
      primary: false,
      padding: const EdgeInsets.only(top: 8, bottom: 40),
      semanticChildCount: tasks.length,
      itemCount: rows.length + (split ? 1 : 2),
      itemBuilder: (_, index) {
        if (index == 0) return header;
        if (index > rows.length) {
          return inset(
            Padding(
              padding: const EdgeInsets.only(top: 36),
              child: _about(project, provider),
            ),
          );
        }
        final row = rows[index - 1];
        if (row is (String, int)) {
          return inset(
            Padding(
              padding: EdgeInsets.only(top: index == 1 ? 10 : 28, bottom: 2),
              child: CountedHeading(title: row.$1.tr(), count: row.$2),
            ),
          );
        }
        final task = row as ProjectTask;
        // A little wider than the page, so that boxes and buttons line up with
        // the text around them.
        return inset(
          DayTaskRow(
            key: ValueKey('task-${task.id}'),
            task: task,
            selected: split && task.id == _shownTaskId,
            picked: _isSelectionMode
                ? _selectedTaskIds.contains(task.id)
                : null,
            showProject: false,
            showDueDate: true,
            showStatus: true,
            showPaid: true,
            onOpen: () => _onTaskTap(task, split: split),
          ),
          by: 10,
        );
      },
    );
  }

  void _onTaskTap(ProjectTask task, {required bool split}) {
    if (_isSelectionMode) {
      setState(() {
        if (!_selectedTaskIds.remove(task.id)) _selectedTaskIds.add(task.id);
      });
    } else if (split) {
      setState(() => _shownTaskId = task.id);
    } else {
      showTaskDetails(context, task, linksProject: false);
    }
  }

  void _openEditor([ProjectTask? task]) => openForm<void>(
    context,
    AddTaskScreen(projectId: widget.project.id, task: task),
  );

  void _addByVoice() => showCupertinoModalPopup<void>(
    useRootNavigator: false,
    context: context,
    builder: (_) => VoiceTaskSheet(projectId: widget.project.id),
  );

  Rect? _shareOrigin(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

class _NavAction {
  const _NavAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.color,
  });

  final FaIconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final Color? color;
}

/// Toolbar actions that stay inline on wide windows but collapse into a
/// single "more" action sheet on phones, so the navigation bar never
/// overflows or crowds out the project title.
class _NavActions extends StatelessWidget {
  const _NavActions({
    required this.actions,
    required this.toggle,
    required this.compact,
  });

  final List<_NavAction> actions;
  final Widget toggle;
  final bool compact;

  void _showSheet(BuildContext context) => showAppActions(
    context,
    title: 'moreActions'.tr(),
    actions: [
      for (final action in actions)
        (
          label: action.label,
          icon: FaIcon(action.icon, size: 17),
          danger: action.destructive,
          onTap: action.onTap,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          toggle,
          CupertinoButton(
            key: const ValueKey('project-more-actions'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(40, 44),
            onPressed: () => _showSheet(context),
            child: Icon(
              CupertinoIcons.ellipsis_circle,
              size: 24,
              semanticLabel: 'moreActions'.tr(),
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final action in actions)
          Tooltip(
            message: action.label,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(40, 44),
              onPressed: action.onTap,
              child: FaIcon(
                action.icon,
                size: 18,
                color: action.destructive
                    ? AppColors.danger(context)
                    : action.color,
              ),
            ),
          ),
        toggle,
      ],
    );
  }
}
