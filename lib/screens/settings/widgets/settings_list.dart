import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_layout.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/settings_provider.dart';
import 'settings_backup_section.dart';
import 'settings_desktop_section.dart';
import 'settings_general_section.dart';
import 'settings_invoices_section.dart';
import 'settings_modules_section.dart';
import 'settings_money_section.dart';
import 'settings_privacy_section.dart';
import 'settings_reminders_section.dart';
import 'settings_reset_section.dart';

class SettingsList extends StatelessWidget {
  const SettingsList({super.key});

  @override
  Widget build(BuildContext context) {
    final showDesktop =
        AppLayout.of(context).isDesktop ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux;
    return Consumer2<LocaleProvider, SettingsProvider>(
      builder: (context, localeProvider, settings, _) {
        return ListView(
          primary: true,
          physics: const ClampingScrollPhysics(),
          addAutomaticKeepAlives: false,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            SettingsGeneralSection(
              localeProvider: localeProvider,
              settings: settings,
            ),
            const SizedBox(height: 16),
            SettingsMoneySection(settings: settings),
            const SizedBox(height: 16),
            SettingsPrivacySection(settings: settings),
            const SizedBox(height: 16),
            SettingsInvoicesSection(settings: settings),
            const SizedBox(height: 16),
            SettingsModulesSection(settings: settings),
            const SizedBox(height: 16),
            SettingsRemindersSection(settings: settings),
            if (showDesktop) ...[
              const SizedBox(height: 16),
              SettingsDesktopSection(settings: settings),
            ],
            const SizedBox(height: 16),
            const SettingsBackupSection(),
            const SizedBox(height: 16),
            const SettingsResetSection(),
            const SizedBox(height: 32),
          ],
        );
      },
    );
  }
}