import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/database_backup_service.dart';
import '../../../core/widgets/app_pickers.dart';
import '../../../providers/account_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../account/account_screen.dart';

DateTime settingsBriefTime(int minutes) =>
    DateTime(2024, 1, 1, minutes ~/ 60, minutes % 60);

Future<File?> prepareSettingsBackup(BuildContext context) async {
  final account = context.read<AccountProvider?>();
  if (account == null) return DatabaseBackupService.createBackupFile();
  return account.exportDatabase(
    allowLocalSnapshot: () async {
      if (!context.mounted) return false;
      return AccountScreen.confirm(
        context,
        'backupLocalTitle',
        'backupLocalMessage',
      );
    },
  );
}

Future<void> pickMorningBriefTime(
  BuildContext context,
  SettingsProvider settings,
) async {
  final picked = await showAppDatePicker(
    context,
    initial: settingsBriefTime(settings.morningBriefMinutes),
    mode: CupertinoDatePickerMode.time,
  );
  if (picked == null) return;
  await settings.setMorningBriefMinutes(picked.hour * 60 + picked.minute);
}
