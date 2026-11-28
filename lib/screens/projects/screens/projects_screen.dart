import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../providers/project_provider.dart';
import '../../../models/project.dart';
import '../widgets/project_dialog.dart';
import '../widgets/project_card.dart';
import 'project_detail_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();
  String? _selectedId;
  String _searchQuery = '';
  String _statusFilter = 'all';
  String _sortOrder = 'name';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Project> _filteredProjects(List<Project> projects) {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = projects.where((project) {
      final matchesSearch =
          query.isEmpty ||
          project.name.toLowerCase().contains(query) ||
          (project.customer?.toLowerCase().contains(query) ?? false) ||
          project.description.toLowerCase().contains(query);
      final matchesStatus =
          _statusFilter == 'all' || project.status == _statusFilter;
      return matchesSearch && matchesStatus;
    }).toList();

    filtered.sort((a, b) {
      if (_sortOrder == 'date') {
        final aDate = a.endDate;
        final bDate = b.endDate;
        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        return aDate.compareTo(bDate);
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return filtered;
  }

  bool get _hasFilters =>
      _searchQuery.trim().isNotEmpty ||
      _statusFilter != 'all' ||
      _sortOrder != 'name';

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _statusFilter = 'all';
      _sortOrder = 'name';
    });
  }

  void _openProject(Project project) {
    if (widget.embedded) {
      setState(() => _selectedId = project.id);
      return;
    }
    Navigator.push(
      context,
      NoAnimationPageRoute(
        builder: (_) => ProjectDetailScreen(project: project),
      ),
    );
  }

  Widget _list(ProjectProvider provider, {required bool showHeader}) {
    final projects = _filteredProjects(provider.projects);
    final Widget list;
    if (projects.isEmpty) {
      list = _hasFilters && provider.projects.isNotEmpty
          ? AppEmptyState(
              icon: CupertinoIcons.search,
              title: 'noData'.tr(),
              ctaLabel: 'clearFilters'.tr(),
              onCta: _clearFilters,
            )
          : AppEmptyState(
              icon: CupertinoIcons.briefcase,
              title: 'noProjectsYet'.tr(),
              subtitle: 'emptyProjectsSubtitle'.tr(),
              ctaLabel: 'addProject'.tr(),
              onCta: () => ProjectDialog.show(context),
            );
    } else {
      list = ListView.builder(
        controller: _scrollController,
        primary: false,
        padding: const EdgeInsets.only(top: 4, bottom: 24),
        itemCount: projects.length,
        itemBuilder: (context, index) {
          final project = projects[index];
          return AppLayout.constrain(
            ProjectCard(
              project: project,
              selected: widget.embedded && _selectedId == project.id,
              onTap: () => _openProject(project),
            ),
            maxWidth: showHeader ? double.infinity : 760,
          );
        },
      );
    }
    return Column(
      children: [
        if (showHeader)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'projects'.tr(),
                        style: AppText.sectionTitle(context),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${provider.projects.length} ${'projects'.tr()}',
                        style: AppText.caption(context),
                      ),
                    ],
                  ),
                ),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(40, 40),
                    onPressed: () => ProjectDialog.show(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                          colors: [AppColors.primaryLight, AppColors.primary],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: AppShadows.card(
                          context,
                          tint: AppColors.primary.withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Center(
                        child: FaIcon(
                          FontAwesomeIcons.plus,
                          size: 16,
                          color: CupertinoColors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        AppLayout.constrain(
          _filterBar(context, provider),
          maxWidth: showHeader ? double.infinity : 760,
        ),
        Expanded(child: list),
      ],
    );
  }

  /// Always-visible search, status chips (with counts) and sort toggle.
  /// Replaces the old collapsed filter panel, which hid the most common
  /// action (search) behind an extra tap on phones.
  Widget _filterBar(BuildContext context, ProjectProvider provider) {
    int count(String status) => status == 'all'
        ? provider.projects.length
        : provider.projects.where((p) => p.status == status).length;
    final byDate = _sortOrder == 'date';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: CupertinoSearchTextField(
                  placeholder: 'searchProjects'.tr(),
                  controller: _searchController,
                  style: AppText.body(context),
                  backgroundColor: AppColors.cardBackground(context),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'sortBy'.tr(),
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(40, 36),
                  onPressed: () =>
                      setState(() => _sortOrder = byDate ? 'name' : 'date'),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: byDate
                          ? AppColors.primary.withValues(alpha: 0.12)
                          : AppColors.cardBackground(context),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: byDate
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : AppColors.separator(context),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          byDate
                              ? CupertinoIcons.calendar
                              : CupertinoIcons.textformat_abc,
                          size: 16,
                          color: byDate
                              ? AppColors.primary
                              : AppColors.secondaryLabel(context),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          CupertinoIcons.arrow_up_arrow_down,
                          size: 12,
                          color: byDate
                              ? AppColors.primary
                              : AppColors.secondaryLabel(context),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (value, label) in [
                ('all', 'allProjects'.tr()),
                ('active', 'active'.tr()),
                ('archived', 'archived'.tr()),
              ])
                AppFilterChip(
                  key: ValueKey('project-status-$value'),
                  label: '$label  ${count(value)}',
                  selected: _statusFilter == value,
                  onTap: () => setState(() => _statusFilter = value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final split = widget.embedded && AppLayout.of(context).isExpanded;
    return CupertinoPageScaffold(
      navigationBar: split
          ? null
          : AppNavigationBar(
              middle: Text('projects'.tr()),
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                child: const FaIcon(FontAwesomeIcons.plus, size: 20),
                onPressed: () => ProjectDialog.show(context),
              ),
            ),
      child: SafeArea(
        child: Consumer<ProjectProvider>(
          builder: (context, provider, child) {
            if (split) {
              Project? selected;
              if (_selectedId != null) {
                for (final project in _filteredProjects(provider.projects)) {
                  if (project.id == _selectedId) {
                    selected = project;
                    break;
                  }
                }
              }
              return Row(
                children: [
                  SizedBox(
                    width: 420,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: BorderDirectional(
                          end: BorderSide(
                            color: AppColors.separator(context),
                            width: 0.5,
                          ),
                        ),
                      ),
                      child: _list(provider, showHeader: true),
                    ),
                  ),
                  Expanded(
                    child: selected == null
                        ? AppEmptyState(
                            icon: CupertinoIcons.square_list,
                            title: 'selectProject'.tr(),
                          )
                        : ProjectDetailScreen(
                            key: ValueKey(selected.id),
                            project: selected,
                            embedded: true,
                          ),
                  ),
                ],
              );
            }
            return _list(provider, showHeader: false);
          },
        ),
      ),
    );
  }
}
