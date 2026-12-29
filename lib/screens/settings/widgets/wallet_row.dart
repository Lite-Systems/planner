import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/utils/icon_utils.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../models/payment_method.dart';
import '../../../providers/settings_provider.dart';

/// A wallet with what it holds, in the app currency.
class WalletRow extends StatelessWidget {
  const WalletRow({
    super.key,
    required this.method,
    required this.balance,
    required this.onTap,
    this.divider = true,
    this.showType = false,
  });

  final PaymentMethod method;
  final double balance;
  final VoidCallback onTap;
  final bool divider;
  final bool showType;

  static String typeLabel(PaymentMethodType type) => switch (type) {
    PaymentMethodType.cash => 'cash'.tr(),
    PaymentMethodType.visa => 'visa'.tr(),
    PaymentMethodType.bank => 'bank'.tr(),
  };

  @override
  Widget build(BuildContext context) => AppRow(
    leading: AppRowIcon.fa(
      IconUtils.getIconData(method.icon),
      color: Color(method.color),
    ),
    title: method.name,
    subtitle: showType ? Text(typeLabel(method.type)) : null,
    trailing: Text(
      context.read<SettingsProvider>().formatMoney(balance),
      textDirection: TextDirection.ltr,
      style: AppText.body(context).copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: balance < 0 ? AppColors.danger(context) : null,
      ),
    ),
    stacks: true,
    divider: divider,
    onTap: onTap,
  );
}
