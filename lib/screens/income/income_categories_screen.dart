import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/category_icons.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:planner/core/widgets/category_editor_sheet.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/models/income_category.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

class IncomeCategoriesScreen extends StatelessWidget {
  const IncomeCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('incomeCategories'.tr()),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () => _openEditor(context, null),
          child: Icon(
            CupertinoIcons.add,
            semanticLabel: 'addCategory'.tr(),
          ),
        ),
      ),
      child: SafeArea(
        child: AppLayout.constrain(
          Builder(
            builder: (context) {
              final categories = context.select<IncomeProvider, List<IncomeCategory>>(
                (p) => p.categories,
              );
              final provider = context.read<IncomeProvider>();
              if (categories.isEmpty) {
                return Center(
                  child: AppEmptyState(
                    icon: CupertinoIcons.tag,
                    title: 'noCategories'.tr(),
                    ctaLabel: 'addCategory'.tr(),
                    onCta: () => _openEditor(context, null),
                  ),
                );
              }
              return ListView(
                children: categories
                    .map(
                      (cat) => Container(
                        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        decoration: AppCard.container(context),
                        child: CupertinoListTile(
                          leading: _CategoryDot(category: cat),
                          title: Text(cat.name),
                          trailing: cat.isDefault
                              ? null
                              : CupertinoButton(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(44, 44),
                                  onPressed: () =>
                                      _confirmDelete(context, cat, provider),
                                  child: Icon(
                                    CupertinoIcons.delete,
                                    color: CupertinoColors.destructiveRed
                                        .resolveFrom(context),
                                    semanticLabel: 'deleteCategory'.tr(),
                                  ),
                                ),
                          onTap: () => _openEditor(context, cat),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          maxWidth: 760,
        ),
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    IncomeCategory? existing,
  ) async {
    final iconCodes = CategoryIcons.incomePickerIcons
        .map((i) => i.codePoint)
        .toList();
    final result = await showCategoryEditorSheet(
      context,
      title: existing == null ? 'addCategory'.tr() : 'editCategory'.tr(),
      initialName: existing?.name,
      initialColor:
          existing?.color ?? AppColors.categoryPalette.first.toARGB32(),
      initialIcon: existing?.icon ?? CupertinoIcons.tag.codePoint,
      iconCodes: iconCodes,
      iconBuilder: (code, selected) => Icon(
        CategoryIcons.iconForCode(code),
        size: 20,
        color: selected
            ? AppColors.primaryText(context)
            : AppColors.secondaryLabel(context),
      ),
    );
    if (result == null || !context.mounted) return;
    final provider = context.read<IncomeProvider>();
    if (existing == null) {
      await provider.addCategory(
        IncomeCategory(
          id: const Uuid().v4(),
          name: result.name,
          color: result.color,
          icon: result.icon,
        ),
      );
    } else {
      await provider.updateCategory(
        IncomeCategory(
          id: existing.id,
          name: result.name,
          color: result.color,
          icon: result.icon,
          isDefault: existing.isDefault,
        ),
      );
    }
  }

  void _confirmDelete(
    BuildContext context,
    IncomeCategory cat,
    IncomeProvider provider,
  ) {
    showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text('deleteCategory'.tr()),
        content: Text(
          'deleteCategoryConfirm'.tr(namedArgs: {'name': cat.name}),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              final deleted = await provider.deleteCategory(cat.id);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (!deleted && context.mounted) {
                showCupertinoDialog<void>(
                  useRootNavigator: false,
                  context: context,
                  builder: (_) => CupertinoAlertDialog(
                    title: Text('cannotDelete'.tr()),
                    content: Text('categoryInUse'.tr()),
                    actions: [
                      CupertinoDialogAction(
                        child: Text('ok'.tr()),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                );
              }
            },
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
  }
}

class _CategoryDot extends StatelessWidget {
  const _CategoryDot({required this.category});

  final IncomeCategory category;

  @override
  Widget build(BuildContext context) {
    final color = Color(category.color);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(
        CategoryIcons.iconForCode(category.icon),
        size: 18,
        color: color,
      ),
    );
  }
}