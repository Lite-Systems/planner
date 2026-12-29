import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/task_grouping.dart';
import '../../core/widgets/app_search_field.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/project.dart';
import '../../models/project_task.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../projects/widgets/project_mark.dart';
import 'app_sections.dart';

/// Only the platform's own key opens the search: on a Mac, Ctrl+K deletes to
/// the end of the line while typing.
bool get searchUsesMeta =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Opens the search over the whole app from a main page's header: a field on
/// wide pages, an icon elsewhere.
class AppSearchButton extends StatelessWidget {
  const AppSearchButton({super.key});

  @override
  Widget build(BuildContext context) {
    final open = AppShellScope.read(context)?.openSearch;
    if (!AppLayout.of(context).twoColumns) {
      final label = 'searchEverything'.tr();
      return Tooltip(
        message: label,
        // The button has the label.
        excludeFromSemantics: true,
        child: CupertinoButton(
          key: const ValueKey('app-search'),
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          onPressed: open,
          child: Icon(CupertinoIcons.search, size: 21, semanticLabel: label),
        ),
      );
    }
    final shortcut = context.select<SettingsProvider, bool>(
      (s) => s.keyboardShortcuts,
    );
    final quiet = AppText.body(
      context,
    ).copyWith(color: AppColors.secondaryLabel(context));
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: Semantics(
        button: true,
        label: 'searchEverything'.tr(),
        excludeSemantics: true,
        onTap: open,
        child: SizedBox(
          width: 220,
          child: CupertinoButton(
            key: const ValueKey('app-search'),
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            borderRadius: BorderRadius.circular(AppRadius.md),
            color: AppColors.cardBackground(context),
            onPressed: open,
            child: Row(
              children: [
                Icon(CupertinoIcons.search, size: 18, color: quiet.color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'search'.tr(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: quiet,
                  ),
                ),
                if (shortcut)
                  Text(
                    searchUsesMeta ? '⌘K' : 'Ctrl K',
                    textDirection: TextDirection.ltr,
                    style: AppText.caption(context),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What a search found. Exactly one of the two is set.
typedef SearchResult = ({Project? project, ProjectTask? task});

/// Projects and tasks whose name has [query] in it, projects first. Without a
/// query, the first few that are still open.
List<SearchResult> searchEverything(
  ProjectProvider provider,
  String query,
  DateTime now,
) {
  final needle = query.trim().toLowerCase();
  bool archived(Project project) => project.status == 'archived';
  bool matches(String? text) => text?.toLowerCase().contains(needle) ?? false;
  final projects = [
    for (final project in provider.projects)
      if (needle.isEmpty
          ? !archived(project)
          : matches(project.name) || matches(project.customer))
        project,
  ];
  final tasks = groupTasks([
    for (final project in provider.projects)
      for (final task in provider.activeTasks(project.id))
        if (needle.isEmpty ? !task.isDone : matches(task.name)) task,
  ], now).values.expand((items) => items);
  return [
    for (final project
        in needle.isEmpty
            ? projects.take(4)
            : projects
                  .where((p) => !archived(p))
                  .followedBy(projects.where(archived)))
      (project: project, task: null),
    for (final task in needle.isEmpty ? tasks.take(6) : tasks)
      (project: null, task: task),
  ];
}

/// Asks what to find. Returns null when the search is closed instead.
Future<SearchResult?> showAppSearch(BuildContext context) =>
    showAppSheet<SearchResult>(context, const _SearchSheet(), tall: true);

class _SearchSheet extends StatefulWidget {
  const _SearchSheet();

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  final _activeKey = GlobalKey();

  /// The result that Return opens; the arrow keys move it.
  int _active = 0;

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<SearchResult> _results(ProjectProvider provider) =>
      searchEverything(provider, _query.text, DateTime.now());

  void _move(int by) {
    final last = _results(context.read<ProjectProvider>()).length - 1;
    if (last < 0) return;
    setState(() => _active = (_active + by).clamp(0, last));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final active = _activeKey.currentContext;
      if (active == null) return;
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(active, alignmentPolicy: policy);
      }
    });
  }

  void _openActive() {
    final results = _results(context.read<ProjectProvider>());
    if (_active < results.length) {
      Navigator.pop(context, results[_active]);
    } else {
      // Nothing to open, so typing goes on.
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProjectProvider>();
    final results = _results(provider);
    final projects = {for (final p in provider.projects) p.id: p};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'searchEverything'.tr(),
                    style: AppText.cardTitle(context),
                  ),
                ),
              ),
              CupertinoButton(
                key: const ValueKey('search-close'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                onPressed: () => Navigator.pop(context),
                child: Icon(
                  CupertinoIcons.xmark,
                  size: 19,
                  color: AppColors.label.resolveFrom(context),
                  semanticLabel: 'close'.tr(),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _move(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _move(-1),
            },
            child: AppSearchField(
              key: const ValueKey('search-field'),
              controller: _query,
              focusNode: _focus,
              autofocus: true,
              placeholder: 'search'.tr(),
              onChanged: (_) => setState(() => _active = 0),
              onSubmitted: (_) => _openActive(),
            ),
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? SingleChildScrollView(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'searchNoResults'.tr(),
                      style: AppText.bodySecondary(context),
                    ),
                  ),
                )
              : ListView.separated(
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: AppDivider(),
                  ),
                  itemBuilder: (context, index) {
                    final (:project, :task) = results[index];
                    return KeyedSubtree(
                      key: index == _active ? _activeKey : null,
                      child: _ResultRow(
                        key: ValueKey(
                          project != null
                              ? 'search-project-${project.id}'
                              : 'search-task-${task!.id}',
                        ),
                        project: project,
                        task: task,
                        subtitle: project != null
                            ? project.customer ?? ''
                            : projects[task!.projectId]?.name ?? '',
                        active: index == _active,
                        onTap: () => Navigator.pop(context, results[index]),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.project,
    required this.task,
    required this.subtitle,
    required this.active,
    required this.onTap,
  });

  final Project? project;
  final ProjectTask? task;
  final String subtitle;
  final bool active;
  final VoidCallback onTap;

  static const _markSize = 36.0;

  @override
  Widget build(BuildContext context) {
    final project = this.project;
    final task = this.task;
    return Semantics(
      selected: active,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        minimumSize: const Size(44, 56),
        borderRadius: BorderRadius.circular(AppRadius.md),
        color: active ? AppColors.selected(context) : null,
        onPressed: onTap,
        child: Row(
          children: [
            if (project != null)
              ProjectMark(project: project, size: _markSize)
            else
              Container(
                width: _markSize,
                height: _markSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.elevatedBackground(context),
                  borderRadius: BorderRadius.circular(_markSize * 0.3),
                ),
                child: Icon(
                  task!.isDone
                      ? CupertinoIcons.checkmark
                      : CupertinoIcons.checkmark_square,
                  size: 18,
                  color: AppColors.secondaryLabel(context),
                  semanticLabel: task.isDone ? 'done'.tr() : null,
                ),
              ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project?.name ?? task!.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      context,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bodySecondary(context),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
