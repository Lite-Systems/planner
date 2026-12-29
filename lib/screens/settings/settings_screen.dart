import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../core/utils/app_layout.dart';
import '../more/more_page.dart';
import 'widgets/settings_backup_section.dart';
import 'widgets/settings_desktop_section.dart';
import 'widgets/settings_general_section.dart';
import 'widgets/settings_invoices_section.dart';
import 'widgets/settings_modules_section.dart';
import 'widgets/settings_money_section.dart';
import 'widgets/settings_privacy_section.dart';
import 'widgets/settings_reminders_section.dart';
import 'widgets/settings_reset_section.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Beside the menu the page itself can be as narrow as a phone's.
    final desktop =
        MorePane.of(context) ||
        AppLayout.of(context).isDesktop ||
        switch (defaultTargetPlatform) {
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => true,
          _ => false,
        };
    return MorePage(
      title: 'settings'.tr(),
      children: [
        const SettingsGeneralSection(),
        const SettingsMoneySection(),
        const SettingsPrivacySection(),
        const SettingsRemindersSection(),
        const SettingsModulesSection(),
        const SettingsInvoicesSection(),
        if (desktop) const SettingsDesktopSection(),
        const SettingsBackupSection(),
        const SettingsResetSection(),
      ],
    );
  }
}
