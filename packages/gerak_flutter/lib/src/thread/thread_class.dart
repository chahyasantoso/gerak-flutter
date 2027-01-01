/// The class a thread is in, as Linux numbers it: the normal one, a real-time one, which comes before
/// every normal thread, or another.
abstract interface class ThreadClass {
  /// The class the thread is in, or a negative number if the system doesn't tell.
  int read();

  /// Asks for the class [policy]. The system may refuse.
  void write(int policy);
}

/// Gives back the real-time class that a phone has put a thread in.
extension GiveBackRealTime on ThreadClass {
  /// `SCHED_OTHER`.
  static const _normal = 0;

  /// `SCHED_FIFO` and `SCHED_RR`.
  static const _realTime = {1, 2};

  /// `SCHED_RESET_ON_FORK`, the mark that a new thread starts out in the normal class. An app
  /// may not take it away, so a wish without it is refused.
  static const _resetOnFork = 0x40000000;

  /// Puts a real-time thread back in the normal class.
  ///
  /// A phone may make the thread that draws real-time for about a second after a touch, to answer
  /// faster. But Linux moves only a normal thread to a fast core when it has a lot to do, so a
  /// real-time one can spend that second on a slow core while the fast ones are nearly idle. On a
  /// Poco X6 a frame then took 17.5 ms in place of 3.2.
  void giveBackRealTime() {
    final now = read();
    final mark = now & _resetOnFork;
    if (_realTime.contains(now ^ mark)) write(_normal | mark);
  }
}
