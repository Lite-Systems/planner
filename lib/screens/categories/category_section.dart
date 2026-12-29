import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/app_colors.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/category_icons.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_list_section.dart';
import '../../core/widgets/app_ui.dart';
import '../../core/widgets/category_editor_sheet.dart';
import '../../models/expense_category.dart';
import '../../models/income_category.dart';
import '../../providers/expenses_provider.dart';
import '../../providers/income_provider.dart';
import '../../providers/settings_provider.dart';
import '../../core/widgets/app_alert.dart';

typedef _Category = ({
  String id,
  String name,
  int color,
  int icon,
  bool isDefault,
});

typedef _Amount = ({String categoryId, double amount, String currency});

/// The income categories with what each brought in.
class IncomeCategorySection extends StatelessWidget {
  const IncomeCategorySection({super.key, this.title});

  final String? title;

  static Future<void> add(BuildContext context) => _edit(context, null);

  static Future<void> _edit(BuildContext context, _Category? existing) async {
    final provider = context.read<IncomeProvider>();
    final result = await _showEditor(
      context,
      existing,
      CategoryIcons.incomePickerIcons,
    );
    if (result == null) return;
    final category = IncomeCategory(
      id: existing?.id ?? const Uuid().v4(),
      name: result.name,
      color: result.color,
      icon: result.icon,
      isDefault: existing?.isDefault ?? false,
    );
    existing == null
        ? await provider.addCategory(category)
        : await provider.updateCategory(category);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<IncomeProvider>();
    final currency = context.select<SettingsProvider, String>(
      (s) => s.currency,
    );
    return _CategorySection(
      title: title,
      currency: currency,
      categories: [
        for (final c in provider.categories)
          (
            id: c.id,
            name: c.name,
            color: c.color,
            icon: c.icon,
            isDefault: c.isDefault,
          ),
      ],
      amounts: [
        for (final e in provider.incomes)
          (categoryId: e.categoryId, amount: e.amount, currency: e.currency),
      ],
      onEdit: (category) => _edit(context, category),
      onDelete: provider.deleteCategory,
    );
  }
}

/// The expense categories with what was spent on each.
class ExpenseCategorySection extends StatelessWidget {
  const ExpenseCategorySection({super.key, this.title});

  final String? title;

  static Future<void> add(BuildContext context) => _edit(context, null);

  static Future<void> _edit(BuildContext context, _Category? existing) async {
    final provider = context.read<ExpensesProvider>();
    final result = await _showEditor(
      context,
      existing,
      CategoryIcons.expensePickerIcons,
    );
    if (result == null) return;
    final category = ExpenseCategory(
      id: existing?.id ?? const Uuid().v4(),
      name: result.name,
      color: result.color,
      icon: result.icon,
      isDefault: existing?.isDefault ?? false,
    );
    existing == null
        ? await provider.addCategory(category)
        : await provider.updateCategory(category);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExpensesProvider>();
    final currency = context.select<SettingsProvider, String>(
      (s) => s.expensesCurrency,
    );
    return _CategorySection(
      title: title,
      currency: currency,
      categories: [
        for (final c in provider.categories)
          (
            id: c.id,
            name: c.name,
            color: c.color,
            icon: c.icon,
            isDefault: c.isDefault,
          ),
      ],
      amounts: [
        for (final e in provider.expenses)
          (categoryId: e.categoryId, amount: e.amount, currency: e.currency),
      ],
      onEdit: (category) => _edit(context, category),
      onDelete: provider.deleteCategory,
    );
  }
}

Future<CategoryEditorResult?> _showEditor(
  BuildContext context,
  _Category? existing,
  List<IconData> icons,
) => showCategoryEditorSheet(
  context,
  title: (existing == null ? 'addCategory' : 'editCategory').tr(),
  initialName: existing?.name,
  initialColor: existing?.color ?? AppColors.categoryPalette.first.toARGB32(),
  initialIcon: existing?.icon ?? CupertinoIcons.tag.codePoint,
  iconCodes: [for (final icon in icons) icon.codePoint],
  iconBuilder: (code, selected) => Icon(
    CategoryIcons.iconForCode(code),
    size: 20,
    color: selected
        ? AppColors.primaryText(context)
        : AppColors.secondaryLabel(context),
  ),
);

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.title,
    required this.currency,
    required this.categories,
    required this.amounts,
    required this.onEdit,
    required this.onDelete,
  });

  final String? title;
  final String currency;
  final List<_Category> categories;
  final List<_Amount> amounts;

  /// Without a category, adds one.
  final ValueChanged<_Category?> onEdit;

  /// Returns false for a category that records still use.
  final Future<bool> Function(String id) onDelete;

  @override
  Widget build(BuildContext context) {
    context.select<SettingsProvider, (bool, double, double)>(
      (s) => (s.hideAmounts, s.usdToEgp, s.usdToSar),
    );
    final settings = context.read<SettingsProvider>();
    final totals = <String, double>{};
    for (final record in amounts) {
      final value = settings.convert(record.amount, record.currency, currency);
      totals.update(
        record.categoryId,
        (sum) => sum + value,
        ifAbsent: () => value,
      );
    }
    return AppListSection(
      title: title,
      trailing: title == null
          ? null
          : AppTextButton(
              label: 'add'.tr(),
              icon: CupertinoIcons.add,
              onPressed: () => onEdit(null),
            ),
      children: [
        if (categories.isEmpty)
          AppEmptyState(
            icon: CupertinoIcons.tag,
            title: 'noCategories'.tr(),
            ctaLabel: 'addCategory'.tr(),
            onCta: () => onEdit(null),
          ),
        for (final category in categories)
          AppRow(
            leading: AppRowIcon(
              CategoryIcons.iconForCode(category.icon),
              color: Color(category.color),
            ),
            title: category.name,
            subtitle: category.isDefault ? Text('defaultCategory'.tr()) : null,
            divider: false,
            onTap: () => onEdit(category),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  settings.formatMoney(totals[category.id] ?? 0, currency),
                  textDirection: TextDirection.ltr,
                  style: AppText.body(context).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: totals.containsKey(category.id)
                        ? null
                        : AppColors.secondaryLabel(context),
                  ),
                ),
                if (category.isDefault)
                  // Keeps the amounts in one column.
                  const SizedBox(width: 44)
                else
                  CupertinoButton(
                    key: ValueKey('delete-category-${category.id}'),
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(44, 44),
                    onPressed: () => _confirmDelete(context, category),
                    child: Icon(
                      CupertinoIcons.trash,
                      size: 18,
                      color: AppColors.secondaryLabel(context),
                      semanticLabel: 'deleteCategory'.tr(),
                    ),
                  ),
              ],
            ),
            stacks: true,
          ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, _Category category) async {
    final confirmed = await showCupertinoDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppAlert(
        title: Text('deleteCategory'.tr()),
        content: Text(
          'deleteCategoryConfirm'.tr(namedArgs: {'name': category.name}),
        ),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(context, false),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final deleted = await onDelete(category.id);
    if (deleted || !context.mounted) return;
    await showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppAlert(
        title: Text('cannotDelete'.tr()),
        content: Text('categoryInUse'.tr()),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(context),
            child: Text('ok'.tr()),
          ),
        ],
      ),
    );
  }
}
