import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/app_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the UI font resolves to the bundled faces', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json'))
            as List<dynamic>;
    final family = manifest.cast<Map<String, dynamic>>().where(
      (entry) => entry['family'] == AppText.family,
    );
    expect(family, hasLength(1), reason: 'Avoid platform fallback fonts.');
    final faces = family.single['fonts'] as List<dynamic>;
    for (final weight in [400, 500, 600]) {
      final face = faces.cast<Map<String, dynamic>>().singleWhere(
        (face) => face['weight'] == weight,
      );
      await rootBundle.load(face['asset'] as String);
    }
  });

  test('no text asks for a weight that has no face', () {
    // The bold faces are not bundled, so a bold style would be drawn faked.
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final weights = RegExp(
        r'(?<!pw\.)FontWeight\.(bold|w700|w800|w900)',
      ).allMatches(file.readAsStringSync());
      expect(weights, isEmpty, reason: file.path);
    }
  });
}
