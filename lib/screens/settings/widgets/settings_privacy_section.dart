import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';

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
      title: 'settingsPrivacy'.tr(),
      children: [
        AppSwitchRow(
          title: 'lockApp'.tr(),
          subtitle: 'lockAppSubtitle'.tr(),
          value: lock,
          onChanged: settings.setBiometricEnabled,
        ),
        AppSwitchRow(
          title: 'hideAmounts'.tr(),
          subtitle: 'hideAmountsSubtitle'.tr(),
          value: hide,
          onChanged: settings.setHideAmounts,
        ),
      ],
    );
  }
}
