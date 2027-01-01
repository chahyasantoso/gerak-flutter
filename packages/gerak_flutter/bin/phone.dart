import 'dart:async';
import 'dart:io';

import 'package:gerak_flutter/src/phone/phone_command.dart';

Future<void> main(List<String> args) async {
  var cancelled = false;
  StreamSubscription<ProcessSignal>? sigint;
  try {
    sigint = ProcessSignal.sigint.watch().listen((_) {
      cancelled = true;
      stderr.writeln('gerak phone: stopping, restoring phone...');
    });
  } on SignalException {
    // Some environments do not support SIGINT watchers.
  }
  try {
    exitCode = await phoneCommand(
      args,
      out: stdout,
      err: stderr,
      isCancelled: () => cancelled,
    );
  } finally {
    await sigint?.cancel();
  }
}
