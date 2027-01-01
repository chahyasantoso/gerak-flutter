import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/theater.dart';

import '../domain/order_state.dart';
import '../motion/order_roles.dart';
import '../state/order_controller.dart';
import 'palette.dart';
import 'parts/pill_button.dart';

/// Standalone wrapper for the Order demo page, useful in tests.
class OrderApp extends StatelessWidget {
  /// Optional clock for tests.
  final Clock? clock;

  /// Creates an [OrderApp].
  const OrderApp({super.key, this.clock});

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: DefaultTextStyle(
      style: const TextStyle(fontSize: 16, color: Palette.ink),
      child: ColoredBox(
        color: Palette.paper,
        child: OrderPage(clock: clock),
      ),
    ),
  );
}

/// The Order demo page, driven by [GerakTheater].
class OrderPage extends StatefulWidget {
  /// Optional clock for the page's [GerakStage].
  final Clock? clock;

  /// Creates an [OrderPage].
  const OrderPage({super.key, this.clock});

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  late final GerakStage _stage = GerakStage(clock: widget.clock);
  final OrderController _controller = OrderController();

  @override
  void dispose() {
    _controller.dispose();
    _stage.dispose();
    super.dispose();
  }

  /// The engine's time, which the ring goes by.
  double get _now => _stage.engine.time().current;

  String _label(OrderState state) => switch (state) {
    Packing(:final things) => 'Packing $things items',
    OnItsWay() => 'On its way',
    AtTheDoor() => 'At the door',
    Received() => 'Received',
  };

  @override
  Widget build(BuildContext context) => GerakStageScope(
    stage: _stage,
    // With "Remove animations" on, everything is in its place at once.
    child: GerakMotionScope(
      engine: _stage.engine,
      child: Center(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final state = _controller.state;
            return Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 24,
              children: [
                const Text(
                  'Order',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                SizedBox(
                  width: 280,
                  height: 220,
                  child: GerakTheater<OrderState, Never>(
                    state: state,
                    props: [
                      Prop.of(ringRole, child: const _DeliveryRing()),
                      Prop.of(parcelRole, child: const _ParcelBox()),
                      Prop.of(receiptRole, child: const _ReceiptSlip()),
                      Prop.of(
                        captionRole,
                        child: Text(
                          _label(state),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    PillButton(
                      label: 'Back',
                      onTap: () => _controller.back(_now),
                    ),
                    PillButton(
                      label: 'Next',
                      onTap: () => _controller.next(_now),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _ParcelBox extends StatelessWidget {
  const _ParcelBox();

  @override
  Widget build(BuildContext context) => Container(
    width: 72,
    height: 58,
    decoration: BoxDecoration(
      color: Palette.lid,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Palette.ink, width: 2),
    ),
    alignment: Alignment.topCenter,
    child: Container(width: 18, height: 22, color: Palette.paper),
  );
}

class _ReceiptSlip extends StatelessWidget {
  const _ReceiptSlip();

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 44,
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: Palette.white,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: Palette.ink, width: 1.5),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Container(height: 2, color: Palette.ink),
        Container(height: 2, color: Palette.ink),
        Container(height: 2, color: Palette.ink),
      ],
    ),
  );
}

class _DeliveryRing extends StatelessWidget {
  const _DeliveryRing();

  @override
  Widget build(BuildContext context) {
    final node = GerakTheater.nodeOf(context);
    return Painted(
      node: node,
      size: const Size(116, 116),
      paint: (canvas, size, numbers) {
        final full = numbers['full'] ?? 0;
        final rect = Offset.zero & size;
        final track = Paint()
          ..color = Palette.glassEdge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6;
        final arc = Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 6;
        canvas.drawOval(rect.deflate(6), track);
        canvas.drawArc(
          rect.deflate(6),
          -math.pi / 2,
          math.pi * 2 * full,
          false,
          arc,
        );
      },
    );
  }
}
