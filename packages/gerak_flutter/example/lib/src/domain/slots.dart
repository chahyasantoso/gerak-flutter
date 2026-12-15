import 'package:gerak_flutter/gerak_flutter.dart';

/// The distance between two cookie centres, in logical pixels.
const slotGap = 58.0;

/// Where cookie [index] of [count] sits, from the middle of the jar's floor: rows of three from the
/// floor up, each row centred.
Pose slot(int index, int count) {
  final row = index ~/ 3;
  final inRow = (count - row * 3).clamp(1, 3);
  final column = index % 3;
  return {'x': (column - (inRow - 1) / 2) * slotGap, 'y': -row * slotGap};
}
