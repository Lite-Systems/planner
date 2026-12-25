import 'package:planner/core/widgets/app_chips.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:planner/core/widgets/month_filter_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/no_animation_route.dart';
import 'package:planner/models/income.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/screens/income/add_income_screen.dart';
import 'package:planner/screens/income/income_categories_screen.dart';
import 'package:provider/provider.dart';

class IncomeScreen extends StatefulWidget {
  const IncomeScreen({super.key});

  @override
  State<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends State<IncomeScreen> {
  final _searchController = TextEditingController();
  DateTime? _month;
  String _categoryId = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() => setState(() {
    _searchController.clear();
    _month = null;
    _categoryId = 'all';
  });

  List<Income> _filtered(List<Income> incomes) {
    final query = _searchController.text.trim().toLowerCase();
    return incomes.where((e) {
      return (_month == null ||
              (e.date.year == _month!.year && e.date.month == _month!.month)) &&
          (_categoryId == 'all' || e.categoryId == _categoryId) &&
          (query.isEmpty ||
              e.title.toLowerCase().contains(query) ||
              (e.note?.toLowerCase().contains(query) ?? false));
    }).toList();
  }

  void _confirmDelete(Income income, IncomeProvider provider) {
    final projects = income.taskId == null
        ? null
        : context.read<ProjectProvider>();
    final task = projects?.projects
        .expand((p) => projects.getTasks(p.id))
        .where((t) => t.id == income.taskId && t.isPaid)
        .firstOrNull;
    showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text('deleteIncome'.tr()),
        content: Text(
          task == null
              ? 'deleteIncomeConfirm'.tr()
              : 'deleteLinkedIncomeConfirm'.tr(namedArgs: {'name': task.name}),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.pop(dialogContext);
              if (task == null) {
                provider.deleteIncome(income.id);
              } else {
                // Saving a paid task recreates its income, so the task has to
                // become unpaid; that also removes this record.
                projects!.updateTask(task.copyWith(isPaid: false));
              }
            },
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
  }

  Widget _filters(IncomeProvider provider) {
    final used = {for (final e in provider.incomes) e.categoryId};
    final categories = provider.categories.where((c) => used.contains(c.id));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: CupertinoSearchTextField(
            key: const ValueKey('income-search'),
            controller: _searchController,
            placeholder: 'searchIncome'.tr(),
            style: AppText.body(context),
            backgroundColor: AppColors.cardBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            onChanged: (_) => setState(() {}),
          ),
        ),
        MonthFilterBar(
          months: MonthFilterBar.monthsOf(provider.incomes.map((e) => e.date)),
          selected: _month,
          onSelected: (month) => setState(() => _month = month),
          gradient: const [Color(0xFF059669), AppColors.success],
        ),
        if (categories.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                for (final (id, name) in [
                  ('all', 'all'.tr()),
                  ...categories.map((c) => (c.id, c.name)),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: AppFilterChip(
                      key: ValueKey('income-category-$id'),
                      label: name,
                      selected: _categoryId == id,
                      onTap: () => setState(() => _categoryId = id),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<IncomeProvider>(
      builder: (context, provider, _) {
        context.select<SettingsProvider, (String, bool, double, double)>(
          (s) => (s.currency, s.hideAmounts, s.usdToEgp, s.usdToSar),
        );
        final settings = context.read<SettingsProvider>();
        final incomes = _filtered(provider.incomes);
        final total = incomes.fold<double>(
          0,
          (sum, e) => sum + settings.convert(e.amount, e.currency),
        );
        return CupertinoPageScaffold(
          navigationBar: AppNavigationBar(
            middle: Text('income'.tr()),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).push(
                    NoAnimationPageRoute(
                      builder: (_) => const IncomeCategoriesScreen(),
                    ),
                  ),
                  child: const Icon(CupertinoIcons.square_grid_2x2),
                ),
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => Navigator.of(context).push(
                    NoAnimationPageRoute(
                      builder: (_) => const AddIncomeScreen(),
                    ),
                  ),
                  child: const Icon(CupertinoIcons.add),
                ),
              ],
            ),
          ),
          child: SafeArea(
            child: provider.incomes.isEmpty
                ? Center(child: Text('noIncome'.tr()))
                : AppLayout.constrain(
                    _IncomeList(
                      total: total,
                      incomes: incomes,
                      filters: _filters(provider),
                      onClearFilters: _clearFilters,
                      categoryName: (id) => provider.getCategoryById(id)?.name,
                      onEdit: (income) => Navigator.of(context).push(
                        NoAnimationPageRoute(
                          builder: (_) => AddIncomeScreen(income: income),
                        ),
                      ),
                      onDelete: (income) => _confirmDelete(income, provider),
                    ),
                    maxWidth: AppLayout.maxContentWidth,
                  ),
          ),
        );
      },
    );
  }
}

class _IncomeList extends StatelessWidget {
  const _IncomeList({
    required this.total,
    required this.incomes,
    required this.filters,
    required this.onClearFilters,
    required this.categoryName,
    required this.onEdit,
    required this.onDelete,
  });

  final double total;
  final List<Income> incomes;
  final Widget filters;
  final VoidCallback onClearFilters;
  final String? Function(String id) categoryName;
  final ValueChanged<Income> onEdit;
  final ValueChanged<Income> onDelete;

  Widget _header(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      padding: const EdgeInsets.all(20),
      decoration: AppCard.container(
        context,
        border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                CupertinoIcons.arrow_down_left,
                color: AppColors.success,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'totalIncome'.tr(),
                  style: AppText.cardTitle(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              context.read<SettingsProvider>().formatMoney(total),
              style: AppText.amount(
                context,
                AppColors.success,
              ).copyWith(fontSize: 30),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Income income) {
    return _IncomeTile(
      income: income,
      categoryName: categoryName(income.categoryId),
      onTap: () => onEdit(income),
      onDelete: () => onDelete(income),
    );
  }

  Widget _top(BuildContext context) => Column(
    children: [
      _header(context),
      filters,
      if (incomes.isEmpty)
        AppEmptyState(
          icon: CupertinoIcons.search,
          title: 'noMatchingIncome'.tr(),
          ctaLabel: 'clearFilters'.tr(),
          onCta: onClearFilters,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (AppLayout.of(context).isExpanded) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _top(context)),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 600,
                mainAxisExtent: 92,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => _tile(incomes[i]),
                childCount: incomes.length,
              ),
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24, top: 8),
      itemCount: incomes.length + 1,
      itemBuilder: (_, index) {
        if (index == 0) return _top(context);
        return _tile(incomes[index - 1]);
      },
    );
  }
}

class _IncomeTile extends StatelessWidget {
  final Income income;
  final String? categoryName;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _IncomeTile({
    required this.income,
    required this.categoryName,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return AppClickable(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: AppCard.container(
          context,
          radius: AppRadius.lg,
          shadows: const [],
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                CupertinoIcons.arrow_down_left,
                size: 18,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    income.title,
                    style: AppText.cardTitle(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${categoryName ?? 'other'.tr()} · ${DateFormat.yMMMd(context.locale.toString()).format(income.date)}',
                    style: AppText.caption(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: AppLayout.of(context).isCompact ? 120 : 220,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  context.read<SettingsProvider>().formatMoney(
                    income.amount,
                    income.currency,
                  ),
                  style: AppText.amount(context, AppColors.success),
                ),
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
              minimumSize: const Size(0, 0),
              onPressed: onDelete,
              child: Icon(
                CupertinoIcons.delete,
                color: CupertinoColors.systemRed,
                size: 18,
                semanticLabel: 'deleteIncome'.tr(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
