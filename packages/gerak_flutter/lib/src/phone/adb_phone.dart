import 'phone.dart';
import 'phone_script.dart';
import 'process_runner.dart';
import 'screen_times.dart';

/// Quotes [value] for a POSIX shell using single quotes.
String shellQuote(String value) => "'${value.replaceAll("'", r"'\''")}'";

/// Lists serial numbers of connected online Android devices via `adb devices`.
Future<List<String>> listAdbDevices(
  ProcessRunner runner, {
  String adb = 'adb',
}) async {
  final out = await runner.run(adb, const ['devices']);
  if (out.exitCode != 0) {
    final detail = out.stderr.trim().isNotEmpty
        ? out.stderr.trim()
        : out.stdout.trim();
    throw PhoneException('adb devices failed (${out.exitCode}): $detail');
  }
  final serials = <String>[];
  for (final line in _splitLines(out.stdout)) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('List of devices')) continue;
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[1] == 'device') {
      serials.add(parts[0]);
    }
  }
  return serials;
}

List<String> _splitLines(String text) =>
    text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');

/// A line of `logcat -v uid`: date and time, the user, and the rest from the process on.
final _userLine = RegExp(r'^(\S+ \S+) +(\S+) +(\d+ +\d+ .*)$');

/// [Phone] implementation for one device, backed by `adb` over a [ProcessRunner].
final class AdbPhone implements Phone {
  final ProcessRunner _runner;

  @override
  final String serial;

  /// Executable name or path for `adb`.
  final String adb;

  /// Creates an `adb`-backed controller for one phone [serial].
  const AdbPhone(this._runner, {required this.serial, this.adb = 'adb'});

  Future<ProcessOutput> _exec(
    List<String> args, {
    bool allowFailure = false,
  }) async {
    final result = await _runner.run(adb, ['-s', serial, ...args]);
    if (!allowFailure && result.exitCode != 0) {
      final detail = result.stderr.trim().isNotEmpty
          ? result.stderr.trim()
          : result.stdout.trim();
      throw PhoneException(
        'adb ${args.join(' ')} failed (${result.exitCode}): $detail',
      );
    }
    return result;
  }

  Future<ProcessOutput> _shell(String command, {bool allowFailure = false}) =>
      _exec(['shell', command], allowFailure: allowFailure);

  @override
  Future<bool> isAppInstalled(String app) async {
    final out = await _shell('pm path $app', allowFailure: true);
    return out.exitCode == 0 && out.stdout.contains('package:');
  }

  @override
  Future<ScreenSize> screenSize() async {
    final out = await _shell('wm size');
    final matches = RegExp(r'(\d+)x(\d+)').allMatches(out.stdout).toList();
    if (matches.isEmpty) {
      throw PhoneException('could not read screen size: ${out.stdout.trim()}');
    }
    // `wm size` prints Physical size first and Override size second; the last line counts.
    final last = matches.last;
    return ScreenSize(int.parse(last.group(1)!), int.parse(last.group(2)!));
  }

  @override
  Future<({bool screenOn, bool unlocked, bool mirrored})> screenState() async {
    final power = await _shell('dumpsys power');
    final screenOn =
        power.stdout.contains('mWakefulness=Awake') ||
        power.stdout.contains('Display Power: state=ON');

    final window = await _shell('dumpsys window');
    final locked =
        window.stdout.contains('mDreamingLockscreen=true') ||
        window.stdout.contains('isStatusBarKeyguard=true') ||
        window.stdout.contains('mShowingLockscreen=true');
    final screens = 'Display: mDisplayId='.allMatches(window.stdout).length;
    return (
      screenOn: screenOn,
      unlocked: screenOn && !locked,
      mirrored: screens > 1,
    );
  }

  @override
  Future<bool> doNotDisturb() async {
    final out = await _shell(
      'settings get global zen_mode',
      allowFailure: true,
    );
    final value = out.stdout.trim();
    return value.isNotEmpty && value != '0' && value != 'null';
  }

  @override
  Future<({bool charging, double? batteryCelsius})> batteryState() async {
    final out = await _shell('dumpsys battery');
    final charging =
        out.stdout.contains('AC powered: true') ||
        out.stdout.contains('USB powered: true') ||
        out.stdout.contains('Wireless powered: true');
    final tempMatch = RegExp(r'temperature:\s*(\d+)').firstMatch(out.stdout);
    final celsius = tempMatch == null
        ? null
        : int.parse(tempMatch.group(1)!) / 10.0;
    return (charging: charging, batteryCelsius: celsius);
  }

  @override
  Future<double?> animationScale() async {
    final out = await _shell(
      'settings get global animator_duration_scale',
      allowFailure: true,
    );
    return double.tryParse(out.stdout.trim());
  }

  @override
  Future<void> installApk(String apkPath) async {
    await _exec(['install', '-r', apkPath]);
  }

  @override
  Future<String> getProperty(String key) async {
    final out = await _shell('getprop $key', allowFailure: true);
    return out.stdout.trim();
  }

  @override
  Future<void> setProperty(String key, String value) async {
    await _shell('setprop $key ${shellQuote(value)}');
  }

  @override
  Future<void> stopApp(String app) async {
    await _shell('am force-stop $app');
  }

  @override
  Future<void> clearLog() async {
    await _exec(['logcat', '-c']);
  }

  @override
  Future<void> startApp(String app, String activity) async {
    await _shell('am start -W -n $app/$activity');
  }

  @override
  Future<StepResult> step(
    String app,
    PhoneStep step,
    ScreenSize size, {
    String? layer,
  }) async {
    final action = switch (step) {
      TapStep(:final x, :final y) => 'input tap ${size.x(x)} ${size.y(y)}',
      SwipeStep(
        :final x1,
        :final y1,
        :final x2,
        :final y2,
        :final durationMs,
      ) =>
        'input swipe ${size.x(x1)} ${size.y(y1)} ${size.x(x2)} ${size.y(y2)} $durationMs',
      BackStep() => 'input keyevent 4',
      WaitStep() => ':',
    };
    final look = layer == null ? '' : '${_latencyOf(layer)}; ';
    // All in one shell command, so nothing can come in front between looking and touching. Screen 0
    // is the one that is touched; a mirrored phone has a second one, which may be listed first.
    final cmd =
        'zen=\$(settings get global zen_mode 2>/dev/null); '
        'case "\$zen" in 0|""|null) echo GERAK_DND_OFF; exit 0 ;; esac; '
        'fg=\$(dumpsys window 2>/dev/null | '
        'sed -n "/Display: mDisplayId=0/,/mCurrentFocus=/p" | grep -m1 mCurrentFocus); '
        'case "\$fg" in *"$app/"*) $look$action; echo GERAK_OK ;; '
        '*) echo "GERAK_LEFT:\$fg" ;; esac';
    final out = await _shell(cmd);
    for (final line in _splitLines(out.stdout)) {
      final trimmed = line.trim();
      if (trimmed == 'GERAK_OK') {
        return StepOk(shownBefore: parseLatency(out.stdout).times.lastOrNull);
      }
      if (trimmed == 'GERAK_DND_OFF') return const StepDndOff();
      if (trimmed.startsWith('GERAK_LEFT:')) {
        return StepLeftApp(trimmed.substring('GERAK_LEFT:'.length).trim());
      }
    }
    return StepLeftApp(out.stdout.trim());
  }

  /// The command that tells when the last pictures of [layer] came on the screen.
  static String _latencyOf(String layer) =>
      'dumpsys SurfaceFlinger --latency ${shellQuote(layer)}';

  @override
  Future<String?> pictureLayer(String app) async {
    final listOut = await _shell(
      'dumpsys SurfaceFlinger --list',
      allowFailure: true,
    );
    final candidates = parseAppLayers(listOut.stdout, app);
    String? bestLayer;
    var bestCount = 0;
    for (final layer in candidates) {
      final shown = await shownPictures(layer);
      if (shown.times.length > bestCount) {
        bestCount = shown.times.length;
        bestLayer = layer;
      }
    }
    return bestLayer;
  }

  @override
  Future<ShownPictures> shownPictures(String layer) async {
    final out = await _shell(_latencyOf(layer), allowFailure: true);
    return parseLatency(out.stdout);
  }

  @override
  Future<List<String>> readLog(String app) async {
    final user = await _userOf(app);
    final out = await _exec([
      'logcat',
      '-d',
      ...['-v', 'uid'],
      ...['-s', 'flutter:V', 'AndroidRuntime:E'],
    ]);
    return [
      for (final line in _splitLines(out.stdout))
        if (_userLine.firstMatch(line) case final match?
            when match.group(2) == user)
          '${match.group(1)} ${match.group(3)}',
    ];
  }

  /// The number Android gave [app]. Each app is a user of its own, also after a crash and a restart.
  Future<String> _userOf(String app) async {
    final out = await _shell('pm list packages -U $app');
    for (final line in _splitLines(out.stdout)) {
      final [name, ...rest] = line.trim().split(' uid:');
      if (name == 'package:$app' && rest.isNotEmpty) return rest.first;
    }
    throw PhoneException('could not read the user id of $app');
  }
}
