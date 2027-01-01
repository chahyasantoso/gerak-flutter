import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/jar_state.dart';
import '../motion/title_stage.dart';
import '../state/jar_controller.dart';
import 'palette.dart';

/// A line under the title that says what is in the jar. Each time it changes, the old words lift
/// away and the new ones rise in, letter by letter: gerak_flutter's [SwapText].
class JarStatus extends StatelessWidget {
  const JarStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final jar = context.watch<JarController>();
    return SizedBox(
      width: 320,
      height: 24,
      child: SwapText(
        jarStatus(jar.state),
        key: const ValueKey<String>('status'),
        engine: context.read<TitleStage>().engine,
        name: 'status',
        style: const TextStyle(fontSize: 16, color: Palette.ink),
      ),
    );
  }
}

/// What the status line says for [state].
String jarStatus(JarState state) {
  final cookies = state.cookies;
  final count =
      '${cookies.length} ${cookies.length == 1 ? 'cookie' : 'cookies'}';
  return switch (state) {
    SealedJar() when cookies.isEmpty => 'Sealed, and empty',
    SealedJar() => 'Sealed with $count',
    OpenJar() when cookies.isEmpty => 'An empty jar',
    OpenJar() when state.isFull => 'Full: $count',
    OpenJar() => '$count, ${cookies.last.flavour.name} on top',
  };
}
