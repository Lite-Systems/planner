import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'agents.dart';
import 'github.dart';
import 'process_runner.dart';
import 'prompts.dart';
import 'result.dart';
import 'schedule.dart';
import 'store.dart';

/// A request the app cannot make, with a code it understands.
class RequestError implements Exception {
  const RequestError(this.code);
  final String code;
}

/// Holds the planner copy, runs one agent at a time and keeps results until
/// the app has saved them.
class Engine {
  Engine({
    required this.store,
    required this.environment,
    List<Agent>? agents,
    GitHub? github,
    this.clock = DateTime.now,
    this.runTimeout = const Duration(minutes: 5),
  }) : _agents = agents,
       github = github ?? GitHub(environment);

  final Store store;
  final Map<String, String> environment;
  final GitHub github;
  final DateTime Function() clock;
  final Duration runTimeout;
  final List<Agent>? _agents;

  static const _maxWaiting = 10;
  static const _maxKept = 50;

  /// What the app last sent: workspace, language, planner, schedules, models.
  Map<String, Object?> _state = {};
  List<Map<String, Object?>> _runs = [];
  Map<String, Object?> _lastDays = {};
  CancelToken? _cancel;
  Future<void>? _working;
  Timer? _timer;

  String? get workspace => _state['workspace'] as String?;

  final _ready = Completer<void>();

  /// Completes once what was saved before a restart is loaded.
  Future<void> get ready => _ready.future;

  Future<void> start() async {
    await store.open();
    _state = await store.read('state.json');
    _lastDays = await store.read('schedule-days.json');
    final saved = (await store.read('runs.json'))['runs'];
    _runs = [
      if (saved is List)
        for (final run in saved)
          if (run is Map) run.cast<String, Object?>(),
    ];
    for (final run in _runs) {
      // The helper stopped in the middle. Asking again could cost the user
      // twice, so this is left to them.
      if (run['status'] != 'done' && run['status'] != 'failed') {
        _fail(run, RunError.failed, null);
      }
    }
    await _saveRuns();
    _ready.complete();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => checkSchedules(),
    );
    await checkSchedules();
  }

  Future<void> stop() async {
    _timer?.cancel();
    _cancel?.cancel();
    await _working;
  }

  /// Read each time, so an agent added to the file shows without a restart.
  Future<List<Agent>> agents() async {
    if (_agents != null) return _agents;
    try {
      return [
        ...builtInAgents,
        ...CustomAgent.parse(await store.file('agents.json').readAsString()),
      ];
    } on FileSystemException {
      return builtInAgents;
    }
  }

  Future<List<Map<String, Object?>>> describeAgents() async =>
      Future.wait([for (final agent in await agents()) _describe(agent)]);

  final _signedIn = <String, (DateTime, bool?)>{};

  Future<Map<String, Object?>> _describe(Agent agent) async {
    final path = findExecutable(agent.program, environment);
    bool? signedIn;
    if (path != null) {
      final known = _signedIn[agent.id];
      // Asking starts the agent, which takes a second or more.
      if (known != null &&
          clock().difference(known.$1).abs() < const Duration(minutes: 1)) {
        signedIn = known.$2;
      } else {
        try {
          signedIn = await agent.isSignedIn(path, environment);
        } on ProcessException {
          signedIn = null;
        }
        _signedIn[agent.id] = (clock(), signedIn);
      }
    }
    return {
      'id': agent.id,
      'name': agent.name,
      'installed': path != null,
      'signedIn': signedIn,
      'restricted': agent.restricted,
    };
  }

  /// Another workspace replaces everything the last one left, except results
  /// the app has not collected; those are only given to their own workspace.
  Future<void> setState(Map<String, Object?> state) async {
    if (state['workspace'] is! String || state['planner'] is! Map) {
      throw const RequestError('badRequest');
    }
    final changed = workspace != null && workspace != state['workspace'];
    if (changed) {
      for (final run in _runs.where((r) => r['workspace'] == workspace)) {
        if (run['status'] == 'waiting') _fail(run, RunError.cancelled, null);
        if (run['status'] == 'running') _cancel?.cancel();
      }
      _lastDays = {};
      await store.write('schedule-days.json', _lastDays);
      await _saveRuns();
    }
    _state = {
      ...state,
      'schedules': _stamped(state['schedules'], changed ? null : _state),
    };
    await store.write('state.json', _state);
    await checkSchedules();
  }

  /// Notes when each schedule was made or last changed, so that turning one on
  /// in the afternoon does not run this morning's.
  List<Map<String, Object?>> _stamped(
    Object? schedules,
    Map<String, Object?>? before,
  ) {
    final known = {
      for (final old in before?['schedules'] as List? ?? const [])
        if (old is Map) old['id']: old.cast<String, Object?>(),
    };
    String content(Map<String, Object?> schedule) =>
        jsonEncode({...schedule, 'since': null});
    return [
      for (final each in schedules as List? ?? const [])
        if (each is Map<String, Object?>)
          {
            ...each,
            'since': switch (known[each['id']]) {
              final old? when content(old) == content(each) => old['since'],
              _ => clock().toIso8601String(),
            },
          },
    ];
  }

  /// Deletes the planner copy, schedules and every result.
  Future<void> clear() async {
    _state = {};
    _runs = [];
    _lastDays = {};
    _cancel?.cancel();
    for (final name in ['state.json', 'runs.json', 'schedule-days.json']) {
      await store.delete(name);
    }
  }

  List<Map<String, Object?>> runsOf(String workspace) => [
    for (final run in _runs)
      if (run['workspace'] == workspace) run,
  ];

  Future<Map<String, Object?>> addRun({
    required String kind,
    required String agent,
    List<String> projectIds = const [],
    String question = '',
    String? scheduleId,
    String? workspace,
  }) async {
    if (this.workspace == null) throw const RequestError('noData');
    if (workspace != null && workspace != this.workspace) {
      throw const RequestError('otherWorkspace');
    }
    if (!runKinds.contains(kind) ||
        (kind == 'ask' && question.trim().isEmpty) ||
        (kind == 'project' && projectIds.isEmpty) ||
        question.length > 4000) {
      throw const RequestError('badRequest');
    }
    if (!(await agents()).any((a) => a.id == agent)) {
      throw const RequestError('unknownAgent');
    }
    if (_runs.where((r) => r['status'] == 'waiting').length >= _maxWaiting) {
      throw const RequestError('busy');
    }
    final run = <String, Object?>{
      'id': newId(),
      'workspace': this.workspace,
      'kind': kind,
      'agent': agent,
      'projectIds': projectIds,
      'question': question.trim(),
      'scheduleId': scheduleId,
      'createdAt': clock().toIso8601String(),
      'status': 'waiting',
    };
    _runs.add(run);
    final finished = _runs.where(_isFinished).toList();
    for (final old in finished.take(
      (finished.length - _maxKept).clamp(0, finished.length),
    )) {
      _runs.remove(old);
    }
    await _saveRuns();
    _work();
    return run;
  }

  static bool _isFinished(Map<String, Object?> run) =>
      run['status'] == 'done' || run['status'] == 'failed';

  /// Cancels a run that has not finished, or forgets one the app has saved.
  Future<void> removeRun(String id) async {
    final run = _runs.where((r) => r['id'] == id).firstOrNull;
    if (run == null) return;
    if (run['status'] == 'running') {
      _cancel?.cancel();
      return;
    }
    if (run['status'] == 'waiting') {
      _fail(run, RunError.cancelled, null);
    } else {
      _runs.remove(run);
    }
    await _saveRuns();
  }

  bool _checking = false;

  Future<void> checkSchedules() async {
    if (_checking) return;
    _checking = true;
    try {
      final now = clock();
      for (final value in _state['schedules'] as List? ?? const []) {
        final schedule = Schedule.parse(value);
        final day = schedule?.dueDay(now);
        if (schedule == null || day == null) continue;
        if (_lastDays[schedule.id] == day) continue;
        // Marked first: after a crash, a missed run is better than a loop.
        _lastDays[schedule.id] = day;
        await store.write('schedule-days.json', _lastDays);
        try {
          await addRun(
            kind: schedule.kind,
            agent: schedule.agent,
            projectIds: schedule.projectIds,
            question: schedule.question,
            scheduleId: schedule.id,
          );
        } on RequestError catch (error) {
          stderr.writeln('Schedule not started: ${error.code}');
        }
      }
    } finally {
      _checking = false;
    }
  }

  void _work() => _working ??= _runWaiting().whenComplete(() {
    _working = null;
    if (_runs.any((r) => r['status'] == 'waiting')) _work();
  });

  Future<void> _runWaiting() async {
    while (true) {
      final run = _runs.where((r) => r['status'] == 'waiting').firstOrNull;
      if (run == null) return;
      final cancel = _cancel = CancelToken();
      run['status'] = 'running';
      run['startedAt'] = clock().toIso8601String();
      try {
        await _perform(run, cancel);
      } catch (error) {
        // One bad run must not stop the ones that wait.
        stderr.writeln('Run failed: ${error.runtimeType}');
        _fail(run, RunError.failed, null);
      }
      _cancel = null;
      await _saveRuns();
    }
  }

  Future<void> _perform(Map<String, Object?> run, CancelToken cancel) async {
    final agent = (await agents()).firstWhere((a) => a.id == run['agent']);
    final data = _state['planner'];
    // Cleared, or handed to another workspace, just before it began.
    if (data is! Map || run['workspace'] != workspace) {
      return _fail(run, RunError.cancelled, null);
    }
    final all = data.cast<String, Object?>();
    final projects = [
      for (final project in all['projects'] as List? ?? const [])
        if (project is Map) project.cast<String, Object?>(),
    ];
    final wanted = {
      for (final id in run['projectIds'] as List? ?? const []) '$id',
    };
    final chosen = wanted.isEmpty
        ? projects
        : [
            for (final project in projects)
              if (wanted.contains(project['id'])) project,
          ];
    if (wanted.isNotEmpty && chosen.isEmpty) {
      return _fail(run, RunError.failed, 'projectMissing');
    }
    final planner = run['kind'] == 'project'
        ? {'currency': all['currency'], 'projects': chosen}
        : {...all, 'projects': chosen};
    final activity = await _activity(run, chosen);
    final language = _state['language'] == 'ar' ? 'ar' : 'en';
    final models = _state['models'];
    final model = models is Map ? models[agent.id] : null;
    final answer = await agent.run(
      buildPrompt(
        kind: run['kind']! as String,
        language: language,
        now: clock(),
        planner: planner,
        github: activity,
        question: run['question'] as String? ?? '',
      ),
      environment: environment,
      timeout: runTimeout,
      model: model is String && isModelName(model) ? model : null,
      cancel: cancel,
    );
    if (answer.error case final error?) {
      return _fail(run, error, answer.message);
    }
    run
      ..['status'] = 'done'
      ..['finishedAt'] = clock().toIso8601String()
      ..['result'] = parseResult(
        answer.answer,
        projectIds: {for (final project in chosen) '${project['id']}'},
      );
  }

  Future<List<Map<String, Object?>>> _activity(
    Map<String, Object?> run,
    List<Map<String, Object?>> projects,
  ) async {
    // A question is only about GitHub when it is about chosen projects.
    if (run['kind'] == 'ask' && (run['projectIds'] as List).isEmpty) return [];
    final since = clock().subtract(
      Duration(days: run['kind'] == 'brief' ? 1 : 14),
    );
    final wanted = <(Object?, String)>[
      for (final project in projects)
        for (final repository in project['repositories'] as List? ?? const [])
          (project['id'], '$repository'),
    ];
    return Future.wait([
      for (final (project, repository) in wanted.take(6))
        github
            .activity(repository, since)
            .then((activity) => {'projectId': project, ...activity}),
    ]);
  }

  void _fail(Map<String, Object?> run, RunError error, String? message) => run
    ..['status'] = 'failed'
    ..['finishedAt'] = clock().toIso8601String()
    ..['error'] = error.name
    ..['message'] = message;

  /// Unfinished runs are saved too, so a restart can report them.
  Future<void> _saveRuns() async {
    // Cleared while an agent was still stopping: leave no file behind.
    if (_state.isEmpty && _runs.isEmpty) return store.delete('runs.json');
    final write = _saving.then(
      (_) => store.write('runs.json', {'runs': _runs}),
    );
    _saving = write.catchError((Object _) {});
    return write;
  }

  Future<void> _saving = Future.value();
}
