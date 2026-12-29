import 'package:flutter/cupertino.dart';

import 'app_colors.dart';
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
  static CupertinoThemeData lightTheme() => _theme(Brightness.light);

  static CupertinoThemeData darkTheme() => _theme(Brightness.dark);

  static CupertinoThemeData _theme(Brightness brightness) {
    Color of(CupertinoDynamicColor color) =>
        brightness == Brightness.dark ? color.darkColor : color.color;
    TextStyle strong(CupertinoDynamicColor color, double size) =>
        _t(color: of(color), fontSize: size, fontWeight: FontWeight.w600);
    return CupertinoThemeData(
      textTheme: CupertinoTextThemeData(
        textStyle: _t(color: of(AppColors.label)),
        dateTimePickerTextStyle: strong(AppColors.label, 16),
        pickerTextStyle: strong(AppColors.label, 17),
        navTitleTextStyle: strong(AppColors.label, 18),
        navActionTextStyle: strong(AppColors.primaryTextColor, 16),
        actionTextStyle: strong(AppColors.primaryTextColor, 16),
        tabLabelTextStyle: _t(color: of(AppColors.muted), fontSize: 12),
      ),
      primaryColor: of(AppColors.primaryTextColor),
      primaryContrastingColor: of(AppColors.onPrimaryFill),
      barBackgroundColor: of(AppColors.background),
      scaffoldBackgroundColor: of(AppColors.background),
      brightness: brightness,
      applyThemeToAll: true,
    );
  }
}
