import 'dart:io';

import 'package:gerak/cli.dart';

// The same command as `dart run gerak:docs`, for an app that depends on gerak_flutter alone.
Future<void> main(List<String> args) async {
  exitCode = await docsCommand(args, out: stdout, err: stderr);
}
