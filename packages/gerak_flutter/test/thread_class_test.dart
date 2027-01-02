import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/steady_frames.dart' show drawingThread;
import 'package:gerak_flutter/src/thread/thread_class.dart';

/// What Linux calls the classes, with the mark "a new thread starts out normal" as the phone sets it.
const _normal = 0, _fifo = 1, _roundRobin = 2, _batch = 3, _idle = 5;
const _mark = 0x40000000;

class _Thread implements ThreadClass {
  _Thread(this.policy);

  int policy;
  final List<int> asked = [];

  @override
  int read() => policy;

  @override
  void write(int policy) {
    asked.add(policy);
    this.policy = policy;
  }
}

class _Binding extends AutomatedTestWidgetsFlutterBinding with SteadyFrames {}

void main() {
  final binding = _Binding();

  group('giveBackRealTime', () {
    test('leaves alone a thread that is not real-time', () {
      for (final policy in [
        _normal,
        _batch,
        _idle,
      ].expand((policy) => [policy, policy | _mark])) {
        final thread = _Thread(policy)..giveBackRealTime();
        expect(thread.asked, isEmpty);
      }
    });

    test('makes a real-time thread normal', () {
      for (final policy in [_fifo, _roundRobin]) {
        expect((_Thread(policy)..giveBackRealTime()).policy, _normal);
      }
    });

    test('keeps the mark, which an app may not take away', () {
      final thread = _Thread(_fifo | _mark)..giveBackRealTime();
      expect(thread.policy, _normal | _mark);
    });

    test('leaves alone a phone that does not tell', () {
      expect((_Thread(-1)..giveBackRealTime()).asked, isEmpty);
    });
  });

  test('there is no such thread off Android', () {
    expect(drawingThread, isNull);
  });

  testWidgets('a steady app gives the real-time class back as a frame begins', (
    tester,
  ) async {
    final thread = drawingThread = _Thread(_fifo | _mark);
    addTearDown(() => drawingThread = null);
    final classes = <int>[];
    binding
      ..scheduleFrameCallback((_) => classes.add(thread.policy))
      ..handleBeginFrame(Duration.zero)
      ..handleDrawFrame();
    expect(classes, [_normal | _mark]);
  });
}
