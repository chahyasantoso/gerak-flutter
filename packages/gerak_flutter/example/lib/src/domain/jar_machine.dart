import 'jar_effect.dart';
import 'jar_event.dart';
import 'jar_state.dart';

/// One step of the machine: the state after an event, and what changed.
typedef JarStep = ({JarState state, JarEffect effect});

/// The jar's rules as one pure function: the same state and event always give the same step.
JarStep transition(JarState state, JarEvent event) => switch ((state, event)) {
  (OpenJar(:final cookies), AddCookie(:final cookie)) when !state.isFull => (
    state: OpenJar([...cookies, cookie]),
    effect: CookieAdded(cookie, [...cookies, cookie]),
  ),
  (OpenJar(:final cookies), TakeCookie()) when cookies.isNotEmpty => (
    state: OpenJar(cookies.sublist(0, cookies.length - 1)),
    effect: CookieTaken(cookies.last, cookies.sublist(0, cookies.length - 1)),
  ),
  (OpenJar(:final cookies), ToggleLid()) => (
    state: SealedJar(cookies),
    effect: const LidMoved(sealed: true),
  ),
  (SealedJar(:final cookies), ToggleLid()) => (
    state: OpenJar(cookies),
    effect: const LidMoved(sealed: false),
  ),
  (OpenJar(), AddCookie() || TakeCookie()) ||
  (
    SealedJar(),
    AddCookie() || TakeCookie(),
  ) => (state: state, effect: const Unchanged()),
};
