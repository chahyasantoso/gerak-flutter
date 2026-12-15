import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/title_stage.dart';

/// The page's title, each letter moved by the [TitleStage].
class JarTitle extends StatelessWidget {
  const JarTitle({super.key});

  @override
  Widget build(BuildContext context) => SplitText(
    context.read<TitleStage>().split,
    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
  );
}
