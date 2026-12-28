import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../../models/expense_category.dart';
import '../../../providers/expenses_provider.dart';
import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/category_icons.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/category_editor_sheet.dart';

class ExpenseCategoriesScreen extends StatelessWidget {
  const ExpenseCategoriesScreen({super.key});

  /// Public static helper so other widgets (ExpenseCard, etc.) can reuse.
  static IconData iconForCode(int code) => CategoryIcons.iconForCode(code);

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('expenseCategories'.tr()),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => _showCategoryDialog(context, null),
          child: Icon(
            CupertinoIcons.add,
            semanticLabel: 'addCategory'.tr(),
          ),
        ),
      ),
      child: SafeArea(
        child: Builder(
          builder: (context) {
            final categories = context.select<ExpensesProvider, List<ExpenseCategory>>(
              (p) => p.categories,
            );
            final provider = context.read<ExpensesProvider>();
            if (categories.isEmpty) {
              return _buildEmptyState(context);
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: categories.length,
              itemBuilder: (context, i) => AppLayout.constrain(
                _buildCategoryItem(context, categories[i], provider),
                maxWidth: 760,
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Empty State ─────────────────────────────────────────────────────────────

  Widget _buildEmptyState(BuildContext context) => Center(
    child: AppEmptyState(
      icon: CupertinoIcons.tag,
      title: 'noCategories'.tr(),
      ctaLabel: 'addCategory'.tr(),
      onCta: () => _showCategoryDialog(context, null),
    ),
  );

  // ── Category List Item ──────────────────────────────────────────────────────

  Widget _buildCategoryItem(
    BuildContext context,
    ExpenseCategory cat,
    ExpensesProvider provider,
  ) {
    final catColor = Color(cat.color);

    return Dismissible(
      key: Key(cat.id),
      direction: cat.isDefault
          ? DismissDirection.none
          : DismissDirection.endToStart,
      confirmDismiss: (_) async {
        if (cat.isDefault) return false;
        _confirmDelete(context, cat, provider);
        return false; // we handle deletion ourselves in _confirmDelete
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.elevatedBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.delete_solid,
              color: CupertinoColors.destructiveRed.resolveFrom(context),
              size: 22,
              semanticLabel: 'delete'.tr(),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'delete'.tr(),
              style: AppText.micro(context).copyWith(
                color: CupertinoColors.destructiveRed.resolveFrom(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      child: GestureDetector(
        onTap: () => _showCategoryDialog(context, cat),
        onLongPress: () => _showActionSheet(context, cat, provider),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: AppCard.container(context, radius: AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Icon container
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(iconForCode(cat.icon), color: catColor, size: 22),
                ),
                const SizedBox(width: 14),
                // Name & badge
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cat.name, style: AppText.cardTitle(context)),
                      if (cat.isDefault) ...[
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.elevatedBackground(context),
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                          child: Text(
                            'defaultCategory'.tr(),
                            style: AppText.caption(context).copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Action button
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: () => _showActionSheet(context, cat, provider),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.elevatedBackground(context),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Icon(
                      CupertinoIcons.ellipsis,
                      size: 16,
                      color: AppColors.secondaryLabel(context),
                      semanticLabel: 'editCategory'.tr(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Action Sheet ────────────────────────────────────────────────────────────

  void _showActionSheet(
    BuildContext context,
    ExpenseCategory cat,
    ExpensesProvider provider,
  ) {
    showCupertinoModalPopup<void>(
      useRootNavigator: false,
      context: context,
      builder: (_) => CupertinoActionSheet(
        title: Text(cat.name, style: AppText.cardTitle(context)),
        message: cat.isDefault ? Text('defaultCategory'.tr()) : null,
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.pop(context);
              _showCategoryDialog(context, cat);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  CupertinoIcons.pencil,
                  size: 18,
                  color: AppColors.primaryText(context),
                ),
                const SizedBox(width: 8),
                Text(
                  'editCategory'.tr(),
                  style: TextStyle(color: AppColors.primaryText(context)),
                ),
              ],
            ),
          ),
          if (!cat.isDefault)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () {
                Navigator.pop(context);
                _confirmDelete(context, cat, provider);
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    CupertinoIcons.delete,
                    size: 18,
                    color: CupertinoColors.destructiveRed,
                  ),
                  const SizedBox(width: 8),
                  Text('deleteCategory'.tr()),
                ],
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.tr()),
        ),
      ),
    );
  }

  // ── Delete Confirmation ─────────────────────────────────────────────────────

  void _confirmDelete(
    BuildContext context,
    ExpenseCategory cat,
    ExpensesProvider provider,
  ) {
    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: Text('deleteCategory'.tr()),
        content: Text(
          'deleteCategoryConfirm'.tr(namedArgs: {'name': cat.name}),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr()),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () async {
              final deleted = await provider.deleteCategory(cat.id);
              if (!context.mounted) return;
              Navigator.pop(context);
              if (!deleted) {
                showCupertinoDialog(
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

  // ── Add / Edit Dialog ───────────────────────────────────────────────────────

  Future<void> _showCategoryDialog(
    BuildContext context,
    ExpenseCategory? existing,
  ) async {
    final iconCodes = CategoryIcons.expensePickerIcons
        .map((ic) => ic.codePoint)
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
        iconForCode(code),
        size: 20,
        color: selected
            ? AppColors.primaryText(context)
            : AppColors.secondaryLabel(context),
      ),
    );
    if (result == null || !context.mounted) return;
    final provider = context.read<ExpensesProvider>();
    if (existing == null) {
      await provider.addCategory(
        ExpenseCategory(
          id: const Uuid().v4(),
          name: result.name,
          color: result.color,
          icon: result.icon,
        ),
      );
    } else {
      await provider.updateCategory(
        existing.copyWith(
          name: result.name,
          color: result.color,
          icon: result.icon,
        ),
      );
    }
  }
}
