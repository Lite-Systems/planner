import 'dart:convert';
import 'dart:math';

/// The shape every agent is asked for.
const resultSchema = <String, Object>{
  'type': 'object',
  'additionalProperties': false,
  'required': ['title', 'summary', 'suggestions'],
  'properties': {
    'title': {'type': 'string'},
    'summary': {'type': 'string'},
    'suggestions': {
      'type': 'array',
      'items': {
        'type': 'object',
        'additionalProperties': false,
        'required': ['kind', 'projectId', 'name', 'details', 'dueDate'],
        'properties': {
          'kind': {
            'type': 'string',
            'enum': ['task', 'note'],
          },
          'projectId': {
            'type': ['string', 'null'],
          },
          'name': {'type': 'string'},
          'details': {'type': 'string'},
          'dueDate': {
            'type': ['string', 'null'],
          },
        },
      },
    },
  },
};

const maxSuggestions = 10;
const _maxSummary = 60000;

/// Reads an agent's answer. Text that is not the asked-for JSON becomes a plain
/// summary without suggestions.
Map<String, Object?> parseResult(Object? answer, {Set<String>? projectIds}) {
  final json = answer is Map ? answer : _findObject('$answer');
  if (json == null) {
    return {
      'title': '',
      'summary': _cut('$answer'.trim(), _maxSummary),
      'suggestions': <Object>[],
    };
  }
  final suggestions = json['suggestions'];
  return {
    'title': _cut(_text(json['title']), 200),
    'summary': _cut(_text(json['summary']), _maxSummary),
    'suggestions': [
      if (suggestions is List)
        ...suggestions
            .map((item) => _suggestion(item, projectIds))
            .nonNulls
            .take(maxSuggestions),
    ],
  };
}

Map<String, Object?>? _suggestion(Object? item, Set<String>? projectIds) {
  if (item is! Map) return null;
  final kind = item['kind'];
  final name = _cut(_text(item['name']), 200);
  if ((kind != 'task' && kind != 'note') || name.isEmpty) return null;
  final project = item['projectId'];
  if (kind == 'task' &&
      (project is! String ||
          (projectIds != null && !projectIds.contains(project)))) {
    return null;
  }
  final due = item['dueDate'];
  final date = due is String && due.isNotEmpty ? parseDay(due) : null;
  // A wrong date is worse than no suggestion.
  if (due is String && due.isNotEmpty && date == null) return null;
  return {
    'id': newId(),
    'kind': kind,
    'projectId': kind == 'task' ? project : null,
    'name': name,
    'details': _cut(_text(item['details']), 4000),
    'dueDate': date?.toIso8601String(),
  };
}

/// A date such as 2026-12-31 or 2026-12-31T14:30. `DateTime.parse` alone turns
/// 2026-02-31 into 3 March.
DateTime? parseDay(String text) {
  final date = DateTime.tryParse(text);
  if (date == null || date.isUtc) return null;
  String two(int value) => '$value'.padLeft(2, '0');
  final day = '${date.year}-${two(date.month)}-${two(date.day)}';
  return text.startsWith(day) ? date : null;
}

String _text(Object? value) => value is String ? value.trim() : '';

String _cut(String text, int length) =>
    text.length <= length ? text : '${text.substring(0, length - 1)}…';

/// Some agents write a sentence, or a code fence, around the JSON.
Map<Object?, Object?>? _findObject(String text) {
  for (
    var start = text.indexOf('{');
    start >= 0;
    start = text.indexOf('{', start + 1)
  ) {
    final end = _closing(text, start);
    if (end < 0) continue;
    try {
      final value = jsonDecode(text.substring(start, end + 1));
      if (value is Map && value['summary'] is String) return value;
    } on FormatException {
      // Not JSON; try the next brace.
    }
  }
  return null;
}

int _closing(String text, int start) {
  var depth = 0;
  var quoted = false;
  for (var i = start; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char == r'\') {
        i++;
      } else if (char == '"') {
        quoted = false;
      }
    } else if (char == '"') {
      quoted = true;
    } else if (char == '{') {
      depth++;
    } else if (char == '}' && --depth == 0) {
      return i;
    }
  }
  return -1;
}

final _random = Random.secure();

/// A version 4 UUID.
String newId() {
  final bytes = List.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  String part(int from, int to) => hex.sublist(from, to).join();
  return [
    part(0, 4),
    part(4, 6),
    part(6, 8),
    part(8, 10),
    part(10, 16),
  ].join('-');
}

String newSecret() => [
  for (var i = 0; i < 32; i++)
    _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
].join();

/// Six digits, easy to type.
String newCode() => '${_random.nextInt(1000000)}'.padLeft(6, '0');
