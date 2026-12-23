## Unreleased

- `GerakStage` and `GerakStageScope`.
- `GerakPresence`, `SliverGerakPresence` and `GerakReorder`. `onReorder` may return a `Future` when the app
  saves before it changes its list.
- `MorphBox`, container transform flights (`morph: true`) and flights that can be retargeted.
- `RouteMotion` transitions for `GerakPageRoute`. The cupertino page stays under the finger on a swipe back.
- Overscroll, `scrollSpeed`, `nestedScrollValue`, reversed scroll views and `CollapsingHeader`.
- Reduced motion with `GerakMotionScope`; route flights no longer travel under it.
- `PauseWhenHidden`, `GerakTickerScope` and `GerakHapticCueSink`.
- Fixed: with reduced motion `relayout` left elements drawn at their old places, and removing an item from a
  `GerakReorder` used a disposed node.
- Fixed: a touch handled just before a frame pushed that frame's time past its vsync, so motion under a
  finger stepped unevenly.
- `GerakInspector`, `GerakPerfOverlay`, and `calm`, `checkCost` and `fling` in `checkScene`.

## 0.0.1

* TODO: Describe initial release.
