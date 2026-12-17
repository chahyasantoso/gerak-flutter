import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/helix_geometry.dart';
import '../motion/helix_stage.dart';
import '../motion/tour_stage.dart';
import '../state/card_shape.dart';
import '../state/lists_controller.dart';
import 'helix_cards.dart';
import 'parts/helix_face.dart';
import 'snap_physics.dart';

/// The helix, turned by a real scroll view laid over it. The scroll view draws nothing: its content
/// is one empty box as tall as the helix is long, so drags, flings, the mouse wheel and the keyboard
/// all scroll with the platform's own physics, snapping to an item. Its offset, in items, is the
/// helix's spin. The cards paint in item order, each over every card before it, as a list's items
/// stack, wherever the helix has turned them. They are bent round the helix, or flat with the Flat
/// switch, and Tour turns the whole helix once on a looping timeline with a scrubber under it.
class HelixSection extends StatefulWidget {
  const HelixSection({super.key});

  @override
  State<HelixSection> createState() => _HelixSectionState();
}

class _HelixSectionState extends State<HelixSection> {
  final _scroll = ScrollController();
  late final HelixStage _stage;
  late final TourStage _tour;
  late final double _rise;

  @override
  void initState() {
    super.initState();
    _stage = context.read<HelixStage>()..scrollTo(0);
    final geometry = context.read<HelixGeometry>();
    _rise = geometry.rise;
    _tour = TourStage(clock: context.read<Clock>(), geometry: geometry);
    _scroll.addListener(() => _stage.scrollTo(_scroll.offset / _rise));
  }

  @override
  void dispose() {
    _tour.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggleTour(int count) {
    if (_tour.touring) {
      _tour.stop();
    } else {
      _tour.start(_stage.spin.round().clamp(0, count - 1), count);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<ListsController>().items;
    final cards = context.watch<HelixStage>().cards;
    final shape = context.watch<CardShapeChoice>();
    Widget face(BuildContext context, int index) => index < items.length
        ? HelixFace(item: items[index])
        : SizedBox.fromSize(size: HelixFace.size);
    String label(int index) =>
        index < items.length ? items[index].title : 'Item ${index + 1}';
    return ListenableBuilder(
      listenable: _tour,
      builder: (context, _) {
        final timeline = _tour.timeline;
        return Column(
          children: [
            Expanded(
              child: ClipRect(
                child: LayoutBuilder(
                  builder: (context, constraints) => Stack(
                    children: [
                      IgnorePointer(
                        child: HelixCards(
                          key: ValueKey(timeline != null),
                          cards: timeline != null ? _tour.cards : cards,
                          itemBuilder: face,
                          cardSize: HelixFace.size,
                          label: label,
                        ),
                      ),
                      // Kept during a tour, so the scroll stays where it was; it takes no input then.
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: timeline != null,
                          child: SingleChildScrollView(
                            key: const Key('helix scroller'),
                            controller: _scroll,
                            physics: SnapPhysics(extent: _rise),
                            child: SizedBox(
                              height:
                                  constraints.maxHeight +
                                  (items.length - 1).clamp(0, items.length) *
                                      _rise,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: items.isEmpty
                        ? null
                        : () => _toggleTour(items.length),
                    child: Text(timeline != null ? 'End tour' : 'Tour'),
                  ),
                  OutlinedButton(
                    onPressed: shape.toggle,
                    child: Text(
                      shape.shape == CardShape.curved ? 'Flat' : 'Curved',
                    ),
                  ),
                ],
              ),
            ),
            if (timeline != null) Scrubber(timeline: timeline),
          ],
        );
      },
    );
  }
}
