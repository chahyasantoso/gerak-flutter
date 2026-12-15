# Particles on a canvas

Many small things (crumbs, sparks, confetti) are cheaper as entries on one canvas than as widgets.

- Make a `CanvasWriter<P>(draw: (canvas, particle, pose) => ...)` and show it with
  `GerakCanvas(writer: writer, size: ..., origin: ...)`. Each particle is an element on its own node object; the
  writer keeps the latest pose per node and repaints once per frame.
- Route writers when one scene has both widgets and particles: `routeWriters` sends each node to the writer for its
  type, so one engine moves both and they share one clock.
- Scatter with `seeded(seed)`, never `Random()`, so the check sees the same burst at 60 and 30 fps.
- Throw a particle with `kick` (a speed) or `arc` (a path that lands), and remove it with `removeWith` or at the end
  of its run, so the writer forgets it.

Look up: `CanvasWriter`, `GerakCanvas`, `routeWriters`, `composeWriters`, `seeded`, `kick`, `arc`, `throwOut`.
