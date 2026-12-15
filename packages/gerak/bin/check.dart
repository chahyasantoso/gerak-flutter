import 'dart:io';

import 'package:gerak/cli.dart';

Future<void> main(List<String> args) async {
  exitCode = await checkCommand(args, out: stdout, err: stderr);
}
