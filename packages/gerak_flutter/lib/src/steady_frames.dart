import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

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
/// refresh, and so does any other platform.
mixin SteadyFrames on SchedulerBinding {
  /// The least time between two frames: more than a refresh at 120 Hz, less than one at 90.
  static const _apart = Duration(milliseconds: 10);

  Duration? _last;
  bool _skipping = false;

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    final last = _last;
    if (rawTimeStamp != null &&
        defaultTargetPlatform == TargetPlatform.android &&
        last != null &&
        rawTimeStamp >= last &&
        rawTimeStamp - last < _apart) {
      _skipping = true;
      return;
    }
    if (rawTimeStamp != null) _last = rawTimeStamp;
    super.handleBeginFrame(rawTimeStamp);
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
