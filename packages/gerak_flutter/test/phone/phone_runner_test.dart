import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/phone.dart';
import 'package:gerak_flutter/src/phone/phone_runner.dart';
import 'package:gerak_flutter/src/phone/phone_script.dart';

final class _FakePhone implements Phone {
  @override
  final String serial = 'dev1';

  final List<String> events = [];
  final Map<String, String> props = {'debug.shop.shadows': 'on'};
  int stepCount = 0;
  String? cannotSet;
  int? leaveOnStep;
  int? dndOffOnStep;
  List<String> logLines = const [
    '01-01 12:00:00.000  1000  1000 I flutter : FRAMES '
        '{"what":"open toy","frames":30,"period":16.67,"late":1,"slow":1,'
        '"avg":16.8,"gap":{"p50":16.67,"p90":17.0,"max":25.0},'
        '"ui":{"p50":4.0,"p90":6.0,"max":9.0},'
        '"gpu":{"p50":8.0,"p90":12.0,"max":18.0}}',
    '01-01 12:00:01.000  1000  1000 E flutter : boom',
    '01-01 12:00:02.000  1000  1000 I flutter : plays in E major',
  ];

  @override
  Future<bool> isAppInstalled(String app) async => true;

  @override
  Future<ScreenSize> screenSize() async => const ScreenSize(1080, 2400);

  @override
  Future<({bool screenOn, bool unlocked, bool mirrored})> screenState() async =>
      (screenOn: true, unlocked: true, mirrored: false);

  @override
  Future<bool> doNotDisturb() async => true;

  @override
  Future<({bool charging, double? batteryCelsius})> batteryState() async =>
      (charging: true, batteryCelsius: 33.5);

  @override
  Future<double?> animationScale() async => 1.0;

  @override
  Future<void> installApk(String apkPath) async {
    events.add('install:$apkPath');
  }

  @override
  Future<String> getProperty(String key) async => props[key] ?? '';

  @override
  Future<void> setProperty(String key, String value) async {
    if (value == cannotSet) throw const PhoneException('the phone is gone');
    props[key] = value;
    events.add('setprop:$key=$value');
  }

  @override
  Future<void> stopApp(String app) async {
    events.add('stop:$app');
  }

  @override
  Future<void> clearLog() async {
    events.add('clearLog');
  }

  @override
  Future<void> startApp(String app, String activity) async {
    events.add('start:$app/$activity');
  }

  @override
  Future<StepResult> step(String app, PhoneStep step, ScreenSize size) async {
    stepCount += 1;
    events.add('step:${step.describe()}');
    if (leaveOnStep != null && stepCount == leaveOnStep) {
      return const StepLeftApp('com.android.launcher');
    }
    if (dndOffOnStep != null && stepCount == dndOffOnStep) {
      return const StepDndOff();
    }
    return const StepOk();
  }

  @override
  Future<List<String>> readLog(String app) async => logLines;
}

void main() {
  group('PhoneRunner', () {
    test('interleaves ways A B A B, extracts level-E errors, and restores properties', () async {
      final phone = _FakePhone();
      final script = PhoneScript(
        app: 'dev.gerak.shop',
        activity: '.MainActivity',
        settleMs: 1000,
        ways: const {
          'a': PhoneWay(name: 'a', apk: 'a.apk'),
          'b': PhoneWay(
            name: 'b',
            properties: {'debug.shop.shadows': 'off'},
            apk: 'b.apk',
          ),
        },
        steps: const [TapStep(x: 0.5, y: 0.5, waitMs: 100)],
      );

      final runner = PhoneRunner(phone, delay: (_) async {});
      final session = await runner.run(
        size: const ScreenSize(1080, 2400),
        script: script,
        ways: [script.ways['a']!, script.ways['b']!],
        starts: 2,
        rounds: 1,
      );

      expect(session.runs.map((r) => r.way).toList(), ['a', 'b', 'a', 'b']);
      expect(session.runs.every((r) => r.outcome is RunFinished), isTrue);
      final first = session.runs.first.outcome as RunFinished;
      expect(first.errors, hasLength(1));
      expect(first.errors.single, contains('boom'));
      expect(phone.props['debug.shop.shadows'], 'on');
      expect(phone.events.last, 'stop:dev.gerak.shop');
      expect(phone.events.where((it) => it.startsWith('install')), [
        'install:a.apk',
        'install:b.apk',
        'install:a.apk',
        'install:b.apk',
      ]);
    });

    test('tells what it could not put back, and still stops the app', () async {
      final phone = _FakePhone()..cannotSet = 'on';
      const way = PhoneWay(
        name: 'a',
        properties: {'debug.shop.shadows': 'off'},
      );
      final told = <String>[];
      await PhoneRunner(phone, delay: (_) async {}).run(
        size: const ScreenSize(1080, 2400),
        script: const PhoneScript(
          app: 'dev.gerak.shop',
          activity: '.MainActivity',
          settleMs: 0,
          ways: {'a': way},
          steps: [BackStep(waitMs: 0)],
        ),
        ways: const [way],
        starts: 1,
        rounds: 1,
        onProgress: told.add,
      );
      expect(
        told.last,
        'could not set debug.shop.shadows back to "on": the phone is gone',
      );
      expect(phone.events.last, 'stop:dev.gerak.shop');
    });

    test('ends the whole session when another app comes in front', () async {
      final phone = _FakePhone()..leaveOnStep = 2;
      final script = PhoneScript(
        app: 'dev.gerak.shop',
        activity: '.MainActivity',
        settleMs: 1000,
        ways: const {
          'a': PhoneWay(name: 'a', properties: {'debug.shop.shadows': 'off'}),
        },
        steps: const [TapStep(x: 0.5, y: 0.5, waitMs: 100)],
      );

      final runner = PhoneRunner(phone, delay: (_) async {});
      final session = await runner.run(
        size: const ScreenSize(1080, 2400),
        script: script,
        ways: [script.ways['a']!],
        starts: 3,
        rounds: 1,
      );

      // Start 1 finished, start 2 left app, start 3 never ran.
      expect(session.runs, hasLength(2));
      expect(session.runs[0].outcome, isA<RunFinished>());
      expect(
        session.runs[1].outcome,
        isA<RunLeftApp>().having(
          (o) => o.foreground,
          'foreground',
          'com.android.launcher',
        ),
      );
      expect(session.interrupted, isTrue);
      // Cleanup still restored properties and stopped the app.
      expect(phone.props['debug.shop.shadows'], 'on');
      expect(phone.events.last, 'stop:dev.gerak.shop');
    });

    test(
      'marks a cancelled run as RunCancelled without reading the log',
      () async {
        final phone = _FakePhone();
        var cancelled = false;
        final script = PhoneScript(
          app: 'dev.gerak.shop',
          activity: '.MainActivity',
          settleMs: 1000,
          ways: const {'a': PhoneWay(name: 'a')},
          steps: const [
            TapStep(x: 0.5, y: 0.5, waitMs: 100),
            BackStep(waitMs: 100),
          ],
        );

        final runner = PhoneRunner(
          phone,
          delay: (_) async {
            if (phone.stepCount == 1) cancelled = true;
          },
        );
        final session = await runner.run(
          size: const ScreenSize(1080, 2400),
          script: script,
          ways: [script.ways['a']!],
          starts: 2,
          rounds: 1,
          isCancelled: () => cancelled,
        );

        expect(session.runs, hasLength(1));
        expect(session.runs.single.outcome, isA<RunCancelled>());
        expect(phone.stepCount, 1);
      },
    );
  });
}
