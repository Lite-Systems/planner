import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_chips.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'on_time_reminders_tile.dart';
import 'settings_actions.dart';

class SettingsRemindersSection extends StatelessWidget {
  const SettingsRemindersSection({super.key});

  @override
  Widget build(BuildContext context) {
    final briefOn = context.select<SettingsProvider, bool>(
      (s) => s.morningBriefEnabled,
    );
    final briefMinutes = context.select<SettingsProvider, int>(
      (s) => s.morningBriefMinutes,
    );
    final briefDays = context.select<SettingsProvider, Set<int>>(
      (s) => s.morningBriefDays,
    );
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      title: 'settingsReminders'.tr(),
      children: [
        AppSwitchRow(
          title: 'morningBrief'.tr(),
          subtitle: 'morningBriefSubtitle'.tr(),
          switchKey: const ValueKey('morning-brief-switch'),
          value: briefOn,
          onChanged: settings.setMorningBriefEnabled,
        ),
        if (briefOn) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                  AppFilterChip(
                    key: ValueKey('morning-brief-day-$day'),
                    label: DateFormat.E(
                      context.locale.toString(),
                    ).format(DateTime(2024, 1, day)),
                    selected: briefDays.contains(day),
                    onTap: () => settings.toggleMorningBriefDay(day),
                  ),
              ],
            ),
          ),
          if (NotificationService.isSupported)
            AppOptionRow(
              key: const ValueKey('morning-brief-time'),
              title: 'morningBriefTime'.tr(),
              value: DateFormat(
                'HH:mm',
                'en',
              ).format(settingsBriefTime(briefMinutes)),
              onTap: () => pickMorningBriefTime(context, settings),
            ),
        ],
        if (NotificationService.needsExactPermission)
          const OnTimeRemindersTile(),
      ],
    );
  }
}
