import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/chapters.dart';
import '../domain/story_effect.dart';
import '../domain/story_poses.dart';
import 'stoppable_clock.dart';
import 'story_motion.dart';

/// A pose function of the scroll share, run with the scroll value as its time.
Move<Pose Function(double u)> _scrolled(String name) =>
    Move((u, start, pose, world) => pose(u), name: name);

/// The pose functions that depend only on the scroll.
final _byScroll = _scrolled('byScroll');

/// The ones that also depend on the view's size.
final _byScrollIn =
    Move<({StoryFrame frame, Pose Function(double, StoryFrame) pose})>(
      (u, start, run, world) => run.pose(u, run.frame),
      name: 'byScrollIn',
    );

/// A pose of the clock's own time, for motion that keeps going while the page is still.
final _byTime = Move<Pose Function(double t)>(
  (t, start, pose, world) => pose(t),
  name: 'byTime',
);

/// One limb of the stickman: its node and its element.
final class Part {
  final GerakNode node;
  final GerakElement<Object> element;

  Part(this.node, this.element);
}

/// The story's motion. Everything the scroll draws runs with the page's scroll share as its time,
/// through the pose functions in `story_poses.dart`, so scrolling back plays it backwards. On top of
/// that, live springs on their own lanes: cards coming in, the landing bump, a gust when the
/// stickman is tapped, and hover poses that blend over the scroll pose and hand back when the
/// pointer leaves.
final class StoryStage implements StoryMotion {
  final StoppableClock _clock;

  /// Whether the platform asks for less motion: then nothing follows the scroll, the cards start in
  /// place and taps and hovers do nothing.
  final bool reduced;

  final WidgetWriter _writer = WidgetWriter();
  late final Engine<Object> _engine;

  late final Part progress = _part('progress', const {'scaleX': 0});
  late final Part grid = _part('grid', const {'y': 0});
  late final Part portal = _part('portal', const {'scale': 0, 'opacity': 0});
  late final Part horizon = _part('horizon', const {'opacity': 0});
  late final Part sun = _part('sun', const {
    'y': 80,
    'scale': 0.75,
    'opacity': 0,
  });
  late final Part ribbon = _part('ribbon', const {'draw': 0, 'opacity': 0});
  late final Part comet = _part('comet', const {
    'x': 80,
    'y': 432,
    'rotate': 0,
    'opacity': 0,
  });

  late final Part rig = _part('rig', const {
    'x': 140,
    'y': 0,
    'rotate': 0,
    'scaleX': 1,
    'scaleY': 1,
  });
  late final Part torso = _limb('torso');
  late final Part head = _limb('head');
  late final Part scarf = _part('scarf', const {'rotate': 14});
  late final Part frontThigh = _limb('front thigh');
  late final Part frontShin = _limb('front shin');
  late final Part backThigh = _limb('back thigh');
  late final Part backShin = _limb('back shin');
  late final Part frontUpperArm = _limb('front upper arm');
  late final Part frontForearm = _limb('front forearm');
  late final Part backUpperArm = _limb('back upper arm');
  late final Part backForearm = _limb('back forearm');

  /// A glowing orb that trails the stickman with a lag and bobs on its own.
  late final Part companion = _part('companion', const {'x': 140, 'y': -92});

  /// One card per chapter.
  late final List<Part> cards = [
    for (var index = 0; index < chapters.length; index++)
      _part(
        'card $index',
        reduced
            ? const {'y': 0, 'opacity': 1, 'scale': 1}
            : const {'y': 28, 'opacity': 0, 'scale': 0.98},
      ),
  ];

  ScrollValue? _scroll;
  final List<ScrollValue> _chapters = [];
  StoryFrame? _frame;

  StoryStage({required Clock clock, this.reduced = false})
    : _clock = StoppableClock(clock) {
    _engine = createEngine(clock: _clock, writer: _writer);
    // Make every part now, in drawing order, so the nodes exist before the first build.
    for (final part in _parts) {
      part.node;
    }
    for (final part in [rig, backUpperArm, backForearm]) {
      part.element.lane('hover', mode: LaneMode.replace, order: 2);
    }
    for (final card in cards) {
      card.element.lane('hover', mode: LaneMode.replace, order: 2);
    }
    if (!reduced) {
      companion.element
        ..run(
          follow,
          FollowParams(
            target: rig.element,
            offset: const {'x': -64, 'y': -92},
            ms: 360,
          ),
        )
        ..run(_byTime, (t) => {'y': math.sin(t * 0.004) * 6}, lane: 'float');
    }
  }

  List<Part> get _parts => [
    progress,
    grid,
    portal,
    horizon,
    sun,
    ribbon,
    comet,
    rig,
    torso,
    head,
    scarf,
    frontThigh,
    frontShin,
    backThigh,
    backShin,
    frontUpperArm,
    frontForearm,
    backUpperArm,
    backForearm,
    companion,
    ...cards,
  ];

  Part _part(String name, Pose rest) {
    final node = GerakNode(name: name);
    return Part(node, _engine.element(node, rest));
  }

  Part _limb(String name) => _part(name, const {'rotate': 0});

  /// The engine, for tests and tools that read poses.
  Engine<Object> get engine => _engine;

  /// The view the poses are laid out in. Runs the size-dependent poses again when it changes.
  void resize(StoryFrame frame) {
    if (frame == _frame) return;
    _frame = frame;
    _runScroll();
  }

  /// Follows [controller]: the whole page's scroll share drives every scrolled pose, and each of
  /// [chapterKeys] (a key on a chapter inside the scroll view) calls [seen] when that chapter comes
  /// a third of the way into view, from either side, and once at the start for the chapters already
  /// in view. Returns the scroll values for a `ScrollValueRefresh` around the scroll view.
  List<ScrollValue> followScroll(
    ScrollController controller,
    List<GlobalKey> chapterKeys,
    void Function(int index) seen,
  ) {
    unfollow();
    final scroll = scrollValue(_engine, controller);
    _scroll = scroll;
    for (var index = 0; index < chapterKeys.length; index++) {
      final chapter = scrollValue(
        _engine,
        controller,
        section: chapterKeys[index],
      );
      _chapters.add(chapter);
      // A section's share runs from its top entering at the bottom to its bottom leaving at the
      // top, two view heights for a chapter one view high: a third in view is a sixth of the way.
      chapter.cross(1 / 6, (direction) {
        if (direction == Direction.forward) seen(index);
      });
      chapter.cross(5 / 6, (direction) {
        if (direction == Direction.back) seen(index);
      });
    }
    _runScroll();
    return [scroll, ..._chapters];
  }

  /// Tells the stage about chapters already a third in view, which a crossing never reports. Call
  /// it once the scroll view has laid out, as after the first frame.
  void reportInView(void Function(int index) seen) {
    for (var index = 0; index < _chapters.length; index++) {
      final share = _chapters[index].value.current;
      if (share >= 1 / 6 && share <= 5 / 6) seen(index);
    }
  }

  /// Lets go of the scroll controller followed, if any.
  void unfollow() {
    _scroll?.stop();
    _scroll = null;
    for (final chapter in _chapters) {
      chapter.stop();
    }
    _chapters.clear();
  }

  void _runScroll() {
    final scroll = _scroll;
    final frame = _frame;
    if (reduced || scroll == null || frame == null) return;
    final u = scroll.value;
    void by(Part part, Pose Function(double u) pose) =>
        part.element.run(_byScroll, pose, time: u);
    void byIn(Part part, Pose Function(double u, StoryFrame frame) pose) =>
        part.element.run(_byScrollIn, (frame: frame, pose: pose), time: u);

    by(progress, progressPose);
    by(grid, gridPose);
    by(portal, portalPose);
    by(horizon, horizonPose);
    by(sun, sunPose);
    by(ribbon, ribbonPose);
    byIn(comet, cometPose);
    byIn(rig, rigPose);
    by(torso, torsoPose);
    by(scarf, scarfPose);
    by(frontThigh, (u) => thighPose(u, Legs.frontUpper));
    by(frontShin, (u) => shinPose(u, Legs.frontLower));
    by(backThigh, (u) => thighPose(u, Legs.backUpper));
    by(backShin, (u) => shinPose(u, Legs.backLower));
    by(frontUpperArm, (u) => upperArmPose(u, Arms.front));
    by(backUpperArm, (u) => upperArmPose(u, Arms.back));
    // Draws now, so the first frame already shows each part at its scrolled spot.
    _engine.draw();
  }

  @override
  void play(StoryEffect effect) {
    if (reduced) return;
    switch (effect) {
      case ChapterRevealed(:final index, :final lands):
        final card = cards[index].element;
        card
          ..run(
            springTo,
            const SpringToParams(
              to: {'y': 0, 'scale': 1},
              stiffness: 160,
              damping: 20,
            ),
          )
          ..run(
            easeTo,
            EaseToParams(
              to: const {'opacity': 1},
              ms: 360,
              ease: Eases.quadOut,
            ),
          );
        if (lands) {
          rig.element.run(
            kick,
            const KickParams(
              speed: {'y': 140, 'scaleY': -1.1, 'scaleX': 0.9},
              stiffness: 260,
              damping: 14,
            ),
            lane: 'impact',
          );
        }
      case Gust():
        scarf.element.run(
          kick,
          const KickParams(speed: {'rotate': -340}, stiffness: 160, damping: 9),
          lane: 'gust',
        );
        rig.element.run(
          kick,
          const KickParams(speed: {'y': -110}, stiffness: 240, damping: 14),
          lane: 'impact',
        );
      case RigHoverChanged(over: true):
        rig.element.run(
          springTo,
          const SpringToParams(
            to: {'scaleX': 1.08, 'scaleY': 1.08},
            stiffness: 260,
            damping: 18,
          ),
          lane: 'hover',
        );
        backUpperArm.element.run(
          springTo,
          const SpringToParams(
            to: {'rotate': 148},
            stiffness: 240,
            damping: 16,
          ),
          lane: 'hover',
        );
        backForearm.element.run(
          _byTime,
          (t) => {'rotate': 24 + math.sin(t * 0.018) * 26},
          lane: 'hover',
        );
      case RigHoverChanged(over: false):
        for (final part in [rig, backUpperArm, backForearm]) {
          part.element.release('hover', ms: 220);
        }
      case CardHoverChanged(:final index, over: true):
        cards[index].element.run(
          springTo,
          const SpringToParams(
            to: {'scale': 1.02, 'y': -4},
            stiffness: 280,
            damping: 20,
          ),
          lane: 'hover',
        );
      case CardHoverChanged(:final index, over: false):
        cards[index].element.release('hover', ms: 220);
      case Unchanged():
        return;
    }
  }

  void dispose() {
    unfollow();
    _clock.stop();
  }
}
