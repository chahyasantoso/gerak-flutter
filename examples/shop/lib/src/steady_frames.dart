import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The app's binding, drawing 60 frames a second on an Android screen that runs at 120.
class SteadyBinding extends WidgetsFlutterBinding with SteadyFrames {
  static bool _made = false;

  /// Makes the binding, once.
  static void ensureInitialized() {
    if (_made) return;
    _made = true;
    SteadyBinding();
  }
}

/// Draws on every second refresh of a 120 Hz Android screen.
///
/// The heaviest part of a page move leaves no room for 120 frames a second on a mid-range phone:
/// some frames make it and some come late, so pages move unevenly. An app can ask Android for a
/// 60 Hz screen, but a phone may go to 120 all the same (a Poco X6 does at each touch), so the shop
/// keeps the pace itself. A screen at 60 or 90 Hz draws on each refresh.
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
