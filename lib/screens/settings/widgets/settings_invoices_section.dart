import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

class SettingsInvoicesSection extends StatelessWidget {
  const SettingsInvoicesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final hour = context.select<SettingsProvider, bool>(
      (s) => s.showHourCostInPrint,
    );
    final time = context.select<SettingsProvider, bool>(
      (s) => s.showTaskTimeInPrint,
    );
    final type = context.select<SettingsProvider, bool>(
      (s) => s.showTaskTypeInPrint,
    );
    final subtasks = context.select<SettingsProvider, bool>(
      (s) => s.showSubtasksInPrint,
    );
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      header: settingsSectionHeader(context, 'settingsInvoices'),
      margin: const EdgeInsets.all(AppSpacing.sm),
      children: [
        CupertinoListTile(
          title: Text('showHourCostInPrint'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: hour,
            onChanged: settings.setShowHourCostInPrint,
          ),
        ),
        CupertinoListTile(
          title: Text('showTaskTimeInPrint'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: time,
            onChanged: settings.setShowTaskTimeInPrint,
          ),
        ),
        CupertinoListTile(
          title: Text('showTaskTypeInPrint'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: type,
            onChanged: settings.setShowTaskTypeInPrint,
          ),
        ),
        CupertinoListTile(
          title: Text('showSubtasksInPrint'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: subtasks,
            onChanged: settings.setShowSubtasksInPrint,
          ),
        ),
      ],
    );
  }
}