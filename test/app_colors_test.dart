import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_palette.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/utils/project_colors.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

Color _onTint(Color color, Color surface) =>
    Color.alphaBlend(color.withValues(alpha: 0.1), surface);

void main() {
  const extremes = [
    Color(0xFF000000),
    Color(0xFFFFFFFF),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
    Color(0xFF0000FF),
    Color(0xFF808080),
  ];
  for (final seed in [...AppPalette.presets, ...extremes]) {
    for (final dark in [false, true]) {
      final palette = AppPalette(seed);
      testWidgets(
        'colours of ${seed.toARGB32().toRadixString(16)} stay readable in ${dark ? 'dark' : 'light'}',
        (tester) async {
          late BuildContext context;
          await tester.pumpWidget(
            CupertinoApp(
              theme: dark
                  ? AppThems.darkTheme(palette)
                  : AppThems.lightTheme(palette),
              builder: (context, child) =>
                  AppPaletteScope(palette: palette, child: child!),
              home: Builder(
                builder: (c) {
                  context = c;
                  return const SizedBox();
                },
              ),
            ),
          );
          expect(
            AppColors.primary(context),
            palette.of(dark ? Brightness.dark : Brightness.light).primary,
          );
          void expectContrast(
            String name,
            Color front,
            Color back, [
            double least = 4.5,
          ]) => expect(
            _contrast(front, back),
            greaterThanOrEqualTo(least),
            reason: name,
          );

          final label = AppColors.label.resolveFrom(context);
          final page = AppColors.backgroundColor(context);
          final surfaces = {
            'page': page,
            'panel': AppColors.cardBackground(context),
            'elevated': AppColors.elevatedBackground(context),
            'selected': AppColors.selected(context),
          };
          for (final MapEntry(key: name, value: surface) in surfaces.entries) {
            for (final (text, color) in [
              ('label', label),
              ('muted', AppColors.secondaryLabel(context)),
              ('primary', AppColors.primaryText(context)),
              ('success', AppColors.success(context)),
              ('danger', AppColors.danger(context)),
            ]) {
              expectContrast('$text on $name', color, surface);
            }
          }
          for (final name in ['page', 'panel']) {
            final surface = surfaces[name]!;
            expectContrast(
              'checkbox on $name',
              AppColors.controlBorder(context),
              surface,
              3,
            );
            // Badges sit on a tint of their own colour.
            for (final (text, color) in [
              ('muted', AppColors.secondaryLabel(context)),
              ('primary', AppColors.primaryText(context)),
              ('success', AppColors.success(context)),
              ('danger', AppColors.danger(context)),
            ]) {
              expectContrast(
                '$text badge on $name',
                AppText.readable(context, color),
                _onTint(color, surface),
              );
            }
            for (final color in AppColors.categoryPalette) {
              expectContrast(
                'picked $color on $name',
                AppText.readable(context, color),
                _onTint(color, surface),
              );
            }
          }
          expectContrast(
            'button',
            AppColors.onPrimary(context),
            AppColors.primary(context),
          );
          final meter = AppColors.meter(context);
          expectContrast('meter', AppColors.onMeter, meter);
          expectContrast('meter muted', AppColors.onMeterMuted(context), meter);
          expectContrast('live on meter', AppColors.live, meter);
          expectContrast('on live', AppColors.onLive, AppColors.live);
          expectContrast('meter button', meter, AppColors.onMeter);
          for (var i = 0; i < ProjectColors.hues.length; i++) {
            expectContrast(
              'project mark $i',
              ProjectColors.ink(context, i),
              ProjectColors.tint(context, i),
              3,
            );
            // Dots on the chosen day, and bars on their track, included.
            for (final surface in [
              page,
              AppColors.cardBackground(context),
              AppColors.elevatedBackground(context),
              AppColors.selected(context),
            ]) {
              expectContrast(
                'project colour $i',
                ProjectColors.hue(context, i),
                surface,
                3,
              );
            }
          }
        },
      );
    }
  }

  testWidgets('a new palette reaches widgets that were kept', (tester) async {
    final seen = <Color>[];
    final child = Builder(
      builder: (context) {
        seen.add(AppColors.primary(context));
        return const SizedBox();
      },
    );
    for (final seed in AppPalette.presets.take(2)) {
      await tester.pumpWidget(
        AppPaletteScope(palette: AppPalette(seed), child: child),
      );
    }
    expect(seen, [
      for (final seed in AppPalette.presets.take(2))
        AppPalette(seed).light.primary,
    ]);
  });

  test('automatic project colours are steady and use all four', () {
    // Written down, because changing them would recolour existing projects.
    expect(
      [
        for (final id in ['a', 'b', 'c', 'p1', '1760000000000'])
          ProjectColors.automatic(id),
      ],
      [0, 1, 2, 0, 2],
    );
    expect(
      {for (var i = 0; i < 40; i++) ProjectColors.automatic('project-$i')},
      {0, 1, 2, 3},
    );
  });
}
