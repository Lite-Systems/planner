import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:planner_agent_helper/planner_agent_helper.dart';
import 'package:test/test.dart';

const answer =
    '{"title":"Day","summary":"Start with the shop.","suggestions":[]}';

/// A stand-in agent: a shell script that gets the prompt on stdin.
class ScriptAgent extends Agent {
  ScriptAgent(this.path, {String id = 'fake'}) : super(id, 'Fake', path);
  final String path;
  @override
  Future<List<String>> prepare(Directory folder, String? model) async => [
    ?model,
  ];
  @override
  AgentAnswer read(ProcessOutcome outcome, Directory folder) =>
      outcome.exitCode == 0
      ? AgentAnswer.ok(outcome.output)
      : failure(outcome.errors);
}

class FakeGitHub extends GitHub {
  FakeGitHub(this.title) : super(const {});
  final String title;
  final asked = <String>[];
  @override
  Future<bool?> isSignedIn() async => true;
  @override
  Future<RepositoryCheck> check(String repository) async =>
      isRepository(repository)
      ? RepositoryCheck.found
      : RepositoryCheck.notFound;
  @override
  Future<Map<String, Object?>> activity(
    String repository,
    DateTime since,
  ) async {
    asked.add(repository);
    return {
      'repository': repository,
      'openIssues': [
        {'number': 1, 'title': title},
      ],
    };
  }
}

void main() {
  late Directory folder;
  late Store store;
  late Map<String, String> environment;
  var now = DateTime(2026, 12, 30, 9);
  final engines = <Engine>[];

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('helper_test_');
    store = Store(Directory('${folder.path}/data'));
    environment = {...Platform.environment, 'SECRET_KEY': 'do-not-pass'};
    now = DateTime(2026, 12, 30, 9);
  });

  tearDown(() async {
    for (final engine in engines) {
      await engine.stop();
    }
    engines.clear();
    await folder.delete(recursive: true);
  });

  Future<ScriptAgent> script(String body, {String id = 'fake'}) async {
    final file = File('${folder.path}/$id.sh');
    await file.writeAsString('#!/bin/bash\n$body\n');
    await Process.run('/bin/chmod', ['700', file.path]);
    return ScriptAgent(file.path, id: id);
  }

  Future<Engine> engineWith(
    Agent agent, {
    GitHub? github,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final engine = Engine(
      store: store,
      environment: environment,
      agents: [agent],
      github: github ?? FakeGitHub('Broken checkout'),
      clock: () => now,
      runTimeout: timeout,
    );
    engines.add(engine);
    await engine.start();
    return engine;
  }

  Map<String, Object?> state({
    String workspace = 'guest',
    List<Object?> schedules = const [],
  }) => {
    'workspace': workspace,
    'language': 'en',
    'planner': {
      'currency': 'USD',
      'projects': [
        {
          'id': 'p1',
          'name': 'Lantern Shop',
          'repositories': ['lantern/shop'],
          'tasks': <Object>[],
        },
        {'id': 'p2', 'name': 'Tide Clinic', 'tasks': <Object>[]},
      ],
    },
    'schedules': schedules,
  };

  Future<Map<String, Object?>> finished(Engine engine, Object? id) async {
    for (var i = 0; i < 400; i++) {
      final run = engine
          .runsOf(engine.workspace ?? 'guest')
          .firstWhere((r) => r['id'] == id);
      if (run['status'] == 'done' || run['status'] == 'failed') return run;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    fail('The run did not finish');
  }

  group('results', () {
    test('JSON is found inside other text and code fences', () {
      for (final text in [
        answer,
        'I will check first.$answer',
        '```json\n$answer\n```',
        'Uses {braces} first. $answer trailing }',
      ]) {
        expect(parseResult(text)['title'], 'Day', reason: text);
      }
    });

    test('other text becomes a plain summary without suggestions', () {
      final result = parseResult('  Just words {"a": 1}  ');
      expect(result['summary'], 'Just words {"a": 1}');
      expect(result['suggestions'], isEmpty);
    });

    test('only complete suggestions for known projects are kept', () {
      Map<String, Object?> task({
        Object? project = 'p1',
        Object? name = 'Call the client',
        Object? due = '2026-12-31',
        Object? kind = 'task',
      }) => {
        'kind': kind,
        'projectId': project,
        'name': name,
        'details': 'Why',
        'dueDate': due,
      };
      final result = parseResult(
        {
          'title': 'T',
          'summary': 'S',
          'suggestions': [
            task(),
            task(project: 'other'),
            task(project: null),
            task(name: '  '),
            task(due: '2026-02-31'),
            task(due: 'soon'),
            task(kind: 'delete'),
            task(kind: 'note', project: null, due: null),
            'text',
          ],
        },
        projectIds: {'p1'},
      );
      final kept = result['suggestions']! as List;
      expect([for (final s in kept) (s as Map)['kind']], ['task', 'note']);
      final id = (kept.first as Map)['id'] as String;
      expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4')));
    });
  });

  group('runs', () {
    test('an agent gets the prompt on stdin and none of my keys', () async {
      final agent = await script(
        'cat > "${folder.path}/prompt"; env > "${folder.path}/env"; '
        'pwd > "${folder.path}/pwd"; echo \'$answer\'',
      );
      final engine = await engineWith(agent);
      await engine.setState(state());
      final run = await engine.addRun(kind: 'brief', agent: 'fake');
      final done = await finished(engine, run['id']);
      expect(done['status'], 'done');
      expect((done['result']! as Map)['title'], 'Day');

      final prompt = File('${folder.path}/prompt').readAsStringSync();
      expect(prompt, contains('Wednesday 2026-12-30, 09:00'));
      expect(prompt, contains('Lantern Shop'));
      expect(prompt, contains('Broken checkout'));
      expect(
        File('${folder.path}/env').readAsStringSync(),
        isNot(contains('do-not-pass')),
      );
      final used = File('${folder.path}/pwd').readAsStringSync().trim();
      expect(used, contains('planner_agent_'));
      expect(Directory(used).existsSync(), isFalse);
    });

    test('a project run sends that project only', () async {
      final agent = await script(
        'cat > "${folder.path}/prompt"; echo \'$answer\'',
      );
      final github = FakeGitHub('x');
      final engine = await engineWith(agent, github: github);
      await engine.setState(state());
      final run = await engine.addRun(
        kind: 'project',
        agent: 'fake',
        projectIds: ['p2'],
      );
      await finished(engine, run['id']);
      final prompt = File('${folder.path}/prompt').readAsStringSync();
      expect(prompt, contains('Tide Clinic'));
      expect(prompt, isNot(contains('Lantern Shop')));
      expect(github.asked, isEmpty);
    });

    test('a failing agent reports why', () async {
      for (final (text, error) in [
        ('Not logged in · Please run /login', 'signedOut'),
        ('Free usage limit reached', 'limit'),
        ('Something broke', 'failed'),
      ]) {
        final agent = await script('echo "$text" >&2; exit 1');
        final engine = await engineWith(agent);
        await engine.setState(state());
        final run = await engine.addRun(kind: 'brief', agent: 'fake');
        final failed = await finished(engine, run['id']);
        expect(failed['error'], error);
        expect(failed['message'], text);
      }
    });

    test('a missing program is reported', () async {
      final engine = await engineWith(ScriptAgent('/nowhere/agent'));
      await engine.setState(state());
      final run = await engine.addRun(kind: 'brief', agent: 'fake');
      expect((await finished(engine, run['id']))['error'], 'missing');
    });

    test('the time limit stops the agent and what it started', () async {
      final agent = await script(
        'sleep 60 & echo \$! > "${folder.path}/child"; wait',
      );
      final engine = await engineWith(
        agent,
        timeout: const Duration(seconds: 1),
      );
      await engine.setState(state());
      final run = await engine.addRun(kind: 'brief', agent: 'fake');
      expect((await finished(engine, run['id']))['error'], 'timedOut');
      final child = File('${folder.path}/child').readAsStringSync().trim();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final alive = await Process.run('/bin/ps', ['-p', child, '-o', 'stat=']);
      expect('${alive.stdout}'.trim(), anyOf(isEmpty, startsWith('Z')));
    });

    test('a run can be cancelled while it works and while it waits', () async {
      final engine = await engineWith(await script('sleep 60'));
      await engine.setState(state());
      final first = await engine.addRun(kind: 'brief', agent: 'fake');
      final second = await engine.addRun(kind: 'brief', agent: 'fake');
      expect(second['status'], 'waiting');
      await engine.removeRun(second['id']! as String);
      expect((await finished(engine, second['id']))['error'], 'cancelled');
      await engine.removeRun(first['id']! as String);
      expect((await finished(engine, first['id']))['error'], 'cancelled');
    });

    test('requests that make no sense are refused', () async {
      final engine = await engineWith(await script('echo'));
      Future<void> refused(String code, Future<Object?> Function() call) =>
          expectLater(
            call,
            throwsA(isA<RequestError>().having((e) => e.code, 'code', code)),
          );
      await refused(
        'noData',
        () => engine.addRun(kind: 'brief', agent: 'fake'),
      );
      await engine.setState(state());
      await refused(
        'badRequest',
        () => engine.addRun(kind: 'x', agent: 'fake'),
      );
      await refused(
        'badRequest',
        () => engine.addRun(kind: 'ask', agent: 'fake'),
      );
      await refused(
        'unknownAgent',
        () => engine.addRun(kind: 'brief', agent: 'z'),
      );
      await refused(
        'otherWorkspace',
        () => engine.addRun(kind: 'brief', agent: 'fake', workspace: 'b'),
      );
    });

    test('results stay with the workspace they were made for', () async {
      final engine = await engineWith(await script("echo '$answer'"));
      await engine.setState(state(workspace: 'a'));
      final run = await engine.addRun(kind: 'brief', agent: 'fake');
      await finished(engine, run['id']);
      await engine.setState(state(workspace: 'b'));
      expect(engine.runsOf('b'), isEmpty);
      expect(engine.runsOf('a'), hasLength(1));
    });

    test('a restart keeps results and closes unfinished runs', () async {
      final engine = await engineWith(await script("echo '$answer'"));
      await engine.setState(state());
      final run = await engine.addRun(kind: 'brief', agent: 'fake');
      await finished(engine, run['id']);
      await engine.stop();
      final saved = await store.read('runs.json');
      (saved['runs']! as List).add({
        'id': 'half',
        'workspace': 'guest',
        'status': 'running',
      });
      await store.write('runs.json', saved);
      final again = await engineWith(await script('echo'));
      expect(
        [for (final r in again.runsOf('guest')) r['status']],
        ['done', 'failed'],
      );
    });

    test('clearing leaves no data behind', () async {
      final engine = await engineWith(await script('sleep 60'));
      await engine.setState(state());
      await engine.addRun(kind: 'brief', agent: 'fake');
      await engine.clear();
      await engine.stop();
      expect(store.folder.listSync(), isEmpty);
    });

    test('files are private', () async {
      final engine = await engineWith(await script('echo'));
      await engine.setState(state());
      expect(store.file('state.json').statSync().modeString(), 'rw-------');
      expect(store.folder.statSync().modeString(), 'rwx------');
    });
  });

  group('schedules', () {
    Map<String, Object?> daily({
      int minutes = 8 * 60,
      int lead = 0,
      List<int> days = const [1, 2, 3, 4, 5, 6, 7],
      String since = '2026-12-01T00:00:00',
    }) => {
      'id': 's1',
      'kind': 'brief',
      'agent': 'fake',
      'days': days,
      'minutes': minutes,
      'lead': lead,
      'since': since,
    };

    String? due(Map<String, Object?> value, DateTime at) =>
        Schedule.parse(value)!.dueDay(at);

    test('starts early by its lead and up to four hours late', () {
      final schedule = daily(lead: 15);
      expect(due(schedule, DateTime(2026, 12, 30, 7, 44)), isNull);
      expect(due(schedule, DateTime(2026, 12, 30, 7, 45)), '2026-12-30');
      expect(due(schedule, DateTime(2026, 12, 30, 11, 45)), '2026-12-30');
      expect(due(schedule, DateTime(2026, 12, 30, 11, 46)), isNull);
    });

    test('crosses midnight in both directions', () {
      expect(
        due(daily(minutes: 5, lead: 15), DateTime(2026, 12, 30, 23, 55)),
        '2026-12-31',
      );
      expect(
        due(daily(minutes: 23 * 60), DateTime(2026, 12, 31, 1)),
        '2026-12-30',
      );
    });

    test('ignores other weekdays and times before it was made', () {
      final wednesday = DateTime(2026, 12, 30, 9);
      expect(due(daily(days: [DateTime.thursday]), wednesday), isNull);
      expect(due(daily(since: '2026-12-30T08:30:00'), wednesday), isNull);
      expect(
        due(daily(since: '2026-12-30T07:50:00', lead: 15), wednesday),
        '2026-12-30',
      );
    });

    test('runs once a day, also after a restart or a clock change', () async {
      final agent = await script("echo '$answer'");
      final engine = await engineWith(agent);
      now = DateTime(2026, 12, 30, 7);
      await engine.setState(state(schedules: [daily()]));
      expect(engine.runsOf('guest'), isEmpty);
      now = DateTime(2026, 12, 30, 9);
      await engine.checkSchedules();
      expect(engine.runsOf('guest'), hasLength(1));
      await finished(engine, engine.runsOf('guest').single['id']);
      expect(engine.runsOf('guest').single['scheduleId'], 's1');

      now = DateTime(2026, 12, 30, 8, 5);
      await engine.checkSchedules();
      await engine.setState(state(schedules: [daily()]));
      expect(engine.runsOf('guest'), hasLength(1));

      await engine.stop();
      final again = await engineWith(agent);
      expect(again.runsOf('guest'), hasLength(1));

      now = DateTime(2026, 12, 31, 9);
      await again.checkSchedules();
      expect(again.runsOf('guest'), hasLength(2));
    });

    test('a schedule made or changed later waits for its next time', () async {
      final engine = await engineWith(await script("echo '$answer'"));
      await engine.setState(state(schedules: [daily()]));
      expect(engine.runsOf('guest'), isEmpty);
      now = DateTime(2026, 12, 30, 10);
      await engine.setState(state(schedules: [daily(minutes: 9 * 60)]));
      expect(engine.runsOf('guest'), isEmpty);
      now = DateTime(2026, 12, 31, 9);
      await engine.checkSchedules();
      expect(engine.runsOf('guest'), hasLength(1));
    });

    test('broken schedules are skipped', () {
      expect(Schedule.parse({'id': 's'}), isNull);
      expect(Schedule.parse(daily(minutes: 24 * 60)), isNull);
      expect(Schedule.parse(daily(since: 'x')), isNull);
    });
  });

  group('server', () {
    late HelperServer server;
    late Engine engine;
    final client = HttpClient();

    setUp(() async {
      engine = await engineWith(await script("echo '$answer'"));
      server = HelperServer(engine: engine, store: store);
      await server.start(port: 0);
    });
    tearDown(() => server.stop());

    Future<(int, Map<String, Object?>)> call(
      String method,
      String path, {
      Object? body,
      String? token,
      Map<String, String> headers = const {},
    }) async {
      final request = await client.open(method, '127.0.0.1', server.port, path);
      if (token != null) request.headers.set('authorization', 'Bearer $token');
      headers.forEach(request.headers.set);
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      return (
        response.statusCode,
        text.isEmpty
            ? <String, Object?>{}
            : (jsonDecode(text) as Map).cast<String, Object?>(),
      );
    }

    Future<String> pair() async {
      final code = await HelperServer.newPairingCode(store, now);
      final (status, body) = await call('POST', '/pair', body: {'code': code});
      expect(status, 200);
      return body['token']! as String;
    }

    test('everything but status and pairing needs the token', () async {
      for (final (method, path) in [
        ('PUT', '/state'),
        ('DELETE', '/state'),
        ('GET', '/runs?workspace=guest'),
        ('POST', '/runs'),
        ('POST', '/github'),
        ('DELETE', '/pair'),
      ]) {
        final (status, _) = await call(method, path, token: 'wrong');
        expect(status, 401, reason: '$method $path');
      }
      final (status, body) = await call('GET', '/status');
      expect(status, 200);
      expect(body.keys, unorderedEquals(['app', 'version', 'paired']));
    });

    test('web pages are refused even with the token', () async {
      final token = await pair();
      final (origin, _) = await call(
        'GET',
        '/status',
        token: token,
        headers: {'origin': 'https://example.com'},
      );
      expect(origin, 403);
      final (rebound, _) = await call(
        'GET',
        '/status',
        token: token,
        headers: {'host': 'example.com'},
      );
      expect(rebound, 403);
    });

    test('a code works once, for ten minutes and five tries', () async {
      final code = await HelperServer.newPairingCode(store, now);
      expect((await call('POST', '/pair', body: {'code': code})).$1, 200);
      expect((await call('POST', '/pair', body: {'code': code})).$1, 403);

      final late = await HelperServer.newPairingCode(store, now);
      now = now.add(const Duration(minutes: 11));
      final (_, expired) = await call('POST', '/pair', body: {'code': late});
      expect(expired['error'], 'codeExpired');

      final guessed = await HelperServer.newPairingCode(store, now);
      for (var i = 0; i < 5; i++) {
        final (_, body) = await call('POST', '/pair', body: {'code': 'x$i'});
        expect(body['error'], 'wrongCode');
      }
      final (status, _) = await call('POST', '/pair', body: {'code': guessed});
      expect(status, 403);
    });

    test('a whole run over the connection', () async {
      final token = await pair();
      expect(
        (await call('PUT', '/state', body: state(), token: token)).$1,
        200,
      );
      final (accepted, run) = await call(
        'POST',
        '/runs',
        token: token,
        body: {'kind': 'brief', 'agent': 'fake', 'workspace': 'guest'},
      );
      expect(accepted, 202);
      await finished(engine, run['id']);
      final (_, list) = await call(
        'GET',
        '/runs?workspace=guest',
        token: token,
      );
      expect(((list['runs']! as List).single as Map)['status'], 'done');
      await call('DELETE', '/runs/${run['id']}', token: token);
      final (_, after) = await call(
        'GET',
        '/runs?workspace=guest',
        token: token,
      );
      expect(after['runs'], isEmpty);

      final (_, status) = await call('GET', '/status', token: token);
      expect(((status['agents']! as List).single as Map)['installed'], isTrue);
      expect(status['github'], isTrue);

      await call('DELETE', '/pair', token: token);
      expect((await call('GET', '/runs', token: token)).$1, 401);
      expect(store.file('state.json').existsSync(), isFalse);
    });

    test('bad bodies get an answer, not a crash', () async {
      final token = await pair();
      final (status, body) = await call(
        'PUT',
        '/state',
        token: token,
        body: ['x'],
      );
      expect((status, body['error']), (400, 'badRequest'));
    });
  });

  test('agent settings switch every tool off', () async {
    final claude = await const ClaudeAgent().prepare(folder, null);
    expect(claude[claude.indexOf('--tools') + 1], '');
    expect(claude, containsAll(['--restricted', '--strict-mcp-config']));

    final codex = await const CodexAgent().prepare(folder, 'gpt-6');
    expect(codex[codex.indexOf('--sandbox') + 1], 'read-only');
    expect(codex, contains('shell_tool'));
    expect(codex, contains('--ignore-user-config'));
    expect(codex.last, '-');

    await const CursorAgent().prepare(folder, null);
    final cursor = File('${folder.path}/.cursor/cli.json').readAsStringSync();
    expect(cursor, contains('Read(/**)'));

    await const OpenCodeAgent().prepare(folder, null);
    final settings =
        jsonDecode(File('${folder.path}/opencode.json').readAsStringSync())
            as Map;
    expect(settings['permissions'], [
      {'action': '*', 'resource': '*', 'effect': 'deny'},
    ]);
  });

  test('model and repository names cannot carry options', () {
    expect(isModelName('opencode/big-pickle'), isTrue);
    for (final name in ['--yolo', '', 'a b', 'x;y']) {
      expect(isModelName(name), isFalse, reason: name);
    }
    expect(isRepository('Lite-Systems/planner'), isTrue);
    for (final name in ['planner', '--repo/x', 'a/b/c', 'a/..', '../x']) {
      expect(isRepository(name), isFalse, reason: name);
    }
  });

  test('agents.json adds agents and skips broken entries', () {
    final agents = CustomAgent.parse(
      '[{"id":"gemini","name":"Gemini","command":["gemini","-p"]},'
      '{"id":"no command"},{"id":"X!","name":"x","command":["x"]}]',
    );
    expect(agents.single.id, 'custom-gemini');
    expect(agents.single.arguments, ['-p']);
    expect(agents.single.restricted, isFalse);
    expect(CustomAgent.parse('nonsense'), isEmpty);
  });
}
