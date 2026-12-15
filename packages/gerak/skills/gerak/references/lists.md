# Lists with gerak

A `ListView` keeps doing layout, scrolling, keyboard and screen-reader support; gerak moves each item on top of it.
`Moved` only paints a transform, so it never fights the list's layout. Three ways combine them, and an app can use
all three (the `examples/lists` app does).

## Items that animate in and out

- Each item's `State` owns its `GerakNode` and element. In `initState` it makes the element and runs the entry
  (`springTo` from an offset, or `stagger` over a batch); in `dispose` it calls `element.remove()`.
- To delete, run the exit first (`throwOut`, or `easeTo` to opacity 0) and drop the item from the app's list when
  the run ends, with `element.removeWith(...)` or an `engine.cross` on the run's end time. The items below slide up
  from where they were: write their offset in the same frame the list changes, never a frame later, or the next
  item shows in the gap for one frame (a flicker the scene check reports as a jump).
- Key every item by its id (`ValueKey(item.id)`) so Flutter keeps each `State`, and its node, with its item.

## Poses from the scroll

- One `engine.value(0)` holds the scroll offset, set from the `ScrollController`'s listener. Each item derives its
  tilt, scale and fade from its distance to the viewport's centre with `engine.derive` or a `follow` run reading
  that value, so a cover flow or a carousel keeps the real list's physics.
- Smooth the offset once with `engine.smooth` if the poses should lag the finger, and share that signal.

## Real scroll physics for a custom layout

- When gerak places the items (a helix, a wheel), keep a hidden `Scrollable` (or a `ListView` of invisible
  placeholders) for its physics and snapping, and feed its offset into `engine.value`. gerak does the placement;
  the scroll view only supplies the number.
- Build only the items near the front: compute the visible index window from the offset, the same way
  `ListView.builder` would, and give each built item its element.

Look up: `springTo`, `throwOut`, `stagger`, `Element.removeWith`, `Engine.value`, `Engine.smooth`, `Engine.derive`,
`follow`, `DepthStack`.
