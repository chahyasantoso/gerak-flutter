import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../tools/motion.dart';
import 'args.dart';

/// The usage text `dart run gerak:check` prints with a usage error.
const checkUsage = '''usage: dart run gerak:check <motion.dart> <script.json> [--name motion] [--text]
  Plays the motion function on numbers, slow, overlapping and at half rate, and prints a JSON
  report of jumps, settled-off elements, frame-rate differences and errors.
  --name   the top-level motion function in the file (default: motion)
  --text   print a short text summary instead of JSON
  Exit code: 0 clean, 1 not clean, 2 the check could not run.''';

/// Runs the motion check on a Dart file. The file needs a top-level function such as
/// `MotionInputs motion<N>(MotionScene<N> scene)` and may import only pure Dart packages, so
/// not Flutter.
Future<int> checkCommand(
  List<String> args, {
  required StringSink out,
  required StringSink err,
}) async {
  final CommandArgs parsed;
  try {
    parsed = CommandArgs.parse(args, booleans: {'text'});
  } on UsageError catch (error) {
    err
      ..writeln('gerak check: $error')
      ..writeln(checkUsage);
    return 2;
  }
  if (parsed.words.length != 2) {
    err.writeln(checkUsage);
    return 2;
  }
  final [motionPath, scriptPath] = parsed.words;
  final name = parsed.values['name'] ?? 'motion';
  if (!RegExp(r'^[A-Za-z_$][\w$]*$').hasMatch(name)) {
    err.writeln('gerak check: --name must be a Dart identifier, got "$name"');
    return 2;
  }
  final motionFile = File(motionPath);
  final scriptFile = File(scriptPath);
  if (!motionFile.existsSync()) {
    err.writeln('gerak check: no file at $motionPath');
    return 2;
  }
  if (!scriptFile.existsSync()) {
    err.writeln('gerak check: no file at $scriptPath');
    return 2;
  }
  final source = motionFile.readAsStringSync();
  if (RegExp(r'''import\s+['"](package:flutter/|dart:ui)''').hasMatch(source)) {
    err.writeln(
      'gerak check: $motionPath imports Flutter, which the check cannot load. '
      'Keep the motion in its own file that imports only package:gerak/gerak.dart and moves.',
    );
    return 2;
  }
  if (!RegExp('\\b$name\\s*(<[^>]*>)?\\s*\\(').hasMatch(source)) {
    err.writeln(
      'gerak check: $motionPath has no function named $name; '
      'name it with --name, as in --name jar',
    );
    return 2;
  }
  final String scriptJson;
  try {
    scriptJson = scriptFile.readAsStringSync();
    parseMotionScript(scriptJson);
  } on FormatException catch (error) {
    err.writeln('gerak check: $scriptPath: ${error.message}');
    return 2;
  }

  final runnerDir = Directory.systemTemp.createTempSync('gerak_check_');
  try {
    final runner = File('${runnerDir.path}/runner.dart')
      ..writeAsStringSync(_runnerSource(motionFile.absolute.uri, name));
    final result = await _runIsolate(runner.uri, scriptJson);
    if (result case {'fatal': final String message}) {
      err.writeln('gerak check: $message');
      return 2;
    }
    final report = result as Map<String, Object?>;
    if (parsed.flags.contains('text')) {
      out.writeln(_textOf(report));
    } else {
      out.writeln(const JsonEncoder.withIndent('  ').convert(report));
    }
    return report['clean'] == true ? 0 : 1;
  } on IsolateSpawnException catch (error) {
    err.writeln('gerak check: $motionPath did not compile:\n${error.message}');
    return 2;
  } finally {
    runnerDir.deleteSync(recursive: true);
  }
}

String _runnerSource(Uri motion, String name) =>
    '''
import 'dart:convert';
import 'dart:isolate';

import 'package:gerak/tools.dart';

import '$motion' as subject;

void main(List<String> args, SendPort port) {
  try {
    final script = parseMotionScript(args.single);
    final report = checkMotion(subject.$name, script);
    port.send(jsonEncode(report.toJson()));
  } catch (error) {
    port.send(jsonEncode({'fatal': '\$error'}));
  }
}
''';

Future<Object?> _runIsolate(Uri runner, String scriptJson) async {
  final results = ReceivePort();
  final errors = ReceivePort();
  final exits = ReceivePort();
  try {
    await Isolate.spawnUri(
      runner,
      [scriptJson],
      results.sendPort,
      packageConfig: await Isolate.packageConfig,
      onError: errors.sendPort,
      onExit: exits.sendPort,
    );
    final done = Completer<Object?>();
    results.listen((message) {
      if (!done.isCompleted) done.complete(jsonDecode(message as String));
    });
    errors.listen((message) {
      if (done.isCompleted) return;
      final [error, _] = message as List<Object?>;
      done.complete({'fatal': '$error'});
    });
    exits.listen((_) {
      Future<void>.delayed(const Duration(milliseconds: 50), () {
        if (!done.isCompleted) {
          done.complete({'fatal': 'the check stopped with no report'});
        }
      });
    });
    return await done.future;
  } finally {
    results.close();
    errors.close();
    exits.close();
  }
}

String _textOf(Map<String, Object?> report) {
  final lines = <String>[report['clean'] == true ? 'clean' : 'not clean'];
  for (final (key, title) in const [
    ('errors', 'errors'),
    ('jumps', 'jumps'),
    ('settledOff', 'settled off'),
    ('frameRate', 'frame rate'),
    ('stillMoving', 'still moving'),
  ]) {
    final items = (report[key] as List<Object?>?) ?? const [];
    if (items.isEmpty) {
      continue;
    }
    lines.add('$title:');
    lines.addAll(items.map((item) => '  $item'));
  }
  return lines.join('\n');
}
