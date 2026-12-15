import 'cookie.dart';

/// What the user asks of the jar.
sealed class JarEvent {
  const JarEvent();
}

/// Put [cookie] in, on top.
final class AddCookie extends JarEvent {
  final Cookie cookie;
  const AddCookie(this.cookie);
}

/// Take the top cookie out.
final class TakeCookie extends JarEvent {
  const TakeCookie();
}

/// Close the lid if it is open, or open it if it is closed.
final class ToggleLid extends JarEvent {
  const ToggleLid();
}
