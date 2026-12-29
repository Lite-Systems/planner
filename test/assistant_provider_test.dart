import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/agent_service.dart';
import 'package:planner/core/services/database_helper.dart';
import 'package:planner/core/sync/sync_store.dart';
import 'package:planner/core/utils/repositories.dart';
import 'package:planner/models/agent_run.dart';
import 'package:planner/models/payment_method.dart';
import 'package:planner/models/project.dart';
import 'package:planner/models/project_member.dart';
import 'package:planner/models/project_task.dart';
import 'package:planner/providers/agent_provider.dart';
import 'package:planner/providers/expenses_provider.dart';
import 'package:planner/providers/income_provider.dart';
import 'package:planner/providers/locale_provider.dart';
import 'package:planner/providers/project_provider.dart';
import 'package:planner/providers/settings_provider.dart';
import 'package:planner/providers/sticky_notes_provider.dart';
import 'package:planner/providers/wallet_provider.dart';
import 'package:planner/screens/assistant/widgets/agent_markdown.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/fake_agent_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final helper = DatabaseHelper.instance;
  final now = DateTime(2026, 12, 29, 10);
  late Directory root;
  late FakeAgentService service;
  late List<ChangeNotifier> open;
  late AgentProvider agent;
  late ProjectProvider projects;
  late SettingsProvider settings;
  late StickyNotesProvider notes;

  Future<AgentProvider> create() async {
    projects = ProjectProvider();
    settings = SettingsProvider();
    notes = StickyNotesProvider();
    final income = IncomeProvider();
    final expenses = ExpensesProvider();
    final wallets = WalletProvider();
    final locale = LocaleProvider();
    final provider = AgentProvider(
      projects: projects,
      settings: settings,
      income: income,
      expenses: expenses,
      wallets: wallets,
      notes: notes,
      locale: locale,
      service: service,
      clock: () => now,
    );
    open.addAll([
      provider,
      projects,
      settings,
      income,
      expenses,
      wallets,
      notes,
      locale,
    ]);
    while (!settings.areSettingsLoaded) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await projects.loadData();
    await wallets.loadData();
    await notes.loadData();
    await provider.loadData();
    return provider;
  }

  Map<String, dynamic> result({
    String id = 'run',
    String workspace = 'guest',
    List<Map<String, Object?>> suggestions = const [],
  }) => {
    'id': id,
    'workspace': workspace,
    'kind': 'ask',
    'agent': 'claude',
    'question': 'What next?',
    'projectIds': <String>[],
    'createdAt': now.toIso8601String(),
    'finishedAt': now.toIso8601String(),
    'status': 'done',
    'result': {
      'title': 'Three things',
      'summary': '- one',
      'suggestions': suggestions,
    },
  };

  const suggestion = {
    'id': 'suggested',
    'kind': 'task',
    'projectId': 'p',
    'name': 'Call the client',
    'details': 'The invoice is late',
    'dueDate': '2026-12-30',
  };

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    root = await Directory.systemTemp.createTemp('planner_assistant_');
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    for (final name in [
      'plugins.flutter.io/path_provider',
      'dexterous.com/flutter/local_notifications',
    ]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => name.endsWith('path_provider') ? root.path : null,
      );
    }
    await helper.close();
    await databaseFactory.setDatabasesPath(root.path);
    await helper.switchAccount(null);
    service = FakeAgentService();
    open = [];
    await helper.insertProject(
      Project(id: 'p', name: 'Website', description: ''),
    );
    agent = await create();
  });

  tearDown(() async {
    for (final each in open) {
      each.dispose();
    }
    await helper.switchAccount(null);
    await helper.close();
    await root.delete(recursive: true);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> connect() async {
    await agent.setEnabled(true);
    expect(await agent.pair('123456'), isNull);
    expect(agent.link, AgentLink.ready);
  }

  test('nothing is sent until the user turns it on and pairs', () async {
    expect(agent.link, AgentLink.off);
    expect(service.calls, isEmpty);
    await agent.setEnabled(true);
    expect(agent.link, AgentLink.unpaired);
    expect(service.state, isNull);
    expect(await agent.pair('999999'), 'wrongCode');
    expect(await agent.pair('123456'), isNull);
    expect(service.state!['workspace'], 'guest');
  });

  test('card numbers, contacts and file paths are never sent', () async {
    await helper.insertPaymentMethod(
      PaymentMethod(
        id: 'card',
        name: 'Main card',
        color: 1,
        icon: 1,
        type: PaymentMethodType.visa,
        cardNumber: '4242424242424242',
      ),
    );
    await helper.insertProject(
      Project(
        id: 'q',
        name: 'With people',
        description: '',
        imagePath: '/private/cover.png',
      ),
    );
    await helper.insertProjectMember(
      const ProjectMember(
        id: 'm',
        projectId: 'q',
        name: 'Sam',
        phone: '+15550100',
        email: 'sam@example.com',
        color: 1,
      ),
    );
    await helper.insertTask(
      ProjectTask(
        id: 't',
        projectId: 'q',
        name: 'Draw',
        details: '',
        attachments: const ['/private/contract.pdf'],
        startDate: now,
        cost: 100,
        assigneeIds: const ['m'],
      ),
    );
    agent = await create();
    await connect();
    final sent = jsonEncode(service.state);
    expect(sent, contains('Main card'));
    expect(sent, contains('Sam'));
    expect(sent, contains('Draw'));
    for (final secret in [
      '4242',
      '+15550100',
      'sam@example.com',
      'contract.pdf',
      'cover.png',
      'cardNumber',
      'imagePath',
      'attachments',
    ]) {
      expect(sent, isNot(contains(secret)), reason: secret);
    }
  });

  test('a result is saved, survives a restart and leaves the helper', () async {
    await connect();
    service.finished = [
      result(suggestions: [suggestion]),
    ];
    await agent.refresh();
    expect(service.finished, isEmpty);
    expect(agent.runs.single.title, 'Three things');
    agent = await create();
    expect(agent.runs.single.suggestions.single.name, 'Call the client');
  });

  test('approving twice makes one task, and undo removes it', () async {
    await connect();
    service.finished = [
      result(suggestions: [suggestion]),
    ];
    await agent.refresh();
    expect(projects.getTasks('p'), isEmpty);
    final run = agent.runs.single;
    final proposed = run.suggestions.single;
    expect(await agent.addSuggestion(run, proposed), isTrue);
    expect(await agent.addSuggestion(run, proposed), isTrue);
    final task = projects.getTasks('p').single;
    expect(task.id, 'suggested');
    expect(task.endDate, DateTime(2026, 12, 30));
    expect(task.isPaid, isFalse);
    expect(agent.runs.single.suggestions.single.state, SuggestionState.added);
    await agent.undoSuggestion(agent.runs.single, proposed);
    expect(projects.getTasks('p'), isEmpty);
    expect(agent.runs.single.suggestions.single.state, SuggestionState.open);
  });

  test('a suggestion saved under another project counts as added', () async {
    await connect();
    await projects.addProject(
      Project(id: 'other', name: 'Other', description: ''),
    );
    service.finished = [
      result(suggestions: [suggestion]),
    ];
    await agent.refresh();
    final run = agent.runs.single;
    final proposed = run.suggestions.single;
    // The task form lets the project be changed before saving.
    await projects.addTask(
      agent.draftOf(proposed).copyWith(projectId: 'other'),
    );
    await agent.noteEdited(run, proposed);
    expect(agent.runs.single.suggestions.single.state, SuggestionState.added);
    expect(await agent.addSuggestion(run, proposed), isTrue);
    expect(projects.getTasks('p'), isEmpty);
    expect(projects.getTasks('other'), hasLength(1));
    await agent.undoSuggestion(agent.runs.single, proposed);
    expect(projects.getTasks('other'), isEmpty);
    expect(agent.runs.single.suggestions.single.state, SuggestionState.open);
  });

  test('a suggested note keeps its id', () async {
    await connect();
    service.finished = [
      result(
        suggestions: [
          {'id': 'n', 'kind': 'note', 'name': 'Renew domain', 'details': 'May'},
        ],
      ),
    ];
    await agent.refresh();
    final run = agent.runs.single;
    expect(await agent.addSuggestion(run, run.suggestions.single), isTrue);
    expect(await agent.addSuggestion(run, run.suggestions.single), isTrue);
    expect(notes.notes.single.id, 'n');
    expect(notes.notes.single.content, 'Renew domain\nMay');
  });

  test('incomplete suggestions and deleted projects are not offered', () async {
    await connect();
    service.finished = [
      result(
        suggestions: [
          {...suggestion, 'id': 'a', 'name': ' '},
          {...suggestion, 'id': 'b', 'dueDate': 'soon'},
          {...suggestion, 'id': 'c', 'projectId': null},
          {...suggestion, 'id': 'd', 'kind': 'delete'},
          {...suggestion, 'id': 'e', 'projectId': 'gone'},
        ],
      ),
    ];
    await agent.refresh();
    final run = agent.runs.single;
    expect(run.suggestions.single.id, 'e');
    expect(agent.canAdd(run.suggestions.single), isFalse);
    expect(await agent.addSuggestion(run, run.suggestions.single), isFalse);
  });

  test('nothing crosses accounts', () async {
    await connect();
    service.finished = [
      result(id: 'mine'),
      result(id: 'other', workspace: 'alice'),
    ];
    await agent.refresh();
    expect(agent.runs.map((r) => r.id), ['mine']);

    final sent = service.states;
    await helper.switchAccount('alice');
    // The providers still hold the guest's records here.
    projects.notifyListeners();
    await agent.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 2100));
    expect(service.states, sent);

    await projects.loadData();
    await agent.loadData();
    expect(agent.link, AgentLink.off);
    expect(agent.runs, isEmpty);
    expect(service.state, isNull, reason: 'the guest copy is deleted');
    expect(service.states, sent);
  });

  test(
    'turning it off deletes the copy, also when the helper is away',
    () async {
      await connect();
      service.offline = true;
      await agent.setEnabled(false);
      expect(agent.mustClear, isTrue);
      expect(service.state, isNotNull);
      service.offline = false;
      agent = await create();
      expect(service.state, isNull);
      expect(agent.mustClear, isFalse);
    },
  );

  test('records are synced with the account', () async {
    await helper.switchAccount('alice');
    await helper.insertProject(
      Project(id: 'p', name: 'Website', description: ''),
    );
    agent = await create();
    var saved = 0;
    agent.onSaved = () => saved++;
    await agent.setRepositories('p', ['owner/site']);
    await projects.setProjectColor('p', 2);
    await agent.saveSchedule(
      const AgentSchedule(
        id: 's',
        kind: AgentRunKind.project,
        days: {1},
        minutes: 540,
        projectIds: ['p'],
      ),
    );
    expect(saved, 2);
    final pending = await SyncStore(await helper.database).pending();
    expect(
      pending.map((change) => '${change['recordId'] ?? change['record_id']}'),
      containsAll(['projectRepo:p', 'agentSchedule:s']),
    );
    await projects.deleteProject('p');
    expect(
      (await helper.accountPreferences()).keys,
      isNot(anyOf(contains('projectRepo:p'), contains('projectColor:p'))),
    );
  });

  test(
    'schedules: the brief follows Settings, others use the default',
    () async {
      await connect();
      await agent.saveSchedule(
        const AgentSchedule(
          id: 's',
          kind: AgentRunKind.ask,
          days: {1, 3},
          minutes: 540,
          question: 'What is late?',
        ),
      );
      await agent.refresh();
      final schedules = service.state!['schedules']! as List;
      expect(schedules, hasLength(2));
      expect(schedules.first, {
        'id': 'morningBrief',
        'kind': 'brief',
        'agent': 'claude',
        'days': settings.morningBriefDays.toList()..sort(),
        'minutes': settings.morningBriefMinutes,
        'lead': 15,
      });
      expect((schedules.last as Map)['agent'], 'claude');
      await agent.saveSchedule(agent.schedules.single.withEnabled(false));
      await agent.setWritesBrief(false);
      await agent.refresh();
      expect(service.state!['schedules'], isEmpty);
    },
  );

  test('only the newest results are kept', () async {
    await connect();
    service.finished = [
      for (var i = 0; i < AgentProvider.maxRuns + 5; i++)
        {
          ...result(id: 'r$i'),
          'createdAt': now.add(Duration(minutes: i)).toIso8601String(),
        },
    ];
    await agent.refresh();
    expect(agent.runs, hasLength(AgentProvider.maxRuns));
    expect(agent.runs.first.id, 'r34');
    expect(
      (await helper.accountPreferences()).keys.where(
        (key) => key.startsWith('agentRun:'),
      ),
      hasLength(AgentProvider.maxRuns),
    );
  });

  test('a run that was stopped is not kept', () async {
    await connect();
    service.finished = [
      {...result(), 'status': 'failed', 'error': 'cancelled', 'result': null},
    ];
    await agent.refresh();
    expect(agent.runs, isEmpty);
    expect(service.finished, isEmpty);
  });

  test('with app lock on, a notification names nothing', () {
    final run = AgentRun.fromMap(result())!;
    expect(AgentProvider.notificationText(run, protected: false), run.title);
    expect(
      AgentProvider.notificationText(run, protected: true),
      isNot(contains('Three')),
    );
  });

  test('notifications can be turned off, all or by kind', () async {
    await connect();
    final ask = AgentRun.fromMap({...result(), 'scheduleId': 's'})!;
    final project = AgentRun.fromMap({
      ...result(),
      'kind': 'project',
      'scheduleId': 's',
    })!;
    final failed = AgentRun.fromMap({
      ...result(),
      'scheduleId': 's',
      'status': 'failed',
      'error': 'limit',
      'result': null,
    })!;
    bool tells(AgentRun run) => agent.announces(run, watching: true);
    expect([ask, project, failed].every(tells), isTrue);
    expect(
      agent.announces(AgentRun.fromMap(result())!, watching: true),
      isFalse,
    );

    await agent.setNotifiesAbout(AgentNotice.ask, false);
    expect(tells(ask), isFalse);
    expect(tells(project), isTrue);
    expect(tells(failed), isTrue);
    await agent.setNotifiesAbout(AgentNotice.failed, false);
    expect(tells(failed), isFalse);

    await agent.setNotifies(false);
    expect(tells(project), isFalse);
    agent = await create();
    expect(agent.notifies, isFalse);
    await agent.setNotifies(true);
    expect(tells(project), isTrue);
    expect(tells(ask), isFalse);
    await agent.setNotifiesAbout(AgentNotice.ask, true);
    expect(tells(ask), isTrue);
  });

  test('on other systems nothing is sent and results still show', () async {
    await helper.setAccountPreference(
      'agentRun:x',
      AgentRun.fromMap(result(id: 'x'))!.toMap(),
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    agent = await create();
    expect(agent.link, AgentLink.unsupported);
    expect(agent.runs.single.id, 'x');
    expect(service.calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  });

  test('repositories are read from names and links', () {
    expect(
      parseRepositories(
        'owner/site, https://github.com/a-b/c.d/pull/4\n'
        'git@github.com:x/y.git  owner/site',
      ),
      ['owner/site', 'a-b/c.d', 'x/y'],
    );
    expect(parseRepositories(''), isEmpty);
    expect(parseRepositories('https://example.com/a/b'), isNull);
    expect(parseRepositories('--flag/x'), isNull);
    expect(parseRepositories('site'), isNull);
  });

  test('plain text of a summary', () {
    expect(
      agentPlainText(
        '## Today\n- **Call** [PR 4](https://github.com/a/b)\n\nEnd',
      ),
      'Call PR 4 End',
    );
    expect(
      agentPlainText(
        'See [[web] Fix the menu](https://github.com/a/b/pull/1).',
      ),
      'See [web] Fix the menu.',
    );
  });

  test('an unreachable helper is reported as offline', () async {
    await HttpOverrides.runZoned(
      () => expectLater(
        AgentService(port: 1).status(),
        throwsA(isA<HelperOffline>()),
      ),
      createHttpClient: (context) => _realClient(context),
    );
  });
}

HttpClient _realClient(SecurityContext? context) =>
    _Overrides().createHttpClient(context);

class _Overrides extends HttpOverrides {}
