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
import '../../../core/widgets/app_empty_state.dart';

class ExpenseCategoriesScreen extends StatelessWidget {
  const ExpenseCategoriesScreen({super.key});

  /// Public static helper so other widgets (ExpenseCard, etc.) can reuse.
  static IconData iconForCode(int code) {
    const iconMap = {
      0xe8b8: CupertinoIcons.tag,
      0xe3b7: CupertinoIcons.wrench,
      0xe0af: CupertinoIcons.briefcase,
      0xe1d5: CupertinoIcons.airplane,
      0xe8f0: CupertinoIcons.repeat,
      0xe862: CupertinoIcons.cart,
      0xe226: CupertinoIcons.flame,
      0xe531: CupertinoIcons.heart_circle,
      0xe80b: CupertinoIcons.heart,
      0xe87f: CupertinoIcons.house,
      0xe559: CupertinoIcons.car,
      0xe8cc: CupertinoIcons.creditcard,
    };
    return iconMap[code] ?? CupertinoIcons.tag;
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('expenseCategories'.tr()),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => _showCategoryDialog(context, null),
          child: const Icon(CupertinoIcons.add),
        ),
      ),
      child: SafeArea(
        child: Consumer<ExpensesProvider>(
          builder: (_, provider, child) {
            final categories = provider.categories;
            if (categories.isEmpty) {
              return _buildEmptyState(context);
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              itemCount: categories.length,
              itemBuilder: (context, i) => AppLayout.constrain(
                _buildCategoryItem(context, categories[i], provider),
                maxWidth: 848,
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
          color: CupertinoColors.destructiveRed,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              CupertinoIcons.delete_solid,
              color: CupertinoColors.white,
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              'delete'.tr(),
              style: const TextStyle(
                color: CupertinoColors.white,
                fontSize: 12,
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
                      Text(
                        cat.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (cat.isDefault) ...[
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.elevatedBackground(context),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'defaultCategory'.tr(),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.secondaryLabel(context),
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
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      CupertinoIcons.ellipsis,
                      size: 16,
                      color: AppColors.secondaryLabel(context),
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
        title: Text(
          cat.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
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

  void _showCategoryDialog(BuildContext context, ExpenseCategory? existing) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final iconOptions = const [
      CupertinoIcons.tag,
      CupertinoIcons.wrench,
      CupertinoIcons.briefcase,
      CupertinoIcons.airplane,
      CupertinoIcons.repeat,
      CupertinoIcons.cart,
      CupertinoIcons.flame,
      CupertinoIcons.heart_circle,
      CupertinoIcons.heart,
      CupertinoIcons.house,
      CupertinoIcons.car,
      CupertinoIcons.creditcard,
    ];
    final iconCodes = iconOptions.map((ic) => ic.codePoint).toList();
    int selectedColor =
        existing?.color ?? AppColors.categoryPalette[0].toARGB32();
    int selectedIcon = existing?.icon ?? CupertinoIcons.tag.codePoint;

    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => CupertinoAlertDialog(
          title: Text(
            existing == null ? 'addCategory'.tr() : 'editCategory'.tr(),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              // Name field
              CupertinoTextField(
                controller: nameCtrl,
                placeholder: 'categoryName'.tr(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.elevatedBackground(ctx),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 14),
              // Section label: Color
              Text(
                'pickColor'.tr(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondaryLabel(context),
                ),
              ),
              const SizedBox(height: 8),
              // Color picker
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppColors.categoryPalette.map((c) {
                  final isSelected = c.toARGB32() == selectedColor;
                  return GestureDetector(
                    onTap: () =>
                        setDialogState(() => selectedColor = c.toARGB32()),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(color: CupertinoColors.white, width: 3)
                            : Border.all(
                                color: CupertinoColors.white.withValues(
                                  alpha: 0,
                                ),
                                width: 0,
                              ),
                      ),
                      child: isSelected
                          ? const Icon(
                              CupertinoIcons.checkmark,
                              size: 14,
                              color: CupertinoColors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              // Section label: Icon
              Text(
                'pickIcon'.tr(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondaryLabel(context),
                ),
              ),
              const SizedBox(height: 8),
              // Icon picker
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(iconOptions.length, (i) {
                  final iconData = iconOptions[i];
                  final iconCode = iconCodes[i];
                  final isSelected = iconCode == selectedIcon;
                  return GestureDetector(
                    onTap: () => setDialogState(() => selectedIcon = iconCode),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Color(selectedColor).withValues(alpha: 0.15)
                            : AppColors.elevatedBackground(ctx),
                        borderRadius: BorderRadius.circular(10),
                        border: isSelected
                            ? Border.all(
                                color: Color(selectedColor),
                                width: 1.8,
                              )
                            : null,
                      ),
                      child: Icon(
                        iconData,
                        size: 20,
                        color: isSelected
                            ? Color(selectedColor)
                            : AppColors.secondaryLabel(context),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel'.tr()),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final provider = Provider.of<ExpensesProvider>(
                  ctx,
                  listen: false,
                );
                if (existing == null) {
                  await provider.addCategory(
                    ExpenseCategory(
                      id: const Uuid().v4(),
                      name: name,
                      color: selectedColor,
                      icon: selectedIcon,
                    ),
                  );
                } else {
                  await provider.updateCategory(
                    existing.copyWith(
                      name: name,
                      color: selectedColor,
                      icon: selectedIcon,
                    ),
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(existing == null ? 'create'.tr() : 'update'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
