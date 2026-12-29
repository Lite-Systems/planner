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
  const SettingsGeneralSection({super.key});

  @override
  Widget build(BuildContext context) {
    final darkMode = context.select<SettingsProvider, bool>(
      (s) => s.isDarkMode,
    );
    return AppListSection(
      header: settingsSectionHeader(context, 'settingsGeneral'),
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
              Text('language'.tr(), style: AppText.body(context)),
              CupertinoSlidingSegmentedControl<String>(
                backgroundColor: AppColors.elevatedBackground(context),
                thumbColor: AppColors.cardBackground(context),
                groupValue: context.locale.languageCode,
                children: {
                  'en': _LangLabel(
                    code: 'en',
                    selected: context.locale.languageCode == 'en',
                  ),
                  'ar': _LangLabel(
                    code: 'ar',
                    selected: context.locale.languageCode == 'ar',
                  ),
                },
                onValueChanged: (value) => _changeLanguage(context, value),
              ),
            ],
          ),
        ),
        CupertinoListTile(
          title: Text('darkMode'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: darkMode,
            onChanged: context.read<SettingsProvider>().setDarkMode,
          ),
        ),
      ],
    );
  }

  Future<void> _changeLanguage(BuildContext context, String? value) async {
    if (value == null || value == context.locale.languageCode) return;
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

class _LangLabel extends StatelessWidget {
  const _LangLabel({required this.code, required this.selected});

  final String code;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final label = code == 'en' ? 'english'.tr() : 'arabic'.tr();
    return Text(
      label,
      style: AppText.body(context).copyWith(
        color: selected
            ? AppColors.label.resolveFrom(context)
            : AppColors.secondaryLabel(context),
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }
}