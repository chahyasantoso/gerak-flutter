import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/helix_controller.dart';
import 'browse_scene.dart';
import 'controls.dart';
import 'tour_bar.dart';
import 'tour_scene.dart';

/// The title, the helix, the controls, and the scrubber during a tour.
class HelixPage extends StatelessWidget {
  const HelixPage({super.key});

  @override
  Widget build(BuildContext context) {
    final touring = context.select<HelixController, bool>((c) => c.isTouring);
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 28, bottom: 8),
          child: Text(
            'Helix',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: ClipRect(
            child: touring ? const TourScene() : const BrowseScene(),
          ),
        ),
        const Padding(padding: EdgeInsets.all(16), child: Controls()),
        const TourBar(),
      ],
    );
  }
}
