import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:helix/src/domain/helix_effect.dart';
import 'package:helix/src/domain/helix_geometry.dart';
import 'package:helix/src/motion/tour_stage.dart';

const geometry = HelixGeometry(reach: 3);

/// Straight behind the front, half a turn round: the lean shortens how deep that reads.
final behind = geometry.poseAt(0, phase: 180)['depth']!;

void main() {
  late ManualClock clock;
  late TourStage tour;

  setUp(() {
    clock = ManualClock();
    tour = TourStage(clock: clock, geometry: geometry, count: 20, ms: 1000);
  });
  tearDown(() => tour.dispose());

  test('has no timeline until a tour starts', () {
    expect(tour.timeline, isNull);
    expect(tour.cards, isEmpty);
  });

  test('starts playing with the cards around the front card', () {
    tour.play(const TourStarted(5));
    expect(tour.timeline!.playing, isTrue);
    expect([for (final c in tour.cards) c.index], [3, 4, 5, 6, 7]);
    final front = tour.cards.firstWhere((c) => c.index == 5).node;
    expect(front.pose['depth'], closeTo(0, 1e-9));
  });

  test(
    'turns the helix half way at half time, and back to start after a turn',
    () {
      tour.play(const TourStarted(5));
      final front = tour.cards.firstWhere((c) => c.index == 5).node;
      tour.timeline!.seek(500);
      expect(behind, lessThan(-400));
      expect(front.pose['depth'], closeTo(behind, 1e-6));
      tour.timeline!.seek(1000);
      expect(front.pose['depth'], closeTo(0, 1e-6));
    },
  );

  test('plays on the page clock and loops', () {
    tour.play(const TourStarted(0));
    clock.step(16);
    clock.step(1300);
    expect(tour.timeline!.playing, isTrue);
    expect(tour.timeline!.time, closeTo(316, 1e-6));
  });

  test('keys poses by card name', () {
    tour.play(const TourStarted(0));
    expect(
      tour.timeline!.poses().keys,
      containsAll(['tour card 0#1', 'tour card 2#1']),
    );
  });

  test('ending the tour drops the timeline and its cards', () {
    var notified = 0;
    tour.addListener(() => notified += 1);
    tour.play(const TourStarted(0));
    final timeline = tour.timeline!;
    tour.play(const TourEnded(0));
    expect(tour.timeline, isNull);
    expect(tour.cards, isEmpty);
    expect(() => timeline.play(), throwsStateError);
    expect(notified, 2);
  });
}
