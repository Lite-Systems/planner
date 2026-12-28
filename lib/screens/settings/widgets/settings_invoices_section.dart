import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

class SettingsInvoicesSection extends StatelessWidget {
  const SettingsInvoicesSection({super.key, required this.settings});

  final SettingsProvider settings;

  @override
  Widget build(BuildContext context) => AppListSection(
    header: settingsSectionHeader(context, 'settingsInvoices'),
    margin: const EdgeInsets.all(8),
    children: [
      CupertinoListTile(
        title: Text('showHourCostInPrint'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.showHourCostInPrint,
          onChanged: settings.setShowHourCostInPrint,
        ),
      ),
      CupertinoListTile(
        title: Text('showTaskTimeInPrint'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.showTaskTimeInPrint,
          onChanged: settings.setShowTaskTimeInPrint,
        ),
      ),
      CupertinoListTile(
        title: Text('showTaskTypeInPrint'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.showTaskTypeInPrint,
          onChanged: settings.setShowTaskTypeInPrint,
        ),
      ),
      CupertinoListTile(
        title: Text('showSubtasksInPrint'.tr()),
        trailing: CupertinoSwitch(
          activeTrackColor: AppColors.primary,
          value: settings.showSubtasksInPrint,
          onChanged: settings.setShowSubtasksInPrint,
        ),
      ),
    ],
  );
}