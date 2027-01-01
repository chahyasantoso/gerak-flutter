import 'dart:convert';
import 'dart:io';

import 'adb_phone.dart';
import 'phone.dart';
import 'phone_format.dart';
import 'phone_runner.dart';
import 'phone_script.dart';
import 'phone_summary.dart';
import 'process_runner.dart';

/// How to use the command, for `--help` and after a mistake.
const phoneUsage = '''usage: dart run gerak_flutter:phone <phone.json> [options]
  Starts an installed Android app, taps through it, reads FRAMES JSON lines, and prints a table.
  --starts <n>      how often each way is started (default: 3)
  --rounds <n>      how often the steps run in one start (default: 1)
  --device <serial> phone serial when more than one is connected
  --way <name>      run only this way (may be repeated)
  --json <file>     save all runs as JSON data
  --slow            also print a table of slow frames
  --dry-run         print what would run, without touching a phone
  Exit code: 0 done, 2 could not run or stopped early.''';

/// Runs `dart run gerak_flutter:phone`. Pure Dart; touches no Flutter library.
Future<int> phoneCommand(
  List<String> args, {
  required StringSink out,
  required StringSink err,
  ProcessRunner? processRunner,
  Future<void> Function(Duration)? delay,
  bool Function()? isCancelled,
}) async {
  if (args.contains('--help')) {
    out.writeln(phoneUsage);
    return 0;
  }
  final _ParsedPhoneArgs parsed;
  try {
    parsed = _ParsedPhoneArgs.parse(args);
  } on FormatException catch (error) {
    err
      ..writeln('gerak phone: ${error.message}')
      ..writeln(phoneUsage);
    return 2;
  }

  try {
    final script = _loadScript(parsed.scriptPath);
    final ways = _pickWays(script, parsed.ways);
    if (parsed.dryRun) {
      _printDryRun(out, script, ways, parsed.starts, parsed.rounds);
      return 0;
    }

    final runner = processRunner ?? const SystemProcessRunner();
    final phone = await _choosePhone(runner, parsed.device, out);
    final size = await _checkPhone(phone, script.app, out);
    final session = await PhoneRunner(phone, delay: delay).run(
      size: size,
      script: script,
      ways: ways,
      starts: parsed.starts,
      rounds: parsed.rounds,
      onProgress: out.writeln,
      isCancelled: isCancelled,
    );
    _writeOutput(session, parsed, out);
    return session.interrupted ? 2 : 0;
  } on PhoneException catch (error) {
    err.writeln('gerak phone: ${error.message}');
    return 2;
  } on ProcessException catch (error) {
    err.writeln(
      'gerak phone: could not run ${error.executable}: ${error.message} '
      "(it comes with Android's platform-tools; is their folder on the PATH?)",
    );
    return 2;
  }
}

PhoneScript _loadScript(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw PhoneException('no file at $path');
  }
  try {
    return parsePhoneScript(file.readAsStringSync());
  } on FormatException catch (error) {
    throw PhoneException('$path: ${error.message}');
  }
}

List<PhoneWay> _pickWays(PhoneScript script, List<String> requested) {
  if (requested.isEmpty) return script.ways.values.toList();
  return [
    for (final name in requested)
      script.ways[name] ??
          (throw PhoneException(
            'unknown --way "$name" '
            '(available: ${script.ways.keys.join(', ')})',
          )),
  ];
}

Future<Phone> _choosePhone(
  ProcessRunner runner,
  String? requestedDevice,
  StringSink out,
) async {
  final devices = await listAdbDevices(runner);
  final String serial;
  if (requestedDevice != null) {
    if (!devices.contains(requestedDevice)) {
      throw PhoneException('device "$requestedDevice" is not connected');
    }
    serial = requestedDevice;
  } else if (devices.isEmpty) {
    throw const PhoneException('no Android phone connected');
  } else if (devices.length > 1) {
    throw PhoneException(
      '${devices.length} phones connected (${devices.join(', ')}); '
      'pick one with --device <serial>',
    );
  } else {
    serial = devices.single;
  }
  out.writeln('device: $serial');
  return AdbPhone(runner, serial: serial);
}

Future<ScreenSize> _checkPhone(Phone phone, String app, StringSink out) async {
  if (!await phone.isAppInstalled(app)) {
    throw PhoneException('$app is not installed on ${phone.serial}');
  }
  out.writeln('app: $app is installed');

  final screen = await phone.screenState();
  if (!screen.screenOn || !screen.unlocked) {
    throw const PhoneException(
      'screen must be on and unlocked before measuring',
    );
  }
  out.writeln('screen: on and unlocked');
  if (screen.mirrored) {
    out.writeln(
      'warning: the phone draws a second screen (is it mirrored?). That makes frames late: '
      'close it, also on the phone (adb shell ps -A | grep scrcpy)',
    );
  }

  if (!await phone.doNotDisturb()) {
    throw const PhoneException(
      'Do Not Disturb is off; switch Do Not Disturb on before measuring',
    );
  }
  out.writeln('do not disturb: on');

  final battery = await phone.batteryState();
  final temp = battery.batteryCelsius == null
      ? 'temp unknown'
      : '${battery.batteryCelsius!.toStringAsFixed(1)} C';
  out.writeln(
    'battery: ${battery.charging ? 'charging' : 'not charging'}, $temp',
  );

  final scale = await phone.animationScale();
  if (scale == 0) {
    out.writeln('note: Android animation scale is 0');
  }

  return phone.screenSize();
}

void _writeOutput(
  PhoneSession session,
  _ParsedPhoneArgs parsed,
  StringSink out,
) {
  if (parsed.jsonPath != null) {
    File(parsed.jsonPath!).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(session.toJson())}\n',
    );
  }
  final summary = summarizeSession(session);
  out.writeln();
  out.writeln(formatSummary(summary, showSlow: parsed.slow));
}

void _printDryRun(
  StringSink out,
  PhoneScript script,
  List<PhoneWay> ways,
  int starts,
  int rounds,
) {
  out.writeln('Dry run for ${script.app}/${script.activity}');
  out.writeln(
    'Order ($starts starts x ${ways.length} ways, $rounds round(s) each, '
    'settle ${script.settleMs}ms):',
  );
  for (var s = 0; s < starts; s += 1) {
    for (final way in ways) {
      final extras = <String>[
        if (way.apk != null) 'apk: ${way.apk}',
        if (way.properties.isNotEmpty)
          'properties: ${way.properties.entries.map((e) => '${e.key}=${e.value}').join(', ')}',
      ];
      final suffix = extras.isEmpty ? '' : ' (${extras.join('; ')})';
      out.writeln('  start ${s + 1}/$starts: ${way.name}$suffix');
    }
  }
  out.writeln('Steps per round:');
  for (var i = 0; i < script.steps.length; i += 1) {
    out.writeln('  ${i + 1}. ${script.steps[i].describe()}');
  }
}

final class _ParsedPhoneArgs {
  final String scriptPath;
  final int starts;
  final int rounds;
  final String? device;
  final List<String> ways;
  final String? jsonPath;
  final bool slow;
  final bool dryRun;

  const _ParsedPhoneArgs({
    required this.scriptPath,
    required this.starts,
    required this.rounds,
    required this.device,
    required this.ways,
    required this.jsonPath,
    required this.slow,
    required this.dryRun,
  });

  factory _ParsedPhoneArgs.parse(List<String> args) {
    final words = <String>[];
    var starts = 3;
    var rounds = 1;
    String? device;
    final ways = <String>[];
    String? jsonPath;
    var slow = false;
    var dryRun = false;

    String nextValue(int i, String flag) {
      if (i + 1 >= args.length || args[i + 1].startsWith('--')) {
        throw FormatException('$flag needs a value');
      }
      return args[i + 1];
    }

    int parsePositive(String raw, String flag) {
      final value = int.tryParse(raw);
      if (value == null || value < 1) {
        throw FormatException('$flag must be a whole number 1 or above');
      }
      return value;
    }

    for (var i = 0; i < args.length; i += 1) {
      final arg = args[i];
      if (!arg.startsWith('--')) {
        words.add(arg);
        continue;
      }
      switch (arg) {
        case '--slow':
          slow = true;
        case '--dry-run':
          dryRun = true;
        case '--starts':
          starts = parsePositive(nextValue(i, arg), arg);
          i += 1;
        case '--rounds':
          rounds = parsePositive(nextValue(i, arg), arg);
          i += 1;
        case '--device':
          device = nextValue(i, arg);
          i += 1;
        case '--way':
          ways.add(nextValue(i, arg));
          i += 1;
        case '--json':
          jsonPath = nextValue(i, arg);
          i += 1;
        default:
          throw FormatException('unknown flag $arg');
      }
    }

    if (words.length != 1) {
      throw const FormatException('give one phone.json file');
    }
    return _ParsedPhoneArgs(
      scriptPath: words.single,
      starts: starts,
      rounds: rounds,
      device: device,
      ways: ways,
      jsonPath: jsonPath,
      slow: slow,
      dryRun: dryRun,
    );
  }
}
