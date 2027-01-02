import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'frame_pace.dart';
import 'thread/android_thread.dart';
import 'thread/refresh_clock.dart';
import 'thread/thread_class.dart';

/// The thread the app draws on, or null off Android.
@visibleForTesting
ThreadClass? drawingThread = androidThread();

/// What tells the time for the pace.
@visibleForTesting
RefreshClock refreshClock = const RefreshClock();

/// The app's binding, drawing 60 frames a second on an Android screen that runs at 120, as
/// [SteadyFrames] says.
///
/// ```dart
/// void main() {
///   SteadyBinding.ensureInitialized();
///   runApp(const MyApp());
/// }
/// ```
///
/// Call [ensureInitialized] first in `main`, before anything that makes another binding. An app with
/// a binding of its own mixes [SteadyFrames] into it, also to log the frames of a steady app:
/// `class LoggedBinding extends FrameLogBinding with SteadyFrames {}`.
class SteadyBinding extends WidgetsFlutterBinding with SteadyFrames {
  static bool _made = false;

  /// Makes the binding, once.
  static WidgetsBinding ensureInitialized() {
    if (!_made) SteadyBinding();
    return WidgetsBinding.instance;
  }

  @override
  void initInstances() {
    super.initInstances();
    _made = true;
  }
}

/// Draws on every second refresh of a 120 Hz Android screen, for a binding.
///
/// It is for an app whose heaviest motion leaves no room for 120 frames a second on a mid-range
/// phone, such as one with 3D: some frames make it and some come late, so motion is uneven. An app can
/// ask Android for a 60 Hz screen, but a phone may go to 120 all the same (a Poco X6 does at each
/// touch), so this keeps the pace in the app itself.
///
/// The price is that nothing runs at 120, scrolling included. A screen at 60 or 90 Hz draws on each
/// refresh, and so does any other platform. A frame that takes a little too long is made up for, as
/// on a real 60 Hz screen: the next one begins right after it.
///
/// At 120 Hz a light picture would be done in time for the refresh before its own, and a heavier one
/// wouldn't, so they would stay for unequal times. So a picture that is done early waits for its turn.
/// It comes up to one refresh (8 ms) later for that.
///
/// It also keeps the app off the slow cores after a touch. Some phones, such as those with HyperOS,
/// then make the thread that draws real-time for about a second, and Android leaves such a thread on
/// whichever core it is on, also a slow one. So each frame gives that class back, if it has it.
mixin SteadyFrames on RendererBinding {
  final FramePace _pace = FramePace();
  bool _skipping = false;
  Duration _heldBack = Duration.zero;

  /// How long the last picture waited, done, for its turn.
  Duration get heldBack => _heldBack;

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    drawingThread?.giveBackRealTime();
    _heldBack = Duration.zero;
    if (rawTimeStamp == null ||
        defaultTargetPlatform != TargetPlatform.android) {
      super.handleBeginFrame(rawTimeStamp);
      return;
    }
    switch (_pace.offer(rawTimeStamp, now: refreshClock.now)) {
      case DrawNow(:final due):
        super.handleBeginFrame(due);
      case WaitForNext():
        _skipping = true;
    }
  }

  /// Asked when a picture is painted, just before it is sent.
  @override
  bool get sendFramesToEngine {
    if (!super.sendFramesToEngine) return false;
    _holdBack();
    return true;
  }

  void _holdBack() {
    final from = refreshClock.now;
    final wait = _pace.holdBack(now: from);
    if (wait == Duration.zero) return;
    refreshClock.wait(wait);
    _heldBack += refreshClock.now - from;
  }

  @override
  void handleDrawFrame() {
    if (_skipping) {
      _skipping = false;
      // The frame that was asked for is still due, so ask the engine for the next refresh.
      platformDispatcher.scheduleFrame();
      return;
    }
    super.handleDrawFrame();
  }
}
