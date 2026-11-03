import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_colors.dart';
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
      (_selectedMemberId != 'all' ? 1 : 0);

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedType = 'all';
      _selectedStatus = 'all';
      _selectedMemberId = 'all';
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
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              onPressed: () {
                FocusScope.of(context).unfocus();
                setState(() => _filtersExpanded = !_filtersExpanded);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FaIcon(
                    _filtersExpanded
                        ? FontAwesomeIcons.chevronUp
                        : FontAwesomeIcons.sliders,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Text('filterTasks'.tr(), style: AppText.caption(context)),
                  if (_hasFilters) ...[
                    const SizedBox(width: 6),
                    Text(
                      '($_activeFilterCount)',
                      style: AppText.caption(context),
                    ),
                  ],
                ],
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
                for (final value in ['all', 'newFeature', 'bug', 'enhancement'])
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
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_isSelectionMode) ...[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(FontAwesomeIcons.userGroup, size: 18),
                    onPressed: () =>
                        ProjectMembersSheet.show(context, widget.project.id),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(FontAwesomeIcons.penToSquare, size: 20),
                    onPressed: () =>
                        ProjectDialog.show(context, project: project),
                  ),
                  if (provider.archivableCount(widget.project.id) > 0)
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      child: const FaIcon(
                        FontAwesomeIcons.boxArchive,
                        size: 18,
                      ),
                      onPressed: () => _confirmArchive(context),
                    ),
                ],
                if (_isSelectionMode) ...[
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(
                      FontAwesomeIcons.trashCan,
                      color: CupertinoColors.destructiveRed,
                      size: 20,
                    ),
                    onPressed: () {
                      if (_selectedTaskIds.isEmpty) return;
                      showCupertinoDialog(
                        useRootNavigator: false,
                        context: context,
                        builder: (context) => CupertinoAlertDialog(
                          title: Text('deleteTasks'.tr()),
                          content: Text('deleteTasksConfirm'.tr()),
                          actions: [
                            CupertinoDialogAction(
                              child: Text('cancel'.tr()),
                              onPressed: () => Navigator.pop(context),
                            ),
                            CupertinoDialogAction(
                              isDestructiveAction: true,
                              child: Text('delete'.tr()),
                              onPressed: () {
                                final provider = Provider.of<ProjectProvider>(
                                  context,
                                  listen: false,
                                );
                                for (var id in _selectedTaskIds) {
                                  provider.deleteTask(id, widget.project.id);
                                }
                                setState(() {
                                  _isSelectionMode = false;
                                  _selectedTaskIds.clear();
                                });
                                Navigator.pop(context);
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(
                      FontAwesomeIcons.whatsapp,
                      size: 20,
                      color: CupertinoColors.activeGreen,
                    ),
                    onPressed: () {
                      if (_selectedTaskIds.isEmpty) return;
                      final provider = Provider.of<ProjectProvider>(
                        context,
                        listen: false,
                      );
                      final allTasks = provider.getTasks(widget.project.id);
                      final selectedTasks = allTasks
                          .where((t) => _selectedTaskIds.contains(t.id))
                          .toList();
                      if (selectedTasks.isNotEmpty) {
                        _sharePdf(
                          selectedTasks,
                          sharePositionOrigin: _shareOrigin(context),
                        );
                        setState(() {
                          _isSelectionMode = false;
                          _selectedTaskIds.clear();
                        });
                      }
                    },
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(FontAwesomeIcons.print, size: 20),
                    onPressed: () {
                      if (_selectedTaskIds.isEmpty) return;
                      final provider = Provider.of<ProjectProvider>(
                        context,
                        listen: false,
                      );
                      final allTasks = provider.getTasks(widget.project.id);
                      final selectedTasks = allTasks
                          .where((t) => _selectedTaskIds.contains(t.id))
                          .toList();
                      if (selectedTasks.isNotEmpty) {
                        _generatePdf(selectedTasks);
                        setState(() {
                          _isSelectionMode = false;
                          _selectedTaskIds.clear();
                        });
                      }
                    },
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(FontAwesomeIcons.boxArchive, size: 18),
                    onPressed: () {
                      if (_selectedTaskIds.isEmpty) return;
                      _confirmArchive(
                        context,
                        ids: Set<String>.from(_selectedTaskIds),
                      );
                    },
                  ),
                ],
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  child: Text(_isSelectionMode ? 'cancel'.tr() : 'select'.tr()),
                  onPressed: () {
                    setState(() {
                      _isSelectionMode = !_isSelectionMode;
                      _selectedTaskIds.clear();
                    });
                  },
                ),
                if (!_isSelectionMode)
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: const FaIcon(FontAwesomeIcons.trashCan, size: 20),
                    onPressed: () => _confirmDeleteProject(context),
                  ),
              ],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    if (project.customer != null &&
                        project.customer!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          0,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            project.customer!,
                            style: AppText.bodySecondary(context),
                          ),
                        ),
                      ),
                    _ProjectSummaryHeader(project: project, provider: provider),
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

                          if (_selectedMemberId != 'all') {
                            tasks = tasks
                                .where(
                                  (t) =>
                                      t.assigneeIds.contains(_selectedMemberId),
                                )
                                .toList();
                          }

                          if (tasks.isEmpty) {
                            return AppEmptyState(
                              icon: _hasFilters
                                  ? CupertinoIcons.search
                                  : CupertinoIcons.list_bullet,
                              title: (_hasFilters
                                      ? 'noMatchingTasks'
                                      : 'noData')
                                  .tr(),
                              subtitle: _hasFilters
                                  ? null
                                  : 'emptyTasksSubtitle'.tr(),
                              ctaLabel: _hasFilters ? 'clearFilters'.tr() : null,
                              onCta: _hasFilters ? _clearFilters : null,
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: CupertinoButton.filled(
                              padding: EdgeInsets.zero,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(CupertinoIcons.add, size: 18),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'addTask'.tr(),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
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
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: CupertinoButton(
                              padding: EdgeInsets.zero,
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: AppSpacing.md,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF8B5CF6),
                                      AppColors.expensePrimary,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  boxShadow: AppShadows.hero(
                                    context,
                                    AppColors.expensePrimary,
                                    alpha: 0.25,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      CupertinoIcons.mic_fill,
                                      color: CupertinoColors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'voiceCreate'.tr(),
                                        textAlign: TextAlign.center,
                                        style: AppText.body(context).copyWith(
                                          color: CupertinoColors.white,
                                          fontWeight: FontWeight.bold,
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
                  ],
                ),
                // Floating Share/Print buttons for all tasks
                if (!_isSelectionMode)
                  Consumer<ProjectProvider>(
                    builder: (context, provider, _) {
                      final tasks = provider.activeTasks(widget.project.id);
                      if (tasks.isEmpty) return const SizedBox.shrink();

                      return Positioned(
                        bottom: 80,
                        right: 16,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () => _sharePdf(
                                tasks,
                                sharePositionOrigin: _shareOrigin(context),
                              ),
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: const BoxDecoration(
                                  color: CupertinoColors.activeGreen,
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: FaIcon(
                                    FontAwesomeIcons.whatsapp,
                                    color: CupertinoColors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () => _generatePdf(tasks),
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: CupertinoColors.systemGrey.withValues(
                                    alpha: 0.8,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: FaIcon(
                                    FontAwesomeIcons.print,
                                    color: CupertinoColors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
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
  });

  final Project project;
  final ProjectProvider provider;

  @override
  Widget build(BuildContext context) {
    final tasks = provider.getTasks(project.id);
    final active = tasks.where((t) => !t.isArchived).toList();
    final done = active.where((t) => t.isDone).length;
    final total = active.length;
    final progress = total == 0 ? 0.0 : done / total;
    final isArchived = project.status == 'archived';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppCard.elevated(context),
        child: Row(
          children: [
            _cover(context),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          project.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.cardTitle(context),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isArchived
                              ? AppColors.elevatedBackground(context)
                              : AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                        ),
                        child: Text(
                          project.status.tr(),
                          style: AppText.micro(context).copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isArchived
                                ? AppColors.secondaryLabel(context)
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (project.customer != null &&
                      project.customer!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      project.customer!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodySecondary(context).copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                  if (total > 0) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$done/$total ${'tasks'.tr()}',
                            style: AppText.caption(context),
                          ),
                        ),
                        Text(
                          '${(progress * 100).round()}%',
                          style: AppText.caption(context).copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 4,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.elevatedBackground(context),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: progress >= 1.0
                                ? AppColors.success
                                : AppColors.primary,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
             ),
           ],
        ),
       ));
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
