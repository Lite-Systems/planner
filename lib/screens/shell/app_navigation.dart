import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:provider/provider.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/project.dart';
import '../../providers/project_provider.dart';
import '../projects/widgets/project_mark.dart';
import 'app_sections.dart';

(String, IconData, IconData) _itemOf(AppSection section) => switch (section) {
  AppSection.home => (
    'today',
    CupertinoIcons.calendar_today,
    CupertinoIcons.calendar_today,
  ),
  AppSection.tasks => (
    'tasks',
    CupertinoIcons.checkmark_square,
    CupertinoIcons.checkmark_square_fill,
  ),
  AppSection.projects => (
    'projects',
    CupertinoIcons.briefcase,
    CupertinoIcons.briefcase_fill,
  ),
  AppSection.money => (
    'money',
    CupertinoIcons.money_dollar_circle,
    CupertinoIcons.money_dollar_circle_fill,
  ),
  AppSection.more => (
    'more',
    CupertinoIcons.ellipsis_circle,
    CupertinoIcons.ellipsis_circle_fill,
  ),
};

/// Phone navigation. It steps aside while the keyboard is open so editors
/// keep the full height.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.section,
    required this.onSelect,
    required this.onAdd,
  });

  final AppSection section;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    // Phones open Tasks from Today, so Today stays marked there.
    final current = section == AppSection.tasks ? AppSection.home : section;
    Widget item(AppSection value) => Expanded(
      child: _NavItem(
        section: value,
        selected: current == value,
        filled: false,
        onTap: () => onSelect(value),
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: DecoratedBox(
        key: const ValueKey('app-bottom-bar'),
        decoration: BoxDecoration(
          color: AppColors.backgroundColor(context),
          border: Border(top: BorderSide(color: AppColors.separator(context))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                item(AppSection.home),
                item(AppSection.projects),
                Expanded(child: _AddButton(onTap: onAdd)),
                item(AppSection.money),
                item(AppSection.more),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Narrow side navigation for tablets and small windows.
class AppNavigationRail extends StatelessWidget {
  const AppNavigationRail({
    super.key,
    required this.sections,
    required this.section,
    required this.onSelect,
    required this.onAdd,
  });

  final List<AppSection> sections;
  final AppSection section;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => _SideSurface(
    key: const ValueKey('app-navigation-rail'),
    width: 92,
    child: SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        children: [
          _AddButton(onTap: onAdd),
          const SizedBox(height: AppSpacing.lg),
          for (final value in sections)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _NavItem(
                section: value,
                selected: section == value,
                onTap: () => onSelect(value),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Labelled side navigation for wide windows, with the active projects under
/// the pages.
class AppSidebar extends StatefulWidget {
  const AppSidebar({
    super.key,
    required this.sections,
    required this.section,
    required this.onSelect,
    required this.onAdd,
    required this.onOpenProject,
  });

  final List<AppSection> sections;
  final AppSection section;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onAdd;
  final ValueChanged<Project> onOpenProject;

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  List<Project> _projects = const [];

  /// Kept as they are while the projects stay the same, so changing page
  /// does not build every project again.
  List<Widget> _rows = const [];

  @override
  Widget build(BuildContext context) {
    // Compared by content, so task changes leave the sidebar alone.
    final projects = context.select<ProjectProvider, List<Project>>(
      (p) => [
        for (final project in p.projects)
          if (project.status != 'archived') project,
      ],
    );
    if (!listEquals(projects, _projects)) {
      _projects = projects;
      _rows = [
        for (final project in projects)
          _SidebarProject(
            project: project,
            onTap: () => widget.onOpenProject(project),
          ),
      ];
    }
    return _SideSurface(
      key: const ValueKey('app-sidebar'),
      width: 236,
      child: ListView.builder(
        primary: false,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        itemCount: projects.length + 1,
        itemBuilder: (context, index) => index == 0
            ? _pages(context, hasProjects: projects.isNotEmpty)
            : _rows[index - 1],
      ),
    );
  }

  Widget _pages(BuildContext context, {required bool hasProjects}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 18),
        child: Row(
          children: [
            const AppMark(),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'appName'.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.cardTitle(context),
              ),
            ),
          ],
        ),
      ),
      _AddButton(onTap: widget.onAdd, labelled: true),
      const SizedBox(height: 14),
      for (final value in widget.sections)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: _NavItem(
            section: value,
            selected: widget.section == value,
            inline: true,
            onTap: () => widget.onSelect(value),
          ),
        ),
      if (hasProjects)
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 22, 10, 6),
          child: Semantics(
            header: true,
            child: Text(
              'activeProjects'.tr(),
              style: AppText.bodySecondary(context),
            ),
          ),
        ),
    ],
  );
}

/// The side navigation's panel, beside the page's safe area.
class _SideSurface extends StatelessWidget {
  const _SideSurface({super.key, required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: ColoredBox(
        color: AppColors.cardBackground(context),
        child: SafeArea(
          left: !rtl,
          right: rtl,
          child: SizedBox(width: width, child: child),
        ),
      ),
    );
  }
}

class _SidebarProject extends StatelessWidget {
  const _SidebarProject({required this.project, required this.onTap});

  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: ValueKey('side-project-${project.id}'),
    padding: const EdgeInsets.symmetric(horizontal: 10),
    minimumSize: const Size(44, 44),
    onPressed: onTap,
    child: Row(
      children: [
        ProjectMark(project: project),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            project.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(context).copyWith(
              color: AppColors.secondaryLabel(context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap, this.labelled = false});

  final VoidCallback onTap;

  /// Fills the width and shows the word beside the icon.
  final bool labelled;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.onPrimary(context);
    return CupertinoButton(
      key: const ValueKey('nav-add'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(48, 48),
      onPressed: onTap,
      child: Container(
        width: labelled ? double.infinity : 48,
        height: labelled ? null : 48,
        constraints: const BoxConstraints(minHeight: 44),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primary(context),
          borderRadius: BorderRadius.circular(
            labelled ? AppRadius.md : AppRadius.lg,
          ),
        ),
        child: labelled
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.add, size: 20, color: color),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'add'.tr(),
                    style: AppText.body(
                      context,
                    ).copyWith(color: color, fontWeight: FontWeight.w600),
                  ),
                ],
              )
            : Icon(
                CupertinoIcons.add,
                size: 24,
                color: color,
                semanticLabel: 'add'.tr(),
              ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.onTap,
    this.inline = false,
    this.filled = true,
  });

  final AppSection section;
  final bool selected;
  final VoidCallback onTap;

  /// The label beside the icon instead of under it.
  final bool inline;

  /// Whether the current page gets a background. The bottom bar shows it with
  /// color, weight and a filled icon instead.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final (label, icon, selectedIcon) = _itemOf(section);
    final color = !selected
        ? AppColors.secondaryLabel(context)
        : filled
        ? AppColors.label.resolveFrom(context)
        : AppColors.primaryText(context);
    final image = Icon(selected ? selectedIcon : icon, size: 22, color: color);
    final text = Text(
      label.tr(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (inline ? AppText.body(context) : AppText.caption(context))
          .copyWith(
            height: 1.25,
            color: color,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
    );
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        child: CupertinoButton(
          key: ValueKey('nav-${section.name}'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: onTap,
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(
              minHeight: inline
                  ? 44
                  : filled
                  ? 60
                  : 52,
            ),
            padding: inline
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                : const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            decoration: BoxDecoration(
              color: selected && filled ? AppColors.selected(context) : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: inline
                ? Row(
                    children: [
                      image,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: text),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [image, const SizedBox(height: 4), text],
                  ),
          ),
        ),
      ),
    );
  }
}
