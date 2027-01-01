## Unreleased

- `Element.stay()` calls an exit off: what it moved rests where it is, and a run started then goes on from there at the
  speed it had. It returns false once the element is gone. In debug builds a run on an element that is leaving prints a
  line, since it does nothing.
- `Element.stop(waiting: true)` stops only the runs that have not begun.
- `Engine.watchAny` hears of several signals together, once a tick.
- `jumpTo`, a move for a jump that comes later (`at:`), and `Move(cuts: true)` for a move of your own that jumps on purpose:
  the checks then don't report it.
- `EaseToParams(distance:)`: how long the way is that takes `ms`, so a shorter one takes less.
- `package:gerak/theater.dart`, a library of its own for screens with several states. A `Role` says where a thing is in each
  state, a `Choreography` brings everything there from wherever it is, and `checkStates` goes from every state to every
  other, interrupted by every third, and gives what isn't in its place.
- Fixed: an app that used the theater crashed dart2js, so it could not be compiled for the web.
- A new skill, `gerak-states`: how to make the table of a screen with several states, and what goes wrong.
- What `Engine.after` starts begins when it was due, in place of up to a frame late, and timers that start timers no longer
  add up those waits. Timers that come due in one frame run in the order of their times.
- Fixed: a run started right after `set`, or after any move that jumps, took the jump for speed and flew off. It now sets
  off from where the jump ended, at the speed the element has there. `Element.speeds` goes by the same rule.
- Fixed: a smoothed value set twice at one moment, the first time with `jump: true`, lost the jump and trailed from where
  it was before.
- `Call` has a new kind, `StayCall`: a `switch` over every kind needs it. A class of your own that implements `Element`
  needs `stay` and the new argument of `stop`, and one that implements `Engine` needs `watchAny`.
- Updated the `gerak`, `gerak-app`, and `gerak-smooth` agent skills, `routes.md` and `lists.md` references, and
  `doc/guide.md` with the shop smoothness lessons (`Scrim`, `Moved(repaintBoundary: true)` parent/child isolation,
  `AsPicture` node scaling and `bleedInsets`, Material ripple and `Hero` shuttle isolation, granular `MediaQuery.*Of`,
  scoped `ValueNotifier` staging, and `RepaintTracker` / `fractionalOpacityLayerCount`).
- The `gerak-smooth` skill also finds what the slow frames are busy with, on the processor and on the graphics chip, and
  has three new pages: what costs the time, painting only what changed, and a whole hunt from start to finish.
- Rewind: an engine made with a `history` shows any moment of it with `Engine.rewindTo`, and `resume` goes on from there
  at the speed everything had.
- `PausableTime.setRate` for slow motion, and `Engine.pausableTime(rate:)`.
- `carrySpeed`, which has `easeTo`, `keyframes` or `along` set off at the speed the element has.
- `Run.lands`, `Run.settles` and cues work for `keyframes` and `along`.
- Fixed: a run started while its pausable time was paused lost the speed the element had.
- Fixed: `follow` on a pausable time that had been paused threw a `RangeError`.
- Fixed: a `loop` that rests under reduced motion kept the engine awake.
- `Call` has three new kinds, `RateCall`, `RewindCall` and `ResumeCall`: a `switch` over every kind needs them. A class of
  your own that implements `Engine` or `PausableTime` needs their new members.
- Springs by feel (`SpringOptions.feel`) and spring tokens (`GerakMotion`).
- `decay`, `snapTo`, `Value.flingTo`, and values with bounds and rubber-band give.
- `wrap` on `springTo`, `easeTo` and `snapTo` to turn the short way round.
- `Run.lands` and `Run.settles`, and named cues with `Engine.cue` and `Engine.onCue`. A cue at a landing
  follows the run when it changes.
- `MotionPolicy` on the engine for reduced motion. A recording keeps the policy it began with.
- Smoothed values trail a flung value along its path.
- `Engine.stats`, typed pose keys (`PoseKey`, `pose`), and short calls such as `element.springTo`.
- A move that stops returning a key it returned before, as when it becomes calm, is told in debug builds: printed, and
  through `EngineObserver.onDroppedKeys`.
- `unband`, the way back from `rubberBand`, and `firstLook`, which has a page drawn before it shows.
- Apps built on gerak compile for the web again: `dart2js` crashed on `run` and `removeWith`.
- The `gerak-smooth` agent skill, for hunting down stutter on a phone and for comparing two builds there.
- The `gerak-app` agent skill, for building a whole app with gerak: layers, pages, buttons, 3D, tests and test builds.

## 1.0.0

- Initial version.
