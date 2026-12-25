# Motion artwork

Artwork for a workout, like the moving cover of a song, but played by gerak instead of a video: each exercise has a scene
that reacts to its reps, and one ball and one line are carried from scene to scene.

| Scene | What moves | What the line is |
| --- | --- | --- |
| Squat | The ball is a weight that sinks a stack of slabs and is driven up | The floor |
| Rest | Everything breathes, and the seconds count down on the ball | The ring that runs out |
| Row | The ball is pulled up against bands, which twang as it lets go | The middle band |

The demo plays by itself: five reps, a nine second rest, the next exercise, and round again. The big button counts a rep at
once, also in the middle of the last one, and the small one stops the demo from counting by itself.

## Where things are

- `lib/src/domain/workout.dart`: where the workout is, and what can happen in it.
- `lib/src/motion/`: the motion, in pure Dart, so `gerak:check` can run it.
  - `cast.dart`: the ball and the line, which outlive every scene, and the ground that spreads as a scene begins.
  - `squat_scene.dart`, `rest_scene.dart`, `row_scene.dart`: one scene each.
  - `artwork.dart`: changes scenes, and is all the app calls.
- `lib/src/ui/`: colours, grain, the painter for each kind of actor, the title and the buttons.

## Adding an exercise

1. Add it to `Exercise`. The compiler then points at every place that must know it.
2. Write a scene that implements `ExerciseScene`: move the ball and the line to their places, make the scene's own actors on
   its layer, and answer `rep` and `leave`. A scene takes the ball over from wherever it is, so it works after any other.
3. Give it a `Ground` with its colours, and a drawing for each new `Actor`.

## Run

```sh
flutter pub get
flutter run -d chrome
dart run gerak:check lib/src/motion/artwork.dart test/artwork_check.json --name artwork --text
tool/build_site.sh <output folder>   # static files that ask no other host for anything
```

The lettering is [Unbounded](https://github.com/googlefonts/unbounded), under the SIL Open Font License in `assets/fonts/OFL.txt`.
