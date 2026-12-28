import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import '../../core/utils/app_colors.dart';
import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/widgets/app_chips.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/month_filter_bar.dart';
import '../../models/expense.dart';
import '../../models/expense_category.dart';
import '../../models/payment_method.dart';
import '../../providers/expenses_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/wallet_provider.dart';
import 'add_expense_screen.dart';
import 'widgets/expense_card.dart';
import 'widgets/expense_summary_chart.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, this.header});

  /// Scrolls above the list, e.g. the Money totals.
  final Widget? header;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String _selectedCategoryId = 'all';
  DateTime? _selectedMonth;

  // ── Safe helpers ────────────────────────────────────────────────────────────

  /// Returns the payment method for an expense, or null if unavailable.
  /// Prevents the "Bad state: No element" crash when paymentMethods is empty.
  PaymentMethod? _paymentMethodFor(
    Expense expense,
    List<PaymentMethod> methods,
  ) {
    if (expense.paymentMethodId == null || methods.isEmpty) return null;
    try {
      return methods.firstWhere((m) => m.id == expense.paymentMethodId);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ExpensesProvider>(
      builder: (context, expProvider, child) {
        context
            .select<SettingsProvider, (String, String, bool, double, double)>(
              (s) => (
                s.currency,
                s.expensesCurrency,
                s.hideAmounts,
                s.usdToEgp,
                s.usdToSar,
              ),
            );
        final settings = context.read<SettingsProvider>();
        // Rebuild only when the wallet *set* changes, not on every balance
        // refresh (which now fires on each income/expense change).
        context.select<WalletProvider, String>(
          (w) => w.paymentMethods.map((m) => '${m.id}:${m.name}').join('|'),
        );
        final walletProvider = context.read<WalletProvider>();
        final allExpenses = expProvider.expenses;
        final availableMonths = MonthFilterBar.monthsOf(
          allExpenses.map((e) => e.date),
        );

        // 1. Filter by Selected Month
        List<Expense> monthFiltered = allExpenses;
        if (_selectedMonth != null) {
          monthFiltered = allExpenses
              .where(
                (e) =>
                    e.date.year == _selectedMonth!.year &&
                    e.date.month == _selectedMonth!.month,
              )
              .toList();
        }

        // Calculate total for monthFiltered
        final double monthTotal = monthFiltered.fold(
          0.0,
          (sum, e) =>
              sum +
              settings.convert(e.amount, e.currency, settings.expensesCurrency),
        );

        // Calculate Category Aggregates for monthFiltered
        final monthExpensesByCategory = <String, double>{};
        for (final exp in monthFiltered) {
          monthExpensesByCategory[exp.categoryId] =
              (monthExpensesByCategory[exp.categoryId] ?? 0.0) +
              settings.convert(
                exp.amount,
                exp.currency,
                settings.expensesCurrency,
              );
        }

        // 2. Filter by Category
        final filtered = _selectedCategoryId == 'all'
            ? monthFiltered
            : monthFiltered
                  .where((e) => e.categoryId == _selectedCategoryId)
                  .toList();

        return CupertinoPageScaffold(
          child: SafeArea(
            child: AppLayout.constrain(
              CustomScrollView(
                slivers: [
                  if (widget.header case final header?)
                    SliverToBoxAdapter(child: header),
                  // ── Total ──────────────────────────────────────────────────
                  SliverToBoxAdapter(
                    child: _buildTotal(
                      monthTotal,
                      monthFiltered.length,
                      settings,
                    ),
                  ),

                  // ── Month Filter ───────────────────────────────────────────
                  SliverToBoxAdapter(
                    child: MonthFilterBar(
                      months: availableMonths,
                      selected: _selectedMonth,
                      onSelected: (month) => setState(() {
                        _selectedMonth = month;
                        // Reset the category filter when switching month.
                        _selectedCategoryId = 'all';
                      }),
                    ),
                  ),

                  // ── Chart ──────────────────────────────────────────────────
                  if (monthExpensesByCategory.isNotEmpty)
                    SliverToBoxAdapter(
                      child: _buildChartSection(
                        monthExpensesByCategory,
                        expProvider.categories,
                        monthTotal,
                        settings,
                      ),
                    ),

                  // ── Category Filter ─────────────────────────────────────────
                  if (monthExpensesByCategory.isNotEmpty)
                    SliverToBoxAdapter(
                      child: _buildCategoryFilter(
                        expProvider,
                        monthExpensesByCategory,
                      ),
                    ),

                  // ── Section Header ──────────────────────────────────────────
                  if (allExpenses.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                        child: Text(
                          '${_selectedCategoryId == 'all' ? monthFiltered.length : filtered.length} ${'expenseRecords'.tr()}',
                          style: AppText.caption(
                            context,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),

                  // ── Expenses List ────────────────────────────────────────────
                  if (filtered.isEmpty)
                    SliverToBoxAdapter(child: _buildEmptyState(context))
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 24),
                      sliver: AppLayout.of(context).isExpanded
                          ? SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 520,
                                    mainAxisExtent: 132,
                                  ),
                              delegate: SliverChildBuilderDelegate((_, i) {
                                return _expenseCard(
                                  context,
                                  filtered[i],
                                  expProvider,
                                  walletProvider,
                                );
                              }, childCount: filtered.length),
                            )
                          : SliverList(
                              delegate: SliverChildBuilderDelegate((_, i) {
                                return _expenseCard(
                                  context,
                                  filtered[i],
                                  expProvider,
                                  walletProvider,
                                );
                              }, childCount: filtered.length),
                            ),
                    ),

                  // Bottom padding
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
              maxWidth: AppLayout.maxContentWidth,
            ),
          ),
        );
      },
    );
  }

  // ── Total ───────────────────────────────────────────────────────────────────

  Widget _buildTotal(
    double totalAmount,
    int recordCount,
    SettingsProvider settings,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('totalExpenses'.tr(), style: AppText.bodySecondary(context)),
            const SizedBox(height: 2),
            Text(
              settings.formatMoney(totalAmount, settings.expensesCurrency),
              textDirection: ui.TextDirection.ltr,
              style: AppText.amount(
                context,
                AppColors.label.resolveFrom(context),
              ).copyWith(fontSize: 22),
            ),
            Text(
              '$recordCount ${'expenseRecords'.tr()}',
              style: AppText.bodySecondary(context),
            ),
          ],
        ),
        CupertinoButton(
          key: const ValueKey('add-expense'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          minimumSize: const Size(44, 44),
          color: AppColors.elevatedBackground(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
          onPressed: () => _navigateTo(context, const AddExpenseScreen()),
          child: Text(
            'addExpense'.tr(),
            style: AppText.body(context).copyWith(
              color: AppColors.primaryText(context),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  // ── Chart Section ───────────────────────────────────────────────────────────

  Widget _buildChartSection(
    Map<String, double> expensesByCategory,
    List<ExpenseCategory> categories,
    double total,
    SettingsProvider settings,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: AppCard.container(context, radius: AppRadius.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              'expenseBreakdown'.tr(),
              style: AppText.cardTitle(
                context,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          // Chart body
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: RepaintBoundary(
              child: ExpenseSummaryChart(
                expensesByCategory: expensesByCategory,
                categories: categories,
                total: total,
                currency: settings.expensesCurrency,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Category Filter ─────────────────────────────────────────────────────────

  Widget _buildCategoryFilter(
    ExpensesProvider provider,
    Map<String, double> expensesByCategory,
  ) {
    final categories = provider.categories
        .where((c) => expensesByCategory.containsKey(c.id))
        .toList();

    if (categories.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          for (final (id, name) in [
            ('all', 'allExpenses'.tr()),
            ...categories.map((c) => (c.id, c.name)),
          ])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: AppFilterChip(
                key: ValueKey('expense-category-$id'),
                label: name,
                selected: _selectedCategoryId == id,
                onTap: () => setState(() => _selectedCategoryId = id),
              ),
            ),
        ],
      ),
    );
  }

  // ── Empty State ─────────────────────────────────────────────────────────────

  Widget _buildEmptyState(BuildContext context) => AppEmptyState(
    icon: CupertinoIcons.arrow_up_right,
    title: 'noExpenses'.tr(),
    subtitle: 'addFirstExpense'.tr(),
    ctaLabel: 'addExpense'.tr(),
    onCta: () => _navigateTo(context, const AddExpenseScreen()),
  );

  // ── Helpers ─────────────────────────────────────────────────────────────────

  Widget _expenseCard(
    BuildContext context,
    Expense expense,
    ExpensesProvider expProvider,
    WalletProvider walletProvider,
  ) => ExpenseCard(
    expense: expense,
    category: expProvider.getCategoryById(expense.categoryId),
    paymentMethod: _paymentMethodFor(expense, walletProvider.paymentMethods),
    onTap: () => _navigateTo(context, AddExpenseScreen(expense: expense)),
    onDelete: () => _confirmDelete(context, expense, expProvider),
  );

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.of(context).push(NoAnimationPageRoute(builder: (_) => screen));
  }

  void _confirmDelete(
    BuildContext context,
    Expense expense,
    ExpensesProvider provider,
  ) {
    showCupertinoDialog(
      useRootNavigator: false,
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: Text('deleteExpense'.tr()),
        content: Text('deleteExpenseConfirm'.tr()),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr()),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              provider.deleteExpense(expense.id);
              Navigator.pop(context);
            },
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
  }
}
