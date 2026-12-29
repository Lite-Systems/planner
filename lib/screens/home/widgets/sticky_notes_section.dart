import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_form.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../models/sticky_note.dart';
import '../../../providers/sticky_notes_provider.dart';
import '../../shell/app_sections.dart';
import '../../../core/widgets/app_alert.dart';

/// "Sticky notes" on Today: the saved notes as flat paper tiles,
/// then a tile that adds one. Tapping a note edits it; delete is in the editor.
class StickyNotesSection extends StatelessWidget {
  const StickyNotesSection({super.key});

  static const _gap = AppSpacing.md;

  @override
  Widget build(BuildContext context) => Consumer<StickyNotesProvider>(
    builder: (context, provider, _) => LayoutBuilder(
      builder: (context, constraints) {
        final notes = provider.notes;
        final width = constraints.maxWidth;
        final columns = width < 560
            ? 2
            : width < 860
            ? 3
            : width < 1160
            ? 4
            : 5;
        final tileWidth = ((width - _gap * (columns - 1)) / columns).clamp(
          0.0,
          280.0,
        );
        // Larger text needs taller paper.
        final textScale = MediaQuery.textScalerOf(
          context,
        ).scale(1).clamp(1.0, 1.5);
        final size = Size(
          tileWidth,
          (tileWidth * 0.68).clamp(124.0, 204.0) * textScale,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'stickyNotes'.tr(),
                style: AppText.cardTitle(context),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final note in notes)
                  _NoteTile(key: ValueKey(note.id), note: note, size: size),
                _AddNoteTile(size: size, showHint: notes.isEmpty),
              ],
            ),
          ],
        );
      },
    ),
  );

  static Future<void> openEditor(BuildContext context, {StickyNote? note}) =>
      showAppSheet<void>(
        context,
        _NoteEditor(
          note: note,
          provider: context.read<StickyNotesProvider>(),
          shell: AppShellScope.read(context),
        ),
      );
}

({Color paper, Color ink}) _colorsOf(BuildContext context, int index) {
  final palette = StickyNotePalette
      .colors[index.clamp(0, StickyNotePalette.colors.length - 1)];
  return AppColors.isDark(context)
      ? (paper: palette.darkPaper, ink: palette.darkInk)
      : (paper: palette.base, ink: palette.ink);
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({super.key, required this.note, required this.size});

  final StickyNote note;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final (:paper, :ink) = _colorsOf(context, note.colorIndex);
    final now = DateTime.now();
    final updated = DateUtils.isSameDay(note.updatedAt, now)
        ? DateFormat('HH:mm', 'en').format(note.updatedAt)
        : DateFormat.MMMd(context.locale.toString()).format(note.updatedAt);
    final footer = AppText.caption(
      context,
    ).copyWith(color: ink, fontWeight: FontWeight.w600);
    return SizedBox.fromSize(
      size: size,
      child: CupertinoButton(
        key: ValueKey('note-${note.id}'),
        padding: const EdgeInsets.all(14),
        color: paper,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onPressed: () => StickyNotesSection.openEditor(context, note: note),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final style = AppText.note(context).copyWith(
                    color: ink,
                    fontWeight: note.isBold ? FontWeight.w600 : null,
                    fontStyle: note.isItalic ? FontStyle.italic : null,
                  );
                  final line =
                      MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                      style.height!;
                  return Text(
                    note.content,
                    maxLines: (constraints.maxHeight / line).floor().clamp(
                      1,
                      20,
                    ),
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                if (note.isImportant) ...[
                  Icon(
                    CupertinoIcons.exclamationmark_circle_fill,
                    size: 16,
                    // Notes keep their paper color in dark mode too.
                    color: AppColors.dangerText.color,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Expanded(
                  child: Text(
                    note.isImportant ? 'stickyImportant'.tr() : updated,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: footer,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddNoteTile extends StatelessWidget {
  const _AddNoteTile({required this.size, required this.showHint});

  final Size size;
  final bool showHint;

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
    size: size,
    child: CupertinoButton(
      key: const ValueKey('note-add'),
      padding: EdgeInsets.zero,
      onPressed: () => StickyNotesSection.openEditor(context),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: AppCard.container(
          context,
          radius: AppRadius.lg,
          color: AppColors.backgroundColor(context),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.add,
              size: 22,
              color: AppColors.primaryText(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: Text(
                'stickyAddNote'.tr(),
                textAlign: TextAlign.center,
                style: AppText.bodySecondary(context).copyWith(
                  color: AppColors.primaryText(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (showHint) ...[
              const SizedBox(height: AppSpacing.xs),
              Flexible(
                child: Text(
                  'stickyEmptyHint'.tr(),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption(context),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.provider, this.note, this.shell});

  final StickyNotesProvider provider;
  final StickyNote? note;

  /// Asked before the navigation bar closes the sheet.
  final AppShellScope? shell;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _text = TextEditingController(text: widget.note?.content ?? '')
    ..addListener(() => setState(() {}));
  late final int _initialColor =
      widget.note?.colorIndex ??
      widget.provider.notes.length % StickyNotePalette.colors.length;
  late int _color = _initialColor;
  late bool _bold = widget.note?.isBold ?? false;
  late bool _italic = widget.note?.isItalic ?? false;
  late bool _important = widget.note?.isImportant ?? false;

  @override
  void initState() {
    super.initState();
    widget.shell?.registerForm(_isDirty);
  }

  @override
  void dispose() {
    widget.shell?.unregisterForm(_isDirty);
    _text.dispose();
    super.dispose();
  }

  bool _isDirty() {
    final content = _text.text.trim();
    final note = widget.note;
    // The style of a note without text is not worth a question.
    if (note == null) return content.isNotEmpty;
    return content != note.content.trim() ||
        _color != _initialColor ||
        _bold != note.isBold ||
        _italic != note.isItalic ||
        _important != note.isImportant;
  }

  Future<void> _close() async {
    if (!_isDirty() || await showDiscardChangesDialog(context)) {
      if (mounted) Navigator.pop(context);
    }
  }

  void _save() {
    final note = widget.note;
    final now = DateTime.now();
    widget.provider.save(
      StickyNote(
        id: note?.id ?? '',
        content: _text.text.trim(),
        colorIndex: _color,
        isBold: _bold,
        isItalic: _italic,
        isImportant: _important,
        createdAt: note?.createdAt ?? now,
        updatedAt: note?.updatedAt ?? now,
      ),
    );
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final confirmed = await showCupertinoDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AppAlert(
        title: Text('stickyDeleteConfirmTitle'.tr()),
        content: Text('stickyDeleteConfirmBody'.tr()),
        actions: [
          AppAlertAction(
            onPressed: () => Navigator.pop(context, false),
            child: Text('cancel'.tr()),
          ),
          AppAlertAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text('delete'.tr()),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    widget.provider.delete(widget.note!.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.note != null;
    final canSave = _text.text.trim().isNotEmpty && _isDirty();
    final muted = AppColors.secondaryLabel(context);
    return PopScope(
      canPop: !_isDirty(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (editing ? 'stickyEdit' : 'stickyNew').tr(),
                    style: AppText.heading(context),
                  ),
                ),
                if (editing)
                  CupertinoButton(
                    key: const ValueKey('note-delete'),
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(44, 44),
                    onPressed: _delete,
                    child: Icon(
                      CupertinoIcons.delete,
                      size: 20,
                      color: AppColors.danger(context),
                      semanticLabel: 'delete'.tr(),
                    ),
                  ),
                CupertinoButton(
                  key: const ValueKey('note-close'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: _close,
                  child: Icon(
                    CupertinoIcons.xmark,
                    size: 18,
                    color: muted,
                    semanticLabel: 'cancel'.tr(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            CupertinoTextField(
              key: const ValueKey('note-text'),
              controller: _text,
              minLines: 3,
              maxLines: 8,
              autofocus: !editing,
              textCapitalization: TextCapitalization.sentences,
              placeholderStyle: AppText.placeholder(context),
              placeholder: 'stickyHint'.tr(),
              padding: const EdgeInsets.all(AppSpacing.md),
              maxLength: 1000,
              style: AppText.body(context).copyWith(
                fontWeight: _bold ? FontWeight.w600 : null,
                fontStyle: _italic ? FontStyle.italic : null,
              ),
              decoration: AppCard.container(context, radius: AppRadius.md),
            ),
            const SizedBox(height: AppSpacing.md),
            // Each applies to the whole note.
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _FormatToggle(
                  icon: CupertinoIcons.bold,
                  label: 'stickyBold'.tr(),
                  active: _bold,
                  onTap: () => setState(() => _bold = !_bold),
                ),
                _FormatToggle(
                  icon: CupertinoIcons.italic,
                  label: 'stickyItalic'.tr(),
                  active: _italic,
                  onTap: () => setState(() => _italic = !_italic),
                ),
                _FormatToggle(
                  icon: CupertinoIcons.exclamationmark_circle,
                  label: 'stickyImportant'.tr(),
                  active: _important,
                  onTap: () => setState(() => _important = !_important),
                ),
              ],
            ),
            if (_important) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'stickyImportantHint'.tr(),
                textAlign: TextAlign.center,
                style: AppText.caption(context),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < StickyNotePalette.colors.length; i++)
                  _PaperChoice(
                    index: i,
                    selected: _color == i,
                    onTap: () => setState(() => _color = i),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            CupertinoButton(
              key: const ValueKey('note-save'),
              color: AppColors.primary(context),
              disabledColor: AppColors.elevatedBackground(context),
              borderRadius: BorderRadius.circular(AppRadius.xxl),
              minimumSize: const Size(44, 48),
              onPressed: canSave ? _save : null,
              child: Text(
                'save'.tr(),
                style: AppText.cardTitle(context).copyWith(
                  color: canSave ? AppColors.onPrimary(context) : muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selected toggles fill with the text colour, like the filter chips.
class _FormatToggle extends StatelessWidget {
  const _FormatToggle({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(52, 44),
      color: active
          ? AppColors.label.resolveFrom(context)
          : AppColors.elevatedBackground(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      onPressed: onTap,
      child: Icon(
        icon,
        size: 18,
        color: active
            ? AppColors.backgroundColor(context)
            : AppColors.secondaryLabel(context),
        semanticLabel: label,
      ),
    ),
  );
}

class _PaperChoice extends StatelessWidget {
  const _PaperChoice({
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (:paper, :ink) = _colorsOf(context, index);
    return Semantics(
      selected: selected,
      label: '${'pickColor'.tr()} ${index + 1}',
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: paper,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? AppColors.label.resolveFrom(context)
                  : AppColors.separator(context),
              width: selected ? 2.5 : 1,
            ),
          ),
          child: selected
              ? Icon(CupertinoIcons.check_mark, size: 16, color: ink)
              : null,
        ),
      ),
    );
  }
}
