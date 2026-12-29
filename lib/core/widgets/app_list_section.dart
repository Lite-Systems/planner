import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';
import 'app_ui.dart';

/// A heading with flat rows under it, parted by thin lines.
class AppListSection extends StatelessWidget {
  const AppListSection({
    super.key,
    this.title,
    this.trailing,
    required this.children,
  });

  final String? title;

  /// A value or link at the end of the heading.
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: AppDensity.space(
        context,
        AppSpacing.xxxl,
        compact: AppSpacing.xl,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: SectionHeading(title: title!, trailing: trailing),
          ),
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const AppDivider(),
          child,
        ],
      ],
    ),
  );
}

/// A row that opens something or shows a value.
class AppOptionRow extends StatelessWidget {
  const AppOptionRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.chevron = true,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Text at the end, before the arrow.
  final String? value;

  /// Takes the place of [value] and the arrow.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// For an action that removes something.
  final bool danger;

  /// Whether a row with [onTap] ends in an arrow.
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? AppColors.danger(context)
        : AppColors.secondaryLabel(context);
    return AppRow(
      leading: icon == null ? null : Icon(icon, size: 21, color: color),
      title: title,
      titleStyle: danger ? AppText.body(context).copyWith(color: color) : null,
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing:
          trailing ??
          (value == null && (onTap == null || danger || !chevron)
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: [
                    if (value != null)
                      Text(
                        value!,
                        style: AppText.body(
                          context,
                        ).copyWith(color: AppColors.secondaryLabel(context)),
                      ),
                    if (onTap != null && chevron)
                      const CupertinoListTileChevron(),
                  ],
                )),
      divider: false,
      onTap: onTap,
    );
  }
}

/// A setting that is on or off.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.switchKey,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Key? switchKey;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppOptionRow(
      title: title,
      subtitle: subtitle,
      icon: icon,
      trailing: CupertinoSwitch(
        key: switchKey,
        activeTrackColor: AppColors.primary(context),
        value: value,
        onChanged: onChanged,
      ),
    ),
  );
}
