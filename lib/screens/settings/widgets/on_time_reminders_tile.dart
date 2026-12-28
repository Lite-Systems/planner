import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/morning_brief_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/app_colors.dart';
import '../../../providers/project_provider.dart';

/// Opens Android's "Alarms & reminders" setting. Without it Android may
/// deliver reminders up to an hour late.
class OnTimeRemindersTile extends StatefulWidget {
  const OnTimeRemindersTile({super.key});

  @override
  State<OnTimeRemindersTile> createState() => _OnTimeRemindersTileState();
}

class _OnTimeRemindersTileState extends State<OnTimeRemindersTile> {
  late final AppLifecycleListener _lifecycle;
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    // The setting lives outside the app, so read it again on every return.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_check()));
    unawaited(_check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final allowed = await NotificationService().canScheduleExact();
    if (!mounted || allowed == _allowed) return;
    final justAllowed = allowed && _allowed == false;
    setState(() => _allowed = allowed);
    if (!justAllowed) return;
    // Reminders already waiting were scheduled with the loose timing.
    final brief = context.read<MorningBriefService?>();
    await context.read<ProjectProvider>().refreshReminders();
    await brief?.refresh();
  }

  @override
  Widget build(BuildContext context) => CupertinoListTile(
    leading: const Icon(
      CupertinoIcons.alarm_fill,
      color: CupertinoColors.systemRed,
    ),
    title: Text('onTimeReminders'.tr()),
    subtitle: Text(
      (_allowed == true ? 'onTimeRemindersOn' : 'onTimeRemindersOff').tr(),
      maxLines: 3,
    ),
    trailing: switch (_allowed) {
      null => null,
      true => const Icon(
        CupertinoIcons.checkmark_alt,
        color: AppColors.success,
      ),
      false => const CupertinoListTileChevron(),
    },
    onTap: _allowed == false
        ? () => unawaited(NotificationService().requestExactPermission())
        : null,
  );
}
