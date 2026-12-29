import 'dart:convert';
import 'dart:io';

/// The helper's files. Only the Mac user who runs it can read them.
class Store {
  Store(this.folder);
  final Directory folder;

  static Directory defaultFolder(Map<String, String> environment) => Directory(
    environment['PLANNER_HELPER_HOME'] ??
        '${environment['HOME']}/Library/Application Support/SmartPlannerHelper',
  );

  Future<void> open() async {
    await folder.create(recursive: true);
    await _restrict(folder.path, '700');
  }

  File file(String name) => File('${folder.path}/$name');

  Future<Map<String, Object?>> read(String name) async {
    try {
      final value = jsonDecode(await file(name).readAsString());
      return value is Map ? value.cast<String, Object?>() : {};
    } on FileSystemException {
      return {};
    } on FormatException {
      return {};
    }
  }

  /// Written beside the old file and then swapped, so a crash leaves one of
  /// the two whole. The folder is closed to others before anything is in it.
  Future<void> write(String name, Map<String, Object?> value) async {
    final next = file('$name.new');
    await next.writeAsString('');
    await _restrict(next.path, '600');
    await next.writeAsString(jsonEncode(value), flush: true);
    await next.rename(file(name).path);
  }

  Future<void> delete(String name) async {
    for (final each in [file(name), file('$name.new')]) {
      if (await each.exists()) await each.delete();
    }
  }

  static Future<void> _restrict(String path, String mode) async {
    final result = await Process.run('/bin/chmod', [mode, path]);
    if (result.exitCode != 0) {
      throw FileSystemException('Could not protect the file', path);
    }
  }
}
