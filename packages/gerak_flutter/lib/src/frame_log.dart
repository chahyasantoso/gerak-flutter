import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'steady_frames.dart';
import 'tools/frame_lines.dart';

/// One frame as a [FrameLog] timed it. Times are in ms.
final class FrameNote {
  /// How far the stretch had got, such as a route's animation from 0 (shut) to 1 (open).
  double progress = 0;

  /// From the last frame's time stamp to this one's, which is how far the motion moved on.
  double since = 0;
  Duration _stamp = Duration.zero;

  /// Whether nobody had asked for this frame when the last one was done, so that [since] is mostly
  /// time in which nothing had to be drawn, and not a stutter.
  bool idle = false;

  /// How late the frame started after its vsync, as the UI thread was busy.
  double wait = 0;

  /// The frame's whole time on the UI thread.
  double ui = 0;

  /// How long the finished picture was held back so that pictures come evenly, in ms; not part of
  /// [ui].
  double held = 0;

  /// The frame's time on the raster thread, which drives the GPU.
  double gpu = 0;

  /// The parts of [ui], or null without a [FrameLogBinding]: the animations' tick, build, layout,
  /// paint, sending the frame off, and what ran after it.
  ({
    double tick,
    double build,
    double layout,
    double paint,
    double send,
    double post,
  })?
  get parts {
    final times = _parts?.times;
    if (times == null || held == 0) return times;
    return (
      tick: times.tick,
      build: times.build,
      layout: times.layout,
      paint: times.paint,
      send: math.max(0, times.send - held),
      post: times.post,
    );
  }

  _Parts? _parts;

  /// What was noted in the frame, or since the one before it.
  final List<String> notes = [];

  /// Whether the frame came late after the last one, though it was asked for.
  bool isLate(double period) => !idle && _isLate(period);

  /// Whether the frame took longer than [period], started late, or came late after the last one
  /// though it was asked for.
  bool isSlow(double period) =>
      ui > period || gpu > period || wait > period / 2 || isLate(period);

  bool _isLate(double period) => since > period * 1.5;

  @override
  String toString() => _line(1000 / 60);

  Map<String, Object?> get _json => {
    'at': roundMs(progress),
    'since': roundMs(since),
    if (idle) 'idle': true,
    'wait': roundMs(wait),
    'ui': roundMs(ui),
    if (held > 0.05) 'held': roundMs(held),
    'gpu': roundMs(gpu),
    if (parts case final parts?)
      'parts': {
        'tick': roundMs(parts.tick),
        'build': roundMs(parts.build),
        'layout': roundMs(parts.layout),
        'paint': roundMs(parts.paint),
        'send': roundMs(parts.send),
        'post': roundMs(parts.post),
      },
    if (notes.isNotEmpty) 'notes': [...notes],
  };

  String _line(double period) {
    String ms(double value) => value.toStringAsFixed(1);
    final parts = this.parts;
    return [
      'at ${progress.toStringAsFixed(2)} after ${ms(since)}${idle && _isLate(period) ? ' idle' : ''}, wait ${ms(wait)}, UI ${ms(ui)}',
      if (parts != null)
        ' (tick ${ms(parts.tick)}, build ${ms(parts.build)}, layout ${ms(parts.layout)}, '
            'paint ${ms(parts.paint)}, send ${ms(parts.send)}, post ${ms(parts.post)})',
      if (held > 0.05) ', held ${ms(held)}',
      ', GPU ${ms(gpu)}',
      if (notes.isNotEmpty) ' | ${notes.join('; ')}',
    ].join();
  }
}

/// The frames of one stretch that a [FrameLog] followed, such as a page's opening.
final class FrameReport {
  /// What the stretch was, as given to [FrameLog.begin].
  final String what;

  /// Its frames, in order, and those of the quarter second after it.
  final List<FrameNote> frames;

  /// Differences of each counter passed to [FrameLog] between the start and end of the stretch.
  final Map<String, int> counters;

  /// Creates a report of [frames].
  const FrameReport(this.what, this.frames, {this.counters = const {}});

  /// The screen's time per frame, in ms, told from the shortest times between the frames. Where most
  /// frames come late, the middle one of those times is two of the screen's frames or more.
  double get period {
    final steps = [for (final frame in frames.skip(1)) frame.since]..sort();
    return steps.isEmpty ? 1000 / 60 : steps[steps.length ~/ 10];
  }

  /// Non-idle gaps between frames, in ms.
  Iterable<double> get _gaps => [
    for (final frame in frames.skip(1))
      if (!frame.idle) frame.since,
  ];

  /// How many frames came late after the previous one, using [FrameNote.isLate].
  int get lateCount {
    final period = this.period;
    var count = 0;
    for (final frame in frames) {
      if (frame.isLate(period)) count += 1;
    }
    return count;
  }

  /// The average non-idle time per frame, in ms, or 0 when there are no non-idle gaps.
  double get averageFrame {
    var sum = 0.0;
    var count = 0;
    for (final step in _gaps) {
      sum += step;
      count += 1;
    }
    return count == 0 ? 0 : sum / count;
  }

  /// The middle, slowest tenth, and slowest non-idle gap between frames, in ms.
  FrameSpread get gap => FrameSpread.of(_gaps);

  /// The middle, slowest tenth, and slowest UI thread time, in ms.
  FrameSpread get ui => FrameSpread.of([for (final f in frames) f.ui]);

  /// The middle, slowest tenth, and slowest GPU (raster) time, in ms.
  FrameSpread get gpu => FrameSpread.of([for (final f in frames) f.gpu]);

  /// The slow frames, with their place in [frames].
  List<(int, FrameNote)> get slow {
    final period = this.period;
    return [
      for (final (i, frame) in frames.indexed)
        if (frame.isSlow(period)) (i, frame),
    ];
  }

  /// The frames of the middle of the motion, where a stutter is seen the most: those that moved it
  /// between 10% and 90% of the way. Empty for a stretch with no progress.
  List<FrameNote> get middle => [
    for (final (i, frame) in frames.indexed)
      if (_inMiddle(frames[i == 0 ? 0 : i - 1].progress, frame.progress)) frame,
  ];

  // One long step can leap over the end of the middle, or all of it.
  static bool _inMiddle(double before, double now) =>
      math.max(before, now) >= 0.1 && math.min(before, now) <= 0.9;

  /// One line for the stretch, one for its [middle], with the longest gap between two frames that was
  /// not [FrameNote.idle], and one for each slow frame. Each starts with `FRAMES`.
  List<String> get lines {
    if (frames.isEmpty) return ['FRAMES $what: none drawn'];
    String worst(
      double Function(FrameNote frame) of, [
      List<FrameNote>? among,
    ]) => (among ?? frames).map(of).reduce(math.max).toStringAsFixed(1);
    final slow = this.slow;
    final middle = this.middle;
    return [
      'FRAMES $what: ${frames.length} of ${period.toStringAsFixed(1)} ms, '
          '${slow.length} slow, worst UI ${worst((f) => f.ui)}, '
          'GPU ${worst((f) => f.gpu)}',
      if (middle.isNotEmpty)
        'FRAMES   middle (0.1 to 0.9): ${middle.length} frames, '
            'longest gap ${worst((f) => f.idle ? math.min(f.since, period) : f.since, middle)}, '
            'worst GPU ${worst((f) => f.gpu, middle)}',
      if (counters.isNotEmpty)
        'FRAMES   ${[for (final e in counters.entries) '${e.key}: ${e.value}'].join(', ')}',
      for (final (i, frame) in slow) 'FRAMES   #$i ${frame._line(period)}',
    ];
  }

  /// Summary numbers of this report as a JSON map with short keys.
  Map<String, Object?> toJson() {
    final middle = this.middle;
    final period = this.period;
    return {
      'what': what,
      'frames': frames.length,
      'period': roundMs(period),
      'late': lateCount,
      'slow': slow.length,
      'avg': roundMs(averageFrame),
      'gap': gap.toJson(),
      'ui': ui.toJson(),
      'gpu': gpu.toJson(),
      if (middle.isNotEmpty)
        'middle': {
          'frames': middle.length,
          'gap': roundMs(
            middle
                .map((f) => f.idle ? math.min(f.since, period) : f.since)
                .reduce(math.max),
          ),
          'gpu': roundMs(middle.map((f) => f.gpu).reduce(math.max)),
        },
      if (counters.isNotEmpty) 'counters': counters,
    };
  }

  /// The summary as one `FRAMES {...}` line, and the slow frames in lines of their own, as many in each
  /// as stay below the 1000 or so characters at which Android cuts a line. A frame with too many notes
  /// for that loses the last of them.
  List<String> get jsonLines {
    const longest = 950;
    String line(List<Map<String, Object?>> slow) =>
        'FRAMES ${jsonEncode({'what': what, 'slow': slow})}';
    final lines = ['FRAMES ${jsonEncode(toJson())}'];
    var group = <Map<String, Object?>>[];
    for (final (index, frame) in slow) {
      final item = {'i': index, ...frame._json};
      if (item['notes'] case final List<String> notes) {
        while (notes.isNotEmpty && line([item]).length > longest) {
          notes.removeLast();
        }
      }
      if (group.isNotEmpty && line([...group, item]).length > longest) {
        lines.add(line(group));
        group = [];
      }
      group.add(item);
    }
    if (group.isNotEmpty) lines.add(line(group));
    return lines;
  }

  @override
  String toString() => lines.join('\n');
}

/// Follows stretches of motion, such as pages opening and closing, and reports the slow frames of
/// each one: how long their parts took, how far the motion was, and what the app noted then. It is
/// for a stutter that comes now and then, which can't be caught by eye. `GerakPerfOverlay` shows the
/// worst times but not when they came, and costs work on every frame itself.
///
/// Nothing is timed until [start], so an app can keep one and start it only in a test build:
///
/// ```dart
/// final frames = FrameLog();
///
/// void main() {
///   if (const bool.fromEnvironment('FRAMES')) {
///     FrameLogBinding.ensureInitialized(); // optional: times build, layout and paint apart
///     frames.start();
///   }
///   runApp(MaterialApp(navigatorObservers: [frames.observer], home: const Home()));
/// }
/// ```
///
/// [observer] follows each page's opening and closing. Follow anything else with [begin] and [end].
/// The report goes to the phone's log, also from a profile or release build:
/// `adb logcat -s flutter`, lines starting with `FRAMES`. Measure in a profile or release build.
final class FrameLog {
  /// Called with each stretch, about two seconds after its end: a release build hands out its frame
  /// times only once a second.
  final void Function(FrameReport report) onReport;

  final Map<String, int Function()> _counters;

  /// A log that hands its reports to [onReport], or else prints them. Each entry in [counters] is
  /// read at the start and end of a stretch, and the difference is stored on [FrameReport.counters].
  FrameLog({
    this.onReport = _print,
    Map<String, int Function()> counters = const {},
  }) : _counters = Map.unmodifiable(counters);

  // Not debugPrint, which holds lines back.
  // ignore: avoid_print
  static void _print(FrameReport report) => report.lines.forEach(print);

  /// Prints [report] as `FRAMES {...}` JSON lines, for a program that reads the phone's log.
  // ignore: avoid_print
  static void printJson(FrameReport report) => report.jsonLines.forEach(print);

  /// How long after a stretch its frames still count: landing often costs the most.
  static const _after = Duration(milliseconds: 250);

  /// How long after a stretch its report comes.
  static const _reportAfter = Duration(milliseconds: 1800);

  bool _on = false;
  bool _hooked = false;
  final List<String> _notes = [];
  // Frames drawn whose times haven't come yet, by the engine's number.
  final Map<int, (_Stretch, FrameNote)> _drawn = {};
  final List<Timer> _timers = [];
  Timer? _changeTimer;
  _Stretch? _stretch;
  // Whether the last frame was done with no other one asked for.
  bool _idle = false;
  Finalizer<Object>? _swept;

  /// Whether the log is on.
  bool get isOn => _on;

  /// Follows a navigator's pages: give it to `navigatorObservers`. It does nothing while the log is
  /// off. A page is named by its route's `settings.name`, or else by the route's type.
  late final NavigatorObserver observer = _RouteObserver(this);

  /// Starts timing frames. Needs the binding, as after `WidgetsFlutterBinding.ensureInitialized()`.
  void start() {
    if (_on) return;
    _on = true;
    final binding = WidgetsBinding.instance;
    binding.addTimingsCallback(_timed);
    // It can't be taken off again, so it stays and does nothing while the log is off. Added after
    // the binding's own, it runs once the frame is built, laid out and painted.
    if (!_hooked) binding.addPersistentFrameCallback(_frameDrawn);
    _hooked = true;
    _swept ??= Finalizer((_) {
      note('garbage collected');
      _watchSweep();
    });
    _watchSweep();
    FrameLogBinding._logs.add(this);
  }

  /// Stops timing frames, and drops what was not reported yet.
  void stop() {
    if (!_on) return;
    _on = false;
    WidgetsBinding.instance.removeTimingsCallback(_timed);
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    _changeTimer?.cancel();
    _changeTimer = null;
    _notes.clear();
    _drawn.clear();
    _stretch = null;
    _idle = false;
    FrameLogBinding._logs.remove(this);
  }

  /// Notes that [what] happened now. It is written with the frame it falls in.
  void note(String what) {
    if (!_on || _stretch == null) return;
    if (_notes.length < 40) _notes.add(what);
  }

  /// A stretch of motion starts, called [what]; [progress] reads how far it is in each frame. One
  /// that is still going on ends here.
  void begin(String what, {double Function()? progress}) {
    if (!_on) return;
    _changeTimer?.cancel();
    _changeTimer = null;
    if (_stretch case final before? when !before.over) {
      note('began before "${before.what}" was over');
      _finish(before);
    }
    _stretch = _Stretch(what, progress, _readCounters());
  }

  /// Follows a state change called [what] for [moves], then `'$what, after'` for [rest] to show what
  /// is still drawn when everything should stand still. Another [change] or [begin] ends whichever
  /// stretch is going on.
  void change(
    String what, {
    Duration moves = const Duration(milliseconds: 1400),
    Duration rest = const Duration(seconds: 2),
  }) {
    if (!_on) return;
    begin(what);
    _changeTimer = Timer(moves, () {
      _changeTimer = null;
      end();
      begin('$what, after');
      _changeTimer = Timer(rest, () {
        _changeTimer = null;
        end();
      });
    });
  }

  /// The stretch is over. Its report follows about two seconds later.
  void end() {
    _changeTimer?.cancel();
    _changeTimer = null;
    final stretch = _stretch;
    if (!_on || stretch == null || stretch.over) return;
    note('over');
    _finish(stretch);
    _later(_after, () {
      if (identical(_stretch, stretch)) _stretch = null;
    });
  }

  Map<String, int> _readCounters() => {
    for (final entry in _counters.entries) entry.key: entry.value(),
  };

  void _finish(_Stretch stretch) {
    stretch.over = true;
    final endCounters = _readCounters();
    final diffs = <String, int>{
      for (final entry in stretch.startCounters.entries)
        entry.key: (endCounters[entry.key] ?? entry.value) - entry.value,
    };
    _later(
      _reportAfter,
      () =>
          onReport(FrameReport(stretch.what, stretch.frames, counters: diffs)),
    );
  }

  void _later(Duration wait, void Function() run) {
    late final Timer timer;
    timer = Timer(wait, () {
      _timers.remove(timer);
      run();
    });
    _timers.add(timer);
  }

  // A small object nobody keeps: once it is gone, the memory was swept.
  void _watchSweep() {
    if (_on) _swept?.attach(Object(), 0);
  }

  void _frameDrawn(Duration _) {
    final stretch = _stretch;
    if (!_on || stretch == null) return;
    final binding = WidgetsBinding.instance;
    final note = FrameNote()
      ..progress = stretch.progress?.call() ?? 0
      .._stamp = binding.currentSystemFrameTimeStamp
      ..idle = _idle
      ..held = switch (binding) {
        SteadyFrames(:final heldBack) => heldBack.inMicroseconds / 1000,
        _ => 0,
      }
      .._parts = FrameLogBinding._made?._now
      ..notes.addAll(_notes);
    _notes.clear();
    // After the frame's other callbacks, which may ask for the next one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _idle = !WidgetsBinding.instance.hasScheduledFrame;
    });
    // Only here: while a frame begins, the engine still gives the last one's number.
    final number =
        WidgetsBinding.instance.platformDispatcher.frameData.frameNumber;
    if (_drawn.length > 600) _drawn.clear();
    _drawn[number] = (stretch, note);
  }

  void _timed(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      final (stretch, note) = _drawn.remove(timing.frameNumber) ?? (null, null);
      if (stretch == null || note == null) continue;
      // The app's first warm-up frame has no time stamp; its vsync is on the same clock.
      if (note._stamp == Duration.zero) {
        note._stamp = Duration(
          microseconds: timing.timestampInMicroseconds(
            ui.FramePhase.vsyncStart,
          ),
        );
      }
      final since = stretch.frames.isEmpty
          ? 0.0
          : (note._stamp - stretch.frames.last._stamp).inMicroseconds / 1000;
      note
        // The wait before the first frame is not a part of the motion.
        ..since = since
        ..wait = timing.vsyncOverhead.inMicroseconds / 1000
        ..ui = math.max(
          0,
          timing.buildDuration.inMicroseconds / 1000 - note.held,
        )
        ..gpu = timing.rasterDuration.inMicroseconds / 1000;
      stretch.frames.add(note);
    }
  }
}

final class _Stretch {
  final String what;
  final double Function()? progress;
  final Map<String, int> startCounters;
  final List<FrameNote> frames = [];
  bool over = false;

  _Stretch(this.what, this.progress, this.startCounters);
}

/// Follows each route's own animation, from when it sets off until it rests.
class _RouteObserver extends NavigatorObserver {
  final FrameLog log;
  final Map<Route<Object?>, void Function()> _stops = {};

  _RouteObserver(this.log);

  void _follow(Route<Object?>? route) {
    if (!log.isOn ||
        route is! ModalRoute<Object?> ||
        _stops.containsKey(route)) {
      return;
    }
    final animation = route.animation;
    if (animation == null) return;
    var on = false;
    void changed(AnimationStatus status) {
      // Hero's measuring frame reports the page open before it has moved at all.
      if (route.offstage) return;
      if (status.isAnimating && !on) {
        on = true;
        final name = route.settings.name ?? '${route.runtimeType}';
        log.begin(
          status == AnimationStatus.forward ? 'open $name' : 'back from $name',
          // Hero's measuring frame has the page open, before it has moved.
          progress: () => route.offstage ? 0 : animation.value,
        );
      } else if (!status.isAnimating && on) {
        on = false;
        log.end();
      }
      if (status == AnimationStatus.dismissed) _drop(route);
    }

    animation.addStatusListener(changed);
    _stops[route] = () => animation.removeStatusListener(changed);
    if (animation.status.isAnimating) changed(animation.status);
  }

  void _drop(Route<Object?>? route) => _stops.remove(route)?.call();

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) =>
      _follow(route);

  // A page pushed before the log was on.
  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) =>
      _follow(route);

  @override
  void didStartUserGesture(
    Route<Object?> route,
    Route<Object?>? previousRoute,
  ) => _follow(route);

  @override
  void didReplace({Route<Object?>? newRoute, Route<Object?>? oldRoute}) {
    _drop(oldRoute);
    _follow(newRoute);
  }

  @override
  void didRemove(Route<Object?> route, Route<Object?>? previousRoute) =>
      _drop(route);
}

/// The parts of one frame on the UI thread, filled in as it goes.
final class _Parts {
  double tick = 0, build = 0, layout = 0, paint = 0, send = 0, post = 0;

  ({
    double tick,
    double build,
    double layout,
    double paint,
    double send,
    double post,
  })
  get times => (
    tick: tick,
    build: build,
    layout: layout,
    paint: paint,
    send: send,
    post: post,
  );
}

/// The app's binding with each part of a frame timed, for a [FrameLog]: tick, build, layout, paint,
/// sending it off and what ran after it. It also notes each message to and from the phone's side,
/// which on Android runs on the UI thread too.
///
/// Call [ensureInitialized] first in `main`, before anything that makes another binding, and only in
/// a build that logs.
class FrameLogBinding extends WidgetsFlutterBinding {
  /// Makes the binding, once.
  static WidgetsBinding ensureInitialized() {
    if (_made == null) FrameLogBinding();
    return WidgetsBinding.instance;
  }

  static FrameLogBinding? _made;
  static final Set<FrameLog> _logs = {};
  static final Stopwatch _clock = Stopwatch()..start();
  static double get _ms => _clock.elapsedMicroseconds / 1000;

  static void _note(String what) {
    for (final log in _logs) {
      log.note(what);
    }
  }

  _Parts? _now;
  double _drew = 0;
  double _sent = 0;

  @override
  void initInstances() {
    super.initInstances();
    _made = this;
  }

  @override
  PipelineOwner createRootPipelineOwner() => _TimedOwner(this);

  @override
  BinaryMessenger createBinaryMessenger() =>
      _NotedMessenger(super.createBinaryMessenger());

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    final from = _ms;
    final parts = _now = _Parts();
    super.handleBeginFrame(rawTimeStamp);
    parts.tick = _ms - from;
  }

  @override
  void drawFrame() {
    _drew = _ms;
    super.drawFrame();
    _sent = _ms;
    final parts = _now;
    if (parts == null) return;
    parts.send = _sent - _drew - parts.build - parts.layout - parts.paint;
  }

  @override
  void handleDrawFrame() {
    super.handleDrawFrame();
    _now?.post = _ms - _sent;
    _now = null;
  }
}

/// The root of the render trees, timing their layout and paint.
final class _TimedOwner extends PipelineOwner {
  final FrameLogBinding binding;

  // As Flutter's own root owner, it only has children, which send their own semantics.
  _TimedOwner(this.binding) : super(onSemanticsUpdate: (_) {});

  @override
  void flushLayout() {
    final from = FrameLogBinding._ms;
    binding._now?.build = from - binding._drew;
    super.flushLayout();
    binding._now?.layout = FrameLogBinding._ms - from;
  }

  @override
  void flushPaint() {
    final from = FrameLogBinding._ms;
    super.flushPaint();
    binding._now?.paint = FrameLogBinding._ms - from;
  }
}

final class _NotedMessenger implements BinaryMessenger {
  final BinaryMessenger inner;

  const _NotedMessenger(this.inner);

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    FrameLogBinding._note('to $channel');
    return inner.send(channel, message);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      inner.setMessageHandler(
        channel,
        handler == null
            ? null
            : (message) {
                FrameLogBinding._note('from $channel');
                return handler(message);
              },
      );

  @override
  // ignore: deprecated_member_use
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    ui.PlatformMessageResponseCallback? callback,
    // ignore: deprecated_member_use
  ) => inner.handlePlatformMessage(channel, data, callback);
}
