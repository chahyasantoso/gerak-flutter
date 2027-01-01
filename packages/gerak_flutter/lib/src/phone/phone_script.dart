import 'dart:convert';

/// One step in a phone measurement script.
sealed class PhoneStep {
  /// Optional name of this step. Named steps are measured on the screen.
  final String? name;

  /// How long to wait after the step, in milliseconds.
  final int waitMs;

  const PhoneStep({this.name, required this.waitMs});

  /// Short human-readable description for dry-run output.
  String describe() =>
      name == null ? _describeAction() : '$name: ${_describeAction()}';

  String _describeAction();
}

/// Taps a point on the screen, given as shares of width and height from 0 to 1.
final class TapStep extends PhoneStep {
  /// Horizontal share of the screen, from 0 to 1.
  final double x;

  /// Vertical share of the screen, from 0 to 1.
  final double y;

  /// Creates a tap step.
  const TapStep({
    super.name,
    required this.x,
    required this.y,
    required super.waitMs,
  });

  @override
  String _describeAction() =>
      'tap (${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}), wait ${waitMs}ms';
}

/// Swipes between two points on the screen, given as shares from 0 to 1.
final class SwipeStep extends PhoneStep {
  /// Starting horizontal share, from 0 to 1.
  final double x1;

  /// Starting vertical share, from 0 to 1.
  final double y1;

  /// Ending horizontal share, from 0 to 1.
  final double x2;

  /// Ending vertical share, from 0 to 1.
  final double y2;

  /// How long the swipe takes, in milliseconds.
  final int durationMs;

  /// Creates a swipe step.
  const SwipeStep({
    super.name,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.durationMs,
    required super.waitMs,
  });

  @override
  String _describeAction() =>
      'swipe (${x1.toStringAsFixed(2)}, ${y1.toStringAsFixed(2)}) -> '
      '(${x2.toStringAsFixed(2)}, ${y2.toStringAsFixed(2)}) in ${durationMs}ms, '
      'wait ${waitMs}ms';
}

/// Presses the Android back button.
final class BackStep extends PhoneStep {
  /// Creates a back step.
  const BackStep({super.name, required super.waitMs});

  @override
  String _describeAction() => 'back, wait ${waitMs}ms';
}

/// Waits without touching the screen.
final class WaitStep extends PhoneStep {
  /// Creates a wait step.
  const WaitStep({super.name, required super.waitMs});

  @override
  String _describeAction() => 'wait ${waitMs}ms';
}

/// One variant to measure, with optional system properties and APK path.
final class PhoneWay {
  /// Name of this way.
  final String name;

  /// Android system properties to set before starting the app.
  final Map<String, String> properties;

  /// Optional APK file path to install before running this way.
  final String? apk;

  /// Creates a way.
  const PhoneWay({required this.name, this.properties = const {}, this.apk});
}

/// A parsed phone measurement script.
final class PhoneScript {
  /// Android application ID (package name), such as `dev.gerak.shop`.
  final String app;

  /// Activity to launch, such as `.MainActivity`.
  final String activity;

  /// Time to wait after starting the app before running steps, in milliseconds.
  final int settleMs;

  /// Target pictures a second, or null to use the screen's own refresh rate.
  final double? fps;

  /// Named ways to measure, in the order listed in the file.
  final Map<String, PhoneWay> ways;

  /// Steps to play in each round.
  final List<PhoneStep> steps;

  /// Creates a phone script.
  const PhoneScript({
    required this.app,
    required this.activity,
    required this.settleMs,
    this.fps,
    required this.ways,
    required this.steps,
  });
}

final _strictName = RegExp(r'^[A-Za-z0-9_.]+$');

/// Parses a JSON phone script and checks every field.
///
/// Throws a [FormatException] with the path of the bad field on any mistake.
PhoneScript parsePhoneScript(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException catch (error) {
    throw FormatException('invalid JSON: ${error.message}');
  }
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('root must be a JSON object');
  }

  final app = decoded['app'];
  if (app is! String || app.trim().isEmpty) {
    throw const FormatException('app must be a non-empty string');
  }
  final appTrimmed = app.trim();
  if (!_strictName.hasMatch(appTrimmed)) {
    throw const FormatException(
      'app may contain only letters, digits, dots and underscores',
    );
  }

  final rawActivity = decoded['activity'];
  final String activity;
  if (rawActivity == null) {
    activity = '.MainActivity';
  } else if (rawActivity is String && rawActivity.trim().isNotEmpty) {
    activity = rawActivity.trim();
    if (!_strictName.hasMatch(activity)) {
      throw const FormatException(
        'activity may contain only letters, digits, dots and underscores',
      );
    }
  } else {
    throw const FormatException('activity must be a non-empty string');
  }

  final rawSettle = decoded['settle'];
  final int settleMs;
  if (rawSettle == null) {
    settleMs = 3000;
  } else {
    settleMs = _nonNegativeInt(rawSettle, 'settle');
  }

  final rawFps = decoded['fps'];
  final double? fps;
  if (rawFps == null) {
    fps = null;
  } else if (rawFps is num && rawFps.isFinite && rawFps > 0) {
    fps = rawFps.toDouble();
  } else {
    throw const FormatException('fps must be a number above 0');
  }

  final ways = _parseWays(decoded['ways']);
  final steps = _parseSteps(decoded['steps']);

  return PhoneScript(
    app: appTrimmed,
    activity: activity,
    settleMs: settleMs,
    fps: fps,
    ways: ways,
    steps: steps,
  );
}

Map<String, PhoneWay> _parseWays(Object? raw) {
  if (raw == null) {
    return const {'default': PhoneWay(name: 'default')};
  }
  if (raw is! Map<String, Object?> || raw.isEmpty) {
    throw const FormatException('ways must be a non-empty object');
  }
  final ways = <String, PhoneWay>{};
  for (final entry in raw.entries) {
    final name = entry.key;
    final value = entry.value;
    if (value is! Map<String, Object?>) {
      throw FormatException('ways.$name must be an object');
    }
    final rawProps = value['properties'];
    final props = <String, String>{};
    if (rawProps != null) {
      if (rawProps is! Map<String, Object?>) {
        throw FormatException('ways.$name.properties must be an object');
      }
      for (final prop in rawProps.entries) {
        if (!_strictName.hasMatch(prop.key)) {
          throw FormatException(
            'ways.$name.properties.${prop.key} may contain only letters, '
            'digits, dots and underscores',
          );
        }
        if (prop.value is! String) {
          throw FormatException(
            'ways.$name.properties.${prop.key} must be a string',
          );
        }
        props[prop.key] = prop.value as String;
      }
    }
    final rawApk = value['apk'];
    String? apk;
    if (rawApk != null) {
      if (rawApk is! String || rawApk.trim().isEmpty) {
        throw FormatException('ways.$name.apk must be a non-empty string');
      }
      apk = rawApk.trim();
    }
    ways[name] = PhoneWay(name: name, properties: props, apk: apk);
  }
  // A way without one would run whatever the way before it had installed.
  final withApk = ways.values.where((way) => way.apk != null).length;
  if (withApk != 0 && withApk != ways.length) {
    throw const FormatException('ways: give all of them an apk, or none');
  }
  return ways;
}

List<PhoneStep> _parseSteps(Object? raw) {
  if (raw is! List<Object?> || raw.isEmpty) {
    throw const FormatException('steps must be a non-empty list');
  }
  final steps = <PhoneStep>[];
  for (var i = 0; i < raw.length; i += 1) {
    final item = raw[i];
    final path = 'steps[$i]';
    if (item is! Map<String, Object?>) {
      throw FormatException('$path must be an object');
    }
    final hasTap = item.containsKey('tap');
    final hasSwipe = item.containsKey('swipe');
    final hasBack = item.containsKey('back');
    final actions = (hasTap ? 1 : 0) + (hasSwipe ? 1 : 0) + (hasBack ? 1 : 0);
    if (actions > 1) {
      throw FormatException(
        '$path must have at most one of tap, swipe, or back',
      );
    }

    final rawName = item['name'];
    String? name;
    if (rawName != null) {
      if (rawName is! String || rawName.trim().isEmpty) {
        throw FormatException('$path.name must be a non-empty string');
      }
      name = rawName.trim();
    }

    final rawWait = item['wait'];
    final waitMs = rawWait == null ? 0 : _nonNegativeInt(rawWait, '$path.wait');

    if (hasTap) {
      final coords = _shares(item['tap'], 2, '$path.tap');
      steps.add(
        TapStep(name: name, x: coords[0], y: coords[1], waitMs: waitMs),
      );
    } else if (hasSwipe) {
      final coords = _shares(item['swipe'], 4, '$path.swipe');
      final rawMs = item['ms'];
      final durationMs = rawMs == null ? 300 : _positiveInt(rawMs, '$path.ms');
      steps.add(
        SwipeStep(
          name: name,
          x1: coords[0],
          y1: coords[1],
          x2: coords[2],
          y2: coords[3],
          durationMs: durationMs,
          waitMs: waitMs,
        ),
      );
    } else if (hasBack) {
      if (item['back'] != true) {
        throw FormatException('$path.back must be true');
      }
      steps.add(BackStep(name: name, waitMs: waitMs));
    } else {
      if (rawWait == null) {
        throw FormatException('$path must have tap, swipe, back, or wait');
      }
      steps.add(WaitStep(name: name, waitMs: waitMs));
    }
  }
  return steps;
}

List<double> _shares(Object? raw, int count, String path) {
  final word = count == 2 ? 'two' : 'four';
  if (raw is! List<Object?> || raw.length != count) {
    throw FormatException('$path must be $word numbers from 0 to 1');
  }
  final out = <double>[];
  for (final item in raw) {
    if (item is! num || !item.isFinite || item < 0 || item > 1) {
      throw FormatException('$path must be $word numbers from 0 to 1');
    }
    out.add(item.toDouble());
  }
  return out;
}

int _nonNegativeInt(Object? raw, String path) {
  if (raw is! int || raw < 0) {
    throw FormatException('$path must be a whole number 0 or above');
  }
  return raw;
}

int _positiveInt(Object? raw, String path) {
  if (raw is! int || raw <= 0) {
    throw FormatException('$path must be a whole number above 0');
  }
  return raw;
}
