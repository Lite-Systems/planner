import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_alert.dart';

/// Success or error notice used across Settings backup flows.
Future<void> showSettingsNotice(
  BuildContext context, {
  required String titleKey,
  required String messageKey,
  Map<String, String>? namedArgs,
  bool error = false,
  VoidCallback? onOk,
}) {
  return showCupertinoDialog<void>(
    useRootNavigator: false,
    context: context,
    builder: (dialogContext) => AppAlert(
      title: Text(titleKey.tr(), style: AppText.cardTitle(context)),
      content: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Text(
          messageKey.tr(namedArgs: namedArgs),
          style: AppText.body(context),
        ),
      ),
      actions: [
        AppAlertAction(
          onPressed: () {
            Navigator.pop(dialogContext);
            onOk?.call();
          },
          child: Text('ok'.tr()),
        ),
      ],
    ),
  );
}
