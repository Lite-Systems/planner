import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

class SettingsModulesSection extends StatelessWidget {
  const SettingsModulesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final expensesOn = context.select<SettingsProvider, bool>(
      (s) => s.isExpensesEnabled,
    );
    final todosOn = context.select<SettingsProvider, bool>(
      (s) => s.isTodosEnabled,
    );
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      header: settingsSectionHeader(context, 'modules'),
      margin: const EdgeInsets.all(AppSpacing.sm),
      children: [
        CupertinoListTile(
          leading: Icon(
            CupertinoIcons.money_dollar_circle,
            color: AppColors.secondaryLabel(context),
            size: 22,
          ),
          title: Text('expensesModule'.tr()),
          subtitle: Text('expensesModuleSubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: expensesOn,
            onChanged: settings.setExpensesEnabled,
          ),
        ),
        CupertinoListTile(
          leading: Icon(
            CupertinoIcons.checkmark_square,
            color: AppColors.secondaryLabel(context),
            size: 22,
          ),
          title: Text('todoModule'.tr()),
          subtitle: Text('todoModuleSubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: todosOn,
            onChanged: settings.setTodosEnabled,
          ),
        ),
      ],
    );
  }
}