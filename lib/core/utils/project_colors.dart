import 'package:flutter/cupertino.dart';

import 'app_colors.dart';

/// The four colours a project can have. Each project is stored with the index
/// of its colour, so the order must not change.
abstract final class ProjectColors {
  static const hues = [
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFF2E7CC4),
      darkColor: Color(0xFF4A97DD),
    ),
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFFAB7C18),
      darkColor: Color(0xFFB8902F),
    ),
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFF136B45),
      darkColor: Color(0xFF349E6A),
    ),
    CupertinoDynamicColor.withBrightness(
      color: Color(0xFFCB5B7F),
      darkColor: Color(0xFFD47695),
    ),
  ];

  /// Translation keys, in the order of [hues].
  static const names = ['colorBlue', 'colorAmber', 'colorGreen', 'colorPink'];

  /// The colour of a project nobody chose one for. It is worked out from the
  /// id, so it is the same on every device and after every restart, which
  /// [String.hashCode] does not promise.
  static int automatic(String projectId) {
    var hash = 0x811c9dc5;
    for (final unit in projectId.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return (hash ^ (hash >> 16)) % hues.length;
  }

  /// For dots and bars.
  static Color hue(BuildContext context, int index) =>
      hues[index].resolveFrom(context);

  /// For an icon on [tint].
  static Color ink(BuildContext context, int index) => Color.lerp(
    AppColors.label.resolveFrom(context),
    hue(context, index),
    0.78,
  )!;

  static Color tint(BuildContext context, int index) => Color.lerp(
    AppColors.backgroundColor(context),
    hue(context, index),
    0.17,
  )!;
}
