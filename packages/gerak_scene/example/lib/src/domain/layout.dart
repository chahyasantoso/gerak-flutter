import 'dart:math' as math;

import 'package:gerak/gerak.dart';

/// The shapes the blocks arrange themselves in.
enum Layout {
  ring('Ring'),
  tower('Tower'),
  wave('Wave');

  final String label;
  const Layout(this.label);
}

/// Where block [index] of [count] sits in [layout], as a gerak pose in scene units and degrees.
/// y points up. Pure, so the machine, the motion and the tests agree on it.
Pose slotOf(Layout layout, int index, int count) {
  if (count < 1 || index < 0 || index >= count) {
    throw RangeError.index(index, List.filled(math.max(count, 0), 0), 'index');
  }
  final u = count == 1 ? 0.0 : index / (count - 1);
  return switch (layout) {
    Layout.ring => () {
      final angle = 2 * math.pi * index / count;
      return {
        'x': 2.2 * math.sin(angle),
        'y': 0.0,
        'z': -2.2 * math.cos(angle),
        'rotateX': 0.0,
        'rotateY': -angle * 180 / math.pi,
        'scale': 1.0,
      };
    }(),
    Layout.tower => {
      'x': 0.0,
      'y': -1.6 + index * 0.75,
      'z': 0.0,
      'rotateX': 0.0,
      'rotateY': index * -25.0,
      'scale': 1.0 - u * 0.25,
    },
    Layout.wave => {
      'x': -3.0 + u * 6.0,
      'y': 0.8 * math.sin(u * 2 * math.pi),
      'z': 0.0,
      'rotateX': -30 * math.cos(u * 2 * math.pi),
      'rotateY': 0.0,
      'scale': 0.85,
    },
  };
}

/// The lift a picked block gets on top of its slot.
const Pose lift = {'y': 0.7, 'scale': 1.3};

/// Where a picked block sits: its slot, raised and grown.
Pose pickedSlotOf(Layout layout, int index, int count) {
  final slot = slotOf(layout, index, count);
  return {
    ...slot,
    'y': slot['y']! + lift['y']!,
    'scale': slot['scale']! * lift['scale']!,
  };
}
