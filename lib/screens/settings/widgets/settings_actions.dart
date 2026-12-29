import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/database_backup_service.dart';
import '../../../core/utils/app_colors.dart';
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

/// Saves once on close, so scrolling the wheel does not reschedule.
Future<void> pickMorningBriefTime(
  BuildContext context,
  SettingsProvider settings,
) async {
  var minutes = settings.morningBriefMinutes;
  await showCupertinoModalPopup<void>(
    useRootNavigator: false,
    context: context,
    builder: (context) => Container(
      height: 216,
      padding: const EdgeInsets.only(top: 6),
      color: AppColors.cardBackground(context),
      child: SafeArea(
        top: false,
        child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.time,
          use24hFormat: true,
          initialDateTime: settingsBriefTime(minutes),
          onDateTimeChanged: (time) => minutes = time.hour * 60 + time.minute,
        ),
      ),
    ),
  );
  await settings.setMorningBriefMinutes(minutes);
}