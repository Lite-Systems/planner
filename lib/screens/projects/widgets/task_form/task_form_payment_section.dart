import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Divider;
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:provider/provider.dart';

/// Paid toggle and wallet picker for the task editor payment fold.
class TaskFormPaymentSection extends StatelessWidget {
  const TaskFormPaymentSection({
    super.key,
    required this.sectionKey,
    required this.isPaid,
    required this.paymentError,
    required this.selectedPaymentMethodId,
    required this.onPaidChanged,
    required this.onMethodSelected,
  });

  final Key sectionKey;
  final bool isPaid;
  final String? paymentError;
  final String? selectedPaymentMethodId;
  final ValueChanged<bool> onPaidChanged;
  final ValueChanged<String> onMethodSelected;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: sectionKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('isPaid'.tr(), style: AppText.body(context)),
              CupertinoSwitch(
                activeTrackColor: AppColors.primary,
                value: isPaid,
                onChanged: onPaidChanged,
              ),
            ],
          ),
          if (paymentError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                paymentError!,
                style: AppText.caption(context).copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          if (isPaid) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: const Divider(height: 1),
            ),
            Selector<WalletProvider, List<PaymentMethod>>(
              selector: (_, w) => w.paymentMethods,
              builder: (context, methods, _) {
                final method = methods
                    .where((m) => m.id == selectedPaymentMethodId)
                    .firstOrNull;

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('paymentMethod'.tr(), style: AppText.body(context)),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                      onPressed: () {
                        showCupertinoModalPopup(
                          useRootNavigator: false,
                          context: context,
                          builder: (context) => CupertinoActionSheet(
                            title: Text('selectPaymentMethod'.tr()),
                            actions: methods.map((m) {
                              return CupertinoActionSheetAction(
                                onPressed: () {
                                  onMethodSelected(m.id);
                                  Navigator.pop(context);
                                },
                                child: Text(m.name),
                              );
                            }).toList(),
                            cancelButton: CupertinoActionSheetAction(
                              onPressed: () => Navigator.pop(context),
                              child: Text('cancel'.tr()),
                            ),
                          ),
                        );
                      },
                      child: Text(
                        method?.name ?? 'select'.tr(),
                        style: AppText.body(context).copyWith(
                          color: AppColors.primaryText(context),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}