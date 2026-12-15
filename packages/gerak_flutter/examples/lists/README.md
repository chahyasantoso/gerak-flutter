# lists

gerak with Flutter lists, three ways, in one app with a tab for each. All three show the same items,
so an item added or deleted in one shows in the others.

1. **Animated:** a plain `ListView.builder`. Each item's State owns a gerak node for as long as the
   list keeps it: an item springs in from the side the first time it is built (items built together
   come in one after another), a deleted item is thrown out and only then leaves the list, like
   `AnimatedList`, and the items below spring from where they were drawn into their new places.
2. **Cover flow:** a real `ListView` keeps its own layout, physics, keyboard and screen-reader
   support. Its scroll offset is a gerak value, and each item's tilt, size and fade come from its
   distance to the middle, every frame.
3. **Helix:** the items on a 3D helix, turned by a real scroll view laid over it, so drags, flings,
   the mouse wheel and the keyboard use the platform's own physics. `SnapPhysics` makes every fling
   end on an item. gerak places the cards, since a `ListView` can't put items on a helix, and only
   the cards near the front are built.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. The items, the state (`ListsState`: the section, the
  items, the ones on their way out), the events (`ShowSection`, `AddItem`, `RemoveItem`, `ItemGone`)
  and `transition(state, event)`, a pure state machine that returns the next state and the effect to
  show (`SectionShown`, `ItemAdded`, `ItemLeaving`, `ItemRemoved`, `Unchanged`). `ListGeometry` holds
  the item height and the cover flow's poses, `HelixGeometry` the helix's.
- `lib/src/state/lists_controller.dart`: a `ChangeNotifier` that holds the state, steps the machine,
  hands each effect to a `ListsMotion` and notifies. The motion can send events back the same way:
  `ItemGone` when a throw ends. It knows nothing about gerak.
- `lib/src/motion/`: one stage per section, each with its own engine. `ListStage` (enter, throw,
  slide), `CoverStage` (poses driven by the scroll offset) and `HelixStage` (cards driven by the
  spin). Item States attach to a stage when built and detach when disposed. `MotionGroup` plays each
  effect on the stages that need it.
- `lib/src/ui/`: widgets only, with Material: `ListsPage` (app bar, add button, navigation bar), one
  widget per section, `ItemCard` and `HelixFace`, and `SnapPhysics`.
- `lib/app.dart`: wires it with provider over a dark `MaterialApp`.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```

## Tests

- `test/domain/`: every transition of the machine, and the cover flow's poses.
- `test/state/lists_controller_test.dart`: the controller with a recording `ListsMotion`.
- `test/motion/`: each stage on a manual clock: entering, throwing, sliding, scroll-driven poses and
  the helix window.
- `test/widget_test.dart`: the whole app, one test per tab.
