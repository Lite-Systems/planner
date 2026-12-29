import 'dart:io';

import 'package:planner_agent_helper/planner_agent_helper.dart';

const _usage =
    '''
Smart Planner helper $helperVersion

  serve   Wait for the app (started for you at login)
  pair    Show a code to type into Smart Planner
''';

Future<void> main(List<String> arguments) async {
  final environment = Platform.environment;
  final store = Store(Store.defaultFolder(environment));
  final port =
      int.tryParse(environment['PLANNER_HELPER_PORT'] ?? '') ?? defaultPort;
  switch (arguments) {
    case ['serve']:
      final engine = Engine(store: store, environment: environment);
      final server = HelperServer(engine: engine, store: store);
      try {
        // Before anything else, so a second copy cannot touch the files.
        await server.start(port: port);
      } on SocketException {
        stderr.writeln('Port $port is in use. Is the helper already running?');
        exit(1);
      }
      await engine.start();
      stdout.writeln('Ready on 127.0.0.1:${server.port}');
      await Future.any([
        ProcessSignal.sigterm.watch().first,
        ProcessSignal.sigint.watch().first,
      ]);
      await server.stop();
      await engine.stop();
      exit(0);
    case ['pair']:
      final code = await HelperServer.newPairingCode(store, DateTime.now());
      stdout.writeln(
        'Code: $code\n'
        'Type it in Smart Planner: More, Assistant. It works for 10 minutes.',
      );
    default:
      stdout.write(_usage);
      if (arguments.isNotEmpty) exitCode = 64;
  }
}
