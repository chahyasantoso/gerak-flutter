import 'cookie.dart';

/// What changed in a step, for whoever shows it.
sealed class JarEffect {
  const JarEffect();
}

/// The event changed nothing: the jar was sealed, full or empty.
final class Unchanged extends JarEffect {
  const Unchanged();
}

/// [cookie] went in; [jar] is every cookie now in it, bottom row first.
final class CookieAdded extends JarEffect {
  final Cookie cookie;
  final List<Cookie> jar;
  const CookieAdded(this.cookie, this.jar);
}

/// [cookie] came out; [jar] is every cookie left.
final class CookieTaken extends JarEffect {
  final Cookie cookie;
  final List<Cookie> jar;
  const CookieTaken(this.cookie, this.jar);
}

/// The lid closed ([sealed]) or opened.
final class LidMoved extends JarEffect {
  final bool sealed;
  const LidMoved({required this.sealed});
}
