import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';
import 'app_toast.dart';

/// Shows [child] as a bottom sheet on phones and as a centred panel on wider
/// screens. The child scrolls itself when it can outgrow the sheet. A [tall]
/// sheet has room for a list above the keyboard.
Future<T?> showAppSheet<T>(
  BuildContext context,
  Widget child, {
  bool tall = false,
}) => raiseToastWhile(
  () => showCupertinoModalPopup<T>(
    useRootNavigator: false,
    context: context,
    builder: (context) {
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final limit =
          MediaQuery.sizeOf(context).height * (tall ? 0.85 : 0.7) - keyboard;
      return Padding(
        // Below the status bar, however tall the sheet is.
        padding: EdgeInsets.only(
          top: MediaQuery.viewPaddingOf(context).top + AppSpacing.sm,
          bottom: keyboard,
        ),
        child: AppLayout.sheet(
          context,
          Container(
            width: double.infinity,
            constraints: BoxConstraints(
              maxHeight: limit.clamp(120.0, double.infinity),
            ),
            decoration: BoxDecoration(
              color: AppColors.backgroundColor(context),
              borderRadius: AppLayout.of(context).isCompact
                  ? const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.xl),
                    )
                  : BorderRadius.circular(AppRadius.xl),
              border: AppLayout.of(context).isCompact
                  ? null
                  : Border.all(color: AppColors.separator(context)),
            ),
            child: SafeArea(top: false, child: child),
          ),
        ),
      );
    },
  ),
);

/// One of the choices of [showAppActions].
typedef AppAction = ({
  String label,
  Widget? icon,
  bool danger,
  VoidCallback onTap,
});

/// Asks which of [actions] to do, in the app's own sheet.
Future<void> showAppActions(
  BuildContext context, {
  required String title,
  required List<AppAction> actions,
}) async {
  final chosen = await showAppSheet<AppAction>(
    context,
    Builder(
      builder: (context) => ListView(
        shrinkWrap: true,
        primary: false,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Text(title, style: AppText.sectionTitle(context)),
          ),
          for (final action in actions)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              minimumSize: const Size(44, 52),
              onPressed: () => Navigator.pop(context, action),
              child: Row(
                children: [
                  if (action.icon != null) ...[
                    SizedBox(
                      width: 24,
                      child: Center(
                        child: IconTheme.merge(
                          data: IconThemeData(
                            size: 20,
                            color: action.danger
                                ? AppColors.danger(context)
                                : AppColors.secondaryLabel(context),
                          ),
                          child: action.icon!,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                  ],
                  Expanded(
                    child: Text(
                      action.label,
                      style: AppText.body(context).copyWith(
                        fontWeight: FontWeight.w600,
                        color: action.danger ? AppColors.danger(context) : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
  chosen?.onTap();
}
