import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

class SettingsPrivacySection extends StatelessWidget {
  const SettingsPrivacySection({super.key});

  @override
  Widget build(BuildContext context) {
    final lock = context.select<SettingsProvider, bool>(
      (s) => s.isBiometricEnabled,
    );
    final hide = context.select<SettingsProvider, bool>((s) => s.hideAmounts);
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      header: settingsSectionHeader(context, 'settingsPrivacy'),
      margin: const EdgeInsets.all(AppSpacing.sm),
      children: [
        CupertinoListTile(
          title: Text('lockApp'.tr()),
          subtitle: Text('lockAppSubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: lock,
            onChanged: settings.setBiometricEnabled,
          ),
        ),
        CupertinoListTile(
          title: Text('hideAmounts'.tr()),
          subtitle: Text('hideAmountsSubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: hide,
            onChanged: settings.setHideAmounts,
          ),
        ),
      ],
    );
  }
}