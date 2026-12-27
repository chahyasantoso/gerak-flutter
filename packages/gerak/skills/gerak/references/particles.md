# Particles on a canvas

Many small things (crumbs, sparks, confetti) are cheaper as entries on one canvas than as widgets.

- Make a `CanvasWriter<P>(draw: (canvas, particle, pose) => ...)` and show it with
  `GerakCanvas(writer: writer, size: ..., origin: ...)`. Each particle is an element on its own node object; the
  writer keeps the latest pose per node and repaints once per frame.
- Route writers when one scene has both widgets and particles: `routeWriters` sends each node to the writer for its
  type, so one engine moves both and they share one clock.
- Things that all follow one rule (snow, stars, drifting dots) are one element whose move gives the time
  (`{'t': t}`), with the `draw` placing every one from it: far cheaper than an element each. Keep an element each
  for things thrown or tapped on their own.
- `CanvasWriter(selfFade: true)` fades by the paint's alpha instead of a layer per node: read `pose['opacity']` in
  `draw`.
- Particles that are each a picture go in one image and a `SpriteWriter(image:, sprite:)`, which draws them all in one
  call: for hundreds of them.
- Particles among 3D models go in the scene, with `SceneSpriteWriter` of gerak_scene: a canvas is wholly in front of the
  3D view or wholly behind it, and in the scene a model hides what is behind it. Start them outside the model that throws
  them, or it hides them too, and pass its `warmUpNode()` to `Scene.warmUp`, or the first burst stutters.
- Scatter with `seeded(seed)`, never `Random()`, so the check sees the same burst at 60 and 30 fps.
- Throw a particle with `kick` (a speed) or `arc` (a path that lands), and remove it with `removeWith` or at the end
  of its run, so the writer forgets it.

Look up: `CanvasWriter`, `SpriteWriter`, `SceneSpriteWriter`, `GerakCanvas`, `routeWriters`, `composeWriters`, `seeded`, `kick`, `arc`, `throwOut`.
