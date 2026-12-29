import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The helper did not answer: it is not installed, or not running.
class HelperOffline implements Exception {
  const HelperOffline();
}

/// The helper answered with a refusal, such as `notPaired` or `wrongCode`.
class HelperRefused implements Exception {
  const HelperRefused(this.code);
  final String code;
}

/// Why a script did not start in Terminal.
enum TerminalError { denied, failed }

class HelperAgent {
  const HelperAgent({
    required this.id,
    required this.name,
    required this.installed,
    this.signedIn,
    this.restricted = true,
  });

  final String id;
  final String name;
  final bool installed;

  /// Null when the agent cannot tell.
  final bool? signedIn;

  /// False for an agent the user added by hand, whose tools stay on.
  final bool restricted;

  bool get usable => installed && signedIn != false;
}

typedef HelperStatus = ({
  bool paired,
  List<HelperAgent> agents,

  /// Whether `gh` is signed in; null when it is not installed.
  bool? github,
});

/// Talks to the Smart Planner helper, a small program on this Mac that starts
/// AI agents. The app is sandboxed and cannot start them itself. See
/// docs/ASSISTANT.md.
class AgentService {
  AgentService({this.port = _port});

  static const _port = int.fromEnvironment(
    'PLANNER_HELPER_PORT',
    defaultValue: 47615,
  );

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static const _terminal = MethodChannel('smart_planner/terminal');

  final int port;
  String? token;

  /// Installs the helper in Terminal, or shows a new code there with [pair].
  /// Returns null once Terminal has started it.
  Future<TerminalError?> runInTerminal({bool pair = false}) async {
    try {
      await _terminal.invokeMethod<void>('run', pair ? 'pair' : 'install');
      return null;
    } on PlatformException catch (error) {
      return error.code == 'denied'
          ? TerminalError.denied
          : TerminalError.failed;
    } on MissingPluginException {
      return TerminalError.failed;
    }
  }

  Future<Map<String, dynamic>> _call(
    String method,
    String path, {
    Object? body,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 3)
      // Never through a proxy: this address is this Mac.
      ..findProxy = (_) => 'DIRECT';
    try {
      final (status, text) = await () async {
        final request = await client.openUrl(
          method,
          Uri.parse('http://127.0.0.1:$port$path'),
        );
        request.followRedirects = false;
        if (token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.add(utf8.encode(jsonEncode(body)));
        }
        final response = await request.close();
        return (response.statusCode, await utf8.decodeStream(response));
      }().timeout(timeout);
      final value = text.isEmpty ? null : jsonDecode(text);
      final map = value is Map<String, dynamic> ? value : <String, dynamic>{};
      if (status >= 400) {
        throw HelperRefused(map['error'] as String? ?? 'failed');
      }
      return map;
    } on IOException {
      throw const HelperOffline();
    } on TimeoutException {
      throw const HelperOffline();
    } on FormatException {
      // Some other program answers at this address.
      throw const HelperOffline();
    } finally {
      client.close(force: true);
    }
  }

  Future<HelperStatus> status() async {
    // Asking each agent whether it is signed in can take some seconds.
    final map = await _call(
      'GET',
      '/status',
      timeout: const Duration(seconds: 25),
    );
    if (map['app'] != 'smart-planner-helper') throw const HelperOffline();
    return (
      paired: map['paired'] == true,
      github: map['github'] as bool?,
      agents: [
        for (final agent in map['agents'] as List? ?? const [])
          if (agent case {
            'id': final String id,
            'name': final String name,
            'installed': final bool installed,
          })
            HelperAgent(
              id: id,
              name: name,
              installed: installed,
              signedIn: agent['signedIn'] as bool?,
              restricted: agent['restricted'] != false,
            ),
      ],
    );
  }

  /// Exchanges the code from the terminal for a token and keeps it.
  Future<String> pair(String code) async {
    final map = await _call('POST', '/pair', body: {'code': code});
    return token = map['token'] as String;
  }

  Future<void> unpair() async {
    await _call('DELETE', '/pair');
    token = null;
  }

  Future<void> sendState(Map<String, Object?> state) =>
      _call('PUT', '/state', body: state);

  /// Deletes the helper's copy of the planner, its schedules and its results.
  Future<void> clear() => _call('DELETE', '/state');

  Future<List<Object?>> runs(String workspace) async {
    final query = Uri.encodeQueryComponent(workspace);
    final map = await _call('GET', '/runs?workspace=$query');
    return map['runs'] as List? ?? const [];
  }

  Future<Map<String, dynamic>> start(Map<String, Object?> request) =>
      _call('POST', '/runs', body: request);

  /// Cancels a run, or lets the helper forget one that is saved here.
  Future<void> removeRun(String id) => _call('DELETE', '/runs/$id');

  /// `found`, `notFound`, `signedOut` or `unavailable`.
  Future<String> checkRepository(String repository) async {
    final map = await _call(
      'POST',
      '/github',
      body: {'repository': repository},
      timeout: const Duration(seconds: 40),
    );
    return map['result'] as String? ?? 'unavailable';
  }
}
