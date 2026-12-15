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

## Scroll-driven motion (scroll values)

- For a share of the scroll rather than px, use `scrollValue(engine, controller)`: a value from 0 at the top to 1 at
  the bottom, on the scroll view's own axis. With `section: key` (a `GlobalKey` on a widget inside the scroll view)
  it is that widget's travel through the view: `ScrollSpan.pass` (default) from entering to leaving, or
  `ScrollSpan.pin` from its start at the view's start to its end at the view's end.
- Run moves on it with `ms: 1` and `time: scroll.value`; wrap them in `scrub` so scrolling back plays them back.
- Wrap the scroll view in `ScrollValueRefresh(scroll: [...])` so the value is read when the view lays out or resizes.
  Call `scroll.refresh()` after a layout change that moves the section without either.
- `scroll.cross(at, (direction) => ...)` for one-off effects at a threshold; `scroll.stop()` before disposing the
  controller.
- Read `reducedMotion(context)` in build and pass the answer to the code that starts runs.

## Real scroll physics for a custom layout

- When gerak places the items (a helix, a wheel), keep a hidden `Scrollable` (or a `ListView` of invisible
  placeholders) for its physics and snapping, and feed its offset into `engine.value`. gerak does the placement;
  the scroll view only supplies the number.
- Build only the items near the front: compute the visible index window from the offset, the same way
  `ListView.builder` would, and give each built item its element.

Look up: `springTo`, `throwOut`, `stagger`, `Element.removeWith`, `Engine.value`, `Engine.smooth`, `Engine.derive`,
`follow`, `DepthStack`, `scrollValue`, `ScrollValueRefresh`, `scrub`.
