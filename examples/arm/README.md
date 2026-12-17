# arm

A skinned glTF arm whose joints follow a gerak rig. The rig's two-bone IK reaches the wrist for a
ball every frame, and its hand joint sways on the driver's `hand` key. The buttons spring the ball
to a spot (front, overhead, far, behind) or set it wandering, and the arm follows.

```sh
flutter run -d windows --enable-flutter-gpu
flutter test --enable-impeller --enable-flutter-gpu
```

The model, `assets/arm.glb`, is made by `dart run tool/make_arm.dart`: three bones along +x
(`upper`, `lower`, `hand`) and one tapered tube skinned to them. A test checks the asset matches
the tool. The Windows, Linux, macOS and Android runners already switch Flutter GPU on.

The code is split like the other examples: `domain` holds the state machine, `state` the
ChangeNotifier controller given by provider, `motion` the gerak stage, and `ui` the widgets.
