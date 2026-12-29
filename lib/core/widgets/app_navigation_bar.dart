import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';

/// The header of module pages and editors: page-coloured, with the title at
/// the start. Main pages use the [large] title.
class AppNavigationBar extends StatelessWidget
    implements ObstructingPreferredSizeWidget {
  const AppNavigationBar({
    super.key,
    this.leading,
    this.middle,
    this.trailing,
    this.large = false,
    this.inset = AppSpacing.lg,
    this.canGoBack = true,
  });

  /// Takes the place of the back button.
  final Widget? leading;
  final Widget? middle;
  final Widget? trailing;
  final bool large;

  /// Space before the title, to line it up with the page under it.
  final double inset;

  /// Whether a page above another one gets a back button.
  final bool canGoBack;

  @override
  Size get preferredSize => Size.fromHeight(large ? 64 : 52);

  @override
  bool shouldFullyObstruct(BuildContext context) => true;

  @override
  Widget build(BuildContext context) {
    final wide = !AppLayout.of(context).isCompact;
    final leading =
        this.leading ??
        (canGoBack && (ModalRoute.of(context)?.canPop ?? false)
            ? const _BackButton()
            : null);
    final edge = wide ? AppSpacing.md : AppSpacing.sm;
    return ColoredBox(
      color: AppColors.backgroundColor(context),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              start: leading == null ? inset : edge,
              // The icons already have room inside them.
              end: inset == 0
                  ? 0
                  : inset > AppSpacing.lg
                  ? inset - AppSpacing.md
                  : edge,
            ),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading,
                  SizedBox(
                    // The back button already has room inside it.
                    width: leading is _BackButton
                        ? AppSpacing.xs
                        : AppSpacing.md,
                  ),
                ],
                Expanded(
                  child: middle == null
                      ? const SizedBox.shrink()
                      : Semantics(
                          header: true,
                          child: DefaultTextStyle(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: large
                                ? AppText.pageTitle(context, wide: wide)
                                : AppText.heading(context),
                            child: middle!,
                          ),
                        ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => CupertinoButton(
    key: const ValueKey('nav-back'),
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    // Not pop(), which would skip a form's unsaved-changes question.
    onPressed: () => Navigator.of(context).maybePop(),
    child: Icon(
      CupertinoIcons.back,
      size: 24,
      semanticLabel: CupertinoLocalizations.of(context).backButtonLabel,
    ),
  );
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
        // The button has the label.
        excludeFromSemantics: true,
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
