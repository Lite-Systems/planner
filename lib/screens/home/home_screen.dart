import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_layout.dart';
import '../../core/utils/app_tokens.dart';
import '../../core/utils/no_animation_route.dart';
import '../../core/utils/timer_ticker.dart';
import '../../core/utils/app_colors.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/payment_method.dart';
import '../../models/project.dart';
import '../../models/project_task.dart';
import '../../providers/expenses_provider.dart';
import '../../providers/income_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/wallet_provider.dart';
import '../expenses/add_expense_screen.dart';
import '../expenses/expenses_screen.dart';
import '../income/add_income_screen.dart';
import '../income/income_screen.dart';
import '../projects/screens/project_detail_screen.dart';
import '../projects/screens/projects_screen.dart';
import '../projects/widgets/project_dialog.dart';
import '../settings/payment_methods_screen.dart';
import '../settings/settings_screen.dart';
import '../shell/app_shell.dart';
import '../todos/todos_screen.dart';
import 'widgets/cash_flow_chart.dart';
import 'widgets/dashboard_style.dart';
import 'widgets/home_summary_cards.dart';
import 'widgets/morning_brief_card.dart';
import 'widgets/sticky_notes_section.dart';
import 'widgets/usd_rate_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _open(AppSection section) {
    if (section == AppSection.home) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    final page = switch (section) {
      AppSection.home => const SizedBox.shrink(),
      AppSection.projects => const ProjectsScreen(),
      AppSection.todos => const TodosScreen(),
      AppSection.income => const IncomeScreen(),
      AppSection.expenses => const ExpensesScreen(),
      AppSection.settings => const SettingsScreen(),
    };
    AppShellScope.open(context, section, page);
  }

  void _openWallets() => Navigator.of(
    context,
  ).push(NoAnimationPageRoute(builder: (_) => const PaymentMethodsScreen()));
  void _openProject(Project project) => Navigator.of(context).push(
    NoAnimationPageRoute(builder: (_) => ProjectDetailScreen(project: project)),
  );

  @override
  Widget build(BuildContext context) {
    final flags = context.select<SettingsProvider, (bool, bool, bool)>(
      (s) => (s.hideAmounts, s.isExpensesEnabled, s.isTodosEnabled),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Use the available pane width, not a fixed device-size assumption.
        final wide = constraints.maxWidth >= AppLayout.mediumMax;
        final gutter = constraints.maxWidth >= 700 ? 28.0 : 16.0;
        final progress = _TaskProgressCard(
          onTap: () => _open(flags.$3 ? AppSection.todos : AppSection.projects),
        );
        final income = _IncomePreview(onSeeAll: () => _open(AppSection.income));
        final expenses = _ExpensesPreview(
          onSeeAll: () => _open(AppSection.expenses),
        );
        final wallets = _WalletsSection(onSeeAll: _openWallets);
        final hero = _WelcomeHeader(
          expensesEnabled: flags.$2,
          onNewProject: () => ProjectDialog.show(context),
          onAddIncome: () => Navigator.of(
            context,
          ).push(NoAnimationPageRoute(builder: (_) => const AddIncomeScreen())),
          onAddExpense: () => Navigator.of(context).push(
            NoAnimationPageRoute(builder: (_) => const AddExpenseScreen()),
          ),
        );

        return CupertinoPageScaffold(
          backgroundColor: DashboardStyle.background(context),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    key: const PageStorageKey('dashboard-scroll'),
                    controller: _scrollController,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          gutter,
                          gutter >= 28 ? 24 : 16,
                          gutter,
                          32,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1440),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (wide && !flags.$1)
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(flex: 7, child: hero),
                                        const SizedBox(width: 24),
                                        const Expanded(
                                          flex: 5,
                                          child: UsdRateWidget(),
                                        ),
                                      ],
                                    )
                                  else ...[
                                    hero,
                                    if (!flags.$1) ...[
                                      const SizedBox(height: AppSpacing.lg),
                                      const UsdRateWidget(),
                                    ],
                                  ],
                                  MorningBriefCard(
                                    onOpenProject: _openProject,
                                    onSeeAll: () => _open(
                                      flags.$3
                                          ? AppSection.todos
                                          : AppSection.projects,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxl),
                                  _SectionHeading(
                                    title: 'dashboardFinancialOverview'.tr(),
                                    subtitle: 'dashboardAutoUpdated'.tr(),
                                    icon: CupertinoIcons.chart_pie,
                                  ),
                                  const SizedBox(height: 12),
                                  HomeSummaryCards(
                                    onWalletTap: _openWallets,
                                    onPendingTap: () =>
                                        _open(AppSection.projects),
                                    onIncomeTap: () => _open(AppSection.income),
                                    onBalanceTap: () => _open(
                                      flags.$2
                                          ? AppSection.expenses
                                          : AppSection.income,
                                    ),
                                  ),
                                  if (!flags.$1)
                                    CashFlowChart(expensesEnabled: flags.$2),
                                  const SizedBox(height: AppSpacing.xxl),
                                  const StickyNotesSection(),
                                  const SizedBox(height: AppSpacing.xxl),
                                  if (wide)
                                    Row(
                                      key: const ValueKey(
                                        'dashboard-wide-columns',
                                      ),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          flex: 7,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              income,
                                              if (flags.$2) ...[
                                                const SizedBox(
                                                  height: AppSpacing.xxl,
                                                ),
                                                expenses,
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 24),
                                        Expanded(
                                          flex: 5,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              progress,
                                              const SizedBox(height: 24),
                                              wallets,
                                            ],
                                          ),
                                        ),
                                      ],
                                    )
                                  else ...[
                                    progress,
                                    const SizedBox(height: AppSpacing.xxl),
                                    income,
                                    if (flags.$2) ...[
                                      const SizedBox(height: AppSpacing.xxl),
                                      expenses,
                                    ],
                                    const SizedBox(height: AppSpacing.xxl),
                                    wallets,
                                  ],
                                  _ActiveTimersSection(
                                    onOpenProject: _openProject,
                                    onSeeAll: () => _open(
                                      flags.$3
                                          ? AppSection.todos
                                          : AppSection.projects,
                                    ),
                                  ),
                                  _RecentProjectsSection(
                                    onOpenProject: _openProject,
                                    onSeeAll: () => _open(AppSection.projects),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader({
    required this.expensesEnabled,
    required this.onNewProject,
    required this.onAddIncome,
    required this.onAddExpense,
  });

  final bool expensesEnabled;
  final VoidCallback onNewProject;
  final VoidCallback onAddIncome;
  final VoidCallback onAddExpense;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'goodMorning'.tr();
    if (hour < 18) return 'goodAfternoon'.tr();
    return 'goodEvening'.tr();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 520;
      final dark = DashboardStyle.dark(context);
      final today = DateFormat.yMMMMEEEEd(
        context.locale.toString(),
      ).format(DateTime.now());

      final statusPill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: DashboardStyle.emerald.withValues(alpha: 0.10),
          border: Border.all(
            color: DashboardStyle.emerald.withValues(alpha: 0.25),
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: DashboardStyle.emerald,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'dashboardLocalWorkspace'.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardStyle.text(
                  context,
                  size: 10,
                  weight: FontWeight.w700,
                  color: dark
                      ? const Color(0xFF34D399)
                      : const Color(0xFF047857),
                ),
              ),
            ),
          ],
        ),
      );

      final actions = <Widget>[
        _QuickAction(
          icon: CupertinoIcons.briefcase_fill,
          label: 'addProject'.tr(),
          color: DashboardStyle.orange,
          primary: true,
          onTap: onNewProject,
        ),
        _QuickAction(
          icon: CupertinoIcons.arrow_down_left,
          label: 'addIncome'.tr(),
          color: DashboardStyle.emerald,
          onTap: onAddIncome,
        ),
        if (expensesEnabled)
          _QuickAction(
            icon: CupertinoIcons.arrow_up_right,
            label: 'addExpense'.tr(),
            color: DashboardStyle.amber,
            onTap: onAddExpense,
          ),
      ];

      return Container(
        key: const ValueKey('dashboard-hero'),
        padding: EdgeInsets.all(compact ? 18 : 22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              Color.alphaBlend(
                DashboardStyle.orange.withValues(alpha: dark ? 0.16 : 0.10),
                DashboardStyle.surface(context),
              ),
              DashboardStyle.surface(context),
            ],
          ),
          borderRadius: BorderRadius.circular(AppRadius.xxl),
          border: Border.all(
            color: DashboardStyle.orange.withValues(alpha: dark ? 0.28 : 0.18),
          ),
          boxShadow: AppShadows.card(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    today,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardStyle.text(
                      context,
                      size: 12,
                      weight: FontWeight.w600,
                      color: DashboardStyle.muted(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: statusPill),
              ],
            ),
            SizedBox(height: compact ? 12 : 14),
            Text(
              _greeting(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: DashboardStyle.text(
                context,
                size: compact ? 22 : 27,
                weight: FontWeight.w800,
              ).copyWith(letterSpacing: -0.3, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              'dashboardOverview'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashboardStyle.text(
                context,
                size: 13,
                color: DashboardStyle.muted(context),
              ),
            ),
            SizedBox(height: compact ? 16 : 20),
            // Quick actions: equal-width row while they fit, wrapping on
            // very narrow phones or large accessibility text.
            LayoutBuilder(
              builder: (context, box) {
                final perItem = box.maxWidth / actions.length;
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                // Wide: icon beside label. Phones: icon above label so
                // three actions still fit on one row. Tiny widths or large
                // accessibility text: one action per line.
                final stacked = perItem < 150 * textScale;
                if (perItem < 84 * textScale) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        actions[i],
                      ],
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < actions.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _QuickActionScope(
                          stacked: stacked,
                          child: actions[i],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      );
    },
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => DashboardHover(
    dimOpacity: 0.85,
    builder: (context, hovered) => CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          minHeight: _QuickActionScope.stackedOf(context)
              ? 72 * MediaQuery.textScalerOf(context).scale(1)
              : 44,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: primary ? color : DashboardStyle.surface(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: primary ? color : DashboardStyle.border(context),
          ),
          boxShadow: primary
              ? AppShadows.hero(context, color, alpha: 0.25)
              : null,
        ),
        child: Builder(
          builder: (context) {
            final stacked = _QuickActionScope.stackedOf(context);
            final iconWidget = Icon(
              icon,
              size: stacked ? 17 : 15,
              color: primary ? CupertinoColors.white : color,
            );
            final text = Text(
              label,
              maxLines: stacked ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: DashboardStyle.text(
                context,
                size: stacked ? 11 : 12,
                weight: FontWeight.w700,
                color: primary ? CupertinoColors.white : null,
              ).copyWith(height: 1.2),
            );
            if (stacked) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [iconWidget, const SizedBox(height: 6), text],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                iconWidget,
                const SizedBox(width: 6),
                Flexible(child: text),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _QuickActionScope extends InheritedWidget {
  const _QuickActionScope({required this.stacked, required super.child});

  final bool stacked;

  static bool stackedOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_QuickActionScope>()
          ?.stacked ??
      false;

  @override
  bool updateShouldNotify(_QuickActionScope old) => old.stacked != stacked;
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    this.subtitle,
    this.onSeeAll,
    this.amount,
    this.color,
    this.icon,
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;
  final String? amount;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        AppIconTile(
          icon: icon!,
          color: color ?? DashboardStyle.orange,
          size: 30,
          iconSize: 15,
        ),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashboardStyle.text(
                context,
                size: 16,
                weight: FontWeight.w800,
              ),
            ),
            if (amount != null) ...[
              const SizedBox(height: 3),
              Text(
                amount!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: DashboardStyle.text(
                  context,
                  size: 12,
                  weight: FontWeight.w700,
                  color: color,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(width: 12),
      if (onSeeAll != null)
        DashboardHover(
          builder: (context, hovered) => CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            minimumSize: const Size(44, 34),
            color: hovered
                ? DashboardStyle.orange.withValues(alpha: 0.16)
                : DashboardStyle.orange.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            onPressed: onSeeAll,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'viewAll'.tr(),
                  style: DashboardStyle.text(
                    context,
                    size: 12,
                    weight: FontWeight.w700,
                    color: DashboardStyle.orange,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(
                  CupertinoIcons.chevron_forward,
                  size: 12,
                  color: DashboardStyle.orange,
                ),
              ],
            ),
          ),
        )
      else if (subtitle != null)
        Flexible(
          child: Text(
            subtitle!,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: DashboardStyle.text(
              context,
              size: 10,
              color: DashboardStyle.muted(context),
            ),
          ),
        ),
    ],
  );
}

class _TaskProgressCard extends StatelessWidget {
  const _TaskProgressCard({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(
    BuildContext context,
  ) => Selector<ProjectProvider, (int, int, int, int)>(
    selector: (_, p) => (
      p.totalTasksCount,
      p.completedTasksCount,
      p.pendingTasksCount,
      p.inProgressTasksCount,
    ),
    builder: (context, stats, _) {
      final progress = stats.$1 == 0
          ? 0.0
          : (stats.$2 / stats.$1).clamp(0.0, 1.0);
      final percent = '${(progress * 100).round()}%';
      final ring = Semantics(
        label: 'tasksProgress'.tr(),
        value: percent,
        child: AppProgressRing(
          value: progress,
          size: 92,
          stroke: 10,
          color: progress >= 1 ? DashboardStyle.emerald : DashboardStyle.orange,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                percent,
                style: DashboardStyle.text(
                  context,
                  size: 20,
                  weight: FontWeight.w800,
                ),
              ),
              Text(
                'completedLabel'.tr(),
                maxLines: 1,
                style: DashboardStyle.text(
                  context,
                  size: 9,
                  color: DashboardStyle.muted(context),
                ),
              ),
            ],
          ),
        ),
      );
      final legend = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _legendRow(
            context,
            'workingOn'.tr(),
            stats.$4,
            stats.$1,
            AppColors.info,
          ),
          const SizedBox(height: 10),
          _legendRow(
            context,
            'pending'.tr(),
            stats.$3,
            stats.$1,
            DashboardStyle.amber,
          ),
          const SizedBox(height: 10),
          _legendRow(
            context,
            'done'.tr(),
            stats.$2,
            stats.$1,
            DashboardStyle.emerald,
          ),
        ],
      );
      return DashboardPanel(
        key: const ValueKey('dashboard-progress'),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const AppIconTile(
                  icon: CupertinoIcons.checkmark_seal_fill,
                  color: DashboardStyle.orange,
                  size: 30,
                  iconSize: 15,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'tasksProgress'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashboardStyle.text(
                          context,
                          size: 16,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '\u2066${stats.$2} / ${stats.$1}\u2069 ${'tasksCompleted'.tr()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DashboardStyle.text(
                          context,
                          size: 11,
                          color: DashboardStyle.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, box) => box.maxWidth < 260
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: ring),
                        const SizedBox(height: 16),
                        legend,
                      ],
                    )
                  : Row(
                      children: [
                        ring,
                        const SizedBox(width: 20),
                        Expanded(child: legend),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: const Size(44, 40),
              color: DashboardStyle.elevated(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              onPressed: onTap,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      'dashboardViewTasks'.tr(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardStyle.text(
                        context,
                        size: 12,
                        weight: FontWeight.w700,
                        color: DashboardStyle.orange,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    CupertinoIcons.chevron_forward,
                    size: 12,
                    color: DashboardStyle.orange,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _legendRow(
    BuildContext context,
    String label,
    int value,
    int total,
    Color color,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashboardStyle.text(
                context,
                size: 12,
                color: DashboardStyle.muted(context),
              ),
            ),
          ),
          Text(
            '$value',
            style: DashboardStyle.text(
              context,
              size: 13,
              weight: FontWeight.w800,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
      const SizedBox(height: 5),
      AppProgressBar(
        value: total == 0 ? 0 : value / total,
        height: 4,
        color: color,
      ),
    ],
  );
}

/// Groups a few rows into one elevated panel separated by hairlines —
/// reads as a single list instead of a stack of loose cards.
class _GroupedPanel extends StatelessWidget {
  const _GroupedPanel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DashboardPanel(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const AppDivider(indent: 62),
          children[i],
        ],
      ],
    ),
  );
}

class _IncomePreview extends StatelessWidget {
  const _IncomePreview({required this.onSeeAll});
  final VoidCallback onSeeAll;
  @override
  Widget build(
    BuildContext context,
  ) => Consumer2<IncomeProvider, SettingsProvider>(
    builder: (context, income, settings, _) {
      final total = income.incomes.fold<double>(
        0,
        (sum, e) => sum + settings.convert(e.amount, e.currency),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(
            title: 'recentIncome'.tr(),
            amount: settings.formatMoney(total),
            color: DashboardStyle.emerald,
            icon: CupertinoIcons.arrow_down_left,
            onSeeAll: onSeeAll,
          ),
          const SizedBox(height: 12),
          if (income.incomes.isEmpty)
            _EmptyState(
              icon: CupertinoIcons.arrow_down_left,
              label: 'noIncome'.tr(),
              onTap: onSeeAll,
            )
          else
            _GroupedPanel(
              children: [
                for (final entry in income.recentIncomes(3))
                  _TransactionRow(
                    title: entry.title,
                    subtitle:
                        '${income.getCategoryById(entry.categoryId)?.name ?? 'other'.tr()} • ${DateFormat.MMMd(context.locale.toString()).format(entry.date)}',
                    amount: settings.hideAmounts
                        ? settings.formatMoney(entry.amount, entry.currency)
                        : '+${settings.formatMoney(entry.amount, entry.currency)}',
                    icon: entry.taskId == null
                        ? CupertinoIcons.arrow_down_left
                        : CupertinoIcons.briefcase,
                    color: DashboardStyle.emerald,
                    onTap: () => Navigator.of(context).push(
                      NoAnimationPageRoute(
                        builder: (_) => AddIncomeScreen(income: entry),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

class _ExpensesPreview extends StatelessWidget {
  const _ExpensesPreview({required this.onSeeAll});
  final VoidCallback onSeeAll;
  @override
  Widget build(
    BuildContext context,
  ) => Consumer2<ExpensesProvider, SettingsProvider>(
    builder: (context, expenses, settings, _) {
      final total = expenses.expenses.fold<double>(
        0,
        (sum, e) =>
            sum +
            settings.convert(e.amount, e.currency, settings.expensesCurrency),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(
            title: 'recentExpenses'.tr(),
            amount: settings.formatMoney(total, settings.expensesCurrency),
            color: DashboardStyle.orange,
            icon: CupertinoIcons.arrow_up_right,
            onSeeAll: onSeeAll,
          ),
          const SizedBox(height: 12),
          if (expenses.expenses.isEmpty)
            _EmptyState(
              icon: CupertinoIcons.arrow_up_right,
              label: 'noExpenses'.tr(),
              onTap: onSeeAll,
            )
          else
            _GroupedPanel(
              children: [
                for (final entry in expenses.recentExpenses(3))
                  _TransactionRow(
                    title: entry.title,
                    subtitle:
                        '${expenses.getCategoryById(entry.categoryId)?.name ?? 'other'.tr()} • ${DateFormat.MMMd(context.locale.toString()).format(entry.date)}',
                    amount: settings.hideAmounts
                        ? settings.formatMoney(entry.amount, entry.currency)
                        : '−${settings.formatMoney(entry.amount, entry.currency)}',
                    icon: CupertinoIcons.arrow_up_right,
                    color: DashboardStyle.orange,
                    onTap: () => Navigator.of(context).push(
                      NoAnimationPageRoute(
                        builder: (_) => AddExpenseScreen(expense: entry),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
    },
  );
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final String amount;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => DashboardHover(
    builder: (context, hovered) => CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              AppIconTile(icon: icon, color: color, size: 36, iconSize: 16),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardStyle.text(
                        context,
                        size: 13,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardStyle.text(
                        context,
                        size: 11,
                        color: DashboardStyle.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.36,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    textDirection: TextDirection.ltr,
                    style:
                        DashboardStyle.text(
                          context,
                          size: 13,
                          weight: FontWeight.w800,
                          color: color,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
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

class _WalletsSection extends StatelessWidget {
  const _WalletsSection({required this.onSeeAll});
  final VoidCallback onSeeAll;
  @override
  Widget build(BuildContext context) =>
      Consumer2<WalletProvider, SettingsProvider>(
        builder: (context, wallet, settings, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeading(
              title: 'dashboardYourWallets'.tr(),
              icon: CupertinoIcons.creditcard,
              color: AppColors.accent,
              onSeeAll: onSeeAll,
            ),
            const SizedBox(height: 12),
            if (wallet.paymentMethods.isEmpty)
              _EmptyState(
                icon: CupertinoIcons.creditcard,
                label: 'dashboardNoWallets'.tr(),
                onTap: onSeeAll,
              )
            else
              _GroupedPanel(
                children: [
                  for (final method in wallet.paymentMethods.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          AppIconTile(
                            icon: switch (method.type) {
                              PaymentMethodType.cash =>
                                CupertinoIcons.money_dollar_circle,
                              PaymentMethodType.bank =>
                                CupertinoIcons.building_2_fill,
                              _ => CupertinoIcons.creditcard_fill,
                            },
                            color: Color(method.color),
                            size: 36,
                            iconSize: 17,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              method.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DashboardStyle.text(
                                context,
                                size: 13,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              settings.formatMoney(
                                wallet.balanceFor(method, settings: settings),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style:
                                  DashboardStyle.text(
                                    context,
                                    size: 13,
                                    weight: FontWeight.w800,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      );
}

class _ActiveTimersSection extends StatelessWidget {
  const _ActiveTimersSection({
    required this.onOpenProject,
    required this.onSeeAll,
  });
  final ValueChanged<Project> onOpenProject;
  final VoidCallback onSeeAll;
  @override
  Widget build(BuildContext context) => Consumer<ProjectProvider>(
    builder: (context, projects, _) {
      final active = projects.projects
          .expand((p) => projects.getTasks(p.id))
          .where((t) => t.isTimerRunning && !t.isArchived)
          .toList();
      if (active.isEmpty) return const SizedBox.shrink();
      final byId = {
        for (final project in projects.projects) project.id: project,
      };
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionHeading(
              title: 'activeTimers'.tr(),
              icon: CupertinoIcons.timer,
              onSeeAll: onSeeAll,
            ),
            const SizedBox(height: 12),
            _GroupedPanel(
              children: [
                for (final task in active.take(3))
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      14,
                      10,
                      8,
                      10,
                    ),
                    child: Row(
                      children: [
                        const _PulsingDot(),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: byId[task.projectId] == null
                                ? null
                                : () => onOpenProject(byId[task.projectId]!),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DashboardStyle.text(
                                    context,
                                    size: 13,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                if (byId[task.projectId] != null) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    byId[task.projectId]!.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DashboardStyle.text(
                                      context,
                                      size: 11,
                                      color: DashboardStyle.muted(context),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: DashboardStyle.orange.withValues(
                              alpha: 0.10,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 76),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _ElapsedTimer(
                                key: ValueKey(task.id),
                                task: task,
                              ),
                            ),
                          ),
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(40, 40),
                          onPressed: () =>
                              projects.toggleTaskTimer(task.id, task.projectId),
                          child: Icon(
                            CupertinoIcons.pause_circle_fill,
                            size: 28,
                            color: DashboardStyle.orange,
                            semanticLabel: 'dashboardPauseTimer'.tr(),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Static "live" indicator for running timers (no repeating animation, so it
/// costs nothing while the dashboard is idle).
class _PulsingDot extends StatelessWidget {
  const _PulsingDot();

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: DashboardStyle.orange.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Center(
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: DashboardStyle.orange,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: DashboardStyle.orange.withValues(alpha: 0.45),
              blurRadius: 6,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ElapsedTimer extends StatefulWidget {
  const _ElapsedTimer({super.key, required this.task});
  final ProjectTask task;
  @override
  State<_ElapsedTimer> createState() => _ElapsedTimerState();
}

class _ElapsedTimerState extends State<_ElapsedTimer> {
  @override
  void initState() {
    super.initState();
    TimerTicker.instance.acquire();
  }

  @override
  void dispose() {
    TimerTicker.instance.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: TimerTicker.instance.tick,
    builder: (context, _, _) {
      var seconds = widget.task.timeSpentInSeconds;
      if (widget.task.lastStartTime != null) {
        seconds += DateTime.now()
            .difference(widget.task.lastStartTime!)
            .inSeconds;
      }
      if (seconds < 0) seconds = 0;
      final label =
          '${(seconds ~/ 3600).toString().padLeft(2, '0')}:${(seconds ~/ 60 % 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
      return Text(
        label,
        textDirection: TextDirection.ltr,
        style: DashboardStyle.text(
          context,
          size: 12,
          weight: FontWeight.w800,
          color: DashboardStyle.orange,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      );
    },
  );
}

class _RecentProjectsSection extends StatelessWidget {
  const _RecentProjectsSection({
    required this.onOpenProject,
    required this.onSeeAll,
  });
  final ValueChanged<Project> onOpenProject;
  final VoidCallback onSeeAll;
  @override
  Widget build(BuildContext context) => Consumer<ProjectProvider>(
    builder: (context, projects, _) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(
            title: 'recentProjects'.tr(),
            icon: CupertinoIcons.briefcase,
            onSeeAll: onSeeAll,
          ),
          const SizedBox(height: 12),
          if (projects.projects.isEmpty)
            _EmptyState(
              icon: CupertinoIcons.briefcase,
              label: 'noProjectsYet'.tr(),
              onTap: onSeeAll,
            )
          else
            LayoutBuilder(
              builder: (context, box) {
                // Two columns of project tiles on tablets/desktop, a single
                // grouped list on phones.
                final columns = box.maxWidth >= 720 ? 3 : 1;
                final items = [
                  for (final project in projects.projects.take(3))
                    _RecentProjectTile(
                      project: project,
                      tasks: projects
                          .getTasks(project.id)
                          .where((t) => !t.isArchived)
                          .toList(),
                      onTap: () => onOpenProject(project),
                      boxed: columns > 1,
                    ),
                ];
                if (columns == 1) return _GroupedPanel(children: items);
                final width = (box.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in items)
                      SizedBox(width: width, child: item),
                  ],
                );
              },
            ),
        ],
      ),
    ),
  );
}

class _RecentProjectTile extends StatelessWidget {
  const _RecentProjectTile({
    required this.project,
    required this.tasks,
    required this.onTap,
    required this.boxed,
  });

  final Project project;
  final List<ProjectTask> tasks;
  final VoidCallback onTap;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final done = tasks.where((t) => t.isDone).length;
    final progress = tasks.isEmpty ? 0.0 : done / tasks.length;
    final content = Padding(
      padding: EdgeInsets.all(boxed ? 16 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIconTile(
                icon: CupertinoIcons.briefcase_fill,
                color: DashboardStyle.orange,
                size: 36,
                iconSize: 16,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardStyle.text(
                        context,
                        size: 13,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      project.customer?.isNotEmpty == true
                          ? project.customer!
                          : '\u2066$done / ${tasks.length}\u2069 ${'tasks'.tr()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardStyle.text(
                        context,
                        size: 11,
                        color: DashboardStyle.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(progress * 100).round()}%',
                style: DashboardStyle.text(
                  context,
                  size: 12,
                  weight: FontWeight.w800,
                  color: progress >= 1
                      ? DashboardStyle.emerald
                      : DashboardStyle.orange,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_forward,
                size: 14,
                color: DashboardStyle.muted(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppProgressBar(value: progress, height: 5),
        ],
      ),
    );
    return DashboardHover(
      builder: (context, hovered) => CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: onTap,
        child: boxed
            ? DashboardPanel(padding: EdgeInsets.zero, child: content)
            : content,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => DashboardHover(
    builder: (context, hovered) => CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: DashboardPanel(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.lg,
          horizontal: AppSpacing.md,
        ),
        child: AppEmptyState(icon: icon, title: label, compact: true),
      ),
    ),
  );
}
