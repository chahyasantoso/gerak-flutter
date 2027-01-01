---
name: gerak-states
description: How to design and build a screen with several states using `GerakTheater`, `Prop`, `Role`, `Choreography`, `Shared`, and `checkStates`. Read it before wiring a multi-state screen, checkout flow, order tracker, or mode switcher where things move between places across states.
---

# Screens with states

Use `package:gerak_flutter/theater.dart` (or `package:gerak/theater.dart` in pure Dart) when a screen has a small
set of states and each thing on screen has a place in each state.

## Start with a table

Before writing code, make a table:

- **Rows are things** (each `Prop` or `Role`).
- **Columns are states** (each subclass of your sealed state).
- **One row is one thing that is carried over**, never two things that fade across each other. A parcel that moves
  from packing to delivery is one `parcel` row, not `packingParcel` fading out while `deliveryParcel` fades in.
- **An empty cell is a question.** Ask: does this thing really leave here, or does it stay somewhere else? If it
  leaves, can it be called back (`Back`) or is it gone for good (`Off`)?
- **Only then write the exceptions:** where a change needs a different `go`, a delay (`after`), a different way per
  number (`Apart`), or a `Knock` from an effect.
- **Write `at` as a `switch` over sealed states with no default**, so the compiler finds a forgotten state. Avoid
  `Prop.during` when every state should be checked by the compiler.

## Rules

- **The motion never decides anything; the app's state does.** `GerakTheater` only reads the current state and moves
  each prop to its place.
- **State says where things stay; an effect only knocks them.** Use `state` for anything that lasts, and `effects`
  (`Knock`) only for a push that springs back to the same place.
- **Compare places, not states.** `Choreography` only moves numbers whose target place changed. Updating state data
  without changing a prop's place moves nothing.
- **What changes each frame is not state.** Use `timed` (given `state` and engine `now` in ms) for clocks, progress
  rings, or countdowns.
- **What moves together is one prop.** Put a badge and its label in one `Prop` if they always share one place.
- **What the screen still shows a moment later is state.** If a receipt or banner stays visible after an action, it
  belongs in the state, not in a fire-and-forget callback.
- **Nothing moves what belongs to something else.** Each prop owns its own `at`, `go`, and `leaves`.
- **Cause first, then what follows from it (`after`).** Count delays from the state change (`Go.settle.after(80)`),
  never one timer inside another.
- **Give a pace (`distance`) to what may be called back halfway.** `Glide(300, distance: {'y': 120})` scales time by
  remaining distance so a prop called back halfway does not crawl back slowly.

- **Reduced motion is the engine's.** Put a `GerakMotionScope` round the theater. Then everything is in its place at once
  and nothing waits; an opacity that glides still fades. Don't write a second table for it.
- **`rotate` is in degrees,** and the place a number is left out of is its rest: 1 for a scale or the opacity, else 0.

## Troubleshooting

| What you see | Why | What to do |
| --- | --- | --- |
| Two copies of a thing cross-fade instead of moving | Two separate props were used instead of one row in the table | Merge them into one `Prop` with a place in both states |
| A prop stays stuck or never leaves | `at` returned a pose instead of `null`, or `leaves` is too slow | Return `null` in `at` for states where it is absent; check with `checkStates` |
| A prop called back halfway loses its widget state | Its exit was `Off` instead of `Back` | Use `Back(...)` when the same thing should turn around and keep its `State` |
| A progress ring or counter jumps when called back | A `Back` exit reused the old node while `timed` reset to 0 | Use `Off(...)` so a new run starts a fresh node while the old one leaves |
| A prop crawls back slowly after a quick tap | Fixed-duration `Glide` had no `distance` | Pass `distance:` to `Glide`, or use a spring (`Swing` / `Go.settle`) |
| A screen with `dynamic` state shows nothing in release | Type arguments were omitted on `GerakTheater` | Write `GerakTheater<MyState, MyEffect>` (`Never` for no effects) |
| A moving prop repaints the whole page | Something outside `GerakTheater` reads the pose every frame | Keep pose reads inside `Painted` or `Posed` with `GerakTheater.nodeOf(context)` |

## Check it

1. **Pure Dart rules check (`checkStates`):** put the `Role` list in a plain Dart file with no Flutter import, show each
   with `Prop.of(role, child: ...)`, and run
   `checkStates(states: [...], roles: (_) => roles)` in a unit test. It tests every state-to-state change and every
   mid-flight interruption under both full and reduced motion.
2. **Widget scene check (`checkScene`):** in `flutter test`, run `checkScene` from `package:gerak_flutter/testing.dart`
   with a script that taps quickly, with `checkRepaints: true`, and once more with `calm: true`.
