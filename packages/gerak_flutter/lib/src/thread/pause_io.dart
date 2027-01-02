import 'dart:io' show sleep;

/// Pauses the calling thread for [time].
void pauseThread(Duration time) => sleep(time);
