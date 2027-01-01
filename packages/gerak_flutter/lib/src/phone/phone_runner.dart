import '../tools/frame_lines.dart';
import 'phone.dart';
import 'phone_script.dart';

/// How one start of one way ended.
sealed class RunOutcome {
  const RunOutcome();
}

/// The start finished all steps and read the log.
final class RunFinished extends RunOutcome {
  /// Frame reports parsed from the log during this start.
  final List<FrameReportData> reports;

  /// Error lines spotted in the app's log, if any.
  final List<String> errors;

  /// Creates a finished run outcome.
  const RunFinished({required this.reports, this.errors = const []});
}

/// Another app came in front, so the session stopped to leave the phone alone.
final class RunLeftApp extends RunOutcome {
  /// Foreground window description reported by the phone.
  final String foreground;

  /// Creates a left-app run outcome.
  const RunLeftApp(this.foreground);
}

/// Do Not Disturb was turned off, so the session stopped.
final class RunDndOff extends RunOutcome {
  /// Creates a Do Not Disturb off run outcome.
  const RunDndOff();
}

/// The user cancelled the run (e.g. Ctrl-C) before it finished.
final class RunCancelled extends RunOutcome {
  /// Creates a cancelled run outcome.
  const RunCancelled();
}

/// Result of one start of one way on a phone.
final class PhoneRunResult {
  /// Name of the way that ran.
  final String way;

  /// Zero-based start number for this way.
  final int startIndex;

  /// How this start ended.
  final RunOutcome outcome;

  /// Creates a run result.
  const PhoneRunResult({
    required this.way,
    required this.startIndex,
    required this.outcome,
  });

  /// Encodes this run as JSON for `--json`.
  Map<String, Object?> toJson() => switch (outcome) {
    RunFinished(:final reports, :final errors) => {
      'way': way,
      'start': startIndex + 1,
      'status': 'finished',
      if (errors.isNotEmpty) 'errors': errors,
      'stretches': [
        for (final r in reports)
          {
            'what': r.what,
            'frames': r.frameCount,
            'period': r.period,
            'late': r.lateCount,
            'slow': r.slowCount,
            'avg': r.averageFrame,
            'gap': r.gap.toJson(),
            'ui': r.ui.toJson(),
            'gpu': r.gpu.toJson(),
            if (r.counters.isNotEmpty) 'counters': r.counters,
          },
      ],
    },
    RunLeftApp(:final foreground) => {
      'way': way,
      'start': startIndex + 1,
      'status': 'left_app',
      'foreground': foreground,
    },
    RunDndOff() => {'way': way, 'start': startIndex + 1, 'status': 'dnd_off'},
    RunCancelled() => {
      'way': way,
      'start': startIndex + 1,
      'status': 'cancelled',
    },
  };
}

/// All runs of a measurement session.
final class PhoneSession {
  /// Android application ID measured.
  final String app;

  /// Names of the ways measured, in order.
  final List<String> ways;

  /// Every run executed, in interleaved order.
  final List<PhoneRunResult> runs;

  /// Creates a session.
  const PhoneSession({
    required this.app,
    required this.ways,
    required this.runs,
  });

  /// The non-finished outcome that ended the session early, or null if all starts ran.
  RunOutcome? get stopReason {
    for (final run in runs) {
      if (run.outcome is! RunFinished) return run.outcome;
    }
    return null;
  }

  /// Whether the session stopped early because of another app, DND off, or cancel.
  bool get interrupted => stopReason != null;

  /// Encodes the full session as JSON for `--json`.
  Map<String, Object?> toJson() => {
    'app': app,
    'ways': ways,
    'runs': [for (final run in runs) run.toJson()],
  };
}

/// A line of level E, as `logcat` prints it: date, time, process, thread, level.
final _errorLine = RegExp(r'^\S+ \S+ +\d+ +\d+ E ');

/// Runs a [PhoneScript] on a [Phone], the ways in turns: A B A B. It changes only the properties that
/// the ways name, and puts them back.
final class PhoneRunner {
  final Phone _phone;
  final Future<void> Function(Duration) _delay;

  /// How long to wait after the last step for the app's last report, in ms.
  final int reportWaitMs;

  /// Creates a runner. [delay] can be replaced in tests to avoid real waits.
  PhoneRunner(
    this._phone, {
    Future<void> Function(Duration)? delay,
    this.reportWaitMs = 2000,
  }) : _delay = delay ?? Future<void>.delayed;

  /// Starts each of [ways] [starts] times and plays the steps of [script] [rounds] times in each
  /// start.
  ///
  /// It ends at the first start that is not finished: whoever picks the phone up is left alone.
  Future<PhoneSession> run({
    required ScreenSize size,
    required PhoneScript script,
    required List<PhoneWay> ways,
    required int starts,
    required int rounds,
    void Function(String message)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final runs = <PhoneRunResult>[];
    final before = <String, String>{};
    String? installed;
    try {
      for (final (index, way) in [
        for (var i = 0; i < starts; i += 1)
          for (final way in ways) (i, way),
      ]) {
        if (isCancelled?.call() ?? false) break;
        onProgress?.call('start ${index + 1}/$starts: ${way.name}');
        if (way.apk case final apk? when apk != installed) {
          await _phone.installApk(apk);
          installed = apk;
        }
        await _setProperties(way, before);
        final outcome = await _play(script, rounds, size, isCancelled);
        runs.add(
          PhoneRunResult(way: way.name, startIndex: index, outcome: outcome),
        );
        if (outcome is! RunFinished) break;
      }
    } finally {
      await _cleanUp(script.app, before, onProgress);
    }
    return PhoneSession(
      app: script.app,
      ways: [for (final way in ways) way.name],
      runs: runs,
    );
  }

  /// Sets the properties of [way], and those of the other ways to what they were. That is written
  /// down in [before], once.
  Future<void> _setProperties(PhoneWay way, Map<String, String> before) async {
    for (final key in way.properties.keys) {
      before[key] ??= await _phone.getProperty(key);
    }
    for (final MapEntry(:key, :value) in {
      ...before,
      ...way.properties,
    }.entries) {
      await _phone.setProperty(key, value);
    }
  }

  /// Starts the app, plays the steps and reads what the app reported.
  Future<RunOutcome> _play(
    PhoneScript script,
    int rounds,
    ScreenSize size,
    bool Function()? isCancelled,
  ) async {
    bool cancelled() => isCancelled?.call() ?? false;

    await _phone.stopApp(script.app);
    await _phone.clearLog();
    await _phone.startApp(script.app, script.activity);
    await _wait(script.settleMs);
    for (var round = 0; round < rounds; round += 1) {
      for (final step in script.steps) {
        if (cancelled()) return const RunCancelled();
        switch (await _phone.step(script.app, step, size)) {
          case StepOk():
            await _wait(step.waitMs);
          case StepLeftApp(:final foreground):
            return RunLeftApp(foreground ?? 'another app');
          case StepDndOff():
            return const RunDndOff();
        }
      }
    }
    await _wait(reportWaitMs);
    if (cancelled()) return const RunCancelled();
    final log = await _phone.readLog(script.app);
    return RunFinished(
      reports: readFrameLines(log),
      errors: [
        for (final line in log)
          if (_errorLine.hasMatch(line)) line.trim(),
      ],
    );
  }

  /// Puts the properties back and stops the app. What fails is told, and the rest is still done.
  Future<void> _cleanUp(
    String app,
    Map<String, String> before,
    void Function(String message)? onProgress,
  ) async {
    Future<void> attempt(String what, Future<void> Function() act) async {
      try {
        await act();
      } on Exception catch (error) {
        onProgress?.call('could not $what: $error');
      }
    }

    for (final MapEntry(:key, :value) in before.entries) {
      await attempt(
        'set $key back to "$value"',
        () => _phone.setProperty(key, value),
      );
    }
    await attempt('stop $app', () => _phone.stopApp(app));
  }

  Future<void> _wait(int ms) async {
    if (ms > 0) await _delay(Duration(milliseconds: ms));
  }
}
