import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/app_colors.dart';
import '../../../core/utils/app_palette.dart';
import '../../../core/utils/app_tokens.dart';
import '../../../core/widgets/app_form.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../providers/settings_provider.dart';

/// `#RRGGBB`.
String hexOf(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Color? colorOfHex(String text) {
  final digits = text.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(digits)) return null;
  return Color(0xFF000000 | int.parse(digits, radix: 16));
}

Future<void> showPrimaryColorSheet(BuildContext context) =>
    showAppSheet<void>(context, const PrimaryColorSheet(), tall: true);

/// Picks the primary colour. The preview follows each change, and the app
/// takes the colour once the change is finished.
class PrimaryColorSheet extends StatefulWidget {
  const PrimaryColorSheet({super.key});

  @override
  State<PrimaryColorSheet> createState() => _PrimaryColorSheetState();
}

class _PrimaryColorSheetState extends State<PrimaryColorSheet> {
  late Color _color = context.read<SettingsProvider>().primaryColor;
  late HSLColor _hsl = HSLColor.fromColor(_color);
  late final _hex = TextEditingController(text: hexOf(_color));

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _save() => context.read<SettingsProvider>().setPrimaryColor(_color);

  void _pick(Color color, {bool typed = false}) {
    setState(() {
      _color = color;
      _hsl = HSLColor.fromColor(color);
    });
    if (!typed) _hex.text = hexOf(color);
    _save();
  }

  void _slide(HSLColor hsl) {
    setState(() {
      _hsl = hsl;
      _color = Color(hsl.toColor().toARGB32());
    });
    _hex.text = hexOf(_color);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette(_color);
    return AppPaletteScope(
      palette: palette,
      child: Builder(
        builder: (context) => SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('primaryColor'.tr(), style: AppText.heading(context)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'primaryColorInfo'.tr(),
                style: AppText.bodySecondary(context),
              ),
              const SizedBox(height: AppSpacing.lg),
              const _Preview(),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final preset in AppPalette.presets)
                    _Swatch(
                      color: preset,
                      selected: preset.toARGB32() == _color.toARGB32(),
                      onTap: () => _pick(preset),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('customColor'.tr(), style: AppText.cardTitle(context)),
              const SizedBox(height: AppSpacing.sm),
              _Slider(
                name: 'hue',
                label: 'colorHue'.tr(),
                value: _hsl.hue / 360,
                colors: [
                  for (var h = 0; h <= 360; h += 60)
                    HSLColor.fromAHSL(1, h % 360, 0.8, 0.5).toColor(),
                ],
                onChanged: (v) => _slide(
                  _hsl
                      .withHue((v * 360).clamp(0, 359.9))
                      .withSaturation(
                        _hsl.saturation < 0.05 ? 0.7 : _hsl.saturation,
                      )
                      .withLightness(
                        _hsl.lightness < 0.05 || _hsl.lightness > 0.95
                            ? 0.5
                            : _hsl.lightness,
                      ),
                ),
                onDone: _save,
              ),
              _Slider(
                name: 'saturation',
                label: 'colorSaturation'.tr(),
                value: _hsl.saturation,
                colors: [
                  _hsl.withSaturation(0).toColor(),
                  _hsl.withSaturation(1).toColor(),
                ],
                onChanged: (v) => _slide(_hsl.withSaturation(v)),
                onDone: _save,
              ),
              _Slider(
                name: 'lightness',
                label: 'colorShade'.tr(),
                value: _hsl.lightness,
                colors: [
                  for (final l in [0.0, 0.5, 1.0])
                    _hsl.withLightness(l).toColor(),
                ],
                onChanged: (v) => _slide(_hsl.withLightness(v)),
                onDone: _save,
              ),
              const SizedBox(height: AppSpacing.sm),
              Directionality(
                textDirection: TextDirection.ltr,
                child: AppTextField(
                  key: const ValueKey('primary-color-hex'),
                  controller: _hex,
                  placeholder: '#4F46E5',
                  semanticLabel: 'colorHex'.tr(),
                  onChanged: (text) {
                    final color = colorOfHex(text);
                    if (color != null) _pick(color, typed: true);
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [
                  AppTextButton(
                    key: const ValueKey('primary-color-reset'),
                    label: 'resetToDefault'.tr(),
                    onPressed: () => _pick(AppPalette.defaultSeed),
                  ),
                  AppButton(
                    key: const ValueKey('primary-color-done'),
                    label: 'done'.tr(),
                    onPressed: () {
                      _save();
                      Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      key: const ValueKey('primary-color-preview'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppCard.container(context, radius: AppRadius.lg),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          const AppMark(size: 40),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                AppBadge('preview'.tr(), color: AppColors.primaryText(context)),
                const AppProgressBar(value: 0.65),
              ],
            ),
          ),
          Container(
            width: 56,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              CupertinoIcons.checkmark_alt,
              size: 18,
              color: AppColors.onPrimary(context),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: hexOf(color),
    child: CupertinoButton(
      key: ValueKey('primary-color-${hexOf(color)}'),
      padding: EdgeInsets.zero,
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Container(
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? AppColors.label.resolveFrom(context)
                : const Color(0x00000000),
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected
              ? Icon(
                  CupertinoIcons.checkmark_alt,
                  size: 16,
                  color: AppShades.contrast(color, CupertinoColors.white) >= 3
                      ? CupertinoColors.white
                      : CupertinoColors.black,
                )
              : null,
        ),
      ),
    ),
  );
}

/// A slider over the colours it moves through.
class _Slider extends StatelessWidget {
  const _Slider({
    required this.name,
    required this.label,
    required this.value,
    required this.colors,
    required this.onChanged,
    required this.onDone,
  });

  final String name;
  final String label;
  final double value;
  final List<Color> colors;
  final ValueChanged<double> onChanged;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: Text(label, style: AppText.bodySecondary(context)),
      ),
      Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: colors,
              ),
            ),
          ),
          Semantics(
            label: label,
            child: SizedBox(
              width: double.infinity,
              child: CupertinoSlider(
                key: ValueKey('primary-color-$name'),
                value: value.clamp(0.0, 1.0),
                activeColor: const Color(0x00000000),
                onChanged: onChanged,
                onChangeEnd: (_) => onDone(),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
