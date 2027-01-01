@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

/// dart2js crashed on generic functions of the engine, and later of the theater. No test on the VM
/// can show that.
void main() {
  test('an app with elements and a theater compiles for the web', () async {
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
