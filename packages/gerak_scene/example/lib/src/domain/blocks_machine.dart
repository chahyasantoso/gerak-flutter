import 'blocks_effect.dart';
import 'blocks_event.dart';
import 'blocks_state.dart';
import 'layout.dart';

typedef BlocksStep = ({BlocksState state, BlocksEffect effect});

/// The demo's state machine: the next state and what to show, for each event. Pure: no clock,
/// no widgets, no gerak.
BlocksStep transition(BlocksState state, BlocksEvent event) =>
    switch ((state, event)) {
      (Loading(:final count), Loaded()) => (
        state: Showing(count, layout: Layout.ring),
        effect: const Enter(Layout.ring),
      ),
      (
        Showing(:final count, :final layout, :final picked),
        Arrange(layout: final next),
      )
          when next != layout =>
        (
          state: Showing(count, layout: next, picked: picked),
          effect: Rearrange(next, picked: picked),
        ),
      (Showing(:final count, :final layout, :final picked), PickNext()) => () {
        final next = picked == null ? 0 : (picked + 1) % count;
        return (
          state: Showing(count, layout: layout, picked: next),
          effect: Pick(layout, picked: next, dropped: picked),
        );
      }(),
      (Showing(:final count, :final layout, :final picked?), Drop()) => (
        state: Showing(count, layout: layout),
        effect: Pick(layout, dropped: picked),
      ),
      _ => (state: state, effect: const Unchanged()),
    };
