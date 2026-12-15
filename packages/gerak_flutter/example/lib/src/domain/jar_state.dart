import 'cookie.dart';

/// How many cookies the jar holds at most.
const jarCapacity = 6;

/// The jar as the state machine sees it: open or sealed, with its cookies bottom row first.
sealed class JarState {
  final List<Cookie> cookies;
  const JarState(this.cookies);

  bool get isFull => cookies.length >= jarCapacity;
}

/// The lid is up: cookies can go in and come out.
final class OpenJar extends JarState {
  const OpenJar([super.cookies = const []]);
}

/// The lid is down: nothing goes in or out until it opens.
final class SealedJar extends JarState {
  const SealedJar(super.cookies);
}
