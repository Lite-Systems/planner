import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_form.dart';
import '../../../core/widgets/app_navigation_bar.dart';
import '../../../core/widgets/app_search_field.dart';
import '../../../models/project.dart';
import '../../../providers/project_provider.dart';
import '../../home/widgets/day_items.dart' show TaskActionButton;
import '../widgets/deadline_line.dart';
import '../widgets/project_card.dart';
import '../widgets/project_dialog.dart';
import '../widgets/project_groups.dart';
import 'project_detail_screen.dart';

/// Every project as a card, with the coming end dates above them where there
/// is room.
class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _status = 'active';
  bool _byDate = true;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  static bool _hasStatus(Project project, String status) => switch (status) {
    'archived' => project.status == 'archived',
    'active' => project.status != 'archived',
    _ => true,
  };

  List<Project> _filtered(List<Project> projects) {
    final query = _searchController.text.trim().toLowerCase();
    return [
      for (final project in projects)
        if (_hasStatus(project, _status) &&
            (project.name.toLowerCase().contains(query) ||
                (project.customer?.toLowerCase().contains(query) ?? false) ||
                project.description.toLowerCase().contains(query)))
          project,
    ];
  }

  void _showAll() => setState(() {
    _searchController.clear();
    _status = 'all';
  });

  void _open(Project project) => Navigator.push(
    context,
    NoAnimationPageRoute(builder: (_) => ProjectDetailScreen(project: project)),
  );

  @override
  Widget build(BuildContext context) {
    // Task changes leave this page alone; each card follows its own.
    final all = context.select<ProjectProvider, List<Project>>(
      (p) => [...p.projects],
    );
    final groups = groupProjects(_filtered(all), byDate: _byDate);
    final today = DateTime.now();
    final ending = projectsEndingSoon(all, today);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = AppColumns(constraints.maxWidth);
        final gutter = columns.gutter;
        final compact = constraints.maxWidth < AppLayout.compactMax;
        final width = constraints.maxWidth - gutter * 2;
        Widget block(Widget child, {required double bottom}) => SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, bottom),
          sliver: SliverToBoxAdapter(child: child),
        );
        return CupertinoPageScaffold(
          navigationBar: _header(gutter, compact: compact),
          child: SafeArea(
            bottom: false,
            child: CustomScrollView(
              key: const PageStorageKey('projects-scroll'),
              controller: _scrollController,
              slivers: [
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
                if (!compact && ending.isNotEmpty)
                  block(
                    DeadlineLine(projects: ending, today: today, onOpen: _open),
                    bottom: 28,
                  ),
                if (all.isNotEmpty)
                  block(_tools(all, width, compact: compact), bottom: 20),
                if (groups.isEmpty)
                  SliverToBoxAdapter(child: _empty(hasProjects: all.isNotEmpty))
                else
                  _grid(groups, gutter, width, compact: compact),
              ],
            ),
          ),
        );
      },
    );
  }

  AppNavigationBar _header(double gutter, {required bool compact}) =>
      AppNavigationBar(
        large: true,
        inset: gutter,
        middle: Text('projects'.tr()),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Wider pages have the button beside the search.
            if (compact)
              CupertinoButton(
                key: const ValueKey('project-new'),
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

  Widget _empty({required bool hasProjects}) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: hasProjects
        ? AppEmptyState(
            icon: CupertinoIcons.search,
            title: 'noData'.tr(),
            ctaLabel: 'clearFilters'.tr(),
            onCta: _showAll,
          )
        : AppEmptyState(
            icon: CupertinoIcons.folder,
            title: 'noProjectsYet'.tr(),
            subtitle: 'emptyProjectsSubtitle'.tr(),
            ctaLabel: 'addProject'.tr(),
            onCta: () => ProjectDialog.show(context),
          ),
  );

  /// Which projects to show, the search, the order and a new project. They
  /// stand on one line where they fit.
  Widget _tools(List<Project> all, double width, {required bool compact}) {
    final status = _statusControl(all);
    final search = AppSearchField(
      placeholder: 'searchProjects'.tr(),
      controller: _searchController,
      onChanged: (_) => setState(() {}),
    );
    final add = TaskActionButton(
      buttonKey: const ValueKey('project-new'),
      icon: CupertinoIcons.add,
      label: 'addProject'.tr(),
      background: AppColors.elevatedBackground(context),
      foreground: AppColors.label.resolveFrom(context),
      onTap: () => ProjectDialog.show(context),
    );
    final scaler = MediaQuery.textScalerOf(context);
    final addBeside = !compact && width >= scaler.scale(480);
    if (width >= scaler.scale(700)) {
      return Row(
        children: [
          status,
          const SizedBox(width: 16),
          Expanded(child: search),
          const SizedBox(width: 4),
          _sortButton(),
          const SizedBox(width: 8),
          add,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        status,
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: search),
            const SizedBox(width: 4),
            _sortButton(),
            if (addBeside) ...[const SizedBox(width: 8), add],
          ],
        ),
        if (!compact && !addBeside) ...[
          const SizedBox(height: 12),
          Align(alignment: AlignmentDirectional.centerStart, child: add),
        ],
      ],
    );
  }

  Widget _statusControl(List<Project> all) => AppSegmented<String>(
    groupValue: _status,
    onValueChanged: (status) => setState(() => _status = status),
    children: {
      for (final (status, label) in const [
        ('active', 'active'),
        ('archived', 'archived'),
        ('all', 'all'),
      ])
        status: Container(
          key: ValueKey('project-status-$status'),
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${label.tr()}  '
              '${all.where((p) => _hasStatus(p, status)).length}',
              style: AppText.body(context).copyWith(
                fontWeight: _status == status ? FontWeight.w600 : null,
                color: _status == status
                    ? null
                    : AppColors.secondaryLabel(context),
              ),
            ),
          ),
        ),
    },
  );

  Widget _sortButton() {
    // Says what a tap changes to; the icon shows the current order.
    final label = (_byDate ? 'sortByName' : 'sortByEndDate').tr();
    return Tooltip(
      message: label,
      // The button has the label.
      excludeFromSemantics: true,
      child: CupertinoButton(
        key: const ValueKey('project-sort'),
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => setState(() => _byDate = !_byDate),
        child: Icon(
          _byDate ? CupertinoIcons.calendar : CupertinoIcons.textformat_abc,
          size: 22,
          color: AppColors.primaryText(context),
          semanticLabel: label,
        ),
      ),
    );
  }

  Widget _grid(
    List<ProjectGroup> groups,
    double gutter,
    double width, {
    required bool compact,
  }) {
    final gap = AppDensity.space(context, compact ? 16 : 20, compact: 12);
    // Large text needs wider cards, so fewer of them.
    final least = MediaQuery.textScalerOf(context).scale(212);
    final perRow = ((width + gap) / (least + gap)).floor().clamp(1, 6);
    final cardWidth = (width - gap * (perRow - 1)) / perRow;
    final rows = <Object>[
      for (final (:heading, :projects) in groups) ...[
        ?heading,
        for (var i = 0; i < projects.length; i += perRow)
          projects.skip(i).take(perRow).toList(),
      ],
    ];
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 40 - gap),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          if (row is! List<Project>) {
            return Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : 12, bottom: 12),
              child: Semantics(
                header: true,
                child: Text('$row'.tr(), style: AppText.cardTitle(context)),
              ),
            );
          }
          return Padding(
            padding: EdgeInsets.only(bottom: gap),
            // Cards in a row are as tall as the tallest of them.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (var i = 0; i < perRow; i++)
                    Expanded(
                      child: i < row.length
                          ? ProjectCard(
                              project: row[i],
                              width: cardWidth,
                              onTap: () => _open(row[i]),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
