import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Folders that a LaunchAgent does not have on its PATH.
List<String> searchPath(Map<String, String> environment) {
  final home = environment['HOME'] ?? '';
  return {
    '$home/.local/bin',
    '/opt/homebrew/bin',
    '/usr/local/bin',
    '$home/.opencode/bin',
    '$home/.bun/bin',
    '$home/.npm-global/bin',
    ...(environment['PATH'] ?? '').split(':').where((p) => p.startsWith('/')),
    '/usr/bin',
    '/bin',
    '/usr/sbin',
    '/sbin',
  }.toList();
}

/// Only what the agents need to start and find their own sign-in. Keys and
/// tokens that happen to be in the helper's environment are not passed on.
Map<String, String> agentEnvironment(Map<String, String> environment) => {
  for (final key in ['HOME', 'USER', 'LOGNAME', 'TMPDIR', 'SHELL'])
    key: ?environment[key],
  'LANG': 'en_US.UTF-8',
  'PATH': searchPath(environment).join(':'),
};

String? findExecutable(String name, Map<String, String> environment) {
  if (name.startsWith('/')) return _canRun(name) ? name : null;
  for (final folder in searchPath(environment)) {
    final path = '$folder/$name';
    if (_canRun(path)) return path;
  }
  return null;
}

bool _canRun(String path) {
  final stat = FileStat.statSync(path);
  return stat.type == FileSystemEntityType.file && stat.mode & 0x49 != 0;
}

enum ProcessEnd { exited, timedOut, cancelled }

class ProcessOutcome {
  const ProcessOutcome(this.end, this.exitCode, this.output, this.errors);
  final ProcessEnd end;
  final int exitCode;
  final String output;
  final String errors;
}

/// Stops a program that is running, from another part of the helper.
class CancelToken {
  final _cancelled = Completer<void>();
  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;
  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }
}

const _maxOutput = 2 * 1024 * 1024;

/// Runs [command] without a shell. [input] goes through stdin, so planner data
/// never shows in the list of running programs.
Future<ProcessOutcome> runProcess(
  List<String> command, {
  required Map<String, String> environment,
  required Duration timeout,
  String? workingDirectory,
  String input = '',
  CancelToken? cancel,
}) async {
  if (cancel?.isCancelled ?? false) {
    return const ProcessOutcome(ProcessEnd.cancelled, -1, '', '');
  }
  final process = await Process.start(
    command.first,
    command.sublist(1),
    workingDirectory: workingDirectory,
    environment: environment,
    includeParentEnvironment: false,
  );
  final output = _collect(process.stdout);
  final errors = _collect(process.stderr);
  // A program may exit without reading its input.
  unawaited(process.stdin.done.catchError((Object _) {}));
  process.stdin.add(utf8.encode(input));
  unawaited(process.stdin.close().catchError((Object _) {}));

  final timer = Completer<ProcessEnd>();
  final clock = Timer(timeout, () => timer.complete(ProcessEnd.timedOut));
  final end = await Future.any([
    process.exitCode.then((_) => ProcessEnd.exited),
    timer.future,
    if (cancel != null) cancel.whenCancelled.then((_) => ProcessEnd.cancelled),
  ]);
  clock.cancel();
  if (end != ProcessEnd.exited) await _stopTree(process);
  final exitCode = await process.exitCode;
  // A grandchild can hold the pipes open after the program itself has gone.
  Future<String> read(Future<String> text) =>
      text.timeout(const Duration(seconds: 2), onTimeout: () => '');
  return ProcessOutcome(end, exitCode, await read(output), await read(errors));
}

Future<String> _collect(Stream<List<int>> stream) async {
  final bytes = <int>[];
  try {
    await for (final chunk in stream) {
      if (bytes.length < _maxOutput) bytes.addAll(chunk);
    }
  } on IOException {
    // What was read so far is still useful.
  }
  return utf8.decode(bytes, allowMalformed: true);
}

/// Agents start programs of their own, which outlive a killed parent.
Future<void> _stopTree(Process process) async {
  final ids = [...await _descendants(process.pid), process.pid];
  void signal(ProcessSignal signal) {
    for (final id in ids) {
      Process.killPid(id, signal);
    }
  }

  signal(ProcessSignal.sigterm);
  final gone = await process.exitCode
      .then((_) => true)
      .timeout(const Duration(seconds: 3), onTimeout: () => false);
  if (!gone || ids.length > 1) signal(ProcessSignal.sigkill);
}

Future<List<int>> _descendants(int root) async {
  final result = await Process.run('/bin/ps', ['-axo', 'pid=,ppid=']);
  final children = <int, List<int>>{};
  for (final line in '${result.stdout}'.split('\n')) {
    final ids = line.trim().split(RegExp(r'\s+')).map(int.tryParse).toList();
    if (ids case [final int id, final int parent]) {
      children.putIfAbsent(parent, () => []).add(id);
    }
  }
  final found = <int>[];
  void visit(int id) {
    for (final child in children[id] ?? const <int>[]) {
      visit(child);
      found.add(child);
    }
  }

  visit(root);
  return found;
}
