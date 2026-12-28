import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/project_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wallet_provider.dart';
import 'settings_section_header.dart';

class SettingsGeneralSection extends StatelessWidget {
  const SettingsGeneralSection({
    super.key,
    required this.localeProvider,
    required this.settings,
  });

  final LocaleProvider localeProvider;
  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) => AppListSection(
    header: settingsSectionHeader(context, 'settingsGeneral'),
    margin: const EdgeInsets.all(8),
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            Text('language'.tr(), style: AppText.body(context)),
            CupertinoSlidingSegmentedControl<String>(
              backgroundColor: AppColors.elevatedBackground(context),
              thumbColor: AppColors.cardBackground(context),
              groupValue: context.locale.languageCode,
              children: {
                'en': _LangLabel(code: 'en', selected: context.locale.languageCode == 'en'),
                'ar': _LangLabel(code: 'ar', selected: context.locale.languageCode == 'ar'),
              },
              onValueChanged: (value) async {
                if (value == null || value == context.locale.languageCode) {
                  return;
                }
                await showCupertinoDialog<void>(
                  useRootNavigator: false,
                  context: context,
                  builder: (_) => CupertinoAlertDialog(
                    title: Text('changeLanguage'.tr()),
                    content: Text('changeLanguageConfirmation'.tr()),
                    actions: [
                      CupertinoDialogAction(
                        onPressed: () => Navigator.pop(context),
                        child: Text('cancel'.tr()),
                      ),
                      CupertinoDialogAction(
                        isDefaultAction: true,
                        child: Text('ok'.tr()),
                        onPressed: () async {
                          await localeProvider.setLocale(
                            context,
                            Locale(value),
                          );
                          if (!context.mounted) return;
                          await Provider.of<WalletProvider>(
                            context,
                            listen: false,
                          ).loadData();
                          if (!context.mounted) return;
                          await Provider.of<ProjectProvider>(
                            context,
                            listen: false,
                          ).loadData();
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
      CupertinoListTile(
        title: Text('darkMode'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.isDarkMode,
          onChanged: settings.setDarkMode,
        ),
      ),
    ],
  );
}

class _LangLabel extends StatelessWidget {
  const _LangLabel({required this.code, required this.selected});

  final String code;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final label = code == 'en' ? 'english'.tr() : 'arabic'.tr();
    return Text(
      label,
      style: TextStyle(
        color: selected
            ? AppColors.label.resolveFrom(context)
            : AppColors.secondaryLabel(context),
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }
}