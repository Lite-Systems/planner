import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/widgets/app_empty_state.dart';
import 'package:planner/core/widgets/app_navigation_bar.dart';
import 'package:planner/core/utils/app_layout.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/utils/icon_utils.dart';
import '../../core/utils/no_animation_route.dart';
import '../../providers/settings_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../models/payment_method.dart';
import 'wallet_editor_screen.dart';

class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});

  static String _typeLabel(PaymentMethodType type) => switch (type) {
    PaymentMethodType.cash => 'cash'.tr(),
    PaymentMethodType.visa => 'visa'.tr(),
    PaymentMethodType.bank => 'bank'.tr(),
  };

  void _openEditor(BuildContext context, {PaymentMethod? method}) {
    Navigator.of(context).push(
      NoAnimationPageRoute(
        builder: (_) => WalletEditorScreen(method: method),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.select<SettingsProvider, (bool, String, double, double)>(
      (s) => (s.hideAmounts, s.currency, s.usdToEgp, s.usdToSar),
    );
    final methods = context.select<WalletProvider, List<PaymentMethod>>(
      (w) => w.paymentMethods,
    );
    final settings = context.read<SettingsProvider>();
    final wallet = context.read<WalletProvider>();
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        middle: Text('paymentMethods'.tr()),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupertinoButton(
              key: const ValueKey('add-wallet'),
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () => _openEditor(context),
              child: Icon(
                CupertinoIcons.add,
                size: 24,
                semanticLabel: 'addPaymentMethod'.tr(),
              ),
            ),
            const AppPrivacyButton(),
          ],
        ),
      ),
      child: SafeArea(
        child: AppLayout.constrain(
          methods.isEmpty
              ? Center(
                  child: AppEmptyState(
                    icon: CupertinoIcons.creditcard,
                    title: 'noPaymentMethods'.tr(),
                    ctaLabel: 'addPaymentMethod'.tr(),
                    onCta: () => _openEditor(context),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'balance'.tr(),
                            style: AppText.caption(context),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            settings.formatMoney(
                              methods.fold<double>(
                                0,
                                (sum, m) =>
                                    sum +
                                    wallet.balanceFor(m, settings: settings),
                              ),
                            ),
                            style: AppText.amount(
                              context,
                              AppColors.label.resolveFrom(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final method in methods)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Container(
                          decoration: AppCard.container(context),
                          child: CupertinoListTile(
                            key: ValueKey('wallet-row-${method.id}'),
                            onTap: () => _openEditor(context, method: method),
                            leading: _WalletIcon(method: method),
                            title: Text(method.name),
                            subtitle: Text(_typeLabel(method.type)),
                            trailing: Text(
                              settings.formatMoney(
                                wallet.balanceFor(method, settings: settings),
                              ),
                              style: AppText.body(context),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
          maxWidth: 760,
        ),
      ),
    );
  }
}

class _WalletIcon extends StatelessWidget {
  const _WalletIcon({required this.method});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    final color = Color(method.color);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Center(
        child: FaIcon(
          IconUtils.getIconData(method.icon),
          size: 18,
          color: color,
        ),
      ),
    );
  }
}