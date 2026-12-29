import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../../screens/shell/app_sections.dart';
import '../utils/app_colors.dart';
import '../utils/app_layout.dart';
import '../utils/app_tokens.dart';
import '../utils/form_route.dart';
import 'app_navigation_bar.dart';
import 'app_alert.dart';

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
    builder: (context) => AppAlert(
      title: Text('discardChangesQuestion'.tr()),
      actions: [
        AppAlertAction(
          onPressed: () => Navigator.pop(context, false),
          child: Text('keepEditing'.tr()),
        ),
        AppAlertAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(context, true),
          child: Text('discard'.tr()),
        ),
      ],
    ),
  );
  return discard ?? false;
}

/// Editor scaffold: title, Cancel, optional delete, and one Save button. They
/// stand in the header of a page, and around the fields of a panel.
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
  /// Keeps the fields when a resize turns the page into a panel.
  final _fieldsKey = GlobalKey();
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
      child: AppFormPanel.of(context) ? _panel(context) : _page(context),
    );
  }

  Widget _cancel() => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: _onPop,
    child: Text('cancel'.tr()),
  );

  Widget? _delete(BuildContext context) => widget.onDelete == null
      ? null
      : CupertinoButton(
          key: widget.deleteButtonKey,
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: widget.isSaving ? null : widget.onDelete,
          child: Text(
            'delete'.tr(),
            style: TextStyle(color: AppColors.danger(context)),
          ),
        );

  Widget _save({bool large = false}) => _SavePill(
    saving: widget.isSaving,
    large: large,
    onPressed: widget.isSaving ? null : widget.onSave,
  );

  Widget _page(BuildContext context) => CupertinoPageScaffold(
    navigationBar: AppNavigationBar(
      middle: Text(widget.title),
      leading: _cancel(),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: [?_delete(context), _save()],
      ),
    ),
    child: SafeArea(
      child: AppLayout.constrain(
        SingleChildScrollView(
          controller: widget.scrollController,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: KeyedSubtree(key: _fieldsKey, child: widget.child),
        ),
      ),
    ),
  );

  Widget _panel(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: AppNavigationBar(
          canGoBack: false,
          inset: AppSpacing.xxl,
          middle: Text(widget.title),
          trailing: CupertinoButton(
            key: const ValueKey('form-close'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: _onPop,
            child: Icon(
              CupertinoIcons.xmark,
              size: 20,
              color: AppColors.secondaryLabel(context),
              semanticLabel: 'close'.tr(),
            ),
          ),
        ),
      ),
      Flexible(
        child: SingleChildScrollView(
          controller: widget.scrollController,
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
          child: KeyedSubtree(key: _fieldsKey, child: widget.child),
        ),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.separator(context))),
        ),
        child: Row(
          children: [
            ?_delete(context),
            const Spacer(),
            _cancel(),
            const SizedBox(width: AppSpacing.xl),
            _save(large: true),
          ],
        ),
      ),
    ],
  );
}

class _SavePill extends StatelessWidget {
  const _SavePill({
    required this.saving,
    required this.onPressed,
    this.large = false,
  });

  final bool saving;
  final bool large;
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
          padding: EdgeInsets.symmetric(
            horizontal: large ? 36 : AppSpacing.lg,
            vertical: large ? 11 : AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.primary(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Keeps the pill's size while the spinner shows.
              Opacity(
                opacity: saving ? 0 : 1,
                child: Text(
                  'save'.tr(),
                  style: AppText.body(context).copyWith(
                    fontSize: large ? 15 : 14,
                    color: AppColors.onPrimary(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (saving)
                Positioned.fill(
                  child: OverflowBox(
                    minWidth: 0,
                    minHeight: 0,
                    maxWidth: 16,
                    maxHeight: 16,
                    child: CupertinoActivityIndicator(
                      radius: 8,
                      color: AppColors.onPrimary(context),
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
                style: AppText.micro(
                  context,
                ).copyWith(color: AppColors.danger(context)),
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
    this.fill,
  });

  final TextEditingController controller;

  /// The field's background, for fields that sit on a card.
  final Color? fill;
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
    final field = AppFocusRing(
      child: CupertinoTextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        maxLines: maxLines,
        placeholderStyle: AppText.placeholder(context),
        placeholder: placeholder,
        padding: const EdgeInsets.all(AppSpacing.md),
        style: AppText.body(context),
        decoration: AppCard.container(
          context,
          radius: AppRadius.md,
          color: fill,
          border: error
              ? Border.all(color: AppColors.danger(context), width: 1.5)
              : null,
        ),
        onChanged: onChanged,
      ),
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

/// Sky-blue ring around a field while it has the focus.
class AppFocusRing extends StatefulWidget {
  const AppFocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<AppFocusRing> createState() => _AppFocusRingState();
}

class _AppFocusRingState extends State<AppFocusRing> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: _focused ? Border.all(color: AppColors.live, width: 2) : null,
      ),
      child: widget.child,
    ),
  );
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
            border: error
                ? Border.all(color: AppColors.danger(context), width: 1.5)
                : null,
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
            child: AppFocusRing(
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
                  border: error
                      ? Border.all(color: AppColors.danger(context), width: 1.5)
                      : null,
                ),
                onChanged: onChanged,
              ),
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
              ).copyWith(fontWeight: FontWeight.w600),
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
      thumbColor: AppColors.backgroundColor(context),
      groupValue: groupValue,
      children: styled,
      onValueChanged: (value) {
        if (value != null) onValueChanged(value);
      },
    );
  }
}

/// The label of one [AppSegmented] choice. It shrinks before it is cut off.
class AppSegmentLabel extends StatelessWidget {
  const AppSegmentLabel(this.label, {super.key, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 40),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Keeps the room of the bold label, so choosing moves nothing.
          ExcludeSemantics(
            child: Opacity(
              opacity: 0,
              child: Text(
                label,
                style: AppText.body(
                  context,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Text(
            label,
            style: AppText.body(context).copyWith(
              fontWeight: selected ? FontWeight.w600 : null,
              color: selected ? null : AppColors.secondaryLabel(context),
            ),
          ),
        ],
      ),
    ),
  );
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
            fontWeight: FontWeight.w600,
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
