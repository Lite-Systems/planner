import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/database_backup_service.dart';
import '../../../core/utils/app_colors.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../core/widgets/restart_widget.dart';
import '../../../providers/account_provider.dart';
import '../../account/account_screen.dart';
import 'settings_actions.dart';
import 'settings_dialogs.dart';
import 'settings_section_header.dart';

class SettingsBackupSection extends StatelessWidget {
  const SettingsBackupSection({super.key});

  @override
  Widget build(BuildContext context) => AppListSection(
    header: settingsSectionHeader(context, 'databaseBackup'),
    margin: const EdgeInsets.all(8),
    children: [
      CupertinoListTile(
        leading: Icon(
          CupertinoIcons.cloud_upload,
          color: AppColors.secondaryLabel(context),
          size: 22,
        ),
        title: Text('exportDatabase'.tr()),
        subtitle: Text('exportDatabaseSubtitle'.tr()),
        trailing: const CupertinoListTileChevron(),
        onTap: () => _export(context),
      ),
      CupertinoListTile(
        leading: Icon(
          CupertinoIcons.tray_arrow_down,
          color: AppColors.secondaryLabel(context),
          size: 22,
        ),
        title: Text('saveBackup'.tr()),
        subtitle: Text('saveBackupSubtitle'.tr()),
        trailing: const CupertinoListTileChevron(),
        onTap: () => _save(context),
      ),
      CupertinoListTile(
        leading: Icon(
          CupertinoIcons.cloud_download,
          color: AppColors.secondaryLabel(context),
          size: 22,
        ),
        title: Text('importDatabase'.tr()),
        subtitle: Text('importDatabaseSubtitle'.tr()),
        trailing: const CupertinoListTileChevron(),
        onTap: () => _import(context),
      ),
    ],
  );

  Future<void> _export(BuildContext context) async {
    try {
      final backup = await prepareSettingsBackup(context);
      if (backup == null || !context.mounted) return;
      await DatabaseBackupService.createAndShareBackup(backup: backup);
      if (!context.mounted) return;
      await showSettingsNotice(
        context,
        titleKey: 'done',
        messageKey: 'backupSuccess',
      );
    } catch (e) {
      if (!context.mounted) return;
      await showSettingsNotice(
        context,
        titleKey: 'invalidInput',
        messageKey: 'backupError',
        namedArgs: {'error': e.toString()},
        error: true,
      );
    }
  }

  Future<void> _save(BuildContext context) async {
    try {
      final backup = await prepareSettingsBackup(context);
      if (backup == null || !context.mounted) return;
      final saved = await DatabaseBackupService.saveBackupToStorage(
        backup: backup,
      );
      if (saved && context.mounted) {
        await showSettingsNotice(
          context,
          titleKey: 'done',
          messageKey: 'saveBackupSuccess',
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      await showSettingsNotice(
        context,
        titleKey: 'invalidInput',
        messageKey: 'backupError',
        namedArgs: {'error': e.toString()},
        error: true,
      );
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final account = context.read<AccountProvider?>();
      final workspaceId = account?.workspaceId;
      final path = await DatabaseBackupService.pickBackupPath();
      if (path == null || !context.mounted) return;
      if (account?.workspaceId != workspaceId) {
        throw StateError(
          'The active planner changed while choosing a backup. Please select the file again.',
        );
      }
      if (account == null) {
        await DatabaseBackupService.restoreBackup(path);
      } else {
        await account.importDatabase(path);
      }
      if (!context.mounted) return;
      final accountAfter = account;
      await showSettingsNotice(
        context,
        titleKey: 'done',
        messageKey: 'restoreSuccess',
        onOk: () {
          if (!context.mounted) return;
          if (accountAfter == null) {
            RestartWidget.restartApp(context);
          } else if (accountAfter.conflicts.isNotEmpty) {
            Navigator.of(context).push(
              NoAnimationPageRoute(builder: (_) => const AccountScreen()),
            );
          }
        },
      );
    } catch (e) {
      if (!context.mounted) return;
      await showSettingsNotice(
        context,
        titleKey: 'invalidInput',
        messageKey: 'restoreError',
        namedArgs: {'error': e.toString()},
        error: true,
      );
    }
  }
}