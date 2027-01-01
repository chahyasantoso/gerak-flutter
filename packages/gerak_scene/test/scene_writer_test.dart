import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

void expectVector(vm.Vector3 actual, vm.Vector3 expected) {
  expect(actual.x, closeTo(expected.x, 1e-5));
  expect(actual.y, closeTo(expected.y, 1e-5));
  expect(actual.z, closeTo(expected.z, 1e-5));
}

/// Where the node's rotation sends [v].
vm.Vector3 turned(Node node, vm.Vector3 v) =>
    node.rotation.asRotationMatrix().transformed(v.clone());

void main() {
  group('SceneWriter transforms', () {
    test('offsets position from the rest it found', () {
      final writer = SceneWriter();
      final node = Node(name: 'box')..position = vm.Vector3(1, 2, 3);
      writer.write(node, {'x': 0.5, 'y': -1, 'z': 2});
      expectVector(node.position, vm.Vector3(1.5, 1, 5));
      writer.write(node, {'x': 0});
      expectVector(node.position, vm.Vector3(1, 2, 3));
    });

    test('scales from rest with scale and each axis', () {
      final writer = SceneWriter();
      final node = Node()..scale = vm.Vector3(2, 2, 2);
      writer.write(node, {'scale': 1.5, 'scaleY': 2});
      expectVector(node.scale, vm.Vector3(3, 6, 3));
      writer.write(node, {});
      expectVector(node.scale, vm.Vector3(2, 2, 2));
    });

    test(
      'turns in degrees: rotateY about y, rotate about z, rotateX about x',
      () {
        final writer = SceneWriter();
        final node = Node();
        writer.write(node, {'rotateY': 90});
        expectVector(turned(node, vm.Vector3(1, 0, 0)), vm.Vector3(0, 0, -1));
        writer.write(node, {'rotate': 90});
        expectVector(turned(node, vm.Vector3(1, 0, 0)), vm.Vector3(0, 1, 0));
        writer.write(node, {'rotateX': 90});
        expectVector(turned(node, vm.Vector3(0, 1, 0)), vm.Vector3(0, 0, 1));
      },
    );

    test('applies Z-X-Y order, as the three.js writer does', () {
      final writer = SceneWriter();
      final node = Node();
      writer.write(node, {'rotate': 30, 'rotateX': 40, 'rotateY': 50});
      double r(double d) => d * math.pi / 180;
      final expected = vm.Matrix3.rotationZ(r(30))
        ..multiply(vm.Matrix3.rotationX(r(40)))
        ..multiply(vm.Matrix3.rotationY(r(50)));
      final v = vm.Vector3(0.3, -0.7, 0.2);
      expectVector(turned(node, v), expected.transformed(v));
    });

    test('turns on top of the rotation it found', () {
      final writer = SceneWriter();
      final rest = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi / 2);
      final node = Node()..rotation = rest;
      writer.write(node, {'rotate': 90});
      // Rest turn applied last: z-turn takes x to y, then the rest y-turn leaves y alone.
      expectVector(turned(node, vm.Vector3(1, 0, 0)), vm.Vector3(0, 1, 0));
      writer.write(node, {'rotate': 0});
      expectVector(turned(node, vm.Vector3(1, 0, 0)), vm.Vector3(0, 0, -1));
    });

    test('ignores keys that are not finite', () {
      final writer = SceneWriter();
      final node = Node()..position = vm.Vector3(1, 1, 1);
      writer.write(node, {'x': double.nan, 'scale': double.infinity});
      expectVector(node.position, vm.Vector3(1, 1, 1));
      expectVector(node.scale, vm.Vector3(1, 1, 1));
    });

    test('preserves rest on custom-only writes and restores after changes', () {
      var glow = 0.0;
      final writer = SceneWriter(custom: {'glow': (_, v) => glow = v});
      final restPos = vm.Vector3(1, 2, 3);
      final restRot = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi / 4);
      final restScale = vm.Vector3(1.5, 2, 0.5);
      final node = Node()
        ..position = restPos
        ..rotation = restRot
        ..scale = restScale;

      writer.write(node, {'glow': 0.8});
      expect(glow, 0.8);
      expectVector(node.position, restPos);
      expectVector(
        turned(node, vm.Vector3(1, 0, 0)),
        restRot.asRotationMatrix().transformed(vm.Vector3(1, 0, 0)),
      );
      expectVector(node.scale, restScale);

      writer.write(node, {'x': 2, 'rotateY': 90, 'scale': 2, 'glow': 0.4});
      expect(glow, 0.4);
      expectVector(node.position, vm.Vector3(3, 2, 3));
      expectVector(node.scale, vm.Vector3(3, 4, 1));

      writer.write(node, {});
      expect(glow, 0.8);
      expectVector(node.position, restPos);
      expectVector(
        turned(node, vm.Vector3(1, 0, 0)),
        restRot.asRotationMatrix().transformed(vm.Vector3(1, 0, 0)),
      );
      expectVector(node.scale, restScale);
    });
  });

  group('SceneWriter opacity', () {
    test('fades its own materials and gives them back', () {
      final writer = SceneWriter();
      final material = PhysicallyBasedMaterial()
        ..baseColorFactor = vm.Vector4(1, 0.5, 0.25, 0.8);
      final node = Node(
        mesh: Mesh(CuboidGeometry(vm.Vector3.all(1)), material),
      );
      writer.write(node, {'opacity': 0.5});
      expect(material.baseColorFactor.a, closeTo(0.4, 1e-5));
      expect(material.baseColorFactor.r, 1);
      expect(material.alphaMode, AlphaMode.blend);
      expect(writer.opacityOf(node), 0.5);
      writer.write(node, {'opacity': 1});
      expect(material.baseColorFactor.a, closeTo(0.8, 1e-5));
      expect(material.alphaMode, AlphaMode.opaque);
      writer.write(node, {'opacity': 0.2});
      writer.write(node, {});
      expect(material.baseColorFactor.a, closeTo(0.8, 1e-5));
      expect(material.alphaMode, AlphaMode.opaque);
      expect(writer.opacityOf(node), 1);
    });

    test('hides at 0 and shows again, keeping a hide the app made', () {
      final writer = SceneWriter();
      final node = Node();
      writer.write(node, {'opacity': 0});
      expect(node.visible, isFalse);
      writer.write(node, {'opacity': 0.3});
      expect(node.visible, isTrue);

      final hiddenByApp = Node()..visible = false;
      writer.write(hiddenByApp, {'opacity': 0});
      writer.write(hiddenByApp, {'opacity': 1});
      expect(hiddenByApp.visible, isFalse);
    });

    test('leaves a child it moves itself to that child’s own opacity', () {
      final writer = SceneWriter();
      final parentMaterial = UnlitMaterial()
        ..baseColorFactor = vm.Vector4(1, 1, 1, 1);
      final childMaterial = UnlitMaterial()
        ..baseColorFactor = vm.Vector4(1, 1, 1, 1);
      final child = Node(
        mesh: Mesh(CuboidGeometry(vm.Vector3.all(1)), childMaterial),
      );
      final parent = Node(
        mesh: Mesh(CuboidGeometry(vm.Vector3.all(1)), parentMaterial),
      )..add(child);
      writer.write(child, {'x': 1});
      writer.write(parent, {'opacity': 0.5});
      expect(parentMaterial.baseColorFactor.a, closeTo(0.5, 1e-5));
      expect(childMaterial.baseColorFactor.a, 1);
    });
  });

  group('SceneWriter visible', () {
    test(
      'hides at 0 or less without touching the materials, shows above 0',
      () {
        final writer = SceneWriter();
        final material = UnlitMaterial()
          ..baseColorFactor = vm.Vector4(1, 1, 1, 1);
        final node = Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3.all(1)), material),
        );
        writer.write(node, {'visible': 0});
        expect(node.visible, isFalse);
        expect(material.alphaMode, AlphaMode.opaque);
        expect(material.baseColorFactor.a, 1);
        writer.write(node, {'visible': -0.2});
        expect(node.visible, isFalse);
        writer.write(node, {'visible': 0.01});
        expect(node.visible, isTrue);
        writer.write(node, {'visible': 0});
        writer.write(node, {});
        expect(node.visible, isTrue);
      },
    );

    test('shows only when neither it nor opacity hides, keeping a hide the app made', () {
      final writer = SceneWriter();
      final node = Node();
      writer.write(node, {'visible': 0, 'opacity': 0});
      writer.write(node, {'visible': 1, 'opacity': 0});
      expect(node.visible, isFalse);
      writer.write(node, {'visible': 0, 'opacity': 1});
      expect(node.visible, isFalse);
      writer.write(node, {'visible': 1, 'opacity': 1});
      expect(node.visible, isTrue);

      final hiddenByApp = Node()..visible = false;
      writer.write(hiddenByApp, {'visible': 0});
      writer.write(hiddenByApp, {'visible': 1});
      expect(hiddenByApp.visible, isFalse);
    });

    test('a custom visible key takes it over', () {
      final seen = <double>[];
      final writer = SceneWriter(
        custom: {'visible': (node, value) => seen.add(value)},
      );
      final node = Node();
      writer.write(node, {'visible': 0});
      expect(node.visible, isTrue);
      expect(seen, [0]);
    });
  });

  group('SceneWriter places, customs and cuts', () {
    test('detach with keep holds the place for the next write', () {
      final writer = SceneWriter();
      final root = Node(name: 'root');
      final a = Node(name: 'a');
      final b = Node(name: 'b');
      final c = Node(name: 'c');
      root.addAll([a, b, c]);
      writer.write(b, {'y': 1});
      writer.detach(b, keep: true);
      expect(b.parent, isNull);
      expect(root.children.map((n) => n.name), ['a', 'b (kept place)', 'c']);
      writer.write(b, {'y': 2});
      expect(root.children, [a, b, c]);
      expect(b.position.y, 2);
    });

    test(
      'detach takes the node out and gives back its materials and visibility',
      () {
        final writer = SceneWriter();
        final material = UnlitMaterial()
          ..baseColorFactor = vm.Vector4(1, 1, 1, 1);
        final node = Node(
          mesh: Mesh(CuboidGeometry(vm.Vector3.all(1)), material),
        );
        final root = Node()..add(node);
        writer.write(node, {'opacity': 0});
        writer.detach(node);
        expect(root.children, isEmpty);
        expect(node.visible, isTrue);
        expect(material.baseColorFactor.a, 1);
        expect(writer.poseOf(node), isNull);
      },
    );

    test(
      'custom keys write their value and their first value when the key goes',
      () {
        final weights = <double>[];
        final writer = SceneWriter(
          custom: {'smile': (node, value) => weights.add(value)},
        );
        final node = Node();
        writer.write(node, {'smile': 0.2});
        writer.write(node, {'smile': 0.2});
        writer.write(node, {'smile': 0.7});
        writer.write(node, {});
        expect(weights, [0.2, 0.7, 0.2]);
      },
    );

    test('counts cuts, names nodes by first write and notifies once per dirty flush', () {
      final writer = SceneWriter();
      var notified = 0;
      writer.addListener(() => notified++);
      final a = Node(name: 'cube');
      final b = Node();
      writer.write(a, {});
      writer.write(b, {});
      writer.cut(a);
      expect(writer.cutsOf(a), 1);
      expect(writer.labelOf(a), 'cube#1');
      expect(writer.labelOf(b), 'node#2');
      expect(writer.written, [a, b]);
      writer.flush();
      writer.flush();
      expect(notified, 1);
    });

    test('dispose frees kept places, and a write after it throws', () {
      final writer = SceneWriter();
      final node = Node(name: 'n');
      final root = Node()..add(node);
      writer.write(node, {});
      writer.detach(node, keep: true);
      writer.dispose();
      expect(root.children, isEmpty);
      expect(() => writer.write(node, {}), throwsStateError);
    });
  });

  test('an engine runs gerak moves on scene nodes', () {
    final clock = ManualClock();
    final writer = SceneWriter();
    final engine = createEngine(clock: clock, writer: writer);
    final node = Node(name: 'box');
    final element = engine.element(node, {});
    element.run(
      easeTo,
      const EaseToParams(to: {'y': 2, 'rotateY': 180}, ms: 500),
    );
    for (var i = 0; i < 40; i++) {
      clock.step(1000 / 60);
    }
    expect(node.position.y, closeTo(2, 1e-5));
    expectVector(turned(node, vm.Vector3(1, 0, 0)), vm.Vector3(-1, 0, 0));
    element.run(springTo, const SpringToParams(to: {'y': 0}));
    for (var i = 0; i < 300; i++) {
      clock.step(1000 / 60);
    }
    expect(node.position.y, closeTo(0, 1e-3));
  });
}
