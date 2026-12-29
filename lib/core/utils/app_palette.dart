import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import 'app_colors.dart';
import 'project_colors.dart';

/// The colours that follow the primary colour the user picked. Each is moved
/// lighter or darker until the text on and around it stays readable.
class AppPalette {
  factory AppPalette(Color seed) {
    final opaque = Color(seed.toARGB32() | 0xFF000000);
    if (opaque.toARGB32() == _last?.seed.toARGB32()) return _last!;
    return _last = AppPalette._(opaque);
  }

  AppPalette._(this.seed)
    : light = AppShades._(seed, dark: false),
      dark = AppShades._(seed, dark: true);

  static AppPalette? _last;

  static const defaultSeed = Color(0xFF4F46E5);
  static final fallback = AppPalette(defaultSeed);

  /// The choices offered in Settings.
  static const presets = [
    defaultSeed,
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
    Color(0xFFC026D3),
    Color(0xFFE11D48),
    Color(0xFFEA580C),
    Color(0xFFCA8A04),
    Color(0xFF16A34A),
    Color(0xFF17565F),
    Color(0xFF475569),
  ];

  final Color seed;
  final AppShades light;
  final AppShades dark;

  AppShades of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  bool operator ==(Object other) =>
      other is AppPalette && other.seed.toARGB32() == seed.toARGB32();

  @override
  int get hashCode => seed.toARGB32();
}

/// One palette's colours in light or in dark mode.
class AppShades {
  factory AppShades._(Color seed, {required bool dark}) {
    Color pick(CupertinoDynamicColor c) => dark ? c.darkColor : c.color;
    final hsl = HSLColor.fromColor(seed);
    final page = pick(AppColors.background);
    final panel = pick(AppColors.panel);
    final elevated = pick(AppColors.elevated);

    // The current item: a tint that every kind of text can sit on.
    final texts = [
      pick(AppColors.label),
      pick(AppColors.muted),
      pick(AppColors.successText),
      pick(AppColors.dangerText),
    ];
    final marks = [for (final hue in ProjectColors.hues) pick(hue)];
    var share = dark ? 0.24 : 0.11;
    var selected = _mix(page, seed, share);
    while (share > 0 &&
        (texts.any((t) => contrast(t, selected) < 4.6) ||
            marks.any((m) => contrast(m, selected) < 3.05))) {
      share = math.max(0, share - 0.01);
      selected = _mix(page, seed, share);
    }

    final onPrimary = dark
        ? _at(hsl, 0.1, saturation: 0.6)
        : const Color(0xFFFFFFFF);
    final surfaces = [page, panel, elevated, selected];
    bool readable(Color c) {
      if (contrast(onPrimary, c) < 4.6) return false;
      if (surfaces.any((s) => contrast(c, s) < 4.6)) return false;
      final badge = AppColors.readableOn(c, dark: dark);
      return [
        page,
        panel,
      ].every((s) => contrast(badge, _mix(s, c, 0.1)) >= 4.6);
    }

    final primary = _seek(hsl, lighter: dark, done: readable);

    // The meter is dark in both themes, so that the running colour shows.
    final meter = _seek(
      hsl
          .withSaturation(math.min(hsl.saturation, 0.55))
          .withLightness(dark ? 0.26 : 0.2),
      lighter: false,
      done: (c) => contrast(AppColors.live, c) >= 4.7,
    );
    final meterLine = _seek(
      HSLColor.fromColor(_mix(meter, AppColors.onMeter, 0.16)),
      lighter: false,
      done: (c) => contrast(AppColors.onMeter, c) >= 4.6,
    );
    final onMeterMuted = _seek(
      hsl.withSaturation(math.min(hsl.saturation, 0.35)).withLightness(0.78),
      lighter: true,
      done: (c) => contrast(c, meter) >= 4.7,
    );
    final expense = _mix(pick(AppColors.control), primary, 0.2);

    return AppShades._of(
      primary: primary,
      onPrimary: onPrimary,
      selected: selected,
      meter: meter,
      meterLine: meterLine,
      onMeterMuted: onMeterMuted,
      chartExpense: dark ? _mix(expense, page, 0.25) : _mix(expense, page, 0.2),
    );
  }

  const AppShades._of({
    required this.primary,
    required this.onPrimary,
    required this.selected,
    required this.meter,
    required this.meterLine,
    required this.onMeterMuted,
    required this.chartExpense,
  });

  /// Both the fill of main actions and the colour of links and icons.
  final Color primary;
  final Color onPrimary;
  final Color selected;
  final Color meter;
  final Color meterLine;
  final Color onMeterMuted;
  final Color chartExpense;

  static double contrast(Color a, Color b) {
    final (x, y) = (a.computeLuminance(), b.computeLuminance());
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  static Color _mix(Color a, Color b, double t) =>
      Color(Color.lerp(a, b, t)!.toARGB32());

  static Color _at(HSLColor hsl, double lightness, {double? saturation}) =>
      Color(
        hsl
            .withSaturation(
              saturation == null
                  ? hsl.saturation
                  : math.min(hsl.saturation, saturation),
            )
            .withLightness(lightness.clamp(0.0, 1.0))
            .toColor()
            .toARGB32(),
      );

  /// The nearest lightness of [hsl] in one direction that is [done].
  static Color _seek(
    HSLColor hsl, {
    required bool lighter,
    required bool Function(Color) done,
  }) {
    var lightness = hsl.lightness;
    var color = _at(hsl, lightness);
    while (!done(color) && (lighter ? lightness < 1 : lightness > 0)) {
      lightness = (lightness + (lighter ? 0.005 : -0.005)).clamp(0.0, 1.0);
      color = _at(hsl, lightness);
    }
    return color;
  }
}

/// Gives the widgets below it the palette of the chosen primary colour.
class AppPaletteScope extends InheritedWidget {
  const AppPaletteScope({
    super.key,
    required this.palette,
    required super.child,
  });

  final AppPalette palette;

  static AppPalette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppPaletteScope>()?.palette ??
      AppPalette.fallback;

  @override
  bool updateShouldNotify(AppPaletteScope oldWidget) =>
      oldWidget.palette != palette;
}
