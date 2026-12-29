import 'dart:convert';
import 'dart:io';

import 'process_runner.dart';
import 'result.dart';

/// Why a run has no result. The app has a message for each.
enum RunError { missing, signedOut, limit, timedOut, cancelled, failed }

class AgentAnswer {
  const AgentAnswer.ok(Object this.answer) : error = null, message = null;
  const AgentAnswer.failed(RunError this.error, [this.message]) : answer = null;

  /// Text, or the decoded JSON where the agent returns it separately.
  final Object? answer;
  final RunError? error;

  /// What the agent said about the failure.
  final String? message;
}

/// One AI agent. Each is started in an empty folder with its tools switched
/// off: it can only answer from the text it is given.
abstract class Agent {
  const Agent(this.id, this.name, this.program);
  final String id;
  final String name;
  final String program;

  /// Whether this project has checked that the agent's tools are off.
  bool get restricted => true;

  /// Writes any settings files the agent needs and returns its arguments.
  Future<List<String>> prepare(Directory folder, String? model);

  AgentAnswer read(ProcessOutcome outcome, Directory folder);

  /// Null when the agent cannot tell.
  Future<bool?> isSignedIn(
    String path,
    Map<String, String> environment,
  ) async => null;

  Future<AgentAnswer> run(
    String prompt, {
    required Map<String, String> environment,
    required Duration timeout,
    String? model,
    CancelToken? cancel,
  }) async {
    final path = findExecutable(program, environment);
    if (path == null) return const AgentAnswer.failed(RunError.missing);
    final folder = await Directory.systemTemp.createTemp('planner_agent_');
    try {
      await Process.run('/bin/chmod', ['700', folder.path]);
      final outcome = await runProcess(
        [path, ...await prepare(folder, model)],
        environment: agentEnvironment(environment),
        workingDirectory: folder.path,
        timeout: timeout,
        input: prompt,
        cancel: cancel,
      );
      return switch (outcome.end) {
        ProcessEnd.timedOut => const AgentAnswer.failed(RunError.timedOut),
        ProcessEnd.cancelled => const AgentAnswer.failed(RunError.cancelled),
        ProcessEnd.exited => read(outcome, folder),
      };
    } on ProcessException catch (error) {
      return AgentAnswer.failed(RunError.failed, error.message);
    } finally {
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        // The system clears its temporary folder.
      }
    }
  }
}

/// Only names, so that a setting can never add an option to the command.
bool isModelName(String text) =>
    RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:/#@=,\[\]-]{0,99}$').hasMatch(text);

AgentAnswer failure(String message) {
  final text = message.replaceAll(RegExp(r'\x1B\[[0-9;]*m'), '').trim();
  final lower = text.toLowerCase();
  bool has(List<String> words) => words.any(lower.contains);
  final error =
      has([
        'not logged in',
        'please log in',
        'please run /login',
        'authentication required',
        'not authenticated',
        'unauthorized',
        'no_credential',
        'invalid api key',
      ])
      ? RunError.signedOut
      : has([
          'usage limit',
          'rate limit',
          'quota',
          'subscription',
          'out of credits',
          'too many requests',
        ])
      ? RunError.limit
      : RunError.failed;
  return AgentAnswer.failed(
    error,
    text.length > 300 ? '${text.substring(0, 299)}…' : text,
  );
}

String _said(ProcessOutcome outcome) =>
    outcome.errors.trim().isNotEmpty ? outcome.errors : outcome.output;

Map<Object?, Object?>? _lastObject(String output) {
  for (final line in const LineSplitter().convert(output).reversed) {
    if (!line.startsWith('{')) continue;
    try {
      final value = jsonDecode(line);
      if (value is Map) return value;
    } on FormatException {
      continue;
    }
  }
  return null;
}

class ClaudeAgent extends Agent {
  const ClaudeAgent() : super('claude', 'Claude Code', 'claude');

  @override
  Future<List<String>> prepare(Directory folder, String? model) async => [
    '-p',
    '--tools',
    '',
    '--restricted',
    '--strict-mcp-config',
    '--no-session-persistence',
    '--output-format',
    'json',
    '--json-schema',
    jsonEncode(resultSchema),
    if (model != null) ...['--model', model],
  ];

  @override
  AgentAnswer read(ProcessOutcome outcome, Directory folder) {
    final reply = _lastObject(outcome.output);
    if (reply == null) return failure(_said(outcome));
    if (reply['is_error'] == true) return failure('${reply['result']}');
    final answer = reply['structured_output'] ?? reply['result'];
    return answer == null
        ? failure('${reply['subtype']}')
        : AgentAnswer.ok(answer);
  }

  @override
  Future<bool?> isSignedIn(String path, Map<String, String> environment) async {
    final outcome = await _status([path, 'auth', 'status'], environment);
    final start = outcome.output.indexOf('{');
    if (start < 0) return null;
    try {
      final value = jsonDecode(outcome.output.substring(start));
      return value is Map ? value['loggedIn'] as bool? : null;
    } on FormatException {
      return null;
    }
  }
}

class CodexAgent extends Agent {
  const CodexAgent() : super('codex', 'Codex (GPT)', 'codex');

  static const _off = [
    'shell_tool',
    'unified_exec',
    'apps',
    'plugins',
    'hooks',
    'browser_use',
    'browser_use_external',
    'computer_use',
    'image_generation',
    'multi_agent',
    'view_image',
  ];

  @override
  Future<List<String>> prepare(Directory folder, String? model) async {
    await File(
      '${folder.path}/schema.json',
    ).writeAsString(jsonEncode(resultSchema));
    return [
      'exec',
      '--sandbox',
      'read-only',
      '--ephemeral',
      '--ignore-user-config',
      '--ignore-rules',
      '--skip-git-repo-check',
      for (final feature in _off) ...['--disable', feature],
      '-c',
      'web_search="disabled"',
      '-c',
      'approval_policy="never"',
      '--output-schema',
      '${folder.path}/schema.json',
      '-o',
      '${folder.path}/answer.json',
      if (model != null) ...['-m', model],
      '-',
    ];
  }

  @override
  AgentAnswer read(ProcessOutcome outcome, Directory folder) {
    final file = File('${folder.path}/answer.json');
    final answer = file.existsSync() ? file.readAsStringSync().trim() : '';
    if (answer.isNotEmpty) return AgentAnswer.ok(answer);
    final lines = const LineSplitter()
        .convert(_said(outcome))
        .where((line) => line.toUpperCase().contains('ERROR'));
    return failure(lines.isEmpty ? 'Codex gave no answer' : lines.last);
  }

  @override
  Future<bool?> isSignedIn(String path, Map<String, String> environment) async {
    final outcome = await _status([path, 'login', 'status'], environment);
    return outcome.end == ProcessEnd.exited ? outcome.exitCode == 0 : null;
  }
}

class CursorAgent extends Agent {
  const CursorAgent() : super('cursor', 'Cursor', 'cursor-agent');

  @override
  Future<List<String>> prepare(Directory folder, String? model) async {
    final settings = File('${folder.path}/.cursor/cli.json');
    await settings.create(recursive: true);
    await settings.writeAsString(
      jsonEncode({
        'permissions': {
          'allow': <String>[],
          'deny': [
            'Shell(*)',
            'Shell(**)',
            'Read(**)',
            'Read(/**)',
            'Write(**)',
            'Write(/**)',
            'WebFetch(*)',
            'WebSearch(*)',
            'Mcp(*:*)',
          ],
        },
      }),
    );
    return [
      '-p',
      '--mode',
      'ask',
      '--sandbox',
      'enabled',
      '--trust',
      '--workspace',
      folder.path,
      '--output-format',
      'json',
      if (model != null) ...['--model', model],
    ];
  }

  @override
  AgentAnswer read(ProcessOutcome outcome, Directory folder) {
    final reply = _lastObject(outcome.output);
    if (reply == null) return failure(_said(outcome));
    if (reply['is_error'] == true) return failure('${reply['result']}');
    return AgentAnswer.ok('${reply['result']}');
  }

  @override
  Future<bool?> isSignedIn(String path, Map<String, String> environment) async {
    final outcome = await _status([path, 'status'], environment);
    final text = '${outcome.output}${outcome.errors}'.toLowerCase();
    if (text.contains('not logged in')) return false;
    return text.contains('logged in') ? true : null;
  }
}

class OpenCodeAgent extends Agent {
  const OpenCodeAgent() : super('opencode', 'OpenCode', 'opencode');

  @override
  Future<List<String>> prepare(Directory folder, String? model) async {
    const nothing = [
      {'action': '*', 'resource': '*', 'effect': 'deny'},
    ];
    await File('${folder.path}/opencode.json').writeAsString(
      jsonEncode({
        r'$schema': 'https://opencode.ai/config.json',
        'permissions': nothing,
        'agents': {
          'planner': {'mode': 'primary', 'permissions': nothing},
        },
      }),
    );
    return [
      'run',
      '--standalone',
      '--archived',
      '--format',
      'json',
      '--agent',
      'planner',
      if (model != null) ...['--model', model],
    ];
  }

  @override
  AgentAnswer read(ProcessOutcome outcome, Directory folder) {
    final text = StringBuffer();
    String? problem;
    for (final line in const LineSplitter().convert(outcome.output)) {
      if (!line.startsWith('{')) continue;
      final Object? event;
      try {
        event = jsonDecode(line);
      } on FormatException {
        continue;
      }
      switch (event) {
        case {'type': 'text', 'part': {'text': final String part}}:
          text.write(part);
        case {'type': 'error', 'error': {'message': final String message}}:
          problem = message;
      }
    }
    if (text.isNotEmpty) return AgentAnswer.ok('$text');
    return failure(problem ?? _said(outcome));
  }
}

/// An agent the user added to `agents.json` by hand. Smart Planner cannot know
/// what its command may do, and the app says so.
class CustomAgent extends Agent {
  const CustomAgent(super.id, super.name, super.program, this.arguments);
  final List<String> arguments;

  @override
  bool get restricted => false;

  @override
  Future<List<String>> prepare(Directory folder, String? model) async =>
      arguments;

  @override
  AgentAnswer read(ProcessOutcome outcome, Directory folder) =>
      outcome.exitCode == 0 && outcome.output.trim().isNotEmpty
      ? AgentAnswer.ok(outcome.output)
      : failure(_said(outcome));

  /// Entries that are not complete are skipped.
  static List<CustomAgent> parse(String text) {
    final Object? list;
    try {
      list = jsonDecode(text);
    } on FormatException {
      return const [];
    }
    return [
      if (list is List)
        for (final item in list)
          if (item case {
            'id': final String id,
            'name': final String name,
            'command': final List<Object?> command,
          } when command.isNotEmpty && RegExp(r'^[a-z0-9-]+$').hasMatch(id))
            CustomAgent('custom-$id', name, '${command.first}', [
              for (final argument in command.skip(1)) '$argument',
            ]),
    ];
  }
}

const builtInAgents = <Agent>[
  ClaudeAgent(),
  CursorAgent(),
  CodexAgent(),
  OpenCodeAgent(),
];

Future<ProcessOutcome> _status(
  List<String> command,
  Map<String, String> environment,
) => runProcess(
  command,
  environment: agentEnvironment(environment),
  timeout: const Duration(seconds: 15),
);
