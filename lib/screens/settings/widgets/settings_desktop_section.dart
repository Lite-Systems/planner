import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:provider/provider.dart';

import '../../../core/services/macos_widget_service.dart';
import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_list_section.dart';
import '../../../providers/settings_provider.dart';
import 'settings_section_header.dart';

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
      header: settingsSectionHeader(context, 'desktopSettings'),
      margin: const EdgeInsets.all(AppSpacing.sm),
      children: [
        CupertinoListTile(
          title: Text('compactDensity'.tr()),
          subtitle: Text('compactDensitySubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: compact,
            onChanged: settings.setCompactDensity,
          ),
        ),
        CupertinoListTile(
          title: Text('rememberLastSection'.tr()),
          subtitle: Text('rememberLastSectionSubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: remember,
            onChanged: settings.setRememberLastSection,
          ),
        ),
        CupertinoListTile(
          title: Text('keyboardShortcuts'.tr()),
          subtitle: Text('keyboardShortcutsSubtitle'.tr()),
          trailing: CupertinoSwitch(
            activeTrackColor: AppColors.primary,
            value: shortcuts,
            onChanged: settings.setKeyboardShortcuts,
          ),
        ),
        if (MacosWidgetService.isSupported) ...[
          CupertinoListTile(
            title: Text('macosWidget'.tr()),
            subtitle: Text('macosWidgetSubtitle'.tr()),
            trailing: CupertinoSwitch(
              activeTrackColor: AppColors.primary,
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
                    builder: (dialogContext) => CupertinoAlertDialog(
                      title: Text('macosWidget'.tr()),
                      content: Text(messageKey.tr()),
                      actions: [
                        CupertinoDialogAction(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text('ok'.tr()),
                        ),
                      ],
                    ),
                  );
                }
              },
            ),
          ),
          CupertinoListTile(
            title: Text('addMacosWidget'.tr()),
            trailing: const CupertinoListTileChevron(),
            onTap: () => showCupertinoDialog<void>(
              useRootNavigator: false,
              context: context,
              builder: (dialogContext) => CupertinoAlertDialog(
                title: Text('addMacosWidget'.tr()),
                content: Text('macosWidgetInstructions'.tr()),
                actions: [
                  CupertinoDialogAction(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text('ok'.tr()),
                  ),
                  CupertinoDialogAction(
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