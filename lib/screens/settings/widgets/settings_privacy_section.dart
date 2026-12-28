import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

class SettingsPrivacySection extends StatelessWidget {
  const SettingsPrivacySection({super.key, required this.settings});

  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) => AppListSection(
    header: settingsSectionHeader(context, 'settingsPrivacy'),
    margin: const EdgeInsets.all(8),
    children: [
      CupertinoListTile(
        title: Text('lockApp'.tr()),
        subtitle: Text('lockAppSubtitle'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.isBiometricEnabled,
          onChanged: settings.setBiometricEnabled,
        ),
      ),
      CupertinoListTile(
        title: Text('hideAmounts'.tr()),
        subtitle: Text('hideAmountsSubtitle'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.hideAmounts,
          onChanged: settings.setHideAmounts,
        ),
      ),
    ],
  );
}