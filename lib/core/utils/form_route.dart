import 'package:flutter/cupertino.dart';

import '../widgets/app_toast.dart';
import 'app_colors.dart';
import 'app_layout.dart';
import 'app_tokens.dart';

/// Opens an editor: a full page on phones, and a centred panel over the page
/// on wider windows. Every editor goes through here, so that they all open,
/// close and ask about unsaved changes the same way.
Future<T?> openForm<T>(BuildContext context, Widget form) {
  final navigator = Navigator.of(context);
  // The page can be narrower than the space the form gets.
  final width = navigator.context.size?.width ?? 0;
  return raiseToastWhile(
    () => navigator.push(
      AppFormRoute<T>(
        form,
        duration: width >= AppLayout.compactMax
            ? AppMotion.of(context, const Duration(milliseconds: 160))
            : Duration.zero,
      ),
    ),
  );
}

/// The route behind [openForm]. It follows the window, so an open form keeps
/// what is typed when a resize turns its page into a panel.
class AppFormRoute<T> extends PageRoute<T> {
  AppFormRoute(this.form, {this.duration = Duration.zero});

  final Widget form;
  final Duration duration;

  /// Whether the page under the form shows around it. A form that fills the
  /// page hides it, so that it is not drawn for nothing.
  bool _panel = true;

  @override
  bool get opaque => !_panel;
  @override
  bool get maintainState => true;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _FormSurface(form: form, onPanel: _setPanel);

  void _setPanel(bool panel) {
    if (_panel == panel) return;
    _panel = panel;
    if (isActive && animation!.isCompleted) {
      overlayEntries.first.opaque = opaque;
    }
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

class _FormSurface extends StatelessWidget {
  const _FormSurface({required this.form, required this.onPanel});

  final Widget form;
  final ValueChanged<bool> onPanel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final panel = constraints.maxWidth >= AppLayout.compactMax;
      WidgetsBinding.instance.addPostFrameCallback((_) => onPanel(panel));
      final media = MediaQuery.of(context);
      final radius = BorderRadius.circular(panel ? AppRadius.xl : 0);
      // The same widgets for both, so that resizing keeps the form's state.
      return Stack(
        fit: StackFit.expand,
        children: [
          // Asks about unsaved changes too, because it does not force the pop.
          ModalBarrier(
            dismissible: panel,
            color: panel
                ? CupertinoDynamicColor.resolve(
                    kCupertinoModalBarrierColor,
                    context,
                  )
                : AppColors.backgroundColor(context),
          ),
          Padding(
            padding: panel
                ? EdgeInsets.only(
                    top: media.viewPadding.top + AppSpacing.xxl,
                    bottom:
                        media.viewPadding.bottom +
                        media.viewInsets.bottom +
                        AppSpacing.xxl,
                  )
                : EdgeInsets.zero,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: panel ? AppLayout.formMaxWidth : double.infinity,
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: ColoredBox(
                    color: AppColors.backgroundColor(context),
                    child: MediaQuery(
                      data: panel
                          ? media
                                .removeViewInsets(removeBottom: true)
                                .removePadding(
                                  removeTop: true,
                                  removeBottom: true,
                                )
                          : media,
                      child: AppFormPanel(
                        active: panel,
                        child: AppLayoutScope(
                          layout: AppLayout(
                            panel
                                ? AppLayout.formMaxWidth
                                : constraints.maxWidth,
                          ),
                          child: form,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Tells a form whether it stands in a panel, which is only as high as the
/// form, or fills a page.
class AppFormPanel extends InheritedWidget {
  const AppFormPanel({super.key, required this.active, required super.child});

  final bool active;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppFormPanel>()?.active ??
      false;

  @override
  bool updateShouldNotify(AppFormPanel oldWidget) => active != oldWidget.active;
}
