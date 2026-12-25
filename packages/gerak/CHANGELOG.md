## Unreleased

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
- The `gerak-smooth` agent skill, for hunting down stutter on a phone.

## 1.0.0

- Initial version.
