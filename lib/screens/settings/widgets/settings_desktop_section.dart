import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:provider/provider.dart';

import '../../../core/services/macos_widget_service.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import '../../../core/widgets/app_alert.dart';

class SettingsDesktopSection extends StatelessWidget {
  const SettingsDesktopSection({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = context.select<SettingsProvider, bool>(
      (s) => s.compactDensity,
    );
    final remember = context.select<SettingsProvider, bool>(
      (s) => s.rememberLastSection,
    );
    final shortcuts = context.select<SettingsProvider, bool>(
      (s) => s.keyboardShortcuts,
    );
    final widgetOn = context.select<SettingsProvider, bool>(
      (s) => s.macosWidgetEnabled,
    );
    final settings = context.read<SettingsProvider>();
    return AppListSection(
      title: 'desktopSettings'.tr(),
      children: [
        AppSwitchRow(
          title: 'compactDensity'.tr(),
          subtitle: 'compactDensitySubtitle'.tr(),
          value: compact,
          onChanged: settings.setCompactDensity,
        ),
        AppSwitchRow(
          title: 'rememberLastSection'.tr(),
          subtitle: 'rememberLastSectionSubtitle'.tr(),
          value: remember,
          onChanged: settings.setRememberLastSection,
        ),
        AppSwitchRow(
          title: 'keyboardShortcuts'.tr(),
          subtitle: 'keyboardShortcutsSubtitle'.tr(),
          value: shortcuts,
          onChanged: settings.setKeyboardShortcuts,
        ),
        if (MacosWidgetService.isSupported) ...[
          AppSwitchRow(
            title: 'macosWidget'.tr(),
            subtitle: 'macosWidgetSubtitle'.tr(),
            value: widgetOn,
            onChanged: (value) async {
              try {
                await context.read<MacosWidgetService>().setEnabled(value);
              } catch (error) {
                if (!context.mounted) return;
                final messageKey = switch (error) {
                  PlatformException(code: 'widget_app_group_unavailable') =>
                    'macosWidgetUnavailable',
                  PlatformException(code: 'widget_extension_missing') =>
                    'macosWidgetExtensionMissing',
                  _ => 'macosWidgetEnableFailed',
                };
                await showCupertinoDialog<void>(
                  useRootNavigator: false,
                  context: context,
                  builder: (dialogContext) => AppAlert(
                    title: Text('macosWidget'.tr()),
                    content: Text(messageKey.tr()),
                    actions: [
                      AppAlertAction(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text('ok'.tr()),
                      ),
                    ],
                  ),
                );
              }
            },
          ),
          AppOptionRow(
            title: 'addMacosWidget'.tr(),
            onTap: () => showCupertinoDialog<void>(
              useRootNavigator: false,
              context: context,
              builder: (dialogContext) => AppAlert(
                title: Text('addMacosWidget'.tr()),
                content: Text('macosWidgetInstructions'.tr()),
                actions: [
                  AppAlertAction(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text('ok'.tr()),
                  ),
                  AppAlertAction(
                    child: Text('openMacosWidgetSettings'.tr()),
                    onPressed: () async {
                      Navigator.pop(dialogContext);
                      try {
                        await context.read<MacosWidgetService>().openSettings();
                      } catch (_) {}
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
