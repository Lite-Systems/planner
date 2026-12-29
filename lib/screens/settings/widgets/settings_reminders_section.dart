import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_chips.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'on_time_reminders_tile.dart';
import 'settings_actions.dart';
import 'settings_section_header.dart';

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppListSection(
          header: settingsSectionHeader(context, 'settingsReminders'),
          margin: const EdgeInsets.all(AppSpacing.sm),
          children: [
            CupertinoListTile(
              title: Text('morningBrief'.tr()),
              subtitle: Text('morningBriefSubtitle'.tr()),
              trailing: CupertinoSwitch(
                key: const ValueKey('morning-brief-switch'),
                activeTrackColor: AppColors.primary,
                value: briefOn,
                onChanged: settings.setMorningBriefEnabled,
              ),
            ),
            if (briefOn) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (
                      var day = DateTime.monday;
                      day <= DateTime.sunday;
                      day++
                    )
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
                CupertinoListTile(
                  key: const ValueKey('morning-brief-time'),
                  title: Text('morningBriefTime'.tr()),
                  additionalInfo: Text(
                    DateFormat('HH:mm', 'en').format(
                      settingsBriefTime(briefMinutes),
                    ),
                  ),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => pickMorningBriefTime(context, settings),
                ),
            ],
          ],
        ),
        if (NotificationService.needsExactPermission) ...[
          const SizedBox(height: AppSpacing.lg),
          const AppListSection(
            margin: EdgeInsets.all(AppSpacing.sm),
            children: [OnTimeRemindersTile()],
          ),
        ],
      ],
    );
  }
}