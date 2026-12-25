import 'package:flutter/widgets.dart';

import 'src/ui/artwork_page.dart';
import 'src/ui/grain.dart';
import 'src/ui/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MotionArtApp(grain: await Grain.make()));
}

class MotionArtApp extends StatelessWidget {
  final Grain grain;

  const MotionArtApp({super.key, required this.grain});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Motion artwork',
    color: Carried.ball,
    debugShowCheckedModeBanner: false,
    builder: (context, _) => ArtworkPage(grain: grain),
  );
}
