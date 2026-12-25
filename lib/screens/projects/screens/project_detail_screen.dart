import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/widgets/app_ui.dart';
import 'dart:io';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/icon_utils.dart';
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/utils/no_animation_route.dart';

import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../providers/project_provider.dart';
import '../../../models/project.dart';
import '../../../models/project_member.dart';

import 'add_task_screen.dart';
import '../widgets/task_card.dart';
import '../../../core/services/pdf_service.dart';
import '../../../providers/settings_provider.dart';
import '../../../models/project_task.dart';
import '../widgets/project_dialog.dart';
import '../widgets/project_members_sheet.dart';
import '../widgets/voice_task_sheet.dart';

class ProjectDetailScreen extends StatefulWidget {
  final Project project;
  final bool embedded;

  const ProjectDetailScreen({
    super.key,
    required this.project,
    this.embedded = false,
  });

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
        builder: (_) => const CupertinoAlertDialog(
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

  Future<void> _generatePdf(List<ProjectTask> tasks) async {
    final pdfService = PdfService();
    final settingsProvider = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    await pdfService.printProjectInvoice(
      widget.project,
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
      widget.project,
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
        builder: (context) => CupertinoAlertDialog(
          title: Text('archiveTasks'.tr()),
          content: Text('onlyCompletedPaidCanArchive'.tr()),
          actions: [
            CupertinoDialogAction(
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
      builder: (context) => CupertinoAlertDialog(
        title: Text('archiveTasks'.tr()),
        content: Text(
          'archiveTasksConfirm'.tr(namedArgs: {'count': '$eligible'}),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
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
      builder: (context) => CupertinoAlertDialog(
        title: Text('deleteProject'.tr()),
        content: Text('deleteProjectConfirm'.tr()),
        actions: [
          CupertinoDialogAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(context),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: Text('delete'.tr()),
            onPressed: () {
              Provider.of<ProjectProvider>(
                context,
                listen: false,
              ).deleteProject(widget.project.id);
              Navigator.pop(context); // Close dialog
              if (!widget.embedded && Navigator.of(context).canPop()) {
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
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: CupertinoSearchTextField(
                key: const ValueKey('project-task-search'),
                controller: _searchController,
                placeholder: 'searchTasks'.tr(),
                style: AppText.body(context),
                backgroundColor: AppColors.cardBackground(context),
                borderRadius: BorderRadius.circular(AppRadius.md),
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
              minimumSize: const Size(40, 36),
              onPressed: () {
                FocusScope.of(context).unfocus();
                setState(() => _filtersExpanded = !_filtersExpanded);
              },
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: _filtersExpanded || _hasFilters
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: _filtersExpanded || _hasFilters
                        ? AppColors.primary.withValues(alpha: 0.4)
                        : AppColors.separator(context),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FaIcon(
                      _filtersExpanded
                          ? FontAwesomeIcons.chevronUp
                          : FontAwesomeIcons.sliders,
                      size: 13,
                      color: AppColors.primary,
                    ),
                    if (!AppLayout.of(context).isCompact) ...[
                      const SizedBox(width: 6),
                      Text(
                        'filterTasks'.tr(),
                        style: AppText.caption(context).copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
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
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$_activeFilterCount',
                          style: AppText.micro(context).copyWith(
                            color: CupertinoColors.white,
                            fontWeight: FontWeight.w800,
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
    margin: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: AppColors.elevatedBackground(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      border: Border.all(color: AppColors.separator(context)),
    ),
    child: ConstrainedBox(
      // Keep the task list usable in short windows and with large mobile text.
      constraints: BoxConstraints(
        maxHeight:
            (MediaQuery.sizeOf(context).height -
                MediaQuery.viewInsetsOf(context).bottom) *
            0.35,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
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
                for (final value in ['all', 'paid', 'unpaid'])
                  value: value.tr(),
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
                onSelected: (value) =>
                    setState(() => _selectedMemberId = value),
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
      ),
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
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text('deleteTasks'.tr()),
        content: Text('deleteTasksConfirm'.tr()),
        actions: [
          CupertinoDialogAction(
            child: Text('cancel'.tr()),
            onPressed: () => Navigator.pop(dialogContext),
          ),
          CupertinoDialogAction(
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
    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        final project = provider.projects.firstWhere(
          (p) => p.id == widget.project.id,
          orElse: () => widget.project,
        );
        return CupertinoPageScaffold(
          navigationBar: AppNavigationBar(
            middle: Text(project.name),
            trailing: _NavActions(
              compact: AppLayout.of(context).isCompact,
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
                        color: CupertinoColors.activeGreen,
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
                      _NavAction(
                        icon: FontAwesomeIcons.userGroup,
                        label: 'members'.tr(),
                        onTap: () => ProjectMembersSheet.show(
                          context,
                          widget.project.id,
                        ),
                      ),
                      _NavAction(
                        icon: FontAwesomeIcons.penToSquare,
                        label: 'editProject'.tr(),
                        onTap: () =>
                            ProjectDialog.show(context, project: project),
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
                  });
                },
              ),
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _ProjectSummaryHeader(
                      project: project,
                      provider: provider,
                      onShare: (origin) => _sharePdf(
                        provider.activeTasks(widget.project.id),
                        sharePositionOrigin: origin,
                      ),
                      onPrint: () =>
                          _generatePdf(provider.activeTasks(widget.project.id)),
                    ),
                    _buildFilters(provider.getMembers(widget.project.id)),
                    Expanded(
                      child: Consumer<ProjectProvider>(
                        builder: (_, provider, child) {
                          var tasks = provider.activeTasks(widget.project.id);

                          // Apply Filters
                          final query = _searchController.text
                              .trim()
                              .toLowerCase();
                          if (query.isNotEmpty) {
                            tasks = tasks
                                .where(
                                  (t) => t.name.toLowerCase().contains(query),
                                )
                                .toList();
                          }
                          if (_selectedStatus != 'all') {
                            tasks = tasks.where((t) {
                              final status = t.isDone
                                  ? 'done'
                                  : (t.status == 'todo' ? 'toDo' : t.status);
                              return status == _selectedStatus;
                            }).toList();
                          }
                          if (_selectedType != 'all') {
                            tasks = tasks
                                .where((t) => t.type == _selectedType)
                                .toList();
                          }

                          if (_selectedPayment != 'all') {
                            final paid = _selectedPayment == 'paid';
                            tasks = tasks
                                .where((t) => t.isPaid == paid)
                                .toList();
                          }

                          if (_selectedMemberId != 'all') {
                            tasks = tasks
                                .where(
                                  (t) =>
                                      t.assigneeIds.contains(_selectedMemberId),
                                )
                                .toList();
                          }

                          if (tasks.isEmpty) {
                            // Scroll-safe: short windows, big text and an
                            // open filter panel leave little room here.
                            return SingleChildScrollView(
                              child: AppEmptyState(
                                icon: _hasFilters
                                    ? CupertinoIcons.search
                                    : CupertinoIcons.list_bullet,
                                title:
                                    (_hasFilters ? 'noMatchingTasks' : 'noData')
                                        .tr(),
                                subtitle: _hasFilters
                                    ? null
                                    : 'emptyTasksSubtitle'.tr(),
                                ctaLabel: _hasFilters
                                    ? 'clearFilters'.tr()
                                    : null,
                                onCta: _hasFilters ? _clearFilters : null,
                              ),
                            );
                          }

                          return ListView.builder(
                            controller: _scrollController,
                            primary: false,
                            itemCount: tasks.length,
                            itemBuilder: (_, index) {
                              final task = tasks[index];
                              return TaskCard(
                                task: task,
                                isSelectionMode: _isSelectionMode,
                                selectedTaskIds: _selectedTaskIds,
                                onTap: () {
                                  if (_isSelectionMode) {
                                    setState(() {
                                      if (_selectedTaskIds.contains(task.id)) {
                                        _selectedTaskIds.remove(task.id);
                                      } else {
                                        _selectedTaskIds.add(task.id);
                                      }
                                    });
                                  } else {
                                    Navigator.push(
                                      context,
                                      NoAnimationPageRoute(
                                        builder: (_) => AddTaskScreen(
                                          projectId: widget.project.id,
                                          task: task,
                                        ),
                                      ),
                                    );
                                  }
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundColor(context),
                        border: Border(
                          top: BorderSide(color: AppColors.separator(context)),
                        ),
                      ),
                      child: AppLayout.constrain(
                        maxWidth: 640,
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(44, 46),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    NoAnimationPageRoute(
                                      builder: (_) => AddTaskScreen(
                                        projectId: widget.project.id,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  height: 46,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: AlignmentDirectional.topStart,
                                      end: AlignmentDirectional.bottomEnd,
                                      colors: [
                                        AppColors.primaryLight,
                                        AppColors.primary,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                    boxShadow: AppShadows.hero(
                                      context,
                                      AppColors.primary,
                                      alpha: 0.25,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        CupertinoIcons.add,
                                        size: 18,
                                        color: CupertinoColors.white,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'addTask'.tr(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.body(context).copyWith(
                                            color: CupertinoColors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              flex: 2,
                              child: CupertinoButton(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(44, 46),
                                onPressed: () {
                                  showCupertinoModalPopup(
                                    useRootNavigator: false,
                                    context: context,
                                    builder: (_) => VoiceTaskSheet(
                                      projectId: widget.project.id,
                                    ),
                                  );
                                },
                                child: Container(
                                  height: 46,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                    border: Border.all(
                                      color: AppColors.accent.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        CupertinoIcons.mic_fill,
                                        color: AppColors.accent,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'voiceCreate'.tr(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.body(context).copyWith(
                                            color: AppColors.accent,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Rect? _shareOrigin(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

class _ProjectSummaryHeader extends StatelessWidget {
  const _ProjectSummaryHeader({
    required this.project,
    required this.provider,
    required this.onShare,
    required this.onPrint,
  });

  final Project project;
  final ProjectProvider provider;
  final ValueChanged<Rect?> onShare;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    context.select<SettingsProvider, (bool, String)>(
      (s) => (s.hideAmounts, s.currency),
    );
    final settings = context.read<SettingsProvider>();
    final tasks = provider.getTasks(project.id);
    final active = tasks.where((t) => !t.isArchived).toList();
    final done = active.where((t) => t.isDone).length;
    final total = active.length;
    final progress = total == 0 ? 0.0 : done / total;
    final isArchived = project.status == 'archived';
    var cost = 0.0;
    var paid = 0.0;
    for (final task in active) {
      final value = settings.convert(task.cost, task.currency);
      cost += value;
      if (task.isPaid) paid += value;
    }

    Widget stat(String label, double value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.elevatedBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.micro(context).copyWith(fontSize: 11),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  settings.formatMoney(value),
                  textDirection: ui.TextDirection.ltr,
                  style: AppText.amount(context, color).copyWith(fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    Widget iconAction(
      FaIconData icon,
      String tooltip,
      Color color,
      void Function(BuildContext) onTap,
    ) => Builder(
      builder: (buttonContext) => Tooltip(
        message: tooltip,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(36, 36),
          onPressed: total == 0 ? null : () => onTap(buttonContext),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: total == 0 ? 0.05 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: FaIcon(
                icon,
                size: 15,
                color: total == 0 ? color.withValues(alpha: 0.4) : color,
              ),
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppCard.elevated(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _cover(context),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.cardTitle(
                          context,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          AppBadge(
                            label: project.status.tr(),
                            color: isArchived
                                ? AppColors.secondaryLabel(context)
                                : AppColors.info,
                            dot: true,
                          ),
                          if (project.customer != null &&
                              project.customer!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                project.customer!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption(context).copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                iconAction(
                  FontAwesomeIcons.whatsapp,
                  'shareInvoice'.tr(),
                  CupertinoColors.activeGreen,
                  (ctx) {
                    final box = ctx.findRenderObject() as RenderBox?;
                    onShare(
                      box == null || !box.hasSize
                          ? null
                          : box.localToGlobal(Offset.zero) & box.size,
                    );
                  },
                ),
                const SizedBox(width: 6),
                iconAction(
                  FontAwesomeIcons.print,
                  'printInvoice'.tr(),
                  AppColors.secondaryLabel(context),
                  (_) => onPrint(),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    total == 0
                        ? 'noTasksYet'.tr()
                        : '$done/$total ${'tasks'.tr()}',
                    style: AppText.caption(context),
                  ),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: AppText.caption(context).copyWith(
                    color: progress >= 1
                        ? AppColors.success
                        : AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AppProgressBar(value: progress, height: 6),
            if (cost > 0) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  stat(
                    'totalCost'.tr(),
                    cost,
                    AppColors.label.resolveFrom(context),
                  ),
                  const SizedBox(width: 8),
                  stat('paid'.tr(), paid, AppColors.success),
                  const SizedBox(width: 8),
                  stat('remainingCost'.tr(), cost - paid, AppColors.warning),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cover(BuildContext context) {
    const size = 44.0;
    if (project.usesIconCover) {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        child: Center(
          child: FaIcon(
            IconUtils.getIconData(project.icon ?? 0xe19f),
            color: CupertinoColors.white,
            size: 22,
          ),
        ),
      );
    }
    if (project.imagePath != null) {
      return ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        child: Image.file(
          File(project.imagePath!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, e, s) => _placeholder(context, size),
        ),
      );
    }
    return _placeholder(context, size);
  }

  Widget _placeholder(BuildContext context, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.elevatedBackground(context),
        borderRadius: const BorderRadius.all(Radius.circular(12)),
      ),
      child: const Center(
        child: FaIcon(
          FontAwesomeIcons.briefcase,
          size: 20,
          color: CupertinoColors.systemGrey,
        ),
      ),
    );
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

  void _showSheet(BuildContext context) {
    showCupertinoModalPopup<void>(
      useRootNavigator: false,
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: Text('moreActions'.tr()),
        actions: [
          for (final action in actions)
            CupertinoActionSheetAction(
              isDestructiveAction: action.destructive,
              onPressed: () {
                Navigator.pop(sheetContext);
                action.onTap();
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FaIcon(
                    action.icon,
                    size: 16,
                    color: action.destructive
                        ? CupertinoColors.destructiveRed
                        : (action.color ?? AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(action.label)),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(sheetContext),
          child: Text('cancel'.tr()),
        ),
      ),
    );
  }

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
            child: const Icon(CupertinoIcons.ellipsis_circle, size: 24),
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
                    ? CupertinoColors.destructiveRed
                    : action.color,
              ),
            ),
          ),
        toggle,
      ],
    );
  }
}
