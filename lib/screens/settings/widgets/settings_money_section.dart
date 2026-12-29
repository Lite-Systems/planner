import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

class SettingsMoneySection extends StatelessWidget {
  const SettingsMoneySection({super.key});

  @override
  Widget build(BuildContext context) {
    final currency = context.select<SettingsProvider, String>((s) => s.currency);
    final expensesCurrency = context.select<SettingsProvider, String>(
      (s) => s.expensesCurrency,
    );
    final hourCost = context.select<SettingsProvider, double>((s) => s.hourCost);
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      header: settingsSectionHeader(context, 'settingsMoney'),
      margin: const EdgeInsets.all(AppSpacing.sm),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.sm,
            horizontal: AppSpacing.lg,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              Text('currency'.tr(), style: AppText.body(context)),
              _CurrencySegmented(
                groupValue: currency,
                codes: const ['EGP', 'USD', 'SAR'],
                onChanged: settings.setCurrency,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('expensesCurrency'.tr(), style: AppText.body(context)),
                    const SizedBox(height: 2),
                    Text(
                      'expensesCurrencySubtitle'.tr(),
                      style: AppText.caption(context),
                    ),
                  ],
                ),
              ),
              _CurrencySegmented(
                groupValue: expensesCurrency,
                codes: const ['USD', 'EGP', 'SAR'],
                onChanged: settings.setExpensesCurrency,
              ),
            ],
          ),
        ),
        CupertinoListTile(
          title: Text('hourCost'.tr()),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(settings.formatMoney(hourCost)),
              const SizedBox(width: AppSpacing.sm),
              const CupertinoListTileChevron(),
            ],
          ),
          onTap: () => _editHourCost(context, hourCost),
        ),
      ],
    );
  }

  void _editHourCost(BuildContext context, double hourCost) {
    final settings = context.read<SettingsProvider>();
    final controller = TextEditingController(text: hourCost.toString());
    showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: Text('editHourCost'.tr()),
        content: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: CupertinoTextField(
            decoration: AppCard.container(context, radius: AppRadius.md),
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholder: 'enterHourCost'.tr(),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          CupertinoDialogAction(
            child: Text('save'.tr()),
            onPressed: () {
              settings.setHourCost(double.tryParse(controller.text) ?? 0);
              Navigator.pop(dialogContext);
            },
          ),
        ],
      ),
    );
  }
}

class _CurrencySegmented extends StatelessWidget {
  const _CurrencySegmented({
    required this.groupValue,
    required this.codes,
    required this.onChanged,
  });

  final String groupValue;
  final List<String> codes;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return CupertinoSlidingSegmentedControl<String>(
      backgroundColor: AppColors.elevatedBackground(context),
      thumbColor: AppColors.cardBackground(context),
      groupValue: groupValue,
      children: {
        for (final code in codes)
          code: Text(
            code.tr(),
            style: AppText.body(context).copyWith(
              color: groupValue == code
                  ? AppColors.label.resolveFrom(context)
                  : AppColors.secondaryLabel(context),
              fontWeight: groupValue == code
                  ? FontWeight.bold
                  : FontWeight.normal,
            ),
          ),
      },
      onValueChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}