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
- `GerakReorder` calls `onReorder` at the drop, while the item still glides into its slot, so leaving the page
  right after a drop keeps the move.
- `GerakPageRoute` opens from the frame after its page is built, so a slow page no longer makes the opening jump
  (`waitsForPage`).
- `checkCost` reports a `Snapshot` whose picture is taken again with nothing changed, and no longer counts a fade on
  a page that an opaque route covers.
- `SheetCascade` follows the engine's reduced motion unless `calm` is given.
- Fixed: a disposed `Timeline` left its inner engine undisposed.
- `GerakInspector`, `GerakPerfOverlay`, and `calm`, `checkCost` and `fling` in `checkScene`.

## 0.0.1

* TODO: Describe initial release.
