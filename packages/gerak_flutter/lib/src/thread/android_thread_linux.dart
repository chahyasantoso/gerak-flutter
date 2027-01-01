import 'dart:ffi';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'thread_class.dart';

/// The thread that calls, or null off Android.
///
/// It goes by the system the app really runs on: a test on a computer that plays an Android phone
/// has none of its calls.
ThreadClass? androidThread() =>
    Platform.isAndroid ? const _LinuxThread() : null;

@Native<Int32 Function(Int32)>(symbol: 'sched_getscheduler', isLeaf: true)
external int _classOf(int thread);

@Native<Int32 Function(Int32, Int32, Pointer<Int32>)>(
  symbol: 'sched_setscheduler',
  isLeaf: true,
)
external int _setClass(int thread, int policy, Pointer<Int32> priority);

/// The calling thread, whichever it is, as Linux knows it.
final class _LinuxThread implements ThreadClass {
  const _LinuxThread();

  static const _caller = 0;

  /// The only priority there is in the normal class.
  static final Int32List _noPriority = Int32List(1);

  @override
  int read() => _classOf(_caller);

  @override
  void write(int policy) => _setClass(_caller, policy, _noPriority.address);
}
