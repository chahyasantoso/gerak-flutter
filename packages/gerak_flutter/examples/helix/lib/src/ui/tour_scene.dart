import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../motion/tour_stage.dart';
import 'card_layer.dart';

/// The tour's cards, moved by its timeline.
class TourScene extends StatelessWidget {
  const TourScene({super.key});

  @override
  Widget build(BuildContext context) => CardLayer(
    cards: context.watch<TourStage>().cards,
    itemBuilder: context.read<HelixItemBuilder>(),
  );
}
