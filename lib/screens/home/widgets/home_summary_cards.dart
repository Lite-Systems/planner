import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../providers/expenses_provider.dart';
import '../../../providers/income_provider.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wallet_provider.dart';
import 'dashboard_style.dart';

class HomeSummaryCards extends StatelessWidget {
  const HomeSummaryCards({
    super.key,
    this.onWalletTap,
    this.onPendingTap,
    this.onIncomeTap,
    this.onBalanceTap,
  });
  final VoidCallback? onWalletTap;
  final VoidCallback? onPendingTap;
  final VoidCallback? onIncomeTap;
  final VoidCallback? onBalanceTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 900
          ? 4
          : constraints.maxWidth >= 280
          ? 2
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          SizedBox(
            width: width,
            child: Consumer2<WalletProvider, SettingsProvider>(
              builder: (_, wallet, settings, _) => _MetricCard(
                id: 'wallet',
                title: 'wallet'.tr(),
                subtitle: 'dashboardTotalValue'.tr(),
                amount: wallet.paymentMethods.fold(
                  0,
                  (sum, m) => sum + wallet.balanceFor(m, settings: settings),
                ),
                settings: settings,
                color: DashboardStyle.orange,
                icon: CupertinoIcons.creditcard_fill,
                onTap: onWalletTap,
              ),
            ),
          ),
          SizedBox(
            width: width,
            child: Consumer2<ProjectProvider, SettingsProvider>(
              builder: (_, projects, settings, _) {
                var pending = 0.0;
                for (final project in projects.projects) {
                  for (final task in projects.getTasks(project.id)) {
                    if (!task.isArchived && !task.isPaid) {
                      pending += settings.convert(task.cost, task.currency);
                    }
                  }
                }
                return _MetricCard(
                  id: 'pending',
                  title: 'pendingPayment'.tr(),
                  subtitle: 'dashboardAwaitingCollection'.tr(),
                  amount: pending,
                  settings: settings,
                  color: DashboardStyle.amber,
                  icon: CupertinoIcons.clock_fill,
                  onTap: onPendingTap,
                );
              },
            ),
          ),
          SizedBox(
            width: width,
            child: Consumer2<IncomeProvider, SettingsProvider>(
              builder: (_, income, settings, _) => _MetricCard(
                id: 'income',
                title: 'totalIncome'.tr(),
                subtitle: 'dashboardAllIncome'.tr(),
                amount: income.incomes.fold(
                  0,
                  (sum, e) => sum + settings.convert(e.amount, e.currency),
                ),
                settings: settings,
                color: DashboardStyle.emerald,
                icon: CupertinoIcons.arrow_down_left,
                onTap: onIncomeTap,
              ),
            ),
          ),
          SizedBox(
            width: width,
            child:
                Consumer3<IncomeProvider, ExpensesProvider, SettingsProvider>(
                  builder: (_, income, expenses, settings, _) {
                    final received = income.incomes.fold<double>(
                      0,
                      (sum, e) => sum + settings.convert(e.amount, e.currency),
                    );
                    final spent = expenses.expenses.fold<double>(
                      0,
                      (sum, e) => sum + settings.convert(e.amount, e.currency),
                    );
                    return _MetricCard(
                      id: 'balance',
                      title: 'netBalance'.tr(),
                      subtitle: 'dashboardIncomeLessExpenses'.tr(),
                      amount: received - spent,
                      settings: settings,
                      color: DashboardStyle.indigo,
                      icon: CupertinoIcons.chart_bar_alt_fill,
                      onTap: onBalanceTap,
                    );
                  },
                ),
          ),
        ],
      );
    },
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.settings,
    required this.color,
    required this.icon,
    this.onTap,
  });
  final String id;
  final String title;
  final String subtitle;
  final double amount;
  final SettingsProvider settings;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = DashboardStyle.dark(context);
    final accent = dark
        ? Color.lerp(color, CupertinoColors.white, 0.18)!
        : Color.lerp(color, CupertinoColors.black, 0.18)!;
    return DashboardHover(
      builder: (context, hovered) => CupertinoButton(
        key: ValueKey('dashboard-metric-$id'),
        padding: EdgeInsets.zero,
        onPressed: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 132),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                Color.alphaBlend(
                  color.withValues(alpha: dark ? 0.10 : 0.06),
                  DashboardStyle.surface(context),
                ),
                DashboardStyle.surface(context),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: color.withValues(
                alpha: hovered ? 0.5 : (dark ? 0.34 : 0.25),
              ),
            ),
            boxShadow: AppShadows.card(
              context,
              tint: color.withValues(alpha: dark ? 0.22 : 0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [
                          Color.lerp(color, CupertinoColors.white, 0.15)!,
                          color,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.30),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(icon, size: 16, color: CupertinoColors.white),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DashboardStyle.text(
                        context,
                        size: 12,
                        weight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_forward,
                    size: 13,
                    color: DashboardStyle.muted(
                      context,
                    ).withValues(alpha: hovered ? 1 : 0.6),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    settings.formatMoney(amount),
                    textDirection: TextDirection.ltr,
                    style:
                        DashboardStyle.text(
                          context,
                          size: 22,
                          weight: FontWeight.w800,
                          color: id == 'balance' && amount < 0
                              ? AppColors.danger
                              : DashboardStyle.label(context),
                        ).copyWith(
                          letterSpacing: -0.3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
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
      ),
    );
  }
}
