import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import 'app_sections.dart';

(String, IconData, IconData) _itemOf(AppSection section) => switch (section) {
  AppSection.home => (
    'today',
    CupertinoIcons.calendar_today,
    CupertinoIcons.calendar_today,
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
    Widget item(AppSection value) => Expanded(
      child: _NavItem(
        section: value,
        selected: section == value,
        onTap: () => onSelect(value),
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: ColoredBox(
        key: const ValueKey('app-bottom-bar'),
        color: AppColors.plum,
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

/// Side navigation for tablets and desktop.
class AppNavigationRail extends StatelessWidget {
  const AppNavigationRail({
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
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: ColoredBox(
        key: const ValueKey('app-navigation-rail'),
        color: AppColors.plum,
        child: SafeArea(
          left: !rtl,
          right: rtl,
          child: SizedBox(
            width: 96,
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              child: Column(
                children: [
                  _AddButton(onTap: onAdd),
                  const SizedBox(height: 16),
                  for (final value in AppSection.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _NavItem(
                        section: value,
                        selected: section == value,
                        onTap: () => onSelect(value),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: const ValueKey('nav-add'),
    padding: EdgeInsets.zero,
    minimumSize: const Size(48, 48),
    onPressed: onTap,
    child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Icon(
        CupertinoIcons.add,
        size: 26,
        color: AppColors.onPrimary,
        semanticLabel: 'add'.tr(),
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final AppSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, icon, selectedIcon) = _itemOf(section);
    final color = selected ? AppColors.onPlum : AppColors.onPlumMuted;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        child: CupertinoButton(
          key: ValueKey('nav-${section.name}'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 52),
          onPressed: onTap,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? const Color(0x24FFFFFF) : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? selectedIcon : icon, size: 22, color: color),
                const SizedBox(height: 4),
                Text(
                  label.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption(context).copyWith(
                    height: 1.2,
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
