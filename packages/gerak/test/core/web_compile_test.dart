@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

/// dart2js once crashed on the engine's generic methods, which no test on the VM can show.
void main() {
  test('an app that runs and removes elements compiles for the web', () async {
    final folder = await Directory.systemTemp.createTemp('gerak_web');
    addTearDown(() => folder.delete(recursive: true));
    final result = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'js',
      '--output=${folder.path}${Platform.pathSeparator}app.js',
      'test/support/web_app.dart',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
