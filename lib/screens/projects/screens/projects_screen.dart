import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../providers/project_provider.dart';
import '../../../models/project.dart';
import '../widgets/project_dialog.dart';
import '../widgets/project_card.dart';
import '../widgets/project_line.dart';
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
  bool _byDate = true;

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
    return projects.where((project) {
      final matchesSearch =
          query.isEmpty ||
          project.name.toLowerCase().contains(query) ||
          (project.customer?.toLowerCase().contains(query) ?? false) ||
          project.description.toLowerCase().contains(query);
      final matchesStatus =
          _statusFilter == 'all' || project.status == _statusFilter;
      return matchesSearch && matchesStatus;
    }).toList();
  }

  bool get _hasFilters =>
      _searchQuery.trim().isNotEmpty || _statusFilter != 'all';

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _statusFilter = 'all';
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

  Widget _list(List<Project> all, List<Project> shown, {required bool split}) {
    final Widget list;
    if (shown.isEmpty) {
      list = _hasFilters && all.isNotEmpty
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
      final entries = projectLine(shown, byDate: _byDate);
      list = ListView.builder(
        controller: _scrollController,
        primary: false,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: entries.length,
        itemBuilder: (context, index) => AppLayout.constrain(
          _entry(context, entries[index]),
          maxWidth: split ? double.infinity : 728,
        ),
      );
    }
    return Column(
      children: [
        if (split) _header(context),
        AppLayout.constrain(
          _filterBar(context, all),
          maxWidth: split ? double.infinity : 760,
        ),
        Expanded(child: list),
      ],
    );
  }

  Widget _entry(BuildContext context, ProjectLineEntry entry) {
    final project = entry.project;
    if (project == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 10),
        child: Semantics(
          header: true,
          child: Text(
            entry.heading!.tr(),
            style: AppText.cardTitle(
              context,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
    final card = ProjectCard(
      project: project,
      showDate: !entry.onLine,
      selected: widget.embedded && _selectedId == project.id,
      onTap: () => _openProject(project),
    );
    if (!entry.onLine) {
      return Padding(padding: const EdgeInsets.only(bottom: 12), child: card);
    }
    return ProjectStop(
      project: project,
      first: entry.first,
      last: entry.last,
      child: card,
    );
  }

  /// Always-visible search, status chips (with counts) and sort toggle.
  Widget _filterBar(BuildContext context, List<Project> projects) {
    int count(String status) => status == 'all'
        ? projects.length
        : projects.where((p) => p.status == status).length;
    // Says what a tap changes to; the icon shows the current order.
    final sortLabel = (_byDate ? 'sortByName' : 'sortByEndDate').tr();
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
                message: sortLabel,
                child: CupertinoButton(
                  key: const ValueKey('project-sort'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => setState(() => _byDate = !_byDate),
                  child: Icon(
                    _byDate
                        ? CupertinoIcons.calendar
                        : CupertinoIcons.textformat_abc,
                    size: 22,
                    color: AppColors.primaryText(context),
                    semanticLabel: sortLabel,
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

  AppNavigationBar _header(BuildContext context) => AppNavigationBar(
    middle: Text('projects'.tr()),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () => ProjectDialog.show(context),
          child: Icon(
            CupertinoIcons.add,
            size: 24,
            semanticLabel: 'addProject'.tr(),
          ),
        ),
        const AppPrivacyButton(),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final split = widget.embedded && AppLayout.of(context).isExpanded;
    return CupertinoPageScaffold(
      navigationBar: split ? null : _header(context),
      child: SafeArea(
        top: !split,
        child: Builder(
          builder: (context) {
            // Task changes leave this list alone; each card follows its own.
            final all = context.select<ProjectProvider, List<Project>>(
              (p) => [...p.projects],
            );
            final shown = _filteredProjects(all);
            if (split) {
              final selected = shown
                  .where((project) => project.id == _selectedId)
                  .firstOrNull;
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
                      child: _list(all, shown, split: true),
                    ),
                  ),
                  Expanded(
                    child: selected == null
                        ? Column(
                            children: [
                              const AppNavigationBar(),
                              Expanded(
                                child: Center(
                                  child: AppEmptyState(
                                    icon: CupertinoIcons.square_list,
                                    title: 'selectProject'.tr(),
                                  ),
                                ),
                              ),
                            ],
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
            return _list(all, shown, split: false);
          },
        ),
      ),
    );
  }
}
