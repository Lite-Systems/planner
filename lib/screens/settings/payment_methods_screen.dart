import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../core/utils/app_tokens.dart';
import '../../core/utils/form_route.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_list_section.dart';
import '../../core/widgets/app_ui.dart';
import '../../models/payment_method.dart';
import '../../providers/settings_provider.dart';
import '../../providers/wallet_provider.dart';
import '../more/more_page.dart';
import 'wallet_editor_screen.dart';
import 'widgets/wallet_row.dart';

/// The wallets: what they hold together, then each one.
class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});

  void _openEditor(BuildContext context, {PaymentMethod? method}) =>
      openForm<void>(context, WalletEditorScreen(method: method));

  @override
  Widget build(BuildContext context) {
    context.select<SettingsProvider, (bool, String, double, double)>(
      (s) => (s.hideAmounts, s.currency, s.usdToEgp, s.usdToSar),
    );
    final wallet = context.watch<WalletProvider>();
    final settings = context.read<SettingsProvider>();
    final balances = [
      for (final method in wallet.paymentMethods)
        (method, wallet.balanceFor(method, settings: settings)),
    ];
    final total = balances.fold<double>(0, (sum, entry) => sum + entry.$2);
    return MorePage(
      title: 'wallets'.tr(),
      showsAmounts: true,
      actions: [
        CupertinoButton(
          key: const ValueKey('add-wallet'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () => _openEditor(context),
          child: Icon(
            CupertinoIcons.add,
            size: 22,
            semanticLabel: 'addPaymentMethod'.tr(),
          ),
        ),
      ],
      child: balances.isEmpty
          ? Center(
              child: AppEmptyState(
                icon: CupertinoIcons.creditcard,
                title: 'noPaymentMethods'.tr(),
                ctaLabel: 'addPaymentMethod'.tr(),
                onCta: () => _openEditor(context),
              ),
            )
          : null,
      children: [
        AppBalance(
          label: 'total'.tr(),
          amount: settings.formatMoney(total),
          negative: total < 0,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppListSection(
          children: [
            for (final (method, balance) in balances)
              WalletRow(
                key: ValueKey('wallet-row-${method.id}'),
                method: method,
                balance: balance,
                showType: true,
                divider: false,
                onTap: () => _openEditor(context, method: method),
              ),
          ],
        ),
      ],
    );
  }
}
