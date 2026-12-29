import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'engine.dart';
import 'result.dart';
import 'store.dart';

const helperVersion = '1.0.0';
const defaultPort = 47615;

/// The helper's door for the app: this Mac only, and only with the token that
/// pairing gave out.
class HelperServer {
  HelperServer({required this.engine, required this.store});
  final Engine engine;
  final Store store;

  static const _maxBody = 8 * 1024 * 1024;
  static const codeLife = Duration(minutes: 10);
  static const _maxTries = 5;

  HttpServer? _server;
  int get port => _server!.port;

  Future<void> start({int port = defaultPort}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _server = server;
    server.listen(
      (request) => unawaited(_handle(request)),
      onError: (Object _) {},
    );
  }

  Future<void> stop() async => _server?.close(force: true);

  /// Makes a code to type into the app. Run by the user in a terminal.
  static Future<String> newPairingCode(Store store, DateTime now) async {
    final code = newCode();
    await store.open();
    await store.write('code.json', {
      'code': code,
      'until': now.add(codeLife).toIso8601String(),
      'tries': 0,
    });
    return code;
  }

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      final (status, body) = await _answer(request);
      response.statusCode = status;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode(body));
    } on RequestError catch (error) {
      response.statusCode = HttpStatus.badRequest;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode({'error': error.code}));
    } catch (error) {
      stderr.writeln('Request failed: ${error.runtimeType}');
      response.statusCode = HttpStatus.internalServerError;
    } finally {
      try {
        await response.close();
      } on Exception {
        // The app went away.
      }
    }
  }

  Future<(int, Object)> _answer(HttpRequest request) async {
    // A web page can reach this address too. Browsers always name the page in
    // Origin, and a rebound domain shows in Host; the app sends neither.
    final host = request.headers.host;
    if (request.headers.value('origin') != null ||
        (host != '127.0.0.1' && host != 'localhost')) {
      return (HttpStatus.forbidden, {'error': 'forbidden'});
    }
    await engine.ready;
    final path = request.uri.pathSegments;
    final route = '${request.method} /${path.firstOrNull ?? ''}';
    final paired = await _isPaired(request);
    if (route == 'GET /status' && !paired) {
      return (
        HttpStatus.ok,
        {
          'app': 'smart-planner-helper',
          'version': helperVersion,
          'paired': false,
        },
      );
    }
    if (route == 'POST /pair') return _pair(await _body(request));
    if (!paired) return (HttpStatus.unauthorized, {'error': 'notPaired'});

    switch (route) {
      case 'GET /status':
        final (agents, github) = await (
          engine.describeAgents(),
          engine.github.isSignedIn(),
        ).wait;
        return (
          HttpStatus.ok,
          {
            'app': 'smart-planner-helper',
            'version': helperVersion,
            'paired': true,
            'workspace': engine.workspace,
            'agents': agents,
            'github': github,
          },
        );
      case 'PUT /state':
        await engine.setState(await _body(request));
      case 'DELETE /state':
        await engine.clear();
      case 'DELETE /pair':
        await engine.clear();
        await store.delete('token.json');
      case 'GET /runs':
        final workspace = request.uri.queryParameters['workspace'] ?? '';
        return (HttpStatus.ok, {'runs': engine.runsOf(workspace)});
      case 'POST /runs':
        final body = await _body(request);
        final run = await engine.addRun(
          kind: '${body['kind']}',
          agent: '${body['agent']}',
          workspace: '${body['workspace']}',
          question: body['question'] as String? ?? '',
          projectIds: [
            for (final id in body['projectIds'] as List? ?? const []) '$id',
          ],
        );
        return (HttpStatus.accepted, run);
      case 'DELETE /runs' when path.length == 2:
        await engine.removeRun(path[1]);
      case 'POST /github':
        final body = await _body(request);
        final found = await engine.github.check('${body['repository']}');
        return (HttpStatus.ok, {'result': found.name});
      default:
        return (HttpStatus.notFound, {'error': 'notFound'});
    }
    return (HttpStatus.ok, {'ok': true});
  }

  Future<Map<String, Object?>> _body(HttpRequest request) async {
    final bytes = <int>[];
    await for (final chunk in request) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBody) throw const RequestError('tooLarge');
    }
    try {
      final value = jsonDecode(utf8.decode(bytes));
      if (value is Map) return value.cast<String, Object?>();
    } on FormatException {
      // Answered below.
    }
    throw const RequestError('badRequest');
  }

  Future<bool> _isPaired(HttpRequest request) async {
    final token = (await store.read('token.json'))['token'];
    final given = request.headers.value('authorization');
    return token is String && given != null && _same(given, 'Bearer $token');
  }

  Future<(int, Object)> _pair(Map<String, Object?> body) async {
    final saved = await store.read('code.json');
    final until = DateTime.tryParse('${saved['until']}');
    final code = saved['code'];
    final tries = saved['tries'];
    if (code is! String || tries is! int || until == null) {
      return (HttpStatus.forbidden, {'error': 'noCode'});
    }
    if (engine.clock().isAfter(until) || tries >= _maxTries) {
      await store.delete('code.json');
      return (HttpStatus.forbidden, {'error': 'codeExpired'});
    }
    if (!_same('${body['code']}', code)) {
      await store.write('code.json', {...saved, 'tries': tries + 1});
      return (HttpStatus.forbidden, {'error': 'wrongCode'});
    }
    // One app at a time: a new pairing replaces the old one and its data.
    final token = newSecret();
    await engine.clear();
    await store.write('token.json', {'token': token});
    await store.delete('code.json');
    return (HttpStatus.ok, {'token': token});
  }

  static bool _same(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }
}
