import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/utils/task_grouping.dart';

void main() {
  Map<String, dynamic> strings(String language) =>
      jsonDecode(File('assets/translations/$language.json').readAsStringSync())
          as Map<String, dynamic>;

  test('both languages have every string the app looks up', () {
    final arabic = strings('ar');
    final english = strings('en');
    expect(arabic.keys.toSet(), english.keys.toSet());

    final lookup = RegExp(r"'(\w+)'\s*\.tr\(");
    final used = {
      // Looked up through the name of the group.
      for (final group in TaskGroup.values) group.name,
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in lookup.allMatches(file.readAsStringSync()))
            match[1]!,
    };
    expect(used.difference(english.keys.toSet()), isEmpty);
  });
}
