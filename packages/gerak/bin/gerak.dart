import 'dart:io';

import 'package:gerak/cli.dart';

const _usage =
    '''usage: dart run gerak <check | docs | skills> ...
$checkUsage

$docsUsage

$skillsUsage''';

Future<void> main(List<String> args) async {
  final [command, ...rest] = args.isEmpty ? ['help'] : args;
  exitCode = switch (command) {
    'check' => await checkCommand(rest, out: stdout, err: stderr),
    'docs' => await docsCommand(rest, out: stdout, err: stderr),
    'skills' => await skillsCommand(rest, out: stdout, err: stderr),
    _ => () {
      stderr.writeln(_usage);
      return 2;
    }(),
  };
}
