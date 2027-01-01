import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/cookie.dart';
import '../domain/jar_effect.dart';
import '../domain/slots.dart';
import 'jar_motion.dart';

/// A cookie on stage: the node its widget shows, and its gerak element.
final class CookieActor {
  final Cookie cookie;
  final GerakNode node;
  final GerakElement<Object> element;
  const CookieActor(this.cookie, this.node, this.element);
}

/// A crumb drawn on the canvas; each one is its own node, so it has no const constructor.
final class Crumb {}

/// Where a new cookie starts, above the jar, and how it is tilted there.
const _dropFrom = <String, double>{'x': 0, 'y': -330, 'rotate': -50};
const _lidOpen = -100.0;

/// The heading a new cookie leaves [_dropFrom] at; it lands heading 90 (straight down), so its
/// rotate goes from -50 to 0 when `along` turns it with the path.
const _dropHeading = 40.0;

/// Plays the jar's effects with gerak, and lists the cookies still drawn, leaving ones included,
/// for the scene to show.
final class JarStage extends ChangeNotifier implements JarMotion {
  final double Function() _random;
  final WidgetWriter _widgets = WidgetWriter();

  /// The crumbs, for the scene's canvas.
  final CanvasWriter<Crumb> crumbs;
  late final Engine<Object> _engine;

  /// The lid's node, for the scene's lid widget.
  final GerakNode lidNode = GerakNode(name: 'lid');
  late final GerakElement<Object> _lid;
  final Map<int, CookieActor> _actors = {};
  final List<CookieActor> _shown = [];

  JarStage({
    required Clock clock,
    required this._random,
    required CanvasDraw<Crumb> drawCrumb,
  }) : crumbs = CanvasWriter<Crumb>(draw: drawCrumb) {
    _engine = createEngine(
      clock: clock,
      writer: routeWriters(_widgets, crumbs),
    );
    _lid = _engine.element(lidNode, const {'rotate': _lidOpen});
  }

  /// Every cookie drawn, oldest first.
  List<CookieActor> get shown => List.unmodifiable(_shown);

  @override
  void play(JarEffect effect) {
    switch (effect) {
      case Unchanged():
        return;
      case CookieAdded(:final cookie, :final jar):
        _arrive(cookie, jar);
      case CookieTaken(:final cookie, :final jar):
        _leave(cookie, jar);
      case LidMoved(:final sealed):
        _lid.run(
          springTo,
          SpringToParams(
            to: {'rotate': sealed ? 0 : _lidOpen},
            stiffness: 260,
            damping: 14,
          ),
        );
    }
  }

  void _arrive(Cookie cookie, List<Cookie> jar) {
    final node = GerakNode(name: 'cookie ${cookie.id}', onRemoved: _forget);
    final actor = CookieActor(cookie, node, _engine.element(node, _dropFrom));
    _actors[cookie.id] = actor;
    _shown.add(actor);
    notifyListeners();
    actor.element.run(along, _dropPath(slot(jar.length - 1, jar.length)));
    _settle(jar, except: cookie);
  }

  void _leave(Cookie cookie, List<Cookie> jar) {
    final actor = _actors.remove(cookie.id);
    if (actor == null) return;
    _burst(actor.node.pose);
    final side = _random() < 0.5 ? -1.0 : 1.0;
    actor.element.removeWith(
      throwOut,
      ThrowOutParams(
        vx: side * 260,
        vy: -760,
        gravity: 1900,
        spin: side * 420,
        ms: 750,
      ),
    );
    _settle(jar);
  }

  /// A swoop from [_dropFrom] that leaves heading down-right and lands heading straight down on
  /// [to]. With `rotate`, the cookie turns with the path: from its -50 at the start, by the 50
  /// degrees the heading turns, to 0 in its slot.
  static AlongParams _dropPath(Pose to) {
    final x0 = _dropFrom['x']!;
    final y0 = _dropFrom['y']!;
    final x3 = to['x'] ?? 0;
    final y3 = to['y'] ?? 0;
    const leave = 200.0;
    final out = _dropHeading * math.pi / 180;
    return AlongParams(
      path: pathOf([
        Cubic(
          x0,
          y0,
          x0 + math.cos(out) * leave,
          y0 + math.sin(out) * leave,
          x3,
          y3 - 160,
          x3,
          y3,
        ),
      ]),
      ms: 700,
      ease: Eases.sineInOut,
      rotate: true,
    );
  }

  /// Springs every cookie in [jar] but [except] to its slot.
  void _settle(List<Cookie> jar, {Cookie? except}) {
    for (final (index, cookie) in jar.indexed) {
      if (cookie == except) continue;
      _actors[cookie.id]?.element.run(
        springTo,
        SpringToParams(to: slot(index, jar.length)),
      );
    }
  }

  /// Throws seven crumbs out from [at].
  void _burst(Pose at) {
    for (var i = 0; i < 7; i += 1) {
      final angle = _random() * math.pi * 2;
      final speed = 120 + _random() * 220;
      _engine
          .element(Crumb(), {
            'x': at['x'] ?? 0,
            'y': at['y'] ?? 0,
            'rotate': _random() * 90,
            'opacity': 1,
          })
          .removeWith(
            throwOut,
            ThrowOutParams(
              vx: math.cos(angle) * speed,
              vy: math.sin(angle) * speed - 200,
              gravity: 900,
              spin: (_random() - 0.5) * 720,
              ms: 550,
            ),
          );
    }
  }

  void _forget(GerakNode node) {
    _shown.removeWhere((actor) => identical(actor.node, node));
    notifyListeners();
  }

  @override
  void dispose() {
    _engine.dispose(); // and with it both writers
    lidNode.dispose();
    super.dispose();
  }
}
