import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../motion/tour_stage.dart';

/// The scrubber for the tour's timeline, while a tour runs.
class TourBar extends StatelessWidget {
  const TourBar({super.key});

  @override
  Widget build(BuildContext context) {
    final timeline = context.watch<TourStage>().timeline;
    return timeline == null
        ? const SizedBox.shrink()
        : Scrubber(timeline: timeline);
  }
}
