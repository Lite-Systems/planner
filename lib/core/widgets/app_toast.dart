import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';

import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';

OverlayEntry? _current;

/// How many sheets and forms are open. They need the bottom of the page for
/// themselves, so the message goes to the top while there are any.
final _covering = ValueNotifier(0);

/// Keeps the message clear of what [open] shows until that closes.
Future<T?> raiseToastWhile<T>(Future<T?> Function() open) async {
  _covering.value++;
  try {
    return await open();
  } finally {
    _covering.value--;
  }
}

void _close(OverlayEntry entry) {
  if (_current == entry) _current = null;
  if (entry.mounted) entry.remove();
}

/// Says what just happened and offers to take it back for a few seconds. A new
/// message replaces the one before.
void showUndoToast(
  OverlayState overlay, {
  required String message,
  required VoidCallback onUndo,
}) {
  final previous = _current;
  if (previous != null) _close(previous);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _UndoToast(
      message: message,
      onClose: () => _close(entry),
      onUndo: () {
        _close(entry);
        onUndo();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

class _UndoToast extends StatefulWidget {
  const _UndoToast({
    required this.message,
    required this.onClose,
    required this.onUndo,
  });

  final String message;
  final VoidCallback onClose;
  final VoidCallback onUndo;

  @override
  State<_UndoToast> createState() => _UndoToastState();
}

class _UndoToastState extends State<_UndoToast> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A screen reader needs time to read the message and reach the button.
    _timer ??= Timer(
      Duration(seconds: MediaQuery.accessibleNavigationOf(context) ? 20 : 6),
      widget.onClose,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppText.body(
      context,
    ).copyWith(color: AppColors.backgroundColor(context));
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final compact = AppLayout.of(context).isCompact;
    return ValueListenableBuilder(
      valueListenable: _covering,
      builder: (context, covering, child) => Positioned(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: covering > 0 ? AppSpacing.sm : null,
        bottom: covering > 0 ? null : keyboard + (compact ? AppSpacing.lg : 28),
        child: child!,
      ),
      child: SafeArea(
        child: Center(
          heightFactor: 1,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: AppMotion.of(context, const Duration(milliseconds: 180)),
            curve: Curves.easeOut,
            builder: (context, value, child) => Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - value)),
                child: child,
              ),
            ),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Container(
                key: const ValueKey('undo-toast'),
                constraints: const BoxConstraints(
                  minHeight: 48,
                  maxWidth: AppLayout.sheetMaxWidth,
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(18, 2, 6, 2),
                decoration: BoxDecoration(
                  color: AppColors.label.resolveFrom(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text(widget.message, style: text)),
                    const SizedBox(width: AppSpacing.sm),
                    CupertinoButton(
                      key: const ValueKey('undo'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      minimumSize: const Size(44, 44),
                      onPressed: widget.onUndo,
                      child: Text(
                        'undo'.tr(),
                        style: text.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          decorationColor: text.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
