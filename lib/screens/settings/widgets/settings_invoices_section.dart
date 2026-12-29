import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';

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
      title: 'settingsInvoices'.tr(),
      children: [
        AppSwitchRow(
          title: 'showHourCostInPrint'.tr(),
          value: hour,
          onChanged: settings.setShowHourCostInPrint,
        ),
        AppSwitchRow(
          title: 'showTaskTimeInPrint'.tr(),
          value: time,
          onChanged: settings.setShowTaskTimeInPrint,
        ),
        AppSwitchRow(
          title: 'showTaskTypeInPrint'.tr(),
          value: type,
          onChanged: settings.setShowTaskTypeInPrint,
        ),
        AppSwitchRow(
          title: 'showSubtasksInPrint'.tr(),
          value: subtasks,
          onChanged: settings.setShowSubtasksInPrint,
        ),
      ],
    );
  }
}
