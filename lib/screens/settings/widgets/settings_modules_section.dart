import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/no_animation_route.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import '../../assistant/assistant_settings_screen.dart';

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
        AppOptionRow(
          key: const ValueKey('settings-assistant'),
          title: 'assistant'.tr(),
          subtitle: 'assistantSubtitle'.tr(),
          icon: CupertinoIcons.sparkles,
          onTap: () => Navigator.of(context).push(
            NoAnimationPageRoute(
              builder: (_) => const AssistantSettingsScreen(),
            ),
          ),
        ),
      ],
    );
  }
}
