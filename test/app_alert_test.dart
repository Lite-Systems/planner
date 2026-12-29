import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_colors.dart';
import 'package:planner/core/utils/app_thems.dart';
import 'package:planner/core/utils/app_tokens.dart';
import 'package:planner/core/widgets/app_alert.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader(AppText.family);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      font.addFont(
        rootBundle.load('assets/fonts/IBMPlexSansArabic-$weight.ttf'),
      );
    }
    await font.load();
  });

  for (final (size, scale, direction, dark) in [
    (const Size(320, 480), 1.6, TextDirection.ltr, true),
    (const Size(320, 480), 1.6, TextDirection.rtl, false),
    (const Size(1280, 800), 1.0, TextDirection.ltr, false),
  ]) {
    testWidgets('a question fits $size at $scale, $direction', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext page;
      await tester.pumpWidget(
        CupertinoApp(
          theme: dark ? AppThems.darkTheme() : AppThems.lightTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: direction, child: child!),
          ),
          home: Builder(
            builder: (context) {
              page = context;
              return const SizedBox();
            },
          ),
        ),
      );
      final answer = showCupertinoDialog<bool>(
        context: page,
        builder: (context) => AppAlert(
          title: const Text('Delete this project and everything in it?'),
          content: Text('Its tasks, times and notes go with it. ' * 6),
          actions: [
            AppAlertAction(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep the project'),
            ),
            AppAlertAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete the project'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final button in find.byType(AppAlertAction).evaluate()) {
        expect(button.size!.height, greaterThanOrEqualTo(44));
      }

      final delete = find.text('Delete the project');
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      final style = tester
          .widget<RichText>(
            find.descendant(of: delete, matching: find.byType(RichText)),
          )
          .text
          .style!;
      expect(style.fontFamily, AppText.family);
      expect(style.color, AppColors.danger(tester.element(delete)));
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(await answer, isTrue);
      expect(find.byType(AppAlert), findsNothing);
    });
  }
}
