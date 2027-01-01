import 'phone_script.dart';
import 'screen_times.dart';

export 'screen_times.dart' show ShownPictures;

/// Physical screen size of a phone, in pixels.
final class ScreenSize {
  /// Screen width in pixels.
  final int width;

  /// Screen height in pixels.
  final int height;

  /// Creates a screen size.
  const ScreenSize(this.width, this.height);

  /// Converts a horizontal share (0 to 1) to a pixel X coordinate.
  int x(double share) => (share * width).round();

  /// Converts a vertical share (0 to 1) to a pixel Y coordinate.
  int y(double share) => (share * height).round();
}

/// Outcome of running one [PhoneStep] on a phone.
sealed class StepResult {
  const StepResult();
}

/// The target app was in front, Do Not Disturb was on, and the step ran.
final class StepOk extends StepResult {
  /// Last picture shown on the screen before the step's touch, if measured.
  final Duration? shownBefore;

  /// Creates a successful step result.
  const StepOk({this.shownBefore});
}

/// Another app was in front, so the step was not sent.
final class StepLeftApp extends StepResult {
  /// Foreground window description reported by the phone, if any.
  final String? foreground;

  /// Creates a left-app result.
  const StepLeftApp([this.foreground]);
}

/// Do Not Disturb was switched off, so the step was not sent.
final class StepDndOff extends StepResult {
  /// Creates a Do Not Disturb off result.
  const StepDndOff();
}

/// Error raised when a phone command fails.
final class PhoneException implements Exception {
  /// Plain description of what failed.
  final String message;

  /// Creates a phone exception.
  const PhoneException(this.message);

  @override
  String toString() => message;
}

/// Operations on one connected Android phone.
abstract interface class Phone {
  /// Serial number of this phone.
  String get serial;

  /// Returns true if [app] is installed on this phone.
  Future<bool> isAppInstalled(String app);

  /// Returns the active screen size (override if set, else physical).
  Future<ScreenSize> screenSize();

  /// Returns whether the screen is on and unlocked, and whether the phone draws a second screen too,
  /// as it does while it is mirrored.
  Future<({bool screenOn, bool unlocked, bool mirrored})> screenState();

  /// Returns whether Do Not Disturb (`zen_mode != 0`) is on.
  Future<bool> doNotDisturb();

  /// Returns whether the phone is charging and its battery temperature in Celsius.
  Future<({bool charging, double? batteryCelsius})> batteryState();

  /// Returns Android's animator duration scale, or null if unreadable.
  Future<double?> animationScale();

  /// Installs [apkPath] on this phone.
  Future<void> installApk(String apkPath);

  /// Reads Android system property [key].
  Future<String> getProperty(String key);

  /// Sets Android system property [key] to [value].
  Future<void> setProperty(String key, String value);

  /// Force-stops [app].
  Future<void> stopApp(String app);

  /// Clears the log buffer.
  Future<void> clearLog();

  /// Starts [activity] of [app].
  Future<void> startApp(String app, String activity);

  /// Checks Do Not Disturb and that [app] is in front, then performs [step] atomically.
  ///
  /// When [layer] is given, also reads the last picture shown on that layer right before the touch.
  Future<StepResult> step(
    String app,
    PhoneStep step,
    ScreenSize size, {
    String? layer,
  });

  /// Returns the SurfaceFlinger layer that gets [app]'s pictures, or null when none shows any.
  Future<String?> pictureLayer(String app);

  /// Reads the pictures recently shown on SurfaceFlinger [layer].
  Future<ShownPictures> shownPictures(String layer);

  /// Reads what [app] logged from Dart, and its crashes. Another app on the phone logs there too.
  Future<List<String>> readLog(String app);
}
