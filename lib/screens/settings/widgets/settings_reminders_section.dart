import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/utils/app_colors.dart';
import '../../../core/widgets/app_chips.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'on_time_reminders_tile.dart';
import 'settings_actions.dart';
import 'settings_section_header.dart';

class SettingsRemindersSection extends StatelessWidget {
  const SettingsRemindersSection({super.key, required this.settings});

  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppListSection(
        header: settingsSectionHeader(context, 'settingsReminders'),
        margin: const EdgeInsets.all(8),
        children: [
          CupertinoListTile(
            title: Text('morningBrief'.tr()),
            subtitle: Text('morningBriefSubtitle'.tr()),
            trailing: CupertinoSwitch(
              key: const ValueKey('morning-brief-switch'),
              activeTrackColor: AppColors.primary,
              value: settings.morningBriefEnabled,
              onChanged: settings.setMorningBriefEnabled,
            ),
          ),
          if (settings.morningBriefEnabled) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                    AppFilterChip(
                      key: ValueKey('morning-brief-day-$day'),
                      label: DateFormat.E(
                        context.locale.toString(),
                      ).format(DateTime(2024, 1, day)),
                      selected: settings.morningBriefDays.contains(day),
                      onTap: () => settings.toggleMorningBriefDay(day),
                    ),
                ],
              ),
            ),
            if (NotificationService.isSupported)
              CupertinoListTile(
                key: const ValueKey('morning-brief-time'),
                title: Text('morningBriefTime'.tr()),
                additionalInfo: Text(
                  DateFormat('HH:mm', 'en').format(
                    settingsBriefTime(settings.morningBriefMinutes),
                  ),
                ),
                trailing: const CupertinoListTileChevron(),
                onTap: () => pickMorningBriefTime(context, settings),
              ),
          ],
        ],
      ),
      if (NotificationService.needsExactPermission) ...[
        const SizedBox(height: 16),
        const AppListSection(
          margin: EdgeInsets.all(8),
          children: [OnTimeRemindersTile()],
        ),
      ],
    ],
  );
}