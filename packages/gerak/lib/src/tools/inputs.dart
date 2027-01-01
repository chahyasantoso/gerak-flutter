import 'motion.dart' show MotionInputs;

/// One input of a motion, declared once with its name and its typed function: the app calls it
/// as a function (`look(dir)`), and [inputsOf] puts it in the [MotionInputs] map a check script
/// calls by name. A typo in the app's call, or a wrong argument, is then a compile error, and the
/// names the check sees can't drift from the ones the app uses.
///
/// ```dart
/// final class Lamp {
///   final Input<double> dim;
///   final Input0 off;
///   Lamp({required this.dim, required this.off});
///   // Off: the same inputs, each doing nothing.
///   Lamp.idle() : dim = Input.idle('dim'), off = Input0.idle('off');
///   MotionInputs get inputs => inputsOf([dim, off]);
/// }
///
/// Lamp lampWith<N>(MotionScene<N> scene) {
///   final glow = scene.engine.element(scene.node('glow'), const {'opacity': 1});
///   return Lamp(
///     dim: Input('dim', (double to) => glow.run(springTo, SpringToParams(to: {'opacity': to}))),
///     off: Input0('off', () => glow.run(easeTo, const EaseToParams(to: {'opacity': 0}, ms: 200))),
///   );
/// }
///
/// // For `dart run gerak:check`: the same motion as a map.
/// MotionInputs lamp<N>(MotionScene<N> scene) => lampWith(scene).inputs;
/// ```
sealed class MotionInput {
  /// The name a check script calls it by.
  String get name;

  /// The function the check calls with the script's `args`, which arrive as JSON values: a
  /// number as a [double]. It turns each into the argument's type: a whole number for an `int`,
  /// any number for a `double`.
  Function get untyped;
}

/// An input that takes no arguments.
final class Input0 implements MotionInput {
  @override
  final String name;
  final void Function() _run;

  const Input0(this.name, this._run);

  /// An input that does nothing, for a part the app switches off.
  const Input0.idle(this.name) : _run = _nothing;

  /// Runs the input.
  void call() => _run();

  @override
  Function get untyped => _run;
}

/// An input that takes one argument of type [A].
final class Input<A> implements MotionInput {
  @override
  final String name;
  final void Function(A a) _run;

  const Input(this.name, this._run);

  /// An input that does nothing, for a part the app switches off.
  Input.idle(this.name) : _run = _nothing1;

  /// Runs the input.
  void call(A a) => _run(a);

  @override
  Function get untyped =>
      (Object? a) => _run(_as<A>(a, name, 0));
}

/// An input that takes two arguments, of types [A] and [B].
final class Input2<A, B> implements MotionInput {
  @override
  final String name;
  final void Function(A a, B b) _run;

  const Input2(this.name, this._run);

  /// An input that does nothing, for a part the app switches off.
  Input2.idle(this.name) : _run = _nothing2;

  /// Runs the input.
  void call(A a, B b) => _run(a, b);

  @override
  Function get untyped =>
      (Object? a, Object? b) => _run(_as<A>(a, name, 0), _as<B>(b, name, 1));
}

/// An input that takes three arguments, of types [A], [B] and [C].
final class Input3<A, B, C> implements MotionInput {
  @override
  final String name;
  final void Function(A a, B b, C c) _run;

  const Input3(this.name, this._run);

  /// An input that does nothing, for a part the app switches off.
  Input3.idle(this.name) : _run = _nothing3;

  /// Runs the input.
  void call(A a, B b, C c) => _run(a, b, c);

  @override
  Function get untyped =>
      (Object? a, Object? b, Object? c) =>
          _run(_as<A>(a, name, 0), _as<B>(b, name, 1), _as<C>(c, name, 2));
}

/// The map a check calls by name, made from typed [inputs]. Two inputs with one name are an
/// error.
MotionInputs inputsOf(Iterable<MotionInput> inputs) {
  final map = <String, Function>{};
  for (final input in inputs) {
    if (map.containsKey(input.name)) {
      throw ArgumentError.value(
        input.name,
        'inputs',
        'two inputs are named "${input.name}"',
      );
    }
    map[input.name] = input.untyped;
  }
  return map;
}

/// [value], from a check script, as the argument type [T].
T _as<T>(Object? value, String name, int place) {
  if (value is T) return value;
  if (value is num) {
    if (0.5 is T) return value.toDouble() as T;
    if (value == value.roundToDouble() && 0 is T) return value.toInt() as T;
  }
  throw ArgumentError(
    'input "$name" takes a $T as argument ${place + 1}, not ${value.runtimeType} $value',
  );
}

void _nothing() {}
void _nothing1(Object? _) {}
void _nothing2(Object? _, Object? _) {}
void _nothing3(Object? _, Object? _, Object? _) {}
