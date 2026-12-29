import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_colors.dart';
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
  for (final dark in [false, true]) {
    testWidgets('colours stay readable in ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        CupertinoApp(
          theme: dark ? AppThems.darkTheme() : AppThems.lightTheme(),
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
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
      expectContrast(
        'meter button',
        AppColors.meterFill.color,
        AppColors.onMeter,
      );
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
    });
  }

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
