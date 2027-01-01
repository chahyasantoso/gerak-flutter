import 'dart:io' show Process, ProcessException;

import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/adb_phone.dart';
import 'package:gerak_flutter/src/phone/phone.dart';
import 'package:gerak_flutter/src/phone/phone_script.dart';
import 'package:gerak_flutter/src/phone/process_runner.dart';

final class _FakeProcessRunner implements ProcessRunner {
  final List<(String, List<String>)> calls = [];
  final ProcessOutput Function(String exe, List<String> args) handler;

  _FakeProcessRunner(this.handler);

  @override
  Future<ProcessOutput> run(String executable, List<String> arguments) async {
    calls.add((executable, List<String>.from(arguments)));
    return handler(executable, arguments);
  }
}

/// Runs what the phone's shell would, with [windows] and [zen] as the phone's answers.
final class _PhoneShell implements ProcessRunner {
  final String zen;
  final String windows;
  final String latency;
  bool touched = false;

  _PhoneShell({required this.zen, required this.windows, this.latency = ''});

  @override
  Future<ProcessOutput> run(String executable, List<String> arguments) async {
    final result = Process.runSync('sh', [
      '-c',
      "settings() { echo '$zen'; }\n"
          'dumpsys() {\n'
          '  if [ "\$1" = "SurfaceFlinger" ]; then\n'
          "    printf '%s' '$latency'\n"
          '  else\n'
          "    printf '%s' '$windows'\n"
          '  fi\n'
          '}\n'
          'input() { echo TOUCHED; }\n'
          '${arguments.last}',
    ]);
    final out = result.stdout as String;
    touched = out.contains('TOUCHED');
    return ProcessOutput(
      exitCode: result.exitCode,
      stdout: out,
      stderr: result.stderr as String,
    );
  }
}

final bool _hasShell = () {
  try {
    return Process.runSync('sh', ['-c', 'true']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}();

void main() {
  group('listAdbDevices', () {
    test('lists online devices and handles CRLF', () async {
      final runner = _FakeProcessRunner(
        (_, _) => const ProcessOutput(
          exitCode: 0,
          stdout:
              'List of devices attached\r\n'
              'R5CT123456\tdevice\r\n'
              'emulator-5554\toffline\r\n\r\n',
          stderr: '',
        ),
      );
      expect(await listAdbDevices(runner), ['R5CT123456']);
    });
  });

  group('shellQuote', () {
    test(
      'quotes values with dollar, double quote, space, and single quote',
      () {
        expect(shellQuote(r'''a $b "c" 'd' '''), r"""'a $b "c" '\''d'\'' '""");
      },
    );
  });

  group('AdbPhone', () {
    test('uses override size when wm size prints two lines', () async {
      final runner = _FakeProcessRunner(
        (_, _) => const ProcessOutput(
          exitCode: 0,
          stdout: 'Physical size: 1080x2400\r\nOverride size: 720x1600\r\n',
          stderr: '',
        ),
      );
      final phone = AdbPhone(runner, serial: 'dev1');
      final size = await phone.screenSize();
      expect(size.width, 720);
      expect(size.height, 1600);
    });

    test(
      'reads screen state, battery, animation scale, and doNotDisturb',
      () async {
        final runner = _FakeProcessRunner((_, args) {
          final joined = args.join(' ');
          if (joined.contains('dumpsys power')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout:
                  'mWakefulness=Awake\r\n'
                  'mHoldingDisplaySuspendBlocker=true\r\n',
              stderr: '',
            );
          }
          if (joined.contains('dumpsys window')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout:
                  'mDreamingLockscreen=false\r\n'
                  'isStatusBarKeyguard=false\r\n',
              stderr: '',
            );
          }
          if (joined.contains('dumpsys battery')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout:
                  '  AC powered: false\r\n'
                  '  USB powered: true\r\n'
                  '  temperature: 342\r\n',
              stderr: '',
            );
          }
          if (joined.contains('animator_duration_scale')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout: '0.0\r\n',
              stderr: '',
            );
          }
          if (joined.contains('zen_mode')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout: '1\r\n',
              stderr: '',
            );
          }
          return const ProcessOutput(exitCode: 0, stdout: '', stderr: '');
        });

        final phone = AdbPhone(runner, serial: 'dev1');

        final screen = await phone.screenState();
        expect(screen.screenOn, isTrue);
        expect(screen.unlocked, isTrue);

        final battery = await phone.batteryState();
        expect(battery.charging, isTrue);
        expect(battery.batteryCelsius, 34.2);

        expect(await phone.animationScale(), 0.0);
        expect(await phone.doNotDisturb(), isTrue);
      },
    );

    test('single-quotes property values in setProperty', () async {
      final runner = _FakeProcessRunner(
        (_, _) => const ProcessOutput(exitCode: 0, stdout: '', stderr: ''),
      );
      final phone = AdbPhone(runner, serial: 'dev1');
      await phone.setProperty('debug.shop.tag', r'''$a "b" 'c' ''');
      expect(
        runner.calls.single.$2.last,
        r"""setprop debug.shop.tag '$a "b" '\''c'\'' '""",
      );
    });

    group('before a touch', () {
      const app = 'dev.gerak.shop';
      const inFront = '$app/.MainActivity';
      const step = TapStep(x: 0.5, y: 0.5, waitMs: 0);

      Future<(StepResult, bool touched)> touch({
        String zen = '1',
        required String windows,
        String? layer,
        String latency = '',
      }) async {
        final shell = _PhoneShell(zen: zen, windows: windows, latency: latency);
        final result = await AdbPhone(
          shell,
          serial: 'dev1',
        ).step(app, step, const ScreenSize(1000, 2000), layer: layer);
        return (result, shell.touched);
      }

      String screen(int id, String focus) =>
          '  Display: mDisplayId=$id (organized)\n'
          '    init=1220x2712\n'
          '  mCurrentFocus=$focus\n'
          '  mFocusedApp=null\n';
      String window(String name) => 'Window{ebd3f85 u0 $name}';

      test('touches when the app is in front', () async {
        final (result, touched) = await touch(
          windows: screen(0, window(inFront)),
        );
        expect(result, isA<StepOk>());
        expect(touched, isTrue);
      });

      test('looks at the screen it touches, and not at a mirror', () async {
        final (result, touched) = await touch(
          windows: screen(123, 'null') + screen(0, window(inFront)),
        );
        expect(result, isA<StepOk>());
        expect(touched, isTrue);

        final (left, touchedOther) = await touch(
          windows: screen(123, window(inFront)) + screen(0, window('other/.A')),
        );
        expect(left, isA<StepLeftApp>());
        expect(touchedOther, isFalse);
      });

      test('leaves another app alone', () async {
        final (result, touched) = await touch(
          windows: screen(0, window('com.android.launcher/.Home')),
        );
        expect(
          result,
          isA<StepLeftApp>().having(
            (left) => left.foreground,
            'foreground',
            contains('com.android.launcher'),
          ),
        );
        expect(touched, isFalse);
      });

      test('leaves the phone alone without Do Not Disturb', () async {
        final (result, touched) = await touch(
          zen: '0',
          windows: screen(0, window(inFront)),
        );
        expect(result, isA<StepDndOff>());
        expect(touched, isFalse);
      });

      test(
        'reads the last shown picture before the touch when layer is given',
        () async {
          final (result, touched) = await touch(
            windows: screen(0, window(inFront)),
            layer: 'SurfaceView[$app/$app.MainActivity](BLAST)#123',
            latency:
                '8333333\n'
                '1000000000\t1000010000\t1000005000\n'
                '1000016667\t1000026667\t1000020000\n',
          );
          expect(
            result,
            isA<StepOk>().having(
              (ok) => ok.shownBefore,
              'shownBefore',
              const Duration(microseconds: 1000027),
            ),
          );
          expect(touched, isTrue);
        },
      );
    }, skip: _hasShell ? false : 'needs sh');

    test(
      'pictureLayer picks the app layer with the most shown pictures',
      () async {
        final runner = _FakeProcessRunner((_, args) {
          final cmd = args.last;
          if (cmd.contains('SurfaceFlinger --list')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout:
                  'dev.gerak.shop/dev.gerak.shop.MainActivity#10\r\n'
                  'RequestedLayerState{SurfaceView[dev.gerak.shop/dev.gerak.shop.MainActivity](BLAST)#11 parentId=10 z=0}\r\n',
              stderr: '',
            );
          }
          if (cmd.contains('#10')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout: '8333333\r\n0\t0\t0\r\n',
              stderr: '',
            );
          }
          if (cmd.contains('#11')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout:
                  '8333333\r\n'
                  '1000000000\t1000016667\t1000010000\r\n'
                  '1000016667\t1000033333\t1000025000\r\n',
              stderr: '',
            );
          }
          return const ProcessOutput(exitCode: 0, stdout: '', stderr: '');
        });

        final phone = AdbPhone(runner, serial: 'dev1');
        expect(
          await phone.pictureLayer('dev.gerak.shop'),
          'SurfaceView[dev.gerak.shop/dev.gerak.shop.MainActivity](BLAST)#11',
        );
      },
    );

    test(
      'pictureLayer returns null when no layer has shown pictures',
      () async {
        final runner = _FakeProcessRunner((_, args) {
          if (args.last.contains('SurfaceFlinger --list')) {
            return const ProcessOutput(
              exitCode: 0,
              stdout: 'dev.gerak.shop/dev.gerak.shop.MainActivity#10\r\n',
              stderr: '',
            );
          }
          return const ProcessOutput(
            exitCode: 0,
            stdout: '8333333\r\n0\t0\t0\r\n',
            stderr: '',
          );
        });

        final phone = AdbPhone(runner, serial: 'dev1');
        expect(await phone.pictureLayer('dev.gerak.shop'), isNull);
      },
    );

    test('reads the log of the app, and of no other', () async {
      final runner = _FakeProcessRunner((_, args) {
        final asksForId = args.join(' ').contains('pm list packages -U');
        return ProcessOutput(
          exitCode: 0,
          stdout: asksForId
              ? 'package:dev.gerak.shop.old uid:10099\r\n'
                    'package:dev.gerak.shop uid:10453\r\n'
              : '--------- beginning of main\r\n'
                    '01-01 12:00:00.000 10453  1000  1000 I flutter : FRAMES {"what":"a"}\r\n'
                    '01-01 12:00:01.000 10099  2000  2000 E flutter : not ours\r\n'
                    '01-01 12:00:01.000  root     1     1 E flutter : nor this\r\n'
                    '01-01 12:00:02.000 10453  1000  1000 E flutter : boom\r\n',
          stderr: '',
        );
      });
      final phone = AdbPhone(runner, serial: 'dev1');
      expect(await phone.readLog('dev.gerak.shop'), [
        '01-01 12:00:00.000 1000  1000 I flutter : FRAMES {"what":"a"}',
        '01-01 12:00:02.000 1000  1000 E flutter : boom',
      ]);
    });
  });
}
