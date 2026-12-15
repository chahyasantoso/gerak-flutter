import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../../motion/helix_card.dart';
import '../card_layer.dart';
import 'bent_mesh.dart';
import 'snapshot.dart';

/// The cards bent round the helix: each card is still built as a normal widget, kept hidden in a
/// [Snapshot], and its picture is drawn on a [BentMesh] through the same transform and perspective
/// a flat card gets. A picture is taken again only when its card repaints. A pointer going down on
/// a bent card is traced back through the curve and handed to the real card at that spot, so its
/// own gestures still work.
class CurvedCardLayer extends StatefulWidget {
  final List<HelixCard> cards;
  final HelixItemBuilder itemBuilder;
  final void Function(int index)? onTap;

  /// The size each card lays out at.
  final Size cardSize;

  /// The cylinder the cards bend round: the helix's radius.
  final double radius;

  /// The shared perspective, as [CardLayer]'s.
  final double distance;

  /// What a screen reader says for card [index].
  final String Function(int index) label;

  /// How far each card's picture reaches past its box, so its shadow bends with it.
  final double bleed;

  const CurvedCardLayer({
    super.key,
    required this.cards,
    required this.itemBuilder,
    required this.cardSize,
    required this.radius,
    this.onTap,
    this.distance = 900,
    this.label = _defaultLabel,
    this.bleed = 16,
  });

  static String _defaultLabel(int index) => 'Card ${index + 1}';

  @override
  State<CurvedCardLayer> createState() => _CurvedCardLayerState();
}

class _CurvedCardLayerState extends State<CurvedCardLayer> {
  final Map<GerakNode, SnapshotImage> _images = {};
  late BentMesh _mesh;

  @override
  void initState() {
    super.initState();
    _mesh = _meshOf(widget);
  }

  /// The card's box with its bleed on every side, bent round the helix.
  static BentMesh _meshOf(CurvedCardLayer layer) => BentMesh(
    Size(
      layer.cardSize.width + 2 * layer.bleed,
      layer.cardSize.height + 2 * layer.bleed,
    ),
    radius: layer.radius,
    columns: 18,
  );

  @override
  void didUpdateWidget(CurvedCardLayer old) {
    super.didUpdateWidget(old);
    if (old.cardSize != widget.cardSize ||
        old.radius != widget.radius ||
        old.bleed != widget.bleed) {
      _mesh = _meshOf(widget);
    }
    final kept = {for (final card in widget.cards) card.node};
    _images.removeWhere((node, image) {
      if (kept.contains(node)) return false;
      // Disposed after this frame, once the snapshot that holds it is gone.
      WidgetsBinding.instance.addPostFrameCallback((_) => image.dispose());
      return true;
    });
  }

  @override
  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  SnapshotImage _imageOf(GerakNode node) =>
      _images.putIfAbsent(node, SnapshotImage.new);

  List<_Shown> _shown(Size layer) {
    final shown = [
      for (final card in widget.cards)
        _Shown(
          card,
          _imageOf(card.node),
          cardMatrix(
            layer: layer,
            card: widget.cardSize,
            node: card.node.transform,
            distance: widget.distance,
          )..translateByDouble(-widget.bleed, -widget.bleed, 0, 1),
          _mesh,
        ),
    ];
    // Far to near, as DepthStack paints.
    shown.sort((a, b) => a.depth.compareTo(b.depth));
    return shown;
  }

  /// Hands a pointer going down on a bent card to the real card, at the spot under it.
  void _down(PointerDownEvent event, Size layer, RenderBox self) {
    final at = self.globalToLocal(event.position);
    for (final shown in _shown(layer).reversed) {
      if (shown.card.node.opacity <= 0.01) continue;
      final padded = shown.locate(at);
      if (padded == null) continue;
      final spot = padded - Offset(widget.bleed, widget.bleed);
      // The shadow around the card is drawn but takes no taps.
      if (!(Offset.zero & widget.cardSize).contains(spot)) continue;
      final box = shown.image.box;
      if (box == null || !box.attached) return;
      final result = BoxHitTestResult();
      if (!box.hitTest(result, position: spot)) return;
      // The card's spot for this pointer's global point; later moves follow by the same shift.
      final shift = Matrix4.translationValues(
        spot.dx - event.position.dx,
        spot.dy - event.position.dy,
        0,
      );
      for (final entry in result.path) {
        final into = (entry.transform ?? Matrix4.identity()) * shift;
        entry.target.handleEvent(event.transformed(into), entry);
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nodes = [for (final card in widget.cards) card.node];
    final images = [for (final card in widget.cards) _imageOf(card.node)];
    return SizedBox.expand(
      child: LayoutBuilder(
        builder: (context, box) {
          final layer = box.biggest;
          return Stack(
            alignment: Alignment.center,
            children: [
              for (final card in widget.cards)
                Snapshot(
                  key: ObjectKey(card.node),
                  image: _imageOf(card.node),
                  bleed: widget.bleed,
                  child: SizedBox.fromSize(
                    size: widget.cardSize,
                    child: GestureDetector(
                      onTap: widget.onTap == null
                          ? null
                          : () => widget.onTap!(card.index),
                      child: widget.itemBuilder(context, card.index),
                    ),
                  ),
                ),
              Positioned.fill(
                child: Builder(
                  builder: (context) => Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (event) => _down(
                      event,
                      layer,
                      context.findRenderObject()! as RenderBox,
                    ),
                    child: CustomPaint(
                      painter: _BentPainter(
                        shown: () => _shown(layer),
                        repaint: Listenable.merge([...nodes, ...images]),
                        label: widget.label,
                        onTap: widget.onTap,
                        direction: Directionality.of(context),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The matrix that takes a spot in a card's own box to the layer: the shared perspective about the
/// layer's middle, the card centred in the layer, then the node's transform about the card's middle,
/// as `Perspective`, a centred `DepthStack` and `Moved` do for a flat card.
Matrix4 cardMatrix({
  required Size layer,
  required Size card,
  required Matrix4? node,
  required double distance,
}) {
  final middle = layer.center(Offset.zero);
  final perspective = Matrix4.translationValues(middle.dx, middle.dy, 0)
    ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / distance))
    ..multiply(Matrix4.translationValues(-middle.dx, -middle.dy, 0));
  final origin = Offset(
    (layer.width - card.width) / 2,
    (layer.height - card.height) / 2,
  );
  final half = card.center(Offset.zero);
  return perspective
    ..multiply(Matrix4.translationValues(origin.dx, origin.dy, 0))
    ..multiply(Matrix4.translationValues(half.dx, half.dy, 0))
    ..multiply(node ?? Matrix4.identity())
    ..multiply(Matrix4.translationValues(-half.dx, -half.dy, 0));
}

/// One card as drawn this frame.
final class _Shown {
  final HelixCard card;
  final SnapshotImage image;
  final Matrix4 matrix;
  final BentMesh mesh;
  late final List<Offset> projected = mesh.project(matrix);
  late final List<double> nearness = [
    for (final point in mesh.points) nearnessOf(matrix, point),
  ];

  _Shown(this.card, this.image, this.matrix, this.mesh);

  double get depth => card.node.pose['depth'] ?? 0;

  Offset? locate(Offset at) => mesh.locate(at, projected, nearness: nearness);
}

class _BentPainter extends CustomPainter {
  final List<_Shown> Function() shown;
  final String Function(int index) label;
  final void Function(int index)? onTap;
  final TextDirection direction;

  _BentPainter({
    required this.direction,
    required this.shown,
    required Listenable repaint,
    required this.label,
    required this.onTap,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    for (final card in shown()) {
      final image = card.image.image;
      final opacity = card.card.node.opacity;
      if (image == null || opacity <= 0) continue;
      final ratio = card.image.ratio;
      final vertices = ui.Vertices(
        VertexMode.triangles,
        card.projected,
        textureCoordinates: [for (final p in card.mesh.flat) p * ratio],
        indices: card.mesh.triangles,
      );
      final paint = Paint()
        ..shader = ImageShader(
          image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        )
        // With no vertex colours, the paint's colour stands in for them and is blended with the
        // picture: white, modulated, leaves the picture as it is, faded by the node's opacity.
        ..color = Color.fromRGBO(255, 255, 255, opacity);
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
      vertices.dispose();
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final card in shown().reversed)
          if (card.card.node.opacity > 0.3)
            CustomPainterSemantics(
              key: ValueKey(card.card.node),
              rect: BentMesh.bounds(card.projected),
              properties: SemanticsProperties(
                label: label(card.card.index),
                textDirection: direction,
                button: onTap != null,
                onTap: onTap == null ? null : () => onTap!(card.card.index),
              ),
            ),
      ];

  @override
  bool shouldRepaint(_BentPainter old) => true;

  @override
  bool shouldRebuildSemantics(_BentPainter old) => true;
}
