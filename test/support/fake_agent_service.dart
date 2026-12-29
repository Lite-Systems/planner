import 'package:planner/core/services/agent_service.dart';

/// Answers like the helper, without one.
class FakeAgentService extends AgentService {
  bool offline = false;
  bool paired = false;
  Map<String, Object?>? state;

  /// How often the planner was sent.
  int states = 0;
  final calls = <String>[];

  /// Runs the helper holds, of any workspace.
  List<Map<String, dynamic>> finished = [];

  /// What Terminal answers when it is asked to run a script.
  TerminalError? terminalError;

  @override
  Future<TerminalError?> runInTerminal({bool pair = false}) async {
    calls.add(pair ? 'terminal-pair' : 'terminal-install');
    return terminalError;
  }

  void _call(String name) {
    calls.add(name);
    if (offline) throw const HelperOffline();
  }

  @override
  Future<HelperStatus> status() async {
    _call('status');
    return (
      paired: paired && token != null,
      github: true,
      agents: !paired
          ? const <HelperAgent>[]
          : const [
              HelperAgent(
                id: 'claude',
                name: 'Claude Code',
                installed: true,
                signedIn: true,
              ),
              HelperAgent(
                id: 'cursor',
                name: 'Cursor',
                installed: true,
                signedIn: false,
              ),
              HelperAgent(id: 'codex', name: 'Codex (GPT)', installed: false),
            ],
    );
  }

  @override
  Future<String> pair(String code) async {
    _call('pair');
    if (code != '123456') throw const HelperRefused('wrongCode');
    paired = true;
    return token = 'token';
  }

  @override
  Future<void> unpair() async {
    _call('unpair');
    paired = false;
    token = null;
    state = null;
  }

  @override
  Future<void> sendState(Map<String, Object?> state) async {
    _call('state');
    this.state = state;
    states++;
  }

  @override
  Future<void> clear() async {
    _call('clear');
    state = null;
    finished = [];
  }

  @override
  Future<List<Object?>> runs(String workspace) async {
    _call('runs');
    return [
      for (final run in finished)
        if (run['workspace'] == workspace) run,
    ];
  }

  @override
  Future<Map<String, dynamic>> start(Map<String, Object?> request) async {
    _call('start');
    final run = {
      ...request,
      'id': 'run-${calls.length}',
      'createdAt': DateTime(2026, 12, 29, 10).toIso8601String(),
      'status': 'running',
    };
    finished = [...finished, run];
    return run;
  }

  @override
  Future<void> removeRun(String id) async {
    _call('remove');
    finished = [
      for (final run in finished)
        if (run['id'] != id) run,
    ];
  }

  @override
  Future<String> checkRepository(String repository) async {
    _call('github');
    return repository == 'owner/site' ? 'found' : 'notFound';
  }
}
