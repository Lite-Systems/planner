import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';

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
      title: 'modules'.tr(),
      children: [
        AppSwitchRow(
          title: 'expensesModule'.tr(),
          subtitle: 'expensesModuleSubtitle'.tr(),
          icon: CupertinoIcons.money_dollar_circle,
          value: expensesOn,
          onChanged: settings.setExpensesEnabled,
        ),
        AppSwitchRow(
          title: 'todoModule'.tr(),
          subtitle: 'todoModuleSubtitle'.tr(),
          icon: CupertinoIcons.checkmark_square,
          value: todosOn,
          onChanged: settings.setTodosEnabled,
        ),
      ],
    );
  }
}
