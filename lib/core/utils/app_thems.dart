import 'package:flutter/cupertino.dart';

import 'app_colors.dart';
import 'app_palette.dart';
import 'app_tokens.dart';

/// Creates a TextStyle with `inherit: false` (required by CupertinoTextThemeData)
/// so Flutter can interpolate between light/dark theme styles without crashing.
TextStyle _t({
  required Color color,
  double fontSize = 15,
  FontWeight fontWeight = FontWeight.w400,
}) => TextStyle(
  fontFamily: AppText.family,
  inherit: false,
  color: color,
  fontSize: fontSize,
  fontWeight: fontWeight,
  decoration: TextDecoration.none,
  textBaseline: TextBaseline.alphabetic,
);

class AppThems {
  static CupertinoThemeData lightTheme([AppPalette? palette]) =>
      _theme(Brightness.light, palette ?? AppPalette.fallback);

  static CupertinoThemeData darkTheme([AppPalette? palette]) =>
      _theme(Brightness.dark, palette ?? AppPalette.fallback);

  static CupertinoThemeData _theme(Brightness brightness, AppPalette palette) {
    final shades = palette.of(brightness);
    Color of(CupertinoDynamicColor color) =>
        brightness == Brightness.dark ? color.darkColor : color.color;
    TextStyle strong(Color color, double size) =>
        _t(color: color, fontSize: size, fontWeight: FontWeight.w600);
    final label = of(AppColors.label);
    return CupertinoThemeData(
      textTheme: CupertinoTextThemeData(
        textStyle: _t(color: of(AppColors.label)),
        dateTimePickerTextStyle: strong(label, 16),
        pickerTextStyle: strong(label, 17),
        navTitleTextStyle: strong(label, 18),
        navActionTextStyle: strong(shades.primary, 16),
        actionTextStyle: strong(shades.primary, 16),
        tabLabelTextStyle: _t(color: of(AppColors.muted), fontSize: 12),
      ),
      primaryColor: shades.primary,
      primaryContrastingColor: shades.onPrimary,
      barBackgroundColor: of(AppColors.background),
      scaffoldBackgroundColor: of(AppColors.background),
      brightness: brightness,
      applyThemeToAll: true,
    );
  }
}
