import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../core/utils/app_tokens.dart';
import '../../core/widgets/app_navigation_bar.dart';

/// Marks a page that stands beside the More menu instead of on its own.
class MorePane extends InheritedWidget {
  const MorePane({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MorePane>() != null;

  @override
  bool updateShouldNotify(MorePane oldWidget) => false;
}

/// The frame of every page under More: its title, actions and content. On its
/// own it has a back button; beside the menu it starts at the pane's edge.
class MorePage extends StatelessWidget {
  const MorePage({
    super.key,
    required this.title,
    this.actions = const [],
    this.showsAmounts = false,
    this.children = const [],
    this.child,
  });

  static const maxWidth = 620.0;

  final String title;
  final List<Widget> actions;

  /// Adds the button that hides amounts. Beside the menu, More has it.
  final bool showsAmounts;
  final List<Widget> children;

  /// Fills the page instead of [children], for an empty or loading page.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final pane = MorePane.of(context);
    return CupertinoPageScaffold(
      navigationBar: AppNavigationBar(
        inset: pane ? 0 : AppSpacing.lg,
        middle: Text(title),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...actions,
            if (showsAmounts && !pane) const AppPrivacyButton(),
          ],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gutter = pane
                ? 0.0
                : math.max(16.0, (constraints.maxWidth - maxWidth) / 2);
            return child ??
                ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    AppSpacing.md,
                    gutter,
                    AppSpacing.xxxl,
                  ),
                  children: children,
                );
          },
        ),
      ),
    );
  }
}
