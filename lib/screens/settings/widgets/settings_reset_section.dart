import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/services/database_helper.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../core/widgets/restart_widget.dart';
import '../../account/account_screen.dart';

class SettingsResetSection extends StatelessWidget {
  const SettingsResetSection({super.key});

  @override
  Widget build(BuildContext context) => AppListSection(
    margin: const EdgeInsets.all(8),
    children: [
      CupertinoListTile(
        leading: Icon(
          CupertinoIcons.trash,
          color: CupertinoColors.destructiveRed.resolveFrom(context),
          size: 22,
        ),
        title: Text(
          'resetDatabase'.tr(),
          style: TextStyle(
            color: CupertinoColors.destructiveRed.resolveFrom(context),
          ),
        ),
        subtitle: Text('resetDatabaseSubtitle'.tr()),
        onTap: () {
          if (DatabaseHelper.instance.accountId != null) {
            Navigator.of(context).push(
              NoAnimationPageRoute(builder: (_) => const AccountScreen()),
            );
            return;
          }
          showCupertinoDialog<void>(
            useRootNavigator: false,
            context: context,
            builder: (dialogContext) => CupertinoAlertDialog(
              title: Text('resetDatabaseConfirmTitle'.tr()),
              content: Text('resetDatabaseConfirmMessage'.tr()),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('cancel'.tr()),
                ),
                CupertinoDialogAction(
                  isDestructiveAction: true,
                  child: Text('reset'.tr()),
                  onPressed: () async {
                    await DatabaseHelper.instance.resetDatabase();
                    if (context.mounted) {
                      Navigator.pop(dialogContext);
                      RestartWidget.restartApp(context);
                    }
                  },
                ),
              ],
            ),
          );
        },
      ),
    ],
  );
}