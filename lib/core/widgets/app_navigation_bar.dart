import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../utils/app_colors.dart';

/// Opaque plum toolbar shared by module pages and editors. It looks the same
/// in both themes, so its contents always use the light-on-dark palette.
class AppNavigationBar extends StatelessWidget
    implements ObstructingPreferredSizeWidget {
  const AppNavigationBar({super.key, this.leading, this.middle, this.trailing});

  final Widget? leading;
  final Widget? middle;
  final Widget? trailing;

  @override
  Size get preferredSize => const CupertinoNavigationBar().preferredSize;

  @override
  bool shouldFullyObstruct(BuildContext context) => true;

  @override
  Widget build(BuildContext context) {
    final theme = CupertinoTheme.of(context);
    final text = theme.textTheme;
    return CupertinoTheme(
      data: theme.copyWith(
        brightness: Brightness.dark,
        primaryColor: AppColors.onPlum,
        textTheme: text.copyWith(
          textStyle: text.textStyle.copyWith(color: AppColors.onPlum),
          navTitleTextStyle: text.navTitleTextStyle.copyWith(
            color: AppColors.onPlum,
          ),
          navActionTextStyle: text.navActionTextStyle.copyWith(
            color: AppColors.onPlum,
          ),
          actionTextStyle: text.actionTextStyle.copyWith(
            color: AppColors.onPlum,
          ),
        ),
      ),
      child: CupertinoNavigationBar(
        leading: leading,
        middle: middle,
        trailing: trailing,
        brightness: Brightness.dark,
        backgroundColor: AppColors.plum,
        border: null,
        automaticBackgroundVisibility: false,
        enableBackgroundFilterBlur: false,
        transitionBetweenRoutes: false,
      ),
    );
  }
}

/// Eye button that hides or shows every amount, placed in main page headers.
class AppPrivacyButton extends StatelessWidget {
  const AppPrivacyButton({super.key});

  @override
  Widget build(BuildContext context) => Selector<SettingsProvider, bool>(
    selector: (_, settings) => settings.hideAmounts,
    builder: (context, hidden, _) {
      final label = (hidden ? 'dashboardShowAmounts' : 'dashboardHideAmounts')
          .tr();
      return Tooltip(
        message: label,
        child: CupertinoButton(
          key: const ValueKey('app-privacy'),
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          onPressed: () =>
              context.read<SettingsProvider>().setHideAmounts(!hidden),
          child: Icon(
            hidden ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
            size: 22,
            semanticLabel: label,
          ),
        ),
      );
    },
  );
}
