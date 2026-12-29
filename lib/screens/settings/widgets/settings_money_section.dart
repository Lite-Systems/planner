import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'setting_choice.dart';
import '../../../core/widgets/app_alert.dart';

class SettingsMoneySection extends StatelessWidget {
  const SettingsMoneySection({super.key});

  static const _codes = ['EGP', 'USD', 'SAR'];

  @override
  Widget build(BuildContext context) {
    final currency = context.select<SettingsProvider, String>(
      (s) => s.currency,
    );
    final expensesCurrency = context.select<SettingsProvider, String>(
      (s) => s.expensesCurrency,
    );
    final hourCost = context.select<SettingsProvider, double>(
      (s) => s.hourCost,
    );
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      title: 'settingsMoney'.tr(),
      children: [
        SettingChoice(
          title: 'currency'.tr(),
          value: currency,
          options: {for (final code in _codes) code: code.tr()},
          onChanged: settings.setCurrency,
        ),
        SettingChoice(
          title: 'expensesCurrency'.tr(),
          subtitle: 'expensesCurrencySubtitle'.tr(),
          value: expensesCurrency,
          options: {for (final code in _codes) code: code.tr()},
          onChanged: settings.setExpensesCurrency,
        ),
        AppOptionRow(
          title: 'hourCost'.tr(),
          value: settings.formatMoney(hourCost),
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
      builder: (dialogContext) => AppAlert(
        title: Text('editHourCost'.tr()),
        content: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: CupertinoTextField(
            decoration: AppCard.container(context, radius: AppRadius.md),
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            placeholderStyle: AppText.placeholder(context),
            placeholder: 'enterHourCost'.tr(),
          ),
        ),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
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
