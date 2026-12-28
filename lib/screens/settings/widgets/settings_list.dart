import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_tokens.dart';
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
    return ListView(
      primary: true,
      physics: const ClampingScrollPhysics(),
      addAutomaticKeepAlives: false,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SettingsGeneralSection(),
        const SizedBox(height: AppSpacing.lg),
        const SettingsMoneySection(),
        const SizedBox(height: AppSpacing.lg),
        const SettingsPrivacySection(),
        const SizedBox(height: AppSpacing.lg),
        const SettingsRemindersSection(),
        const SizedBox(height: AppSpacing.lg),
        const SettingsModulesSection(),
        const SizedBox(height: AppSpacing.lg),
        const SettingsInvoicesSection(),
        if (showDesktop) ...[
          const SizedBox(height: AppSpacing.lg),
          const SettingsDesktopSection(),
        ],
        const SizedBox(height: AppSpacing.lg),
        const SettingsBackupSection(),
        const SizedBox(height: AppSpacing.lg),
        const SettingsResetSection(),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}