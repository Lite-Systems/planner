import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';
import 'app_form.dart';
import 'app_pickers.dart';
import 'app_sheet.dart';

class CategoryEditorResult {
  const CategoryEditorResult({
    required this.name,
    required this.color,
    required this.icon,
  });

  final String name;
  final int color;
  final int icon;
}

/// Shared income/expense category editor in a sheet.
Future<CategoryEditorResult?> showCategoryEditorSheet(
  BuildContext context, {
  required String title,
  String? initialName,
  required int initialColor,
  required int initialIcon,
  required List<int> iconCodes,
  required Widget Function(int codePoint, bool selected) iconBuilder,
}) {
  return showAppSheet<CategoryEditorResult>(
    context,
    CategoryEditorSheet(
      title: title,
      initialName: initialName,
      initialColor: initialColor,
      initialIcon: initialIcon,
      iconCodes: iconCodes,
      iconBuilder: iconBuilder,
    ),
  );
}

class CategoryEditorSheet extends StatefulWidget {
  const CategoryEditorSheet({
    super.key,
    required this.title,
    this.initialName,
    required this.initialColor,
    required this.initialIcon,
    required this.iconCodes,
    required this.iconBuilder,
  });

  final String title;
  final String? initialName;
  final int initialColor;
  final int initialIcon;
  final List<int> iconCodes;
  final Widget Function(int codePoint, bool selected) iconBuilder;

  @override
  State<CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<CategoryEditorSheet> {
  late final TextEditingController _name;
  late int _color;
  late int _icon;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialName ?? '');
    _color = widget.initialColor;
    _icon = widget.initialIcon;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _nameError = 'pleaseEnterName'.tr());
      return;
    }
    Navigator.pop(
      context,
      CategoryEditorResult(name: trimmed, color: _color, icon: _icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final previewColor = Color(_color);
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.xl,
          right: AppSpacing.xl,
          top: AppSpacing.xl,
          bottom: AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Text(widget.title, style: AppText.sectionTitle(context)),
          const SizedBox(height: AppSpacing.lg),
          Container(
            decoration: AppCard.container(context),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: previewColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Center(child: widget.iconBuilder(_icon, true)),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    _name.text.trim().isEmpty
                        ? 'categoryName'.tr()
                        : _name.text.trim(),
                    style: AppText.cardTitle(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppField(
            label: 'categoryName'.tr(),
            error: _nameError,
            child: AppTextField(
              controller: _name,
              error: _nameError != null,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
                setState(() {});
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('pickColor'.tr(), style: AppText.caption(context)),
          const SizedBox(height: AppSpacing.sm),
          AppColorPicker(
            colors: AppColors.categoryPalette,
            selected: previewColor,
            onSelected: (c) => setState(() => _color = c.toARGB32()),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('pickIcon'.tr(), style: AppText.caption(context)),
          const SizedBox(height: AppSpacing.sm),
          AppIconPicker(
            icons: widget.iconCodes,
            selected: _icon,
            onSelected: (code) => setState(() => _icon = code),
            iconBuilder: widget.iconBuilder,
          ),
          const SizedBox(height: AppSpacing.xl),
          CupertinoButton.filled(
            padding: const EdgeInsets.symmetric(vertical: 14),
            borderRadius: BorderRadius.circular(AppRadius.xxl),
            color: AppColors.primary(context),
            onPressed: _save,
            child: Text(
              widget.initialName == null ? 'create'.tr() : 'update'.tr(),
              style: AppText.cardTitle(context).copyWith(color: AppColors.onPrimary(context)),
            ),
          ),
        ],
        ),
      ),
    );
  }
}