import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_list_section.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wallet_provider.dart';
import '../../../core/utils/app_colors.dart';
import 'primary_color_sheet.dart';
import 'setting_choice.dart';
import '../../../core/widgets/app_alert.dart';

class SettingsGeneralSection extends StatelessWidget {
  const SettingsGeneralSection({super.key});

  @override
  Widget build(BuildContext context) {
    final darkMode = context.select<SettingsProvider, bool>(
      (s) => s.isDarkMode,
    );
    return AppListSection(
      title: 'settingsGeneral'.tr(),
      children: [
        SettingChoice(
          title: 'language'.tr(),
          value: context.locale.languageCode,
          options: {'en': 'english'.tr(), 'ar': 'arabic'.tr()},
          onChanged: (value) => _changeLanguage(context, value),
        ),
        AppSwitchRow(
          title: 'darkMode'.tr(),
          value: darkMode,
          onChanged: context.read<SettingsProvider>().setDarkMode,
        ),
        AppOptionRow(
          key: const ValueKey('primary-color'),
          title: 'primaryColor'.tr(),
          onTap: () => showPrimaryColorSheet(context),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: context.select<SettingsProvider, Color>(
                    (s) => s.primaryColor,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.separator(context)),
                ),
              ),
              const CupertinoListTileChevron(),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _changeLanguage(BuildContext context, String value) async {
    if (value == context.locale.languageCode) return;
    await showCupertinoDialog<void>(
      useRootNavigator: false,
      context: context,
      builder: (_) => AppAlert(
        title: Text('changeLanguage'.tr()),
        content: Text('changeLanguageConfirmation'.tr()),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            child: Text('ok'.tr()),
            onPressed: () async {
              await context.read<LocaleProvider>().setLocale(
                context,
                Locale(value),
              );
              if (!context.mounted) return;
              await context.read<WalletProvider>().loadData();
              if (!context.mounted) return;
              await context.read<ProjectProvider>().loadData();
              if (!context.mounted) return;
              Navigator.of(context).pop();
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }
}
