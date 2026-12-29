# Pages that move: routes and swipe-back

Read this when a page opens or closes with gerak motion, when its motion must follow a finger that drags it back, or
when motion on one page must follow another page covering it. Look each export up with
`dart run gerak:docs <name>`. The guide's "Routes and swipe-back" section has the rules.

## Why the route's number and not a transition

A route's animation runs from 0 (shut) to 1 (open). Flutter's own transitions wrap the page in widgets that set its
transform, so gerak's motion on the same page has a second owner, and the scene check reports "drawn differs". Put
the route's number on the engine instead and let gerak move the page: the motion then follows the route when it
plays, when a finger drags it, and when it turns round half way, with no jump.

## What the need calls for

| Need | Use |
| --- | --- |
| A page whose open and close gerak draws | `GerakPageRoute(builder:, transitionDuration:, onRoute: openValue.set)`, then runs on `time: openValue` |
| A standard transition | `GerakPageRoute(motion: RouteMotion.cupertino(), builder:)`, or `sharedAxis`, `fadeThrough`, `predictiveBack`; `veil:` fades pages through their flat colour |
| A page gerak moves that fades | `PageVeil(node:, color:, child:)` with `veil` in the pose, not `opacity`, on a flat background; `firstLook(t, opacity)` has it drawn before it shows |
| A dimming backdrop over a covered route or sheet | `Scrim(node:, color:, onTap:)` (or `absorbPointers: true`), which paints without rebuilds, `OpacityLayer`, or parent boundary repaints |
| Page motion kept with its route | subclass `GerakPageRoute` and override `onRoute`, `onGone`, `onDispose` and `buildPage` |
| Motion that follows any route (`MaterialPageRoute`, a bottom sheet) | `routeValue(engine, ModalRoute.of(context)!)` in `didChangeDependencies`, `stop()` in `dispose` |
| Motion on a page while another page covers it | `onSecondary` on `GerakPageRoute`, or `RouteValue.secondary` |
| Something that happens once at a point of the open | `RouteValue.cross(at, fn)` or `engine.cross` on the value |
| A pose that is a function of the route's number | `run(onValue, (t) => {...}, time: open)`; `valueAsPose` puts the number under one key |
| A finger that drags the page back from the left edge | mix `HandSwipe` into the route, put `EdgeSwipe(route: this)` in the page's `Stack` |
| Android's predictive back gesture | wrap the page in `BackGesture(route: this, child: ...)`; the manifest needs `android:enableOnBackInvokedCallback="true"` |
| Clean up a page's stage | `onGone` (closed), `onRemoved` (taken away without closing), `onDispose` (widgets gone) |

## How the pieces go together

- **The route's animation is linear.** Ease inside the moves (`Eases.cubicOut(t)` in an `onValue` pose, or
  `keyframes` with eases), not with a curve on the route.
- **One number, many elements.** Every element of the page runs on the same value, so they stay together whatever
  the finger does. Keep `onRoute(t)` cheap: run scene-pacing or visibility side effects on open, close, and direct
  value listeners rather than every route tick.
- **A first frame that is cheap.** In the first frame of the open build only what that frame shows: the places
  flights and heroes land on. Gate heavy below-the-fold sections behind a `ValueNotifier<bool>` inside
  `ValueListenableBuilder` (never full-screen `setState`) and stagger them past F2–F3 snapshot frames; avoid deferring
  small forms on shallow sheets where moving work onto F2 slows the visible slide-in.
- **Keep covered routes quiet.** Use granular `MediaQuery.sizeOf` / `paddingOf` / `viewInsetsOf` (never
  `MediaQuery.of`) on stacked routes so keyboard frames don't rebuild pages below, and wrap Material buttons that push
  a route in a `RepaintBoundary` so their ink ripple doesn't repaint the covered sheet behind the opening page.
- **Back button.** It has no finger to follow: close the page in `didPopRoute` and let the route's animation play.
- **Hero.** `onRoute` skips the frame `Hero` lays the page out offstage, so the motion keeps its real number. Inside a
  `flightShuttleBuilder`'s `FittedBox`, wrap custom-painted children in a `RepaintBoundary`.

The shop example builds every page this way: `examples/shop/lib/src/ui/product_route.dart`, `sack_route.dart` and
`checkout_route.dart`.
