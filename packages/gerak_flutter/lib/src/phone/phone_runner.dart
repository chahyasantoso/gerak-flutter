import 'dart:math' as math;

import '../tools/frame_lines.dart';
import 'phone.dart';
import 'phone_script.dart';
import 'screen_summary.dart';
import 'screen_times.dart';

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

  /// What the screen showed in each step that has a name.
  final List<ShownStep> shown;

  /// Whether the steps could not be measured, as Android knew of no pictures of the app.
  final bool noLayer;

  /// Creates a finished run outcome.
  const RunFinished({
    required this.reports,
    this.errors = const [],
    this.shown = const [],
    this.noLayer = false,
  });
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

  /// Encodes this run as JSON for `--json`, for an app that aims for [fps] pictures a second.
  Map<String, Object?> toJson({double? fps}) => switch (outcome) {
    RunFinished(:final reports, :final errors, :final shown) => {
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
      if (shown.isNotEmpty)
        'shown': [for (final step in shown) step.toJson(fps: fps)],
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

  /// How many pictures a second the app aims for, or null for one in each refresh of the screen.
  final double? fps;

  /// Every run executed, in interleaved order.
  final List<PhoneRunResult> runs;

  /// Creates a session.
  const PhoneSession({
    required this.app,
    required this.ways,
    required this.runs,
    this.fps,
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
    'fps': ?fps,
    'runs': [for (final run in runs) run.toJson(fps: fps)],
  };
}

/// A line of level E, as `logcat` prints it: date, time, process, thread, level.
final _errorLine = RegExp(r'^\S+ \S+ +\d+ +\d+ E ');

/// Runs a [PhoneScript] on a [Phone], the ways in turns: A B A B. It changes only the properties that
/// the ways name, and puts them back.
final class PhoneRunner {
  final Phone _phone;
  final Future<void> Function(Duration) _delay;

  /// How often the times of the pictures are read: Android keeps 128, about a second at 120 Hz.
  static const _readEveryMs = 800;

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
      fps: script.fps,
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
    final measures = script.steps.any((step) => step.name != null);
    // It has a new name after each start.
    final layer = measures ? await _phone.pictureLayer(script.app) : null;
    final shown = <ShownStep>[];
    for (var round = 0; round < rounds; round += 1) {
      for (final step in script.steps) {
        if (cancelled()) return const RunCancelled();
        final watched = step.name == null ? null : layer;
        switch (await _phone.step(script.app, step, size, layer: watched)) {
          case StepOk(:final shownBefore) when watched != null:
            shown.add(await _watch(step, watched, from: shownBefore));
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
      shown: shown,
      noLayer: measures && layer == null,
    );
  }

  /// Waits after [step] as the script says, and reads meanwhile when its pictures came on the screen,
  /// starting with the one at [from], the last before the touch.
  Future<ShownStep> _watch(
    PhoneStep step,
    String layer, {
    Duration? from,
  }) async {
    final reads = <ShownPictures>[];
    var left = step.waitMs;
    do {
      final ms = math.min(left, _readEveryMs);
      await _wait(ms);
      left -= ms;
      reads.add(await _phone.shownPictures(layer));
    } while (left > 0);
    return ShownStep(
      name: step.name!,
      refresh: reads.last.refresh,
      times: mergeShownTimes([
        for (final read in reads) read.times,
      ], from: from),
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
