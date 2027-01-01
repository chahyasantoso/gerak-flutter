import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/catalogue.dart';
import '../motion/shop_stage.dart';
import '../state/shop_controller.dart';
import 'look.dart';
import 'type.dart';

/// The panel's index, as a magazine's contents line: All, then each category, in small capitals.
/// The chosen topic is in ink, the others quieter, and a red line under the chosen one springs
/// to the next when another is tapped. It scrolls sideways when it does not fit.
class TopicIndex extends StatefulWidget {
  const TopicIndex({super.key});

  /// The index's height.
  static const height = 40.0;

  @override
  State<TopicIndex> createState() => _TopicIndexState();
}

/// A topic's words in the index.
TextStyle _topicStyle(Color colour) => labelStyle(colour);

/// The room between two topics, the dot between them included.
const _gap = 30.0;

/// How far the index starts from the panel's edge.
const _inset = 20.0;

class _TopicIndexState extends State<TopicIndex> {
  /// Where the line was last sent.
  ({double x, double width})? _underlined;

  /// Every topic's label, All first; null stands for All.
  static final _topics = <(ToyCategory?, String)>[
    (null, 'ALL'),
    for (final category in ToyCategory.values)
      (category, category.label.toUpperCase()),
  ];

  /// Where each topic starts across the index, and how wide it is, from its words in the [style]
  /// they are drawn in.
  List<({double x, double width})> _spans(TextStyle style, TextScaler scaler) {
    var x = 0.0;
    return [
      for (final (_, label) in _topics)
        () {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout();
          final full = painter.width;
          painter.dispose();
          // Letter spacing trails the last letter too; the line stops at the letter.
          final span = (x: x, width: full - 1.8);
          x += full + _gap;
          return span;
        }(),
    ];
  }

  /// Springs the line to [filter]'s topic; the first time it is simply there.
  void _underline(ToyCategory? filter) {
    // As a [Text] makes its style: over the font and size it inherits, and bold if asked for.
    var style = DefaultTextStyle.of(context).style
        .merge(_topicStyle(const Color(0xFF000000)));
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final index = _topics.indexWhere((topic) => topic.$1 == filter);
    final span = _spans(style, MediaQuery.textScalerOf(context))[index];
    if (span == _underlined) return;
    _underlined = span;
    context.read<ShopStage>().underline(span.x, span.width);
  }

  @override
  Widget build(BuildContext context) {
    final filter = context.select<ShopController, ToyCategory?>(
      (c) => c.state.filter,
    );
    final look = ShopLook.of(context);
    final fade = FadeScope.of(context);
    _underline(filter);
    final stage = context.read<ShopStage>();
    return SizedBox(
      height: TopicIndex.height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _inset),
        child: Stack(
          children: [
            Row(
              children: [
                for (final (i, (category, label)) in _topics.indexed) ...[
                  if (i > 0)
                    SizedBox(
                      width: _gap,
                      child: Center(
                        child: Text(
                          '·',
                          style: _topicStyle(fadeColour(look.dim, fade)),
                        ),
                      ),
                    ),
                  _Topic(
                    key: ValueKey<String>('chip ${category?.name ?? 'all'}'),
                    label: label,
                    on: filter == category,
                    onTap: () =>
                        context.read<ShopController>().choose(category),
                  ),
                ],
              ],
            ),
            Positioned(
              left: 0,
              bottom: 6,
              child: Moved(
                node: stage.indexLine,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: indexLineWidth,
                  height: 2,
                  child: ColoredBox(color: fadeColour(look.accent, fade)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Topic extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;

  const _Topic({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final look = ShopLook.of(context);
    final fade = FadeScope.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: TopicIndex.height,
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: _topicStyle(fadeColour(on ? look.ink : look.dim, fade)),
            ),
          ),
        ),
      ),
    );
  }
}
