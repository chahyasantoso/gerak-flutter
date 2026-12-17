import 'package:flutter_test/flutter_test.dart';
import 'package:stickman_scroll/src/domain/chapters.dart';
import 'package:stickman_scroll/src/domain/story_effect.dart';
import 'package:stickman_scroll/src/domain/story_event.dart';
import 'package:stickman_scroll/src/domain/story_machine.dart';
import 'package:stickman_scroll/src/domain/story_state.dart';

void main() {
  const start = StoryState();

  test('a chapter seen for the first time brings its card in, once', () {
    final step = transition(start, const ChapterSeen(1));
    expect(step.state.revealed, {1});
    final effect = step.effect as ChapterRevealed;
    expect(effect.index, 1);
    expect(effect.lands, isFalse);

    final again = transition(step.state, const ChapterSeen(1));
    expect(identical(again.state, step.state), isTrue);
    expect(again.effect, isA<Unchanged>());
  });

  test('the landing chapter lands the stickman, once', () {
    final step = transition(start, const ChapterSeen(landingChapter));
    expect(step.state.landed, isTrue);
    expect((step.effect as ChapterRevealed).lands, isTrue);
  });

  test('a chapter that does not exist changes nothing', () {
    expect(transition(start, const ChapterSeen(9)).effect, isA<Unchanged>());
    expect(transition(start, const ChapterSeen(-1)).effect, isA<Unchanged>());
  });

  test('every tap is a gust, and the state stays as it was', () {
    final step = transition(start, const RigTapped());
    expect(step.effect, isA<Gust>());
    expect(identical(step.state, start), isTrue);
  });

  test('hovering the stickman goes on and off, ignoring repeats', () {
    final on = transition(start, const RigHover(true));
    expect(on.state.rigHovered, isTrue);
    expect((on.effect as RigHoverChanged).over, isTrue);
    expect(transition(on.state, const RigHover(true)).effect, isA<Unchanged>());
    final off = transition(on.state, const RigHover(false));
    expect(off.state.rigHovered, isFalse);
    expect((off.effect as RigHoverChanged).over, isFalse);
  });

  test(
    'a card hover tracks one card, and leaving another card changes nothing',
    () {
      final on = transition(start, const CardHover(2, true));
      expect(on.state.hoveredCard, 2);
      expect(
        transition(on.state, const CardHover(1, false)).effect,
        isA<Unchanged>(),
      );
      final off = transition(on.state, const CardHover(2, false));
      expect(off.state.hoveredCard, isNull);
      expect(off.effect, isA<CardHoverChanged>());
    },
  );
}
