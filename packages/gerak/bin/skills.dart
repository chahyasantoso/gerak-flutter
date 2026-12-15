import 'dart:io';

import 'package:gerak/cli.dart';

Future<void> main(List<String> args) async {
  exitCode = await skillsCommand(args, out: stdout, err: stderr);
}
