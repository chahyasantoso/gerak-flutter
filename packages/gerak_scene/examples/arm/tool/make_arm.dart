// Writes assets/arm.glb, the skinned arm the example loads.
//
//   dart run tool/make_arm.dart
//
// The arm lies along +x at rest, in three bones chained from the shoulder at the origin:
// `upper` (2.0 long), `lower` (1.6) and `hand` (0.6). Each bone's rest turn is zero, so a joint's
// local turn about z is its rig angle minus its parent's. The skin is one tapered tube with soft
// weights across the elbow and the wrist, and a flat paddle for a hand.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Where each bone starts along x, and its length.
const bones = [('upper', 0.0, 2.0), ('lower', 2.0, 1.6), ('hand', 3.6, 0.6)];

const _segments = 28;

void main(List<String> args) {
  final out = args.isEmpty ? 'assets/arm.glb' : args.first;
  File(out)
    ..createSync(recursive: true)
    ..writeAsBytesSync(buildArmGlb());
  stdout.writeln('wrote $out');
}

/// The tube's half sizes at [x]: (height, depth). Rounded ends, swollen joints, a flat hand.
(double, double) _radiusAt(double x) {
  const start = -0.3;
  const end = 4.25;
  double cap(double d, double r) =>
      d >= r ? 1 : math.sqrt(1 - math.pow(1 - d / r, 2));
  double bump(double at, double width) {
    final d = (x - at) / width;
    return math.exp(-d * d);
  }

  final ends = math.min(cap(x - start, 0.3), cap(end - x, 0.25));
  final taper = 0.27 - 0.025 * x;
  final r =
      taper +
      0.08 * bump(0, 0.35) +
      0.06 * bump(2.0, 0.22) +
      0.03 * bump(3.6, 0.15);
  if (x <= 3.65) return (r * ends, r * ends);
  // The hand: as tall as the wrist, then wider and flatter.
  final u = ((x - 3.65) / 0.6).clamp(0.0, 1.0);
  return (r * (1 - 0.45 * u) * ends, r * (1 + 0.7 * u) * ends);
}

/// Smooth weights for the bones at [x]: up to two (joint, weight) pairs.
List<(int, double)> _weightsAt(double x) {
  double blend(double at, double width) {
    final t = ((x - (at - width)) / (2 * width)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  if (x < 2.8) {
    final w = blend(2.0, 0.22);
    return [(0, 1 - w), (1, w)];
  }
  final w = blend(3.6, 0.12);
  return [(1, 1 - w), (2, w)];
}

Uint8List buildArmGlb() {
  final positions = <double>[];
  final joints = <int>[];
  final weights = <double>[];
  final indices = <int>[];

  final xs = <double>[];
  for (var x = -0.3; x <= 4.25 + 1e-9; x += 0.05) {
    xs.add(x);
  }
  for (final x in xs) {
    final (h, d) = _radiusAt(x);
    final ws = _weightsAt(x);
    for (var s = 0; s < _segments; s++) {
      final a = 2 * math.pi * s / _segments;
      positions.addAll([x, h * math.cos(a), d * math.sin(a)]);
      joints.addAll([ws[0].$1, ws[1].$1, 0, 0]);
      weights.addAll([ws[0].$2, ws[1].$2, 0, 0]);
    }
  }
  for (var i = 0; i < xs.length - 1; i++) {
    for (var s = 0; s < _segments; s++) {
      final a = i * _segments + s;
      final b = i * _segments + (s + 1) % _segments;
      final c = a + _segments;
      final e = b + _segments;
      // Wound counter-clockwise seen from outside.
      indices.addAll([a, e, c, a, b, e]);
    }
  }
  final normals = _vertexNormals(positions, indices);

  final bin = BytesBuilder();
  final views = <Map<String, Object>>[];
  final accessors = <Map<String, Object>>[];

  int addView(Uint8List bytes, {int? target}) {
    while (bin.length % 4 != 0) {
      bin.addByte(0);
    }
    views.add({
      'buffer': 0,
      'byteOffset': bin.length,
      'byteLength': bytes.length,
      'target': ?target,
    });
    bin.add(bytes);
    return views.length - 1;
  }

  int addAccessor(
    Uint8List bytes,
    int componentType,
    int count,
    String type, {
    int? target,
    List<double>? min,
    List<double>? max,
  }) {
    accessors.add({
      'bufferView': addView(bytes, target: target),
      'componentType': componentType,
      'count': count,
      'type': type,
      'min': ?min,
      'max': ?max,
    });
    return accessors.length - 1;
  }

  const float = 5126, ubyte = 5121, ushort = 5123;
  const array = 34962, elements = 34963;
  final count = positions.length ~/ 3;
  final (lo, hi) = _bounds(positions);
  final position = addAccessor(
    _floats(positions),
    float,
    count,
    'VEC3',
    target: array,
    min: lo,
    max: hi,
  );
  final normal = addAccessor(
    _floats(normals),
    float,
    count,
    'VEC3',
    target: array,
  );
  final joint = addAccessor(
    Uint8List.fromList(joints),
    ubyte,
    count,
    'VEC4',
    target: array,
  );
  final weight = addAccessor(
    _floats(weights),
    float,
    count,
    'VEC4',
    target: array,
  );
  final index = addAccessor(
    Uint16List.fromList(indices).buffer.asUint8List(),
    ushort,
    indices.length,
    'SCALAR',
    target: elements,
  );
  final inverseBind = <double>[];
  for (final (_, start, _) in bones) {
    // Column-major translation by -start along x.
    inverseBind.addAll([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -start, 0, 0, 1]);
  }
  final ibm = addAccessor(_floats(inverseBind), float, bones.length, 'MAT4');

  final gltf = {
    'asset': {'version': '2.0', 'generator': 'gerak tool/make_arm.dart'},
    'scene': 0,
    'scenes': [
      {
        'nodes': [0],
      },
    ],
    'nodes': [
      {
        'name': 'arm',
        'children': [1, 4],
      },
      {
        'name': 'upper',
        'children': [2],
      },
      {
        'name': 'lower',
        'translation': [2.0, 0.0, 0.0],
        'children': [3],
      },
      {
        'name': 'hand',
        'translation': [1.6, 0.0, 0.0],
      },
      {'name': 'arm skin', 'mesh': 0, 'skin': 0},
    ],
    'skins': [
      {
        'name': 'arm',
        'joints': [1, 2, 3],
        'inverseBindMatrices': ibm,
        'skeleton': 1,
      },
    ],
    'meshes': [
      {
        'name': 'arm',
        'primitives': [
          {
            'attributes': {
              'POSITION': position,
              'NORMAL': normal,
              'JOINTS_0': joint,
              'WEIGHTS_0': weight,
            },
            'indices': index,
            'material': 0,
          },
        ],
      },
    ],
    'materials': [
      {
        'name': 'arm',
        'pbrMetallicRoughness': {
          'baseColorFactor': [0.93, 0.62, 0.36, 1.0],
          'metallicFactor': 0.1,
          'roughnessFactor': 0.55,
        },
      },
    ],
    'accessors': accessors,
    'bufferViews': views,
    'buffers': [
      {'byteLength': _padded(bin.length)},
    ],
  };
  return _glb(utf8.encode(jsonEncode(gltf)), bin.takeBytes());
}

List<double> _vertexNormals(List<double> p, List<int> idx) {
  final n = List<double>.filled(p.length, 0);
  for (var i = 0; i < idx.length; i += 3) {
    final a = idx[i] * 3, b = idx[i + 1] * 3, c = idx[i + 2] * 3;
    final ux = p[b] - p[a], uy = p[b + 1] - p[a + 1], uz = p[b + 2] - p[a + 2];
    final vx = p[c] - p[a], vy = p[c + 1] - p[a + 1], vz = p[c + 2] - p[a + 2];
    final nx = uy * vz - uz * vy,
        ny = uz * vx - ux * vz,
        nz = ux * vy - uy * vx;
    for (final k in [a, b, c]) {
      n[k] += nx;
      n[k + 1] += ny;
      n[k + 2] += nz;
    }
  }
  for (var i = 0; i < n.length; i += 3) {
    var len = math.sqrt(
      n[i] * n[i] + n[i + 1] * n[i + 1] + n[i + 2] * n[i + 2],
    );
    if (len == 0) {
      // A ring shrunk to a point at an end: face along the arm.
      n[i] = p[i] < 2 ? -1 : 1;
      len = 1;
    }
    n[i] /= len;
    n[i + 1] /= len;
    n[i + 2] /= len;
  }
  return n;
}

(List<double>, List<double>) _bounds(List<double> p) {
  final lo = [double.infinity, double.infinity, double.infinity];
  final hi = [-double.infinity, -double.infinity, -double.infinity];
  for (var i = 0; i < p.length; i++) {
    lo[i % 3] = math.min(lo[i % 3], p[i]);
    hi[i % 3] = math.max(hi[i % 3], p[i]);
  }
  return (lo, hi);
}

Uint8List _floats(List<double> values) =>
    Float32List.fromList(values).buffer.asUint8List();

int _padded(int n) => (n + 3) & ~3;

Uint8List _glb(List<int> json, Uint8List bin) {
  final jsonLength = _padded(json.length);
  final binLength = _padded(bin.length);
  final total = 12 + 8 + jsonLength + 8 + binLength;
  final out = ByteData(total);
  out
    ..setUint32(0, 0x46546C67, Endian.little) // glTF
    ..setUint32(4, 2, Endian.little)
    ..setUint32(8, total, Endian.little)
    ..setUint32(12, jsonLength, Endian.little)
    ..setUint32(16, 0x4E4F534A, Endian.little); // JSON
  final bytes = out.buffer.asUint8List();
  bytes.setRange(20, 20 + json.length, json);
  for (var i = 20 + json.length; i < 20 + jsonLength; i++) {
    bytes[i] = 0x20;
  }
  final binAt = 20 + jsonLength;
  out
    ..setUint32(binAt, binLength, Endian.little)
    ..setUint32(binAt + 4, 0x004E4942, Endian.little); // BIN
  bytes.setRange(binAt + 8, binAt + 8 + bin.length, bin);
  return bytes;
}
