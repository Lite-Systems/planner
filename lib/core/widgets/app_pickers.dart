import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';
import 'app_sheet.dart';
import 'app_ui.dart';

/// Popped when the user explicitly chooses the None row (not sheet dismiss).
const Object appPickerNone = Object();

/// Date picker with Cancel and Done. Nothing changes until Done.
Future<DateTime?> showAppDatePicker(
  BuildContext context, {
  required DateTime initial,
  DateTime? min,
  DateTime? max,
  CupertinoDatePickerMode mode = CupertinoDatePickerMode.date,
}) async {
  var picked = initial;
  return showAppSheet<DateTime>(
    context,
    Builder(
      builder: (context) => SizedBox(
        height: 290,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AppTextButton(
                    label: 'cancel'.tr(),
                    color: AppColors.secondaryLabel(context),
                    onPressed: () => Navigator.pop(context),
                  ),
                  AppTextButton(
                    label: 'done'.tr(),
                    onPressed: () => Navigator.pop(context, picked),
                  ),
                ],
              ),
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: mode,
                use24hFormat: true,
                initialDateTime: initial,
                minimumDate: min,
                maximumDate: max,
                onDateTimeChanged: (value) => picked = value,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Lists options in [showAppSheet]. Returns null when cancelled, [appPickerNone]
/// when the None row is chosen, otherwise the selected value.
Future<Object?> showAppPicker<T>({
  required BuildContext context,
  String? title,
  required List<T> options,
  required T? current,
  required String Function(T) label,
  bool allowNone = false,
  String? noneLabel,
}) async {
  return showAppSheet<Object?>(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.sm,
            ),
            child: Text(title, style: AppText.sectionTitle(context)),
          ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            primary: false,
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            itemCount: options.length + (allowNone ? 1 : 0),
            itemBuilder: (context, index) {
              if (allowNone && index == 0) {
                final selected = current == null;
                return _PickerRow(
                  label: noneLabel ?? 'none'.tr(),
                  selected: selected,
                  onTap: () => Navigator.pop(context, appPickerNone),
                );
              }
              final option = options[allowNone ? index - 1 : index];
              final selected = current == option;
              return _PickerRow(
                label: label(option),
                selected: selected,
                onTap: () => Navigator.pop(context, option),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: 12,
      ),
      minimumSize: const Size(44, 48),
      onPressed: onTap,
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.body(context))),
          if (selected)
            Icon(
              CupertinoIcons.check_mark,
              size: 20,
              color: AppColors.label.resolveFrom(context),
            ),
        ],
      ),
    );
  }
}

/// Colour grid with 44px targets.
class AppColorPicker extends StatelessWidget {
  const AppColorPicker({
    super.key,
    required this.colors,
    required this.selected,
    required this.onSelected,
  });

  final List<Color> colors;
  final Color selected;
  final ValueChanged<Color> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final color in colors)
          Semantics(
            button: true,
            selected: color.value == selected.value,
            label: 'pickColor'.tr(),
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => onSelected(color),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: color.value == selected.value
                        ? AppColors.label.resolveFrom(context)
                        : AppColors.separator(context),
                    width: color.value == selected.value ? 2.5 : 1,
                  ),
                ),
                child: color.value == selected.value
                    ? Icon(
                        CupertinoIcons.check_mark,
                        size: 18,
                        color: AppColors.label.resolveFrom(context),
                      )
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// Icon grid with 44px targets (pass [iconData] list and selection).
class AppIconPicker extends StatelessWidget {
  const AppIconPicker({
    super.key,
    required this.icons,
    required this.selected,
    required this.onSelected,
    required this.iconBuilder,
  });

  final List<int> icons;
  final int selected;
  final ValueChanged<int> onSelected;
  final Widget Function(int codePoint, bool selected) iconBuilder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: icons.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final code = icons[index];
          final isSelected = code == selected;
          return Semantics(
            button: true,
            selected: isSelected,
            label: 'pickIcon'.tr(),
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => onSelected(code),
              child: iconBuilder(code, isSelected),
            ),
          );
        },
      ),
    );
  }
}
