import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/phone_command.dart';
import 'package:gerak_flutter/src/phone/process_runner.dart';

final class _FakeAdbRunner implements ProcessRunner {
  final bool locked;
  final bool mirrored;
  final bool dndOn;
  final double animScale;
  final List<String> logLines;
  final bool leaveAppOnStep;
  final Map<String, String> props = {'debug.shop.shadows': 'on'};

  _FakeAdbRunner({
    this.locked = false,
    this.mirrored = false,
    this.dndOn = true,
    this.animScale = 1.0,
    this.leaveAppOnStep = false,
    this.logLines = const [
      '01-01 12:00:00.000  1000  1000 I flutter : FRAMES '
          '{"what":"open toy","frames":30,"period":16.67,"late":1,"slow":1,'
          '"avg":16.8,"gap":{"p50":16.67,"p90":17.0,"max":25.0},'
          '"ui":{"p50":4.0,"p90":6.0,"max":9.0},'
          '"gpu":{"p50":8.0,"p90":12.0,"max":18.0}}',
    ],
  });

  @override
  Future<ProcessOutput> run(String executable, List<String> arguments) async {
    final joined = arguments.join(' ');
    if (joined == 'devices') {
      return const ProcessOutput(
        exitCode: 0,
        stdout: 'List of devices attached\r\nR5CT123456\tdevice\r\n',
        stderr: '',
      );
    }
    if (joined.contains('pm path ')) {
      return const ProcessOutput(
        exitCode: 0,
        stdout: 'package:/data/app/base.apk\r\n',
        stderr: '',
      );
    }
    if (joined.contains('pm list packages -U')) {
      return const ProcessOutput(
        exitCode: 0,
        stdout: 'package:dev.gerak.shop uid:10453\r\n',
        stderr: '',
      );
    }
    if (joined.contains('wm size')) {
      return const ProcessOutput(
        exitCode: 0,
        stdout: 'Physical size: 1080x2400\r\n',
        stderr: '',
      );
    }
    if (joined.contains('dumpsys power')) {
      return const ProcessOutput(
        exitCode: 0,
        stdout: 'mWakefulness=Awake\r\n',
        stderr: '',
      );
    }
    if (joined.contains('dumpsys window') && !joined.contains('GERAK_OK')) {
      return ProcessOutput(
        exitCode: 0,
        stdout:
            '${mirrored ? '  Display: mDisplayId=10 (organized)\r\n' : ''}'
            '  Display: mDisplayId=0 (organized)\r\n'
            'isStatusBarKeyguard=$locked\r\n',
        stderr: '',
      );
    }
    if (joined.contains('zen_mode') && !joined.contains('GERAK_OK')) {
      return ProcessOutput(
        exitCode: 0,
        stdout: '${dndOn ? 1 : 0}\r\n',
        stderr: '',
      );
    }
    if (joined.contains('dumpsys battery')) {
      return const ProcessOutput(
        exitCode: 0,
        stdout: '  USB powered: true\r\n  temperature: 325\r\n',
        stderr: '',
      );
    }
    if (joined.contains('animator_duration_scale')) {
      return ProcessOutput(exitCode: 0, stdout: '$animScale\r\n', stderr: '');
    }
    if (joined.contains('GERAK_OK')) {
      if (leaveAppOnStep) {
        return const ProcessOutput(
          exitCode: 0,
          stdout:
              'GERAK_LEFT:mCurrentFocus=Window{123 com.android.launcher}\r\n',
          stderr: '',
        );
      }
      return const ProcessOutput(
        exitCode: 0,
        stdout: 'GERAK_OK\r\n',
        stderr: '',
      );
    }
    if (joined.contains('logcat -d')) {
      return ProcessOutput(
        exitCode: 0,
        // Android puts the app's number behind the time.
        stdout: [
          for (final line in logLines)
            '${line.replaceFirst('  1000', ' 10453  1000')}\r\n',
        ].join(),
        stderr: '',
      );
    }
    if (joined.contains('getprop ')) {
      final key = arguments.last.split(' ').last;
      return ProcessOutput(
        exitCode: 0,
        stdout: '${props[key] ?? ''}\r\n',
        stderr: '',
      );
    }
    if (joined.contains('setprop ')) {
      final parts = arguments.last.split(' ');
      if (parts.length >= 3) {
        props[parts[1]] = parts[2].replaceAll("'", '');
      }
      return const ProcessOutput(exitCode: 0, stdout: '', stderr: '');
    }
    return const ProcessOutput(exitCode: 0, stdout: '', stderr: '');
  }
}

final class _NoAdb implements ProcessRunner {
  const _NoAdb();

  @override
  Future<ProcessOutput> run(String executable, List<String> arguments) =>
      throw ProcessException(executable, arguments, 'not found');
}

void main() {
  late Directory tempDir;
  late File scriptFile;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('gerak_phone_test_');
    scriptFile = File('${tempDir.path}/phone.json')
      ..writeAsStringSync('''
{
  "app": "dev.gerak.shop",
  "activity": ".MainActivity",
  "settle": 1000,
  "ways": {
    "as it is": {},
    "no shadows": {"properties": {"debug.shop.shadows": "off"}}
  },
  "steps": [
    {"tap": [0.5, 0.92], "wait": 500},
    {"back": true, "wait": 500}
  ]
}
''');
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  group('phoneCommand', () {
    test('says in plain words that there is no adb', () async {
      final err = StringBuffer();
      final code = await phoneCommand(
        [scriptFile.path],
        out: StringBuffer(),
        err: err,
        processRunner: const _NoAdb(),
      );
      expect(code, 2);
      expect('$err', contains('could not run adb: not found'));
      expect('$err', contains('platform-tools'));
    });

    test('--dry-run prints plan without calling adb', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      var adbCalled = false;
      final runner = _FakeAdbRunner();
      final code = await phoneCommand(
        [scriptFile.path, '--dry-run', '--starts', '2'],
        out: out,
        err: err,
        processRunner: _GuardRunner(() {
          adbCalled = true;
          return runner;
        }),
        delay: (_) async {},
      );
      expect(code, 0);
      expect(adbCalled, isFalse);
      expect(out.toString(), contains('dev.gerak.shop'));
      expect(out.toString(), contains('as it is'));
      expect(out.toString(), contains('no shadows'));
    });

    test(
      'runs end-to-end with fake adb, writes --json, and prints table',
      () async {
        final out = StringBuffer();
        final err = StringBuffer();
        final jsonOut = File('${tempDir.path}/out.json');
        final runner = _FakeAdbRunner(animScale: 0.0);

        final code = await phoneCommand(
          [
            scriptFile.path,
            '--starts',
            '1',
            '--way',
            'no shadows',
            '--json',
            jsonOut.path,
          ],
          out: out,
          err: err,
          processRunner: runner,
          delay: (_) async {},
        );

        expect(code, 0, reason: err.toString());
        expect(out.toString(), contains('device: R5CT123456'));
        expect(out.toString(), contains('do not disturb: on'));
        expect(out.toString(), contains('animation scale is 0'));
        expect(out.toString(), contains('open toy'));
        expect(jsonOut.existsSync(), isTrue);
        final decoded =
            jsonDecode(jsonOut.readAsStringSync()) as Map<String, Object?>;
        expect(decoded['app'], 'dev.gerak.shop');
        expect(decoded['ways'], ['no shadows']);
        expect(runner.props['debug.shop.shadows'], 'on');
      },
    );

    test('--help prints how to use it', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      expect(await phoneCommand(['--help'], out: out, err: err), 0);
      expect(out.toString(), startsWith('usage: '));
      expect(err.toString(), isEmpty);
    });

    for (final mirrored in [false, true]) {
      test(
        'mirrored: $mirrored, and it ${mirrored ? 'warns' : 'does not'}',
        () async {
          final out = StringBuffer();
          final code = await phoneCommand(
            [scriptFile.path, '--starts', '1'],
            out: out,
            err: StringBuffer(),
            processRunner: _FakeAdbRunner(mirrored: mirrored),
            delay: (_) async {},
          );
          expect(code, 0);
          expect(out.toString().contains('second screen'), mirrored);
        },
      );
    }

    test('fails with exit code 2 when screen is locked', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await phoneCommand(
        [scriptFile.path, '--starts', '1'],
        out: out,
        err: err,
        processRunner: _FakeAdbRunner(locked: true),
        delay: (_) async {},
      );
      expect(code, 2);
      expect(err.toString(), contains('unlocked'));
    });

    test('fails with exit code 2 when Do Not Disturb is off', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await phoneCommand(
        [scriptFile.path, '--starts', '1'],
        out: out,
        err: err,
        processRunner: _FakeAdbRunner(dndOn: false),
        delay: (_) async {},
      );
      expect(code, 2);
      expect(err.toString(), contains('switch Do Not Disturb on'));
    });

    test('returns exit code 2 when another app comes in front', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await phoneCommand(
        [scriptFile.path, '--starts', '2', '--way', 'as it is'],
        out: out,
        err: err,
        processRunner: _FakeAdbRunner(leaveAppOnStep: true),
        delay: (_) async {},
      );
      expect(code, 2);
      expect(out.toString(), contains('com.android.launcher'));
    });

    test('tells how to enable FrameLog when no FRAMES lines appear', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final code = await phoneCommand(
        [scriptFile.path, '--starts', '1', '--way', 'as it is'],
        out: out,
        err: err,
        processRunner: _FakeAdbRunner(logLines: const ['I flutter : hello']),
        delay: (_) async {},
      );
      expect(code, 0);
      expect(
        out.toString(),
        contains('FrameLog(onReport: FrameLog.printJson)'),
      );
    });
  });
}

final class _GuardRunner implements ProcessRunner {
  final ProcessRunner Function() onCall;
  _GuardRunner(this.onCall);

  @override
  Future<ProcessOutput> run(String executable, List<String> arguments) =>
      onCall().run(executable, arguments);
}
