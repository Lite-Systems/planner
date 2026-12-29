import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/services/database_helper.dart';
import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../core/widgets/restart_widget.dart';
import '../../account/account_screen.dart';
import '../../../core/widgets/app_alert.dart';

class SettingsResetSection extends StatelessWidget {
  const SettingsResetSection({super.key});

  @override
  Widget build(BuildContext context) => AppListSection(
    children: [
      AppOptionRow(
        title: 'resetDatabase'.tr(),
        subtitle: 'resetDatabaseSubtitle'.tr(),
        icon: CupertinoIcons.trash,
        danger: true,
        onTap: () {
          if (DatabaseHelper.instance.accountId != null) {
            Navigator.of(
              context,
            ).push(NoAnimationPageRoute(builder: (_) => const AccountScreen()));
            return;
          }
          showCupertinoDialog<void>(
            useRootNavigator: false,
            context: context,
            builder: (dialogContext) => AppAlert(
              title: Text('resetDatabaseConfirmTitle'.tr()),
              content: Text('resetDatabaseConfirmMessage'.tr()),
              actions: [
                AppAlertAction(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text('cancel'.tr()),
                ),
                AppAlertAction(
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
