import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../screens/shell/app_sections.dart';
import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';
import 'app_navigation_bar.dart';

const _discardRoute = 'discard-changes';

/// Asks whether to discard unsaved edits. Returns true when the user chooses
/// Discard, and false at once if the question is already open.
Future<bool> showDiscardChangesDialog(BuildContext context) async {
  Route<dynamic>? top;
  Navigator.of(context).popUntil((route) {
    top = route;
    return true;
  });
  if (top?.settings.name == _discardRoute) return false;
  final discard = await showCupertinoDialog<bool>(
    useRootNavigator: false,
    routeSettings: const RouteSettings(name: _discardRoute),
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text('discardChangesQuestion'.tr()),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(context, false),
          child: Text('keepEditing'.tr()),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(context, true),
          child: Text('discard'.tr()),
        ),
      ],
    ),
  );
  return discard ?? false;
}

/// Editor scaffold: Cancel, title, optional delete, and one orange Save pill.
class AppFormPage extends StatefulWidget {
  const AppFormPage({
    super.key,
    required this.title,
    required this.child,
    required this.changes,
    required this.isDirty,
    required this.onSave,
    this.onDelete,
    this.deleteButtonKey,
    this.isSaving = false,
    this.scrollController,
  });

  final String title;
  final Widget child;

  /// Fires when a text field changes, so that leaving is checked against what
  /// is typed now. Other fields rebuild the form themselves.
  final Listenable changes;
  final bool Function() isDirty;
  final Future<void> Function() onSave;
  final VoidCallback? onDelete;
  final Key? deleteButtonKey;
  final bool isSaving;
  final ScrollController? scrollController;

  @override
  State<AppFormPage> createState() => _AppFormPageState();
}

class _AppFormPageState extends State<AppFormPage> {
  AppShellScope? _shell;

  bool _isDirty() => widget.isDirty();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shell != null) return;
    _shell = AppShellScope.read(context)?..registerForm(_isDirty);
  }

  @override
  void dispose() {
    _shell?.unregisterForm(_isDirty);
    super.dispose();
  }

  Future<void> _onPop() async {
    if (!widget.isDirty()) {
      Navigator.of(context).pop();
      return;
    }
    if (await showDiscardChangesDialog(context) && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.changes,
      builder: (context, child) => PopScope(
        canPop: !widget.isDirty(),
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          await _onPop();
        },
        child: child!,
      ),
      child: CupertinoPageScaffold(
        navigationBar: AppNavigationBar(
          middle: Text(widget.title),
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: _onPop,
            child: Text('cancel'.tr()),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onDelete != null)
                CupertinoButton(
                  key: widget.deleteButtonKey,
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                  minimumSize: const Size(44, 44),
                  onPressed: widget.isSaving ? null : widget.onDelete,
                  child: Text(
                    'delete'.tr(),
                    style: const TextStyle(
                      color: CupertinoColors.destructiveRed,
                    ),
                  ),
                ),
              _SavePill(
                saving: widget.isSaving,
                onPressed: widget.isSaving ? null : widget.onSave,
              ),
            ],
          ),
        ),
        child: SafeArea(
          child: AppLayout.constrain(
            ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [widget.child],
            ),
          ),
        ),
      ),
    );
  }
}

class _SavePill extends StatelessWidget {
  const _SavePill({required this.saving, required this.onPressed});

  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !saving,
      label: 'save'.tr(),
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        // Disabling would fade the spinner; taps while saving do nothing.
        onPressed: saving ? () {} : onPressed,
        child: Container(
          key: const ValueKey('form-save'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Keeps the pill's size while the spinner shows.
              Opacity(
                opacity: saving ? 0 : 1,
                child: Text(
                  'save'.tr(),
                  style: AppText.caption(context).copyWith(
                    color: AppColors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (saving)
                const Positioned.fill(
                  child: OverflowBox(
                    minWidth: 0,
                    minHeight: 0,
                    maxWidth: 16,
                    maxHeight: 16,
                    child: CupertinoActivityIndicator(
                      radius: 8,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label above, control, then error or hint below.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.label,
    required this.child,
    this.error,
    this.hint,
  });

  final String label;
  final Widget child;
  final String? error;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.bodySecondary(context)),
          const SizedBox(height: AppSpacing.sm - 2),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                error!,
                style: AppText.micro(context).copyWith(
                  color: CupertinoColors.destructiveRed.resolveFrom(context),
                ),
              ),
            )
          else if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(hint!, style: AppText.micro(context)),
            ),
        ],
      ),
    );
  }
}

/// Shared text field: panel fill, 48px minimum height, red border on error.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.keyboardType,
    this.maxLines = 1,
    this.placeholder,
    this.suffix,
    this.semanticLabel,
    this.onChanged,
    this.error = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? placeholder;
  final Widget? suffix;
  final String? semanticLabel;
  final ValueChanged<String>? onChanged;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final field = CupertinoTextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      maxLines: maxLines,
      placeholder: placeholder,
      padding: const EdgeInsets.all(AppSpacing.md),
      style: AppText.body(context),
      decoration: AppCard.container(
        context,
        radius: AppRadius.md,
        border: Border.all(
          color: error
              ? CupertinoColors.destructiveRed.resolveFrom(context)
              : AppColors.separator(context),
        ),
      ),
      onChanged: onChanged,
    );
    Widget body = suffix == null
        ? field
        : Row(
            crossAxisAlignment: maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Expanded(child: field),
              const SizedBox(width: AppSpacing.sm),
              suffix!,
            ],
          );
    if (semanticLabel != null) {
      body = Semantics(label: semanticLabel, child: body);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: body,
    );
  }
}

/// Tappable field row: value or placeholder, trailing icon, optional clear.
class AppPickerField extends StatelessWidget {
  const AppPickerField({
    super.key,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.onClear,
    this.error = false,
    this.icon = CupertinoIcons.chevron_down,
    this.clearButtonKey,
  });

  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final bool error;
  final IconData icon;
  final Key? clearButtonKey;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    return Semantics(
      button: true,
      label: hasValue ? value! : placeholder,
      child: AppClickable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: AppCard.container(
            context,
            radius: AppRadius.md,
            border: Border.all(
              color: error
                  ? CupertinoColors.destructiveRed.resolveFrom(context)
                  : AppColors.separator(context),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  hasValue ? value! : placeholder,
                  style: AppText.body(context).copyWith(
                    color: hasValue ? null : AppColors.secondaryLabel(context),
                  ),
                ),
              ),
              if (onClear != null && hasValue)
                CupertinoButton(
                  key: clearButtonKey,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: onClear,
                  child: Icon(
                    CupertinoIcons.clear_circled_solid,
                    size: 20,
                    color: AppColors.secondaryLabel(context),
                    semanticLabel: 'clearEndDate'.tr(),
                  ),
                ),
              Icon(icon, size: 18, color: AppColors.secondaryLabel(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Amount entry with currency picker button and tabular figures.
class AppAmountField extends StatelessWidget {
  const AppAmountField({
    super.key,
    required this.controller,
    required this.currencyLabel,
    required this.onPickCurrency,
    this.focusNode,
    this.error = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String currencyLabel;
  final VoidCallback onPickCurrency;
  final FocusNode? focusNode;
  final bool error;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: CupertinoTextField(
              controller: controller,
              focusNode: focusNode,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              padding: const EdgeInsets.all(AppSpacing.md),
              style: AppText.amount(
                context,
                AppColors.label.resolveFrom(context),
              ).copyWith(fontSize: 15),
              decoration: AppCard.container(
                context,
                radius: AppRadius.md,
                border: Border.all(
                  color: error
                      ? CupertinoColors.destructiveRed.resolveFrom(context)
                      : AppColors.separator(context),
                ),
              ),
              onChanged: onChanged,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Semantics(
          button: true,
          label: currencyLabel,
          child: CupertinoButton(
            color: AppColors.elevatedBackground(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            minimumSize: const Size(44, 48),
            onPressed: onPickCurrency,
            child: Text(
              currencyLabel,
              style: AppText.body(
                context,
              ).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

/// Single wrapper for [CupertinoSlidingSegmentedControl] using design tokens.
class AppSegmented<T extends Object> extends StatelessWidget {
  const AppSegmented({
    super.key,
    required this.groupValue,
    required this.children,
    required this.onValueChanged,
    this.labelBuilder,
  });

  final T groupValue;
  final Map<T, Widget> children;
  final ValueChanged<T> onValueChanged;
  final Widget Function(BuildContext context, T value, bool selected)?
  labelBuilder;

  @override
  Widget build(BuildContext context) {
    final styled = labelBuilder != null
        ? {
            for (final entry in children.entries)
              entry.key: labelBuilder!(
                context,
                entry.key,
                entry.key == groupValue,
              ),
          }
        : children;
    return CupertinoSlidingSegmentedControl<T>(
      backgroundColor: AppColors.elevatedBackground(context),
      thumbColor: AppColors.cardBackground(context),
      groupValue: groupValue,
      children: styled,
      onValueChanged: (value) {
        if (value != null) onValueChanged(value);
      },
    );
  }
}

/// Shown in place of the choices when a form has no categories yet.
class AppNoCategories extends StatelessWidget {
  const AppNoCategories({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.md,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text('noCategories'.tr(), style: AppText.body(context)),
      CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onAdd,
        child: Text(
          'addCategory'.tr(),
          style: AppText.body(context).copyWith(
            color: AppColors.primaryText(context),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

/// Scrolls to [key] and focuses [focusNode] after validation errors.
Future<void> focusFirstInvalidField(
  BuildContext context,
  ScrollController scrollController,
  GlobalKey key,
  FocusNode focusNode,
) async {
  final target = key.currentContext;
  if (target != null) {
    await Scrollable.ensureVisible(
      target,
      duration: AppMotion.of(context, const Duration(milliseconds: 200)),
      curve: Curves.easeOut,
    );
  }
  if (context.mounted) focusNode.requestFocus();
}
