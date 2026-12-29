import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_tokens.dart';

/// A question or a short notice in the middle of the screen, for
/// [showCupertinoDialog]. The last action stands out, unless it deletes.
class AppAlert extends StatelessWidget {
  const AppAlert({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
  });

  final Widget? title;
  final Widget? content;
  final List<AppAlertAction> actions;

  @override
  Widget build(BuildContext context) => Padding(
    // Above the keyboard, for the ones with a field.
    padding: MediaQuery.viewInsetsOf(context),
    child: SafeArea(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          margin: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.backgroundColor(context),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: AppColors.separator(context)),
          ),
          child: Semantics(
            namesRoute: true,
            scopesRoute: true,
            explicitChildNodes: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title case final title?)
                    DefaultTextStyle(
                      style: AppText.sectionTitle(context),
                      child: title,
                    ),
                  if (title != null && content != null)
                    const SizedBox(height: 8),
                  if (content case final content?)
                    DefaultTextStyle(
                      style: AppText.body(
                        context,
                      ).copyWith(color: AppColors.secondaryLabel(context)),
                      child: content,
                    ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final action in actions)
                          _MainAction(
                            isMain: action == actions.last,
                            child: action,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One of the answers of an [AppAlert].
class AppAlertAction extends StatelessWidget {
  const AppAlertAction({
    super.key,
    required this.onPressed,
    required this.child,
    this.isDestructiveAction = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool isDestructiveAction;

  @override
  Widget build(BuildContext context) {
    final main = _MainAction.of(context);
    final danger = AppColors.danger(context);
    final (background, foreground) = isDestructiveAction
        ? (danger.withValues(alpha: .1), danger)
        : main
        ? (AppColors.primary(context), AppColors.onPrimary(context))
        : (null, AppColors.primaryText(context));
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      minimumSize: const Size(44, 44),
      color: background,
      disabledColor: AppColors.elevatedBackground(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      onPressed: onPressed,
      child: DefaultTextStyle(
        style: AppText.body(context).copyWith(
          fontWeight: FontWeight.w600,
          color: onPressed == null
              ? AppColors.secondaryLabel(context)
              : foreground,
        ),
        child: child,
      ),
    );
  }
}

class _MainAction extends InheritedWidget {
  const _MainAction({required this.isMain, required super.child});

  final bool isMain;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MainAction>()?.isMain ??
      false;

  @override
  bool updateShouldNotify(_MainAction oldWidget) => isMain != oldWidget.isMain;
}
