# Why gerak_flutter, and when plain Flutter is enough

Plain Flutter can draw every move gerak_flutter draws. What gerak changes is how much you write to
get there, where that code lives, and whether you can check the motion without watching it. This
page compares the two using [Playlift](https://github.com/chahyasantoso/playlift), a workout app
built with gerak_flutter: a 3D cover drum, a spinning weight plate, a cover that flies between
screens, a rigged creature called Moko, a helix queue and a rest ring.

The numbers below come from Playlift's code and from a plain Flutter sketch of one of its pieces.
The sketch was written for this page and has not been compiled, so treat its line count as close,
not exact.

## The short version

- **Composed and interrupted moves are where gerak saves the most.** A move that starts from
  wherever the thing is, keeps its speed, and adds on top of another move is one `run` call. By
  hand it is a controller, a simulation and some bookkeeping per key.
- **Plain pose math costs the same either way.** A curve, a path or a "where is the cover at
  60%" function is the same Dart in both. Much of Playlift's motion code is this kind of math.
- **A simple one-off animation is no shorter in gerak.** A timer that drains, a caret that blinks
  or a button that cross-fades is fine as an `AnimationController` or `AnimatedSwitcher`, and
  Playlift uses those for exactly that.
- **Some things Flutter doesn't have at all:** a joint rig with two-bone IK, painting 3D children
  back to front, and tests that check motion rather than still frames.
- **The checks are the biggest difference.** Every Playlift screen has a scene check and a reel
  render in `flutter test`, which is how its motion was built and verified without someone
  watching each change on a phone.

## One piece, both ways: the weight plate

Now playing shows a weight plate leaning back in depth. Its face spins up while a set plays and
slows to a stop on rest. Each counted rep makes it dip and spring back, and quick taps must not
pile up into one big lurch. The next exercise flips it over through 180 degrees, and the dip can
land in the middle of a flip. With reduced motion, none of it bounces.

With gerak (from `lib/src/motion/plate_motion.dart`, shortened):

```dart
final plate = engine.element(scene.node('plate'), const {
  'rotateX': plateTilt,
  'rotateY': 0,
  'scale': 1,
})..lane('bump', mode: LaneMode.add, order: 1); // the dip adds on top of the flip

'bump': () {
  final now = engine.time().current;
  if (calm || now - bumped < _bumpGapMs) return;
  bumped = now;
  plate.run(
    kick,
    const KickParams(speed: {'rotateX': 140, 'scale': -0.9}, stiffness: 520, damping: 17),
    lane: 'bump',
  );
},
'flip': () {
  side += 180;
  plate.run(keyframes, KeyframesParams(stops: [
    Keyframe(at: flipMs * 0.45, to: {'rotateY': side - 70, 'scale': 0.9, 'rotateX': 28},
        ease: Eases.cubicIn),
    Keyframe(at: flipMs, to: {'rotateY': side, 'scale': 1, 'rotateX': plateTilt},
        ease: backEase(amount: 1.4, direction: EaseDirection.outward)),
  ]));
},
```

and the widget is `Perspective(distance: 900, child: Moved(node: stage.node('plate'), ...))`.

In plain Flutter (the sketch, shortened):

```dart
class PlateMotion extends ChangeNotifier {
  PlateMotion(TickerProvider vsync)
    : _bumpTilt = AnimationController.unbounded(vsync: vsync),
      _bumpScale = AnimationController.unbounded(vsync: vsync),
      _flip = AnimationController(vsync: vsync, duration: const Duration(milliseconds: 640)) {
    for (final c in [_bumpTilt, _bumpScale, _flip]) {
      c.addListener(notifyListeners);
    }
  }

  // What the screen draws: the flip's pose with the dip added on top, key by key.
  double get tilt => _flipPose.tilt + _bumpTilt.value;
  double get scale => _flipPose.scale + _bumpScale.value;

  // The flip must start from wherever the plate is, so a flip during a flip stays smooth.
  PlatePose _from = (tilt: 16, turn: 0, scale: 1);
  PlatePose get _flipPose { /* two segments, each lerping three keys with its own curve */ }

  void flip() {
    _from = _flipPose;
    _side += 180;
    _flip.forward(from: 0);
  }

  void bump() {
    // ...the same gap check, on the frame's time...
    // Kick each key from where its spring is now, keeping its speed.
    _bumpTilt.animateWith(
        SpringSimulation(_kick, _bumpTilt.value, 0, _bumpTilt.velocity + 140));
    _bumpScale.animateWith(
        SpringSimulation(_kick, _bumpScale.value, 0, _bumpScale.velocity - 0.9));
  }

  // Plus: a Ticker for the spin that tracks its own angle and speed, a back-out Curve with an
  // adjustable overshoot, dispose for four controllers, and an AnimatedBuilder that builds the
  // Matrix4 from tilt, turn, scale and perspective.
}
```

| | gerak | plain Flutter |
| --- | --- | --- |
| Motion code for the plate | 59 lines | about 123 lines |
| Drawing it | 3 widgets (`Perspective`, two `Moved`) | an `AnimatedBuilder` building a `Matrix4`, about 12 lines |
| Spin math (ramp up, stop on a whole turn) | about 40 lines | about the same, plus tracking speed by hand |

Blank lines and comments aren't counted. The plain version is about twice as long, and the extra
lines are not hard, they are bookkeeping: one controller per key that springs, the flip's start
pose saved by hand, the dip added to the flip key by key, and four things to dispose. That
bookkeeping is also where bugs live. Forget to read the spring's current velocity and quick taps
make the plate jerk. Forget to save the start pose and a second flip snaps.

## Where gerak doesn't save much

- **The rest ring.** It drains evenly over the rest, can be lengthened mid-rest, and can be
  dragged forward. In Playlift that is about 58 lines on a gerak `Timeline`. One
  `AnimationController` with `forward(from:)` and a status listener does the same in about the
  same, or a little less.
- **The cover's flight between screens.** It follows one value, the route's own animation, and
  most of `trip_motion.dart` is pose math: the curved path, the spin, the square turning round.
  That math is the same in plain Flutter. Driving it is `run(onValue, coverAt, time: route)` in
  gerak and an `AnimatedBuilder` on the route's animation by hand, a few lines either way.
  Flutter's `Hero` couldn't do this flight on its own, but Playlift doesn't use `Hero`, and an
  overlay layer like the one it does use works the same without gerak.
- **Small moves on one widget.** The Play/Done button's face uses `AnimatedContainer` and
  `AnimatedSwitcher`, and the name field's caret uses a plain `AnimationController`. Nothing is
  gained by moving those to gerak, and gerak doesn't ask you to.

So for Playlift as a whole, doubling is too high. Its motion code is about 2,200 of its 9,800
lines, and only part of it is the plate's kind of motion. A fair guess, not a measurement, is that
it would grow by about half by hand, before adding a rig and depth sorting of your own.

## What plain Flutter doesn't have

- **A rig.** Moko lifts a bar with arms solved by two-bone IK (`package:gerak/rig.dart`, about 260
  lines in gerak). Plain Flutter has no joints or IK. You would write that math or bring in Rive.
- **Depth sorting.** `Transform` has perspective, but a `Stack` paints in child order, so the cards
  of a 3D helix overlap wrongly as it turns. `DepthStack` paints them back to front.
- **Motion checks.** See below.

## Checking motion

Flutter's own tests pump frames and compare values or goldens: still pictures. They don't tell
you that something jumped between two frames, that a fast tap ends somewhere a slow tap doesn't,
or that a pose depends on the frame rate.

gerak's motion is a function of the calls made and their times, so it can be checked as data:

- `dart run gerak_flutter:check` plays a motion file's inputs from a JSON script three ways,
  patient, hurried and at two frame rates, and reports jumps, end poses that depend on timing and
  poses that depend on frame rate. Playlift keeps eight such scripts in `tool/`.
- `checkScene` drives the real app in a widget test, follows every moving node, and reports jumps,
  a second widget fighting over a transform, and motion that comes to rest over text, with a
  contact sheet.
- `renderReel` films a scripted walk through the app to PNG frames and an MP4, and can check that
  two renders match frame for frame.

Each Playlift screen has a scene check per look, one with reduced motion, and a reel. That is what
made it possible to build the app in milestones where a person only looked at a reel and a contact
sheet at the end of each one. Without these, every change to a move needs someone to run the app
and watch it.

## Readability and maintenance

- **Reading a move.** In gerak a move reads as what happens: "kick the plate's tilt and scale on
  the bump lane". By hand the same move is spread over the constructor, a getter that combines
  keys, the method that starts it and `dispose`.
- **Changing a move.** Changing the flip's timing or ease is one `Keyframe` in gerak. By hand it is
  the segment math in `_flipPose`, which other code reads.
- **Adding a move to the same thing.** gerak adds a lane. By hand it is another controller and
  another term in every getter.

## What gerak costs

- **It's another API to learn.** Elements, runs, lanes, values and moves are new words, and anyone
  joining the project learns them first. Plain Flutter's controllers are known to every Flutter
  developer.
- **Pose keys are strings.** `pose['left'] ?? 1` and `_plate['work']!()` are not checked by the
  compiler, so a typo is a quiet bug that the motion checks may or may not catch. Plain Flutter's
  fields are typed.
- **It's young and its own.** gerak_flutter isn't on pub.dev, apps pin it by git commit, and its
  bugs are yours to fix.
- **Two ways of animating live side by side.** Playlift mixes gerak with Flutter's implicit
  animations. That's the right call, but readers need to know which one moves a given widget,
  and `checkScene` flags a node that both draw.

## When to reach for which

- **Use plain Flutter** for a single widget's state change, a page transition Flutter already
  offers, a simple timer, or a team that won't learn another API.
- **Use gerak_flutter** when moves combine on the same thing, get interrupted and must carry on
  from where they are, when you need a rig or 3D depth, or when you want an agent or a test to
  check motion without anyone watching.
