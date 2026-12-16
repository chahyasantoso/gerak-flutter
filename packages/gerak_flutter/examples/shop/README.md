# Toy Box: a Christmas toy shop that moves

An example for gerak_flutter: a front-end-only toy shop for portrait phones, with widgets, canvases
and a real 3D shelf (flutter_scene) all moved by one gerak engine. The five toys and the shelf are
made in Blender (`tool/blender/`). Prices and the catalogue are made up.

## Run it

```
flutter run --enable-flutter-gpu
```

The 3D shelf needs Impeller with Flutter GPU. Without it the shop still runs, with a note where the
shelf would be.

## What moves

- The sign's letters drop in and swing like ornaments; a Santa hat lands on the "T".
- The cards and the shelf turn together: a swipe on either one turns the other (`scrollValue`).
- Each toy has its own move: the digger digs snow with a two-bone IK arm, the train runs its
  figure eight puffing smoke, the top spins and precesses, the rings fly round the post and stack
  back, the wind-up robot marches, jumps and reaches. Only the toy at the front plays; a tap on one
  either side brings it to the front.
- A tap on the tree shakes it, chases its lights and drops snow from its branches; a tap on the snow
  beside the digger digs there.

## Night and day

The shop has two looks, a Christmas night (dark mode) and a snowy winter day (light mode). It opens
in the phone's own setting and follows it; the sun/moon button switches it too.

The change is never instant. The app takes one picture of the screen as it is
(`RepaintBoundary.toImageSync`), changes the whole look under it at once, and the picture melts off
the screen from the top, as snow melts off a window: a rippling wet edge comes down, drips run ahead
of it, and a few drops are left behind. The picture is a node of the one gerak engine, and the melt
is a gerak move (`lib/src/motion/melt.dart`) over its edge and each drip, checked like every other
motion:

```
dart run gerak_flutter:check lib/src/motion/melt.dart tool/melt.json --name melting --text
```

With reduced motion the old look only fades out.

## Tests

```
flutter test
flutter test --enable-impeller --enable-flutter-gpu test/widget_test.dart
```

The first runs everything without the 3D view; the second draws the shelf and writes contact
sheets to `build/sheets/`. Each motion file has its own `tool/<file>.json` for
`gerak_flutter:check`.
