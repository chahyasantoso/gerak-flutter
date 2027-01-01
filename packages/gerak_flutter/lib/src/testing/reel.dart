import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart'
    show CueEvent, DroppedKeys, EngineObserver, EngineStats, InspectableEngine;
import 'package:gerak/tools.dart' show formatNumber;

import '../clock.dart';
import 'approved_pictures.dart';
import 'calm_switch.dart';
import 'capture.dart';
import 'scene_finding.dart';
import 'scene_script.dart';
import 'script_input.dart';

/// What [renderReel] made.
final class ReelReport {
  /// True when there were no errors, both renders of `verify` drew the same frames, and every frame
  /// is as it was approved in `against`.
  final bool clean;

  /// Errors thrown while rendering, with the frame they happened in.
  final List<String> errors;

  /// How many frames were rendered.
  final int frames;

  /// The folder the PNG frames are in, named `frame-00000.png` and on.
  final String out;

  /// Whether the app was rendered a second time to compare the frames.
  final bool verified;

  /// With `verify`: whether the second render drew every frame the same; null without it.
  final bool? same;

  /// With `verify`: the frames the second render drew differently.
  final List<String> differences;

  // How many picture differences [toString] gives; [pictureDifferences] has them all.
  static const _printed = 20;

  /// With `against`: where the frames differ from the approved ones, in order.
  final List<PictureDifference> pictureDifferences;

  /// With `against`: a picture of the frames that changed, as approved, as now, and where they
  /// differ. Null when none changed.
  final String? diffSheet;

  /// The MP4's path, when one was asked for and ffmpeg made it.
  final String? mp4;

  /// The contact sheet's path, when one was asked for.
  final String? sheet;

  /// Cue events fired during the first render pass.
  final List<CueEvent> cues;

  /// Path to the written `cues.json` sidecar file when any cue fired.
  final String? cuesFile;

  const ReelReport({
    required this.clean,
    required this.errors,
    required this.frames,
    required this.out,
    required this.verified,
    required this.same,
    required this.differences,
    this.pictureDifferences = const [],
    this.diffSheet,
    this.mp4,
    this.sheet,
    this.cues = const [],
    this.cuesFile,
  });

  /// The report as JSON-friendly data, for a test or an agent to print.
  Map<String, Object?> toJson() => {
    'clean': clean,
    'errors': errors,
    'frames': frames,
    'out': out,
    'verified': verified,
    'same': ?same,
    'differences': differences,
    'pictureDifferences': [for (final d in pictureDifferences) d.toJson()],
    'diffSheet': ?diffSheet,
    'mp4': ?mp4,
    'sheet': ?sheet,
    'cues': [for (final c in cues) cueToJson(c)],
    'cuesFile': ?cuesFile,
  };

  @override
  String toString() => [
    '${clean ? 'clean' : 'not clean'}: $frames frames in $out',
    if (verified)
      same == true
          ? 'verified: both renders drew the same frames'
          : 'verified: renders differ',
    ...differences.map((d) => '  $d'),
    ...pictureDifferences.take(_printed).map((d) => '  $d'),
    if (pictureDifferences.length > _printed)
      '  and ${pictureDifferences.length - _printed} more frames',
    if (diffSheet != null) 'diff sheet: $diffSheet',
    ...errors.map((e) => 'error: $e'),
    if (mp4 != null) 'mp4: $mp4',
    if (sheet != null) 'sheet: $sheet',
    if (cuesFile != null) 'cues: $cuesFile',
  ].join('\n');
}

/// Renders the app that [app] builds frame by frame for [ms] at [fps] on the test's fake clock,
/// writing each frame to [out] as `frame-00000.png` and on. With [script], plays its taps and
/// drags at their times, as `checkScene` does, so a reel can show a walk through the app; its
/// `frame` steps are left out, and without [ms] the reel runs to the script's end and its
/// `settle`. With [mp4], joins them into an H.264
/// video with ffmpeg. With [verify], renders a second time from a fresh app and reports each frame
/// that differs: a reel that differs has motion that depends on something other than its time.
/// [padding] gives the view a notch and home bar, as `checkScene`'s does. With [sheet], writes a
/// contact sheet of up to [sheetFrames] frames spread over the reel.
///
/// With [against], compares each frame pixel for pixel with the approved picture of the same name in
/// that folder: [ReelReport.pictureDifferences] says what differs, and `diff-sheet.png` in [out]
/// shows the first 20 frames that changed. `flutter test --update-goldens` approves the frames as
/// they are now: it puts them in the folder in place of the old ones and compares nothing. Another
/// operating system or Flutter version draws text a little differently, so approve and compare on
/// the same machine.
///
/// Call it inside `testWidgets`. Every `FrameClock` reads the test's frame time while it runs.
Future<ReelReport> renderReel(
  WidgetTester tester,
  Widget Function() app, {
  double? ms,
  SceneScript? script,
  required String out,
  double fps = 60,
  bool verify = false,
  String? against,
  String? mp4,
  String? sheet,
  int sheetFrames = 12,
  Size size = const Size(800, 600),
  EdgeInsets padding = EdgeInsets.zero,
  bool loadFonts = true,
  String? cuesPath,
}) async {
  final errors = <String>[];
  final frameMs = 1000 / fps;
  // The script's taps and drags, each at the frame it comes before, as `checkScene` plays them:
  // a tap then a frame; a drag's moves a frame each, then its lift and a frame.
  final inputs = <int, List<_Input>>{};
  var scriptMs = 0.0;
  void input(double at, _Input step) =>
      inputs.putIfAbsent((at / frameMs).round() + 1, () => []).add(step);
  for (final step in script?.steps ?? const <SceneStep>[]) {
    switch (step) {
      case TapStep(:final target):
        input(scriptMs, _Input.tap(target, scriptMs));
        scriptMs += frameMs;
      case DragStep(:final target, :final by, ms: final dragMs):
        final moves = math.max(1, (dragMs / frameMs).round());
        input(scriptMs, _Input.press(target, scriptMs));
        for (var i = 0; i < moves; i += 1) {
          input(scriptMs + i * frameMs, _Input.move(by / moves.toDouble()));
        }
        input(scriptMs + moves * frameMs, _Input.lift());
        scriptMs += (moves + 1) * frameMs;
      case FlingStep(:final target, :final by, :final speed):
        final count = flingMoveCount(by, speed, fps);
        final stepOffset = by / count.toDouble();
        input(scriptMs, _Input.press(target, scriptMs, what: 'fling'));
        for (var i = 1; i <= count; i += 1) {
          input(scriptMs + i * frameMs, _Input.move(stepOffset));
        }
        input(scriptMs + count * frameMs, _Input.lift());
        scriptMs += (count + 1) * frameMs;
      case TypeStep(:final target, :final text, ms: final typeMs):
        final count = math.max(1, (typeMs / frameMs).round());
        input(scriptMs, _Input.focus(target, scriptMs));
        final typed = typedByFrame(text, count);
        for (var i = 0; i < count; i += 1) {
          if (i == 0 || typed[i] != typed[i - 1]) {
            input(scriptMs + (i + 1) * frameMs, _Input.type(typed[i]));
          }
        }
        scriptMs += (count + 1) * frameMs;
      case HoldStep(:final target, ms: final holdMs, :final by, :final moveMs):
        input(scriptMs, _Input.press(target, scriptMs, what: 'hold'));
        final still = (holdMs / frameMs).round();
        final moves = by == Offset.zero
            ? 0
            : math.max(1, (moveMs / frameMs).round());
        for (var i = 0; i < moves; i += 1) {
          input(
            scriptMs + (still + i) * frameMs,
            _Input.move(by / moves.toDouble()),
          );
        }
        input(scriptMs + (still + moves) * frameMs, _Input.lift());
        scriptMs += (still + moves + 1) * frameMs;
      case WaitStep(ms: final waitMs):
        scriptMs += waitMs;
      case CalmStep(:final on):
        input(scriptMs, _Input.calm(on: on));
        scriptMs += frameMs;
      case FrameStep():
        break;
    }
  }
  final length = ms ?? (script == null ? null : scriptMs + script.settle);
  if (length == null) {
    throw ArgumentError(
      'renderReel needs ms, or a script to take its length from',
    );
  }
  final count = (length * fps / 1000).floor() + 1;
  final frameMicros = 1e6 / fps;
  final samples = math.min(sheetFrames, count);
  final sampled = <int>{
    for (var i = 0; i < samples; i += 1)
      samples == 1 ? 0 : (i * (count - 1) / (samples - 1)).round(),
  };
  final dir = Directory(out)..createSync(recursive: true);
  final approved = against == null ? null : Directory(against);
  if (approved != null &&
      approved.existsSync() &&
      FileSystemEntity.identicalSync(approved.path, dir.path)) {
    throw ArgumentError.value(against, 'against', 'is the folder of out');
  }
  final diffSheet = File('${dir.path}/diff-sheet.png');
  for (final old in [...frameFiles(dir).values, diffSheet]) {
    if (old.existsSync()) old.deleteSync();
  }

  void takeErrors(int frame) {
    for (
      var error = tester.takeException();
      error != null;
      error = tester.takeException()
    ) {
      errors.add('frame $frame: $error');
    }
  }

  double msOf(int frame) => frame * 1000 / fps;

  Future<List<String>> render({
    required bool write,
    List<CapturedFrame>? keep,
    required _ReelCueObserver cueObserver,
  }) async {
    final key = GlobalKey();
    final hashes = <String>[];
    TestGesture? gesture;
    var gestureStamped = false;
    String? typedOn;
    final previousObserver = EngineObserver.debugObserver;
    cueObserver
      ..currentFrame = 0
      ..calm = CalmSwitch();
    EngineObserver.debugObserver = cueObserver;
    final switches = script?.steps.any((step) => step is CalmStep) ?? false;
    try {
      await tester.pumpWidget(
        captureBoundary(
          key,
          switches ? cueObserver.calm.wrap(tester, app()) : app(),
        ),
      );
      final start = fakeNowMicros(tester);
      Duration pointerTime() =>
          Duration(microseconds: fakeNowMicros(tester) - start);
      for (var frame = 0; frame < count; frame += 1) {
        cueObserver.currentFrame = frame;
        for (final step in inputs[frame] ?? const <_Input>[]) {
          switch (step) {
            case _Input(kind: _InputKind.tap, :final target!, :final at):
            case _Input(kind: _InputKind.press, :final target!, :final at):
              final found = target.finder.hitTestable();
              if (found.evaluate().isEmpty) {
                final what = step.what;
                errors.add(
                  '$what at ${formatNumber(at)} ms: no widget to $what with $target',
                );
                continue;
              }
              final centre = tester.getCenter(found.first);
              if (step.kind == _InputKind.tap) {
                await tester.tapAt(centre);
              } else if (step.what == 'fling') {
                gesture = await tester.createGesture();
                gestureStamped = true;
                await gesture.down(centre, timeStamp: pointerTime());
              } else {
                gesture = await tester.startGesture(centre);
                gestureStamped = false;
              }
            case _Input(kind: _InputKind.focus, :final target!, :final at):
              final field = typingField(target);
              if (field == null) {
                errors.add(
                  'type at ${formatNumber(at)} ms: no text field to type in with $target',
                );
                typedOn = null;
                continue;
              }
              typedOn = await startTyping(tester, field);
            case _Input(kind: _InputKind.type, :final text):
              if (typedOn != null) {
                tester.testTextInput.enterText(typedOn + text);
              }
            case _Input(kind: _InputKind.move, :final by):
              await gesture?.moveBy(
                by,
                timeStamp: gestureStamped ? pointerTime() : Duration.zero,
              );
            case _Input(kind: _InputKind.lift):
              await gesture?.up(
                timeStamp: gestureStamped ? pointerTime() : Duration.zero,
              );
              gesture = null;
              gestureStamped = false;
            case _Input(kind: _InputKind.calm, :final on):
              cueObserver.calm.on = on;
          }
        }
        if (frame > 0) {
          final target = start + (frame * frameMicros).round();
          final now = fakeNowMicros(tester);
          await tester.pump(Duration(microseconds: math.max(0, target - now)));
        }
        takeErrors(frame);
        final image = await captureBoundaryImage(tester, key);
        hashes.add(await pixelHash(tester, image));
        if (write) {
          await writePng(tester, image, framePath(dir, frame));
        }
        if (keep != null && sampled.contains(frame)) {
          keep.add(
            CapturedFrame(
              image,
              '${frameName(frame)} · ${formatNumber(msOf(frame))} ms',
            ),
          );
        } else {
          image.dispose();
        }
      }
      await gesture?.up();
      await tester.pumpWidget(const SizedBox.shrink());
      FrameClock.debugCancelPending();
      return hashes;
    } finally {
      EngineObserver.debugObserver = previousObserver;
    }
  }

  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  setViewPadding(tester, padding);
  FrameClock.debugNowOverride = () => fakeNowMicros(tester) / 1000;
  final kept = <CapturedFrame>[];
  try {
    if (loadFonts) await loadSdkFonts(tester);
    final cueObserver = _ReelCueObserver(
      previous: EngineObserver.debugObserver,
    );
    final first = await render(
      write: true,
      keep: sheet == null ? null : kept,
      cueObserver: cueObserver,
    );
    String? writtenCuesFile;
    if (cueObserver.captured.isNotEmpty) {
      final targetPath = cuesPath ?? '${dir.path}/cues.json';
      final payload = [
        for (final entry in cueObserver.captured)
          cueToJson(entry.event, frame: entry.frame),
      ];
      final file = File(targetPath);
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(payload),
      );
      writtenCuesFile = targetPath;
    }
    final differences = <String>[];
    bool? same;
    if (verify) {
      final second = await render(
        write: false,
        cueObserver: _ReelCueObserver(previous: EngineObserver.debugObserver),
      );
      final differing = [
        for (var i = 0; i < count; i += 1)
          if (first[i] != second[i]) i,
      ];
      same = differing.isEmpty;
      for (final frame in differing.take(10)) {
        differences.add(
          'frame $frame (${formatNumber(msOf(frame))} ms) differed on the second render',
        );
      }
      if (differing.length > 10) {
        differences.add('and ${differing.length - 10} more frames');
      }
    }
    if (sheet != null) await writeSheet(tester, kept, sheet);
    var pictureDifferences = const <PictureDifference>[];
    if (approved != null && autoUpdateGoldenFiles) {
      approvePictures(dir, approved);
    } else if (approved != null) {
      pictureDifferences = await comparePictures(
        tester,
        drawn: dir,
        approved: approved,
        msOf: msOf,
        sheet: diffSheet.path,
      );
    }
    String? video;
    if (mp4 != null) {
      final result = await tester
          .runAsync(
            () => Process.run('ffmpeg', [
              '-y',
              '-loglevel',
              'error',
              '-framerate',
              formatNumber(fps),
              '-i',
              '${dir.path}/frame-%05d.png',
              '-vf',
              'pad=ceil(iw/2)*2:ceil(ih/2)*2',
              '-c:v',
              'libx264',
              '-pix_fmt',
              'yuv420p',
              mp4,
            ]),
          )
          .catchError((Object error) => null);
      if (result == null) {
        errors.add(
          'mp4: could not run ffmpeg; install it, or leave mp4 out and use the PNG frames',
        );
      } else if (result.exitCode != 0) {
        errors.add('mp4: ffmpeg failed: ${'${result.stderr}'.trim()}');
      } else {
        video = mp4;
      }
    }
    return ReelReport(
      clean: errors.isEmpty && same != false && pictureDifferences.isEmpty,
      errors: errors,
      frames: count,
      out: dir.path,
      verified: verify,
      same: same,
      differences: differences,
      pictureDifferences: pictureDifferences,
      diffSheet: diffSheet.existsSync() ? diffSheet.path : null,
      mp4: video,
      sheet: sheet,
      cues: [for (final entry in cueObserver.captured) entry.event],
      cuesFile: writtenCuesFile,
    );
  } finally {
    FrameClock.debugNowOverride = null;
    for (final shot in kept) {
      shot.image.dispose();
    }
  }
}

enum _InputKind { tap, press, move, lift, focus, type, calm }

final class _ReelCueObserver extends EngineObserver {
  final EngineObserver? previous;
  final List<({CueEvent event, int frame})> captured = [];
  int currentFrame = 0;

  /// Reduced motion for the render going on now.
  CalmSwitch calm = CalmSwitch();

  _ReelCueObserver({this.previous});

  @override
  void onDroppedKeys(InspectableEngine engine, DroppedKeys dropped) {
    previous?.onDroppedKeys(engine, dropped);
  }

  @override
  void onEngineCreated(InspectableEngine engine) {
    calm.add(engine);
    previous?.onEngineCreated(engine);
  }

  @override
  void onEngineDisposed(InspectableEngine engine) {
    calm.engines.remove(engine);
    previous?.onEngineDisposed(engine);
  }

  @override
  void onCue(InspectableEngine engine, CueEvent event) {
    captured.add((event: event, frame: currentFrame));
    previous?.onCue(engine, event);
  }

  @override
  void onTick(InspectableEngine engine, double now, EngineStats stats) {
    previous?.onTick(engine, now, stats);
  }
}

/// One of a script's inputs, played before a frame of the reel.
final class _Input {
  final _InputKind kind;
  final SceneTarget? target;
  final Offset by;

  /// Whether a calm input reduces motion.
  final bool on;

  /// What a type input has typed so far in its step.
  final String text;

  /// The step's name for an error: tap, drag, fling or hold.
  final String what;

  /// When its step comes in the script, in ms, for an error to name.
  final double at;

  const _Input._(
    this.kind, {
    this.target,
    this.by = Offset.zero,
    this.at = 0,
    this.on = false,
    this.text = '',
    this.what = 'tap',
  });
  const _Input.tap(SceneTarget target, double at)
    : this._(_InputKind.tap, target: target, at: at);
  const _Input.press(SceneTarget target, double at, {String what = 'drag'})
    : this._(_InputKind.press, target: target, at: at, what: what);
  const _Input.focus(SceneTarget target, double at)
    : this._(_InputKind.focus, target: target, at: at);
  const _Input.type(String text) : this._(_InputKind.type, text: text);
  const _Input.move(Offset by) : this._(_InputKind.move, by: by);
  const _Input.lift() : this._(_InputKind.lift);
  const _Input.calm({required bool on}) : this._(_InputKind.calm, on: on);
}
