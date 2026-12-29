import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/money_context.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../models/payment_method.dart';
import '../../../providers/wallet_provider.dart';
import '../../settings/payment_methods_screen.dart';
import '../../settings/widgets/wallet_row.dart';

/// What all wallets hold together, then each of them. It opens the wallets
/// page; [compact] leaves out the wallets themselves.
class MoneyWallets extends StatelessWidget {
  const MoneyWallets({super.key, this.compact = false});

  final bool compact;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final settings = context.watchMoney();
    // Balances change without the wallets themselves changing.
    final wallets = context.watch<WalletProvider>();
    final methods = wallets.paymentMethods;
    double balance(PaymentMethod method) =>
        wallets.balanceFor(method, settings: settings);
    final total = methods.fold<double>(0, (sum, m) => sum + balance(m));
    void open() => Navigator.of(context).push(
      NoAnimationPageRoute<void>(builder: (_) => const PaymentMethodsScreen()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CupertinoButton(
          key: const ValueKey('money-wallets'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: open,
          child: SectionHeading(
            title: 'wallets'.tr(),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Text(
                  settings.formatMoney(total),
                  key: const ValueKey('money-total-wallet'),
                  textDirection: TextDirection.ltr,
                  style: AppText.body(context).copyWith(
                    color: total < 0 ? AppColors.danger(context) : null,
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 14,
                  color: AppColors.secondaryLabel(context),
                ),
              ],
            ),
          ),
        ),
        if (!compact)
          for (final (index, method) in methods.take(_shown).indexed)
            WalletRow(
              method: method,
              balance: balance(method),
              divider: index < methods.length - 1 && index < _shown - 1,
              onTap: open,
            ),
      ],
    );
  }
}
