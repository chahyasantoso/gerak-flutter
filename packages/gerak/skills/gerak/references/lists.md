# Lists with gerak

A `ListView` keeps doing layout, scrolling, keyboard and screen-reader support; gerak moves each item on top of it.
`Moved` only paints a transform, so it never fights the list's layout. Three ways combine them, and an app can use
all three.

## Ready-made lists

- `GerakPresence` (or `SliverGerakPresence` in a `CustomScrollView`) keeps items until their exit ends and glides the
  rest. Reach for it before writing the steps below by hand. Pass `selfFade: true` and wrap each item in
  `AsPicture(node: node, child: ...)` to fade entering and leaving rows without an `OpacityLayer` per item.
- `GerakReorder` is drag to reorder on a long press. Return the `Future` from `onReorder` when the app saves before it
  changes its list. A row that shows its number reads `shownIndex`, not `index`. The builder runs for every row on each
  move of the drag: hand back the same widget while nothing a row shows has changed (the guide has the code).

## Items that animate in and out

- Each item's `State` owns its `GerakNode` and element: mix in `GerakOwner` and make it with `own(engine, rest)`, which
  removes the element in `dispose` and disposes the node once the engine lets it go. In `initState` run the entry
  (`springTo` from an offset, or `stagger` over a batch).
- To delete, run the exit first (`throwOut`, or `easeTo` to opacity 0) and drop the item from the app's list when
  the run ends, with `element.removeWith(...)` or an `engine.cross` on the run's end time. The items below slide up
  from where they were: start their offset run while the list rebuilds (gerak draws a run started mid-frame in that
  frame), never from a post-frame callback, or the next item shows in the gap for one frame (a flicker the scene
  check reports as a jump). `remove(now: true)` cuts short an exit still playing, and `stay()` calls it off when the
  item comes back: `if (element.stay()) element.springTo(shown)`.
- Key every item by its id (`ValueKey(item.id)`) so Flutter keeps each `State`, and its node, with its item.

## Layout moves (reorder, shuffle, reflow)

- When the layout itself moves items (a reorder, a shuffle, a filter, a grid that reflows), wrap the change in
  `relayout(elements, () => setState(...))`. It measures each `Moved`'s layout box, runs the change, and after the
  next layout runs `shift` from the old place on the `'layout'` add lane, so nothing jumps and a second change
  mid-glide stays continuous. Never compute the offsets by hand from indexes and extents: `relayout` measures.
- If the rebuild is already scheduled (a controller that notifies after the motion runs), pass an empty change:
  the glide resolves at the next layout either way.
- `place(node)` gives a node's layout centre without its own pose, and `place(node, origin: other)` the same from
  another node's box, for aiming one element at another. `place(node, drawn: true)` counts its pose too, for aiming
  at where a scaled or moved target is drawn now.
- Items built only after the change (scrolled in) have no old place and simply appear: give them an entry move.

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
`follow`, `DepthStack`, `scrollValue`, `ScrollValueRefresh`, `scrub`, `relayout`, `place`.
