# blocks

Six lit blocks drawn with flutter_scene and moved by gerak through `SceneWriter`. They fall in,
the turntable sways, the layout buttons spring them between a ring, a tower and a wave, and
"Lift next" lifts one block and spins it on a lane of its own.

```sh
flutter run -d windows --enable-flutter-gpu
flutter test --enable-impeller --enable-flutter-gpu
```

The Windows, Linux, macOS and Android runners already switch Flutter GPU on, so a plain
`flutter run` works there too. The code is split like the other examples: `domain` holds the state
machine, `state` the ChangeNotifier controller given by provider, `motion` the gerak stage, and `ui`
the widgets.
