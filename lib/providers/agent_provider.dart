import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/services/agent_service.dart';
import '../core/services/database_helper.dart';
import '../core/services/notification_service.dart';
import '../core/utils/agent_snapshot.dart';
import '../models/agent_run.dart';
import '../models/project_task.dart';
import '../models/sticky_note.dart';
import 'expenses_provider.dart';
import 'income_provider.dart';
import 'locale_provider.dart';
import 'project_provider.dart';
import 'settings_provider.dart';
import 'sticky_notes_provider.dart';
import 'wallet_provider.dart';

enum AgentLink {
  /// Not a Mac: results show here, but runs start on the Mac.
  unsupported,

  /// The user has not turned the assistant on for this account.
  off,
  connecting,

  /// The helper is not installed or not running.
  offline,

  /// The helper runs but does not know this app yet.
  unpaired,
  ready,
}

/// What the assistant can notify about. The names are saved.
enum AgentNotice { brief, project, ask, failed }

/// The assistant: AI agents that read the planner and answer with a summary and
/// suggestions. The helper on the Mac runs them; this keeps its copy of the
/// planner fresh, saves results with the account, and applies suggestions the
/// user accepts.
class AgentProvider extends ChangeNotifier {
  AgentProvider({
    required this.projects,
    required this.settings,
    required this.income,
    required this.expenses,
    required this.wallets,
    required this.notes,
    required this.locale,
    AgentService? service,
    this.storage = const FlutterSecureStorage(
      mOptions: MacOsOptions(usesDataProtectionKeychain: false),
    ),
    this.clock = DateTime.now,
  }) : service = service ?? AgentService() {
    if (!AgentService.isSupported) return;
    for (final source in _sources) {
      source.addListener(_scheduleSend);
    }
    _lifecycle = AppLifecycleListener(onResume: refresh);
  }

  final ProjectProvider projects;
  final SettingsProvider settings;
  final IncomeProvider income;
  final ExpensesProvider expenses;
  final WalletProvider wallets;
  final StickyNotesProvider notes;
  final LocaleProvider locale;
  final AgentService service;
  final FlutterSecureStorage storage;
  final DateTime Function() clock;

  /// Called after a synced record was saved.
  VoidCallback? onSaved;

  static const _tokenKey = 'planner.assistant.token';
  static const _runKey = 'agentRun:';
  static const _scheduleKey = 'agentSchedule:';
  static const _repositoriesKey = DatabaseHelper.projectRepositoriesKey;

  /// The schedule that follows the morning brief in Settings.
  static const briefScheduleId = 'morningBrief';
  static const _briefLead = 15;
  static const maxRuns = 30;
  static const _notificationId = -100;

  AppLifecycleListener? _lifecycle;
  Timer? _sendTimer;
  Timer? _poll;
  bool _disposed = false;

  /// The account whose data is loaded. While another one is opening, the
  /// providers may still hold the old records, and nothing is sent.
  String? _workspace;
  AgentLink _link = AgentService.isSupported
      ? AgentLink.off
      : AgentLink.unsupported;
  List<HelperAgent> _agents = const [];
  bool? _github;
  bool _enabled = false;
  String? _chosenAgent;
  Map<String, String> _models = {};
  bool _briefOn = true;
  bool _notifies = true;
  Set<AgentNotice> _muted = const {};
  bool _mustClear = false;
  String? _sent;
  List<AgentRun> _runs = const [];
  List<AgentRun> _active = const [];
  List<AgentSchedule> _schedules = const [];
  Map<String, List<String>> _repositories = const {};

  List<Listenable> get _sources => [
    projects,
    settings,
    income,
    expenses,
    wallets,
    notes,
    locale,
  ];

  AgentLink get link => _link;
  bool get isReady => _link == AgentLink.ready;
  bool get isEnabled => _enabled;

  /// Whether the open account's records have been read.
  bool get isLoaded => _isCurrent;
  List<HelperAgent> get agents => _agents;
  bool? get github => _github;

  /// Saved results, newest first.
  List<AgentRun> get runs => _runs;

  /// Runs that wait or work now.
  List<AgentRun> get active => _active;
  List<AgentSchedule> get schedules => _schedules;

  /// Whether an agent also writes the morning brief of Settings.
  bool get writesBrief => _briefOn;

  /// Whether the assistant sends notifications at all.
  bool get notifies => _notifies;

  bool notifiesAbout(AgentNotice notice) => !_muted.contains(notice);

  /// The data copy could not be deleted yet, because the helper is not running.
  bool get mustClear => _mustClear;

  static String get _currentWorkspace =>
      DatabaseHelper.instance.accountId ?? 'guest';

  bool get _isCurrent => _workspace != null && _workspace == _currentWorkspace;

  HelperAgent? agentById(String id) =>
      _agents.where((agent) => agent.id == id).firstOrNull;

  String agentName(String id) =>
      agentById(id)?.name ??
      const {
        'claude': 'Claude Code',
        'cursor': 'Cursor',
        'codex': 'Codex (GPT)',
        'opencode': 'OpenCode',
      }[id] ??
      id;

  /// The user's choice, or the first agent that can work.
  String? get defaultAgent {
    final chosen = _chosenAgent;
    if (chosen != null &&
        (_agents.isEmpty || (agentById(chosen)?.installed ?? false))) {
      return chosen;
    }
    return (_agents.where((a) => a.usable && a.restricted).firstOrNull ??
            _agents.where((a) => a.usable).firstOrNull)
        ?.id;
  }

  String modelFor(String agent) => _models[agent] ?? '';

  AgentRun? runById(String id) =>
      [..._active, ..._runs].where((run) => run.id == id).firstOrNull;

  /// Today's finished morning brief, if there is one.
  AgentRun? get todaysBrief {
    final now = clock();
    return _runs
        .where(
          (run) =>
              run.kind == AgentRunKind.brief &&
              !run.failed &&
              DateUtils.isSameDay(run.createdAt, now),
        )
        .firstOrNull;
  }

  List<String> repositoriesOf(String projectId) =>
      _repositories[projectId] ?? const [];

  // ---------------------------------------------------------------- Loading

  /// Reads the saved records of the open account. Called whenever the other
  /// providers have loaded theirs, so it also marks them as belonging together.
  Future<void> loadData() async {
    final workspace = _currentWorkspace;
    try {
      final saved = await DatabaseHelper.instance.accountPreferences();
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || workspace != _currentWorkspace) return;
      Iterable<MapEntry<String, dynamic>> all(String prefix) =>
          saved.entries.where((e) => e.key.startsWith(prefix));
      _runs = [for (final entry in all(_runKey)) ?AgentRun.fromMap(entry.value)]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _schedules = [
        for (final entry in all(_scheduleKey))
          ?AgentSchedule.fromMap(entry.value),
      ]..sort((a, b) => a.minutes.compareTo(b.minutes));
      _repositories = {
        for (final entry in all(_repositoriesKey))
          if (entry.value is List)
            entry.key.substring(_repositoriesKey.length): [
              for (final name in entry.value as List) '$name',
            ],
      };
      _chosenAgent = prefs.getString('assistantAgent');
      _briefOn = prefs.getBool('assistantBrief') ?? true;
      _notifies = prefs.getBool('assistantNotifies') ?? true;
      final muted = prefs.getStringList('assistantMuted') ?? const [];
      _muted = {
        for (final notice in AgentNotice.values)
          if (muted.contains(notice.name)) notice,
      };
      _mustClear = prefs.getBool('assistantMustClear') ?? false;
      final models = jsonDecode(prefs.getString('assistantModels') ?? '{}');
      _models = {
        if (models is Map)
          for (final entry in models.entries) '${entry.key}': '${entry.value}',
      };
      final changed = _workspace != workspace;
      _workspace = workspace;
      _enabled =
          AgentService.isSupported &&
          (prefs.getBool('assistantOn:$workspace') ?? false);
      if (changed) {
        _active = const [];
        _sent = null;
      }
      // Turned on for one account only: another one must not leave its copy
      // with the helper, nor have its own taken without being asked.
      if (changed && !_enabled && await _hasToken()) await _setMustClear(true);
    } catch (error) {
      log('AgentProvider loadData error: $error');
    }
    _notify();
    await refresh();
  }

  Future<bool> _hasToken() async {
    if (service.token != null) return true;
    if (!AgentService.isSupported) return false;
    try {
      service.token = await storage.read(key: _tokenKey);
    } on PlatformException catch (error) {
      log('Assistant token could not be read: ${error.code}');
    }
    return service.token != null;
  }

  Future<void> _setMustClear(bool value) async {
    _mustClear = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('assistantMustClear', value);
  }

  // ------------------------------------------------------------- Connection

  Future<void>? _refreshing;

  /// Until when an answer is expected from a helper that is being installed.
  DateTime? _installingUntil;

  /// Installs the helper in Terminal, or shows a new code there with [pair].
  /// The first answer of a new helper is noticed within seconds.
  Future<TerminalError?> runInTerminal({bool pair = false}) async {
    final error = await service.runInTerminal(pair: pair);
    if (error == null && !pair) {
      _installingUntil = clock().add(const Duration(minutes: 5));
      _schedulePoll();
    }
    return error;
  }

  /// Checks the helper, sends what changed and collects results.
  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    if (_disposed || !AgentService.isSupported || !_isCurrent) return;
    if (!_enabled) {
      _setLink(AgentLink.off);
      if (_mustClear) await _tryClear();
      return;
    }
    if (_link == AgentLink.off) _setLink(AgentLink.connecting);
    try {
      await _hasToken();
      final status = await service.status();
      if (_disposed || !_enabled) return;
      _agents = status.agents;
      _github = status.github;
      if (!status.paired) {
        _setLink(AgentLink.unpaired);
      } else {
        _setLink(AgentLink.ready);
        await _send();
        await _collect();
      }
    } on HelperOffline {
      _setLink(AgentLink.offline);
    } on HelperRefused catch (error) {
      _onRefused(error);
    }
    _notify();
    _schedulePoll();
  }

  Future<void> _tryClear() async {
    try {
      if (await _hasToken()) await service.clear();
      await _setMustClear(false);
    } on HelperOffline {
      // Tried again below, and when the app opens.
    } on HelperRefused {
      // The helper no longer knows this app, so it holds nothing from it.
      await _setMustClear(false);
    }
    _notify();
    _schedulePoll();
  }

  void _onRefused(HelperRefused error) {
    log('Assistant helper refused: ${error.code}');
    if (error.code == 'notPaired') _setLink(AgentLink.unpaired);
  }

  void _setLink(AgentLink link) {
    if (_link == link) return;
    _link = link;
    _notify();
  }

  bool get _awaitsHelper =>
      _link == AgentLink.offline &&
      (_installingUntil?.isAfter(clock()) ?? false);

  void _schedulePoll() {
    _poll?.cancel();
    if (_disposed || (!_enabled && !_mustClear)) return;
    _poll = Timer(
      _active.isNotEmpty || _awaitsHelper
          ? const Duration(seconds: 2)
          : const Duration(seconds: 30),
      _onPoll,
    );
  }

  Future<void> _onPoll() async {
    if (_link != AgentLink.ready) return refresh();
    try {
      // The brief days in the copy move with the calendar.
      await _send();
      await _collect();
    } on HelperOffline {
      _setLink(AgentLink.offline);
    } on HelperRefused catch (error) {
      _onRefused(error);
    }
    _schedulePoll();
  }

  /// Turns the assistant on for the open account. The page explains first what
  /// is sent.
  Future<void> setEnabled(bool enabled) async {
    final workspace = _workspace;
    if (workspace == null || !AgentService.isSupported) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('assistantOn:$workspace', enabled);
    _enabled = enabled;
    _sent = null;
    if (enabled) {
      await _setMustClear(false);
    } else {
      _sendTimer?.cancel();
      _active = const [];
      await _setMustClear(true);
    }
    _notify();
    // A refresh that began before the change must not be the last one.
    await _refreshing;
    await refresh();
  }

  /// Returns null, or the reason the code was refused.
  Future<String?> pair(String code) async {
    try {
      final token = await service.pair(code.trim());
      await storage.write(key: _tokenKey, value: token);
    } on HelperRefused catch (error) {
      return error.code;
    } on HelperOffline {
      return 'offline';
    } on PlatformException catch (error) {
      log('Assistant token could not be saved: ${error.code}');
      return 'failed';
    }
    _sent = null;
    await refresh();
    return null;
  }

  /// Deletes everything the helper holds and forgets the pairing.
  Future<bool> disconnect() async {
    try {
      await service.unpair();
    } on HelperOffline {
      _setLink(AgentLink.offline);
      return false;
    } on HelperRefused {
      service.token = null;
    }
    await storage.delete(key: _tokenKey);
    await setEnabled(false);
    return true;
  }

  // -------------------------------------------------------- Copy of the data

  void _scheduleSend() {
    if (_disposed || !_enabled || _link != AgentLink.ready) return;
    _sendTimer?.cancel();
    _sendTimer = Timer(const Duration(seconds: 2), () async {
      try {
        await _send();
      } on HelperOffline {
        _setLink(AgentLink.offline);
        _schedulePoll();
      } on HelperRefused catch (error) {
        _onRefused(error);
      }
    });
  }

  Future<void> _send() async {
    if (!_enabled || !_isCurrent || !settings.areSettingsLoaded) return;
    final state = _state();
    final text = jsonEncode(state);
    if (text == _sent) return;
    await service.sendState(state);
    _sent = text;
  }

  Map<String, Object?> _state() {
    final agent = defaultAgent;
    return {
      'workspace': _workspace,
      'language': locale.locale?.languageCode ?? _systemLanguage,
      'models': _models,
      'planner': buildAgentSnapshot(
        now: clock(),
        projects: projects.projects,
        tasksOf: projects.getTasks,
        membersOf: projects.getMembers,
        repositoriesOf: repositoriesOf,
        currency: settings.currency,
        convert: settings.convert,
        incomes: income.incomes,
        expenses: settings.isExpensesEnabled ? expenses.expenses : const [],
        incomeCategory: (i) => income.getCategoryById(i.categoryId)?.name ?? '',
        expenseCategory: (e) =>
            expenses.getCategoryById(e.categoryId)?.name ?? '',
        wallets: [
          for (final wallet in wallets.paymentMethods)
            (
              name: wallet.name,
              type: wallet.type.name,
              balance: wallets.balanceFor(wallet, settings: settings),
            ),
        ],
        notes: notes.notes,
      ),
      'schedules': [
        if (settings.morningBriefEnabled && _briefOn && agent != null)
          {
            'id': briefScheduleId,
            'kind': AgentRunKind.brief.name,
            'agent': agent,
            'days': settings.morningBriefDays.toList()..sort(),
            'minutes': settings.morningBriefMinutes,
            'lead': _briefLead,
          },
        for (final schedule in _schedules)
          if (schedule.enabled && (schedule.agent ?? agent) != null)
            {
              ...schedule.toMap(),
              'agent': schedule.agent ?? agent,
              // A deleted project leaves nothing to ask about.
              'projectIds': [
                for (final id in schedule.projectIds)
                  if (projects.projects.any((p) => p.id == id)) id,
              ],
            },
      ],
    };
  }

  /// The app falls back to Arabic, see main.dart.
  String get _systemLanguage =>
      Intl.getCurrentLocale().startsWith('en') ? 'en' : 'ar';

  // ------------------------------------------------------------------- Runs

  /// Starts a run and returns its id. Throws [HelperOffline] or
  /// [HelperRefused].
  Future<String> start(
    AgentRunKind kind, {
    String? agent,
    List<String> projectIds = const [],
    String question = '',
  }) async {
    final chosen = agent ?? defaultAgent;
    if (chosen == null) throw const HelperRefused('unknownAgent');
    _sendTimer?.cancel();
    await _send();
    final map = await service.start({
      'kind': kind.name,
      'agent': chosen,
      'workspace': _workspace,
      'projectIds': projectIds,
      'question': question,
    });
    final run = AgentRun.fromMap(map);
    if (run == null) throw const HelperRefused('failed');
    _active = [..._active.where((r) => r.id != run.id), run];
    _notify();
    _schedulePoll();
    return run.id;
  }

  Future<void> cancel(String id) async {
    try {
      await service.removeRun(id);
      await _collect();
    } on HelperOffline {
      _setLink(AgentLink.offline);
    } on HelperRefused catch (error) {
      _onRefused(error);
    }
  }

  Future<void>? _collecting;

  Future<void> _collect() =>
      _collecting ??= _collectResults().whenComplete(() => _collecting = null);

  Future<void> _collectResults() async {
    final workspace = _workspace;
    if (workspace == null || !_enabled || !_isCurrent) return;
    final found = [
      for (final map in await service.runs(workspace)) ?AgentRun.fromMap(map),
    ];
    for (final run in found.where((r) => r.isFinished)) {
      // The account may have changed while the answer was on its way.
      if (workspace != _currentWorkspace || workspace != _workspace) return;
      if (run.error != 'cancelled' && !_runs.any((r) => r.id == run.id)) {
        await _saveRun(run);
        await _trim();
        _announce(run);
      }
      await service.removeRun(run.id);
    }
    if (workspace != _workspace) return;
    _active = [
      for (final run in found)
        if (!run.isFinished) run,
    ];
    _notify();
  }

  Future<void> _saveRun(AgentRun run) async {
    await DatabaseHelper.instance.setAccountPreference(
      '$_runKey${run.id}',
      run.toMap(),
    );
    _runs = [run, ..._runs.where((r) => r.id != run.id)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    onSaved?.call();
    _notify();
  }

  Future<void> _trim() async {
    for (final old in _runs.skip(maxRuns).toList()) {
      await deleteRun(old.id);
    }
  }

  Future<void> deleteRun(String id) async {
    await DatabaseHelper.instance.deleteAccountPreference('$_runKey$id');
    _runs = [
      for (final run in _runs)
        if (run.id != id) run,
    ];
    onSaved?.call();
    _notify();
  }

  Future<void> deleteAllRuns() async {
    for (final run in _runs.toList()) {
      await deleteRun(run.id);
    }
  }

  /// Tells the user about a result they are not looking at. The morning brief
  /// has its own notification at its own time.
  void _announce(AgentRun run) {
    final watching =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (!announces(run, watching: watching)) return;
    unawaited(
      NotificationService().showNotification(
        id: _notificationId,
        title: 'assistant'.tr(),
        body: notificationText(run, protected: settings.isBiometricEnabled),
      ),
    );
  }

  /// Whether a notification tells of [run].
  bool announces(AgentRun run, {required bool watching}) {
    if (!_notifies ||
        run.scheduleId == briefScheduleId ||
        (run.scheduleId == null && watching)) {
      return false;
    }
    return notifiesAbout(
      run.failed
          ? AgentNotice.failed
          : switch (run.kind) {
              AgentRunKind.brief => AgentNotice.brief,
              AgentRunKind.project => AgentNotice.project,
              AgentRunKind.ask => AgentNotice.ask,
            },
    );
  }

  /// With app lock on, nothing from the planner shows outside the app.
  static String notificationText(AgentRun run, {required bool protected}) =>
      run.failed
      ? 'assistantRunFailed'.tr()
      : protected || run.title.isEmpty
      ? 'assistantResultReady'.tr()
      : run.title;

  // ------------------------------------------------------------ Suggestions

  /// Whether [suggestion] can be added: its project may be gone by now.
  bool canAdd(AgentSuggestion suggestion) =>
      !suggestion.isTask ||
      projects.projects.any((p) => p.id == suggestion.projectId);

  Future<bool> addSuggestion(AgentRun run, AgentSuggestion suggestion) async {
    if (!canAdd(suggestion)) return false;
    try {
      if (!_exists(suggestion)) {
        if (suggestion.isTask) {
          await projects.addTask(draftOf(suggestion));
        } else {
          final now = clock();
          await notes.add(
            StickyNote(
              id: suggestion.id,
              content: [
                suggestion.name,
                if (suggestion.details.isNotEmpty) suggestion.details,
              ].join('\n'),
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
    } catch (error) {
      log('Suggestion was not added: ${error.runtimeType}');
      return false;
    }
    if (!_exists(suggestion)) return false;
    await markSuggestion(run.id, suggestion.id, SuggestionState.added);
    return true;
  }

  /// The task [suggestion] would become.
  ProjectTask draftOf(AgentSuggestion suggestion) => ProjectTask(
    id: suggestion.id,
    projectId: suggestion.projectId!,
    name: suggestion.name,
    details: suggestion.details,
    attachments: const [],
    startDate: clock(),
    endDate: suggestion.dueDate,
    cost: 0,
    currency: settings.currency,
  );

  /// The project that has the task of [suggestion]. The task form can save it
  /// under another project than the suggested one.
  String? _projectOf(AgentSuggestion suggestion) =>
      [
            suggestion.projectId!,
            for (final project in projects.projects) project.id,
          ]
          .where(
            (id) => projects.getTasks(id).any((t) => t.id == suggestion.id),
          )
          .firstOrNull;

  bool _exists(AgentSuggestion suggestion) => suggestion.isTask
      ? _projectOf(suggestion) != null
      : notes.notes.any((note) => note.id == suggestion.id);

  /// Records a task that was saved through the task form, if it was.
  Future<void> noteEdited(AgentRun run, AgentSuggestion suggestion) async {
    if (_exists(suggestion)) {
      await markSuggestion(run.id, suggestion.id, SuggestionState.added);
    }
  }

  Future<void> undoSuggestion(AgentRun run, AgentSuggestion suggestion) async {
    if (_exists(suggestion)) {
      suggestion.isTask
          ? await projects.deleteTask(suggestion.id, _projectOf(suggestion)!)
          : await notes.delete(suggestion.id);
    }
    await markSuggestion(run.id, suggestion.id, SuggestionState.open);
  }

  Future<void> markSuggestion(
    String runId,
    String suggestionId,
    SuggestionState state,
  ) async {
    final run = _runs.where((r) => r.id == runId).firstOrNull;
    if (run != null) await _saveRun(run.withSuggestion(suggestionId, state));
  }

  // --------------------------------------------------------------- Settings

  Future<void> setDefaultAgent(String id) async {
    _chosenAgent = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('assistantAgent', id);
    _settingsChanged();
  }

  /// An empty [model] uses the agent's own default.
  Future<void> setModel(String agent, String model) async {
    _models = {..._models}..remove(agent);
    if (model.trim().isNotEmpty) _models[agent] = model.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('assistantModels', jsonEncode(_models));
    _settingsChanged();
  }

  Future<void> setWritesBrief(bool value) async {
    _briefOn = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('assistantBrief', value);
    _settingsChanged();
  }

  Future<void> setNotifies(bool value) async {
    _notifies = value;
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('assistantNotifies', value);
  }

  Future<void> setNotifiesAbout(AgentNotice notice, bool value) async {
    _muted = {..._muted}..remove(notice);
    if (!value) _muted.add(notice);
    _notify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('assistantMuted', [
      for (final each in _muted) each.name,
    ]);
  }

  void _settingsChanged() {
    _notify();
    _scheduleSend();
  }

  static String newScheduleId() => const Uuid().v4();

  Future<void> saveSchedule(AgentSchedule schedule) async {
    await DatabaseHelper.instance.setAccountPreference(
      '$_scheduleKey${schedule.id}',
      schedule.toMap(),
    );
    _schedules = [schedule, ..._schedules.where((s) => s.id != schedule.id)]
      ..sort((a, b) => a.minutes.compareTo(b.minutes));
    onSaved?.call();
    _settingsChanged();
  }

  Future<void> deleteSchedule(String id) async {
    await DatabaseHelper.instance.deleteAccountPreference('$_scheduleKey$id');
    _schedules = [
      for (final schedule in _schedules)
        if (schedule.id != id) schedule,
    ];
    onSaved?.call();
    _settingsChanged();
  }

  Future<void> setRepositories(String projectId, List<String> names) async {
    if (names.join('\n') == repositoriesOf(projectId).join('\n')) return;
    final key = '$_repositoriesKey$projectId';
    names.isEmpty
        ? await DatabaseHelper.instance.deleteAccountPreference(key)
        : await DatabaseHelper.instance.setAccountPreference(key, names);
    _repositories = {..._repositories, projectId: names};
    onSaved?.call();
    _settingsChanged();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _sendTimer?.cancel();
    _lifecycle?.dispose();
    if (AgentService.isSupported) {
      for (final source in _sources) {
        source.removeListener(_scheduleSend);
      }
    }
    super.dispose();
  }
}
