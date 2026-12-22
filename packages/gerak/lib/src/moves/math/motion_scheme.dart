import 'spring.dart';

/// Material 3 motion personality variants for [GerakMotion].
enum MotionSchemeKind {
  /// Balanced, functional motion with minimal bounce for everyday UI transitions.
  standard,

  /// Energetic, responsive spatial springs paired with crisp, non-overshooting effects.
  expressive,
}

/// A trio of [fast], [normal], and [slow] [SpringOptions] tokens for a motion category.
final class MotionSpringGroup {
  /// High-stiffness spring for small components, micro-interactions, and quick state changes.
  final SpringOptions fast;

  /// Medium-stiffness spring for cards, sheets, and medium-distance transitions.
  final SpringOptions normal;

  /// Low-stiffness spring for full-screen transitions and large spatial movements.
  final SpringOptions slow;

  /// Creates a group of [fast], [normal], and [slow] spring tokens.
  const MotionSpringGroup({
    required this.fast,
    required this.normal,
    required this.slow,
  });

  /// Returns a copy of this group with the given [fast], [normal], or [slow] springs replaced.
  MotionSpringGroup copyWith({
    SpringOptions? fast,
    SpringOptions? normal,
    SpringOptions? slow,
  }) {
    return MotionSpringGroup(
      fast: fast ?? this.fast,
      normal: normal ?? this.normal,
      slow: slow ?? this.slow,
    );
  }
}

/// Material 3 spring motion tokens split into [spatial] and [effects] groups.
///
/// Matches Compose Material 3 `MotionScheme` unit-mass spring specifications:
/// - [spatial] springs animate position, size, scale, and rotation (allowing subtle bounce).
/// - [effects] springs animate opacity and color (critically damped with zero overshoot).
final class GerakMotion {
  /// Springs for spatial properties such as position, bounds, scale, and rotation.
  final MotionSpringGroup spatial;

  /// Critically damped springs for visual effects such as opacity and color, with zero overshoot.
  final MotionSpringGroup effects;

  /// Default spatial spring tokens for the Material 3 standard motion scheme:
  /// `fast` (`stiffness: 1400, ratio: 0.9`), `normal` (`700, 0.9`), and `slow` (`300, 0.9`).
  static const MotionSpringGroup standardSpatial = MotionSpringGroup(
    fast: SpringOptions(stiffness: 1400, damping: 67.349832961930957),
    normal: SpringOptions(stiffness: 700, damping: 47.623523599162631),
    slow: SpringOptions(stiffness: 300, damping: 31.176914536239796),
  );

  /// Default effects spring tokens for the Material 3 standard motion scheme:
  /// critically damped (`ratio: 1.0`) at `fast` (`3800`), `normal` (`1600`), and `slow` (`800`).
  static const MotionSpringGroup standardEffects = MotionSpringGroup(
    fast: SpringOptions(stiffness: 3800, damping: 123.28828005937953),
    normal: SpringOptions(stiffness: 1600, damping: 80),
    slow: SpringOptions(stiffness: 800, damping: 56.568542494923804),
  );

  /// Default spatial spring tokens for the Material 3 expressive motion scheme:
  /// `fast` (`stiffness: 800, ratio: 0.6`), `normal` (`380, 0.8`), and `slow` (`200, 0.8`).
  static const MotionSpringGroup expressiveSpatial = MotionSpringGroup(
    fast: SpringOptions(stiffness: 800, damping: 33.941125496954278),
    normal: SpringOptions(stiffness: 380, damping: 31.189741903388683),
    slow: SpringOptions(stiffness: 200, damping: 22.627416997969522),
  );

  /// Default effects spring tokens for the Material 3 expressive motion scheme:
  /// critically damped (`ratio: 1.0`) at `fast` (`3800`), `normal` (`1600`), and `slow` (`800`).
  static const MotionSpringGroup expressiveEffects = standardEffects;

  /// Prebuilt compile-time constant [GerakMotion.standard] scheme with default tokens.
  static const GerakMotion standardDefaults = GerakMotion.standard();

  /// Prebuilt compile-time constant [GerakMotion.expressive] scheme with default tokens.
  static const GerakMotion expressiveDefaults = GerakMotion.expressive();

  /// Creates a custom motion scheme from explicit [spatial] and [effects] spring groups.
  const GerakMotion({required this.spatial, required this.effects});

  /// Creates a standard Material 3 motion scheme, optionally overriding [spatial] or [effects].
  const GerakMotion.standard({
    MotionSpringGroup? spatial,
    MotionSpringGroup? effects,
  }) : spatial = spatial ?? standardSpatial,
       effects = effects ?? standardEffects;

  /// Creates an expressive Material 3 motion scheme, optionally overriding [spatial] or [effects].
  const GerakMotion.expressive({
    MotionSpringGroup? spatial,
    MotionSpringGroup? effects,
  }) : spatial = spatial ?? expressiveSpatial,
       effects = effects ?? expressiveEffects;

  /// Returns the default [GerakMotion] scheme corresponding to [kind].
  factory GerakMotion.of(MotionSchemeKind kind) {
    switch (kind) {
      case MotionSchemeKind.standard:
        return standardDefaults;
      case MotionSchemeKind.expressive:
        return expressiveDefaults;
    }
  }

  /// Returns a copy of this motion scheme with [spatial] or [effects] replaced.
  GerakMotion copyWith({
    MotionSpringGroup? spatial,
    MotionSpringGroup? effects,
  }) {
    return GerakMotion(
      spatial: spatial ?? this.spatial,
      effects: effects ?? this.effects,
    );
  }
}
