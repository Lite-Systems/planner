import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/core/services/agent_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('smart_planner/terminal');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('asks the app for a script by name and reads its answer', () async {
    final asked = <Object?>[];
    String? code;
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.arguments);
      if (code != null) throw PlatformException(code: code);
      return null;
    });
    final service = AgentService();
    expect(await service.runInTerminal(), isNull);
    expect(await service.runInTerminal(pair: true), isNull);
    expect(asked, ['install', 'pair']);
    code = 'denied';
    expect(await service.runInTerminal(), TerminalError.denied);
    code = 'missing';
    expect(await service.runInTerminal(), TerminalError.failed);
    messenger.setMockMethodCallHandler(channel, null);
    expect(await service.runInTerminal(), TerminalError.failed);
  });

  test('every file of the helper is in the Mac app', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final files = [
      for (final folder in ['agent_helper/bin', 'agent_helper/lib'])
        ...Directory(folder).listSync(recursive: true).whereType<File>(),
    ];
    expect(files, isNotEmpty);
    for (final folder in {for (final file in files) file.parent.path}) {
      expect(
        pubspec,
        contains('- path: $folder/\n      platforms: [macos]'),
        reason: folder,
      );
    }
    for (final script in ['install_agent_helper.sh', 'pair_agent_helper.sh']) {
      expect(pubspec, contains('- path: tool/$script\n'));
      expect(File('tool/$script').statSync().modeString(), contains('x'));
      expect(
        File('macos/Runner/TerminalChannel.swift').readAsStringSync(),
        contains('"$script"'),
      );
    }
  });
}
