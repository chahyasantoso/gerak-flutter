import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:qr/qr.dart';

import '../../domain/catalogue.dart' show formatPrice;
import '../../domain/qris.dart';
import '../../motion/checkout_motion.dart' show qrisCodeSize, qrisShutterTravel;
import '../../motion/checkout_stage.dart';
import '../look.dart';
import '../type.dart';
import 'rolling_price.dart';

// The ticket is paper white in both looks: a code scans best dark on light.
const _paper = Color(0xFFFFFFFF);
const _ink = Color(0xFF17182B);
const _quiet = Color(0xFF6B6E80);
const _rule = Color(0xFFE6E4EC);
const _paid = Color(0xFF1F9D57);

/// The order's QRIS code on a paper ticket: the shop and the amount over the code, how long is
/// left to pay it, and whether it is paid. The code prints in under its shutter (`qris shutter`)
/// as the ticket rises; once [paid], a tick pops in (`qris paid`) as the waiting words fade
/// (`qris waiting`), and so does the button to cancel.
class QrisTicket extends StatefulWidget {
  final CheckoutStage stage;

  /// What the code says: the shop, the amount and the bill number (see [qrisPayload]).
  final String payload;

  /// The amount, in rupiah.
  final int total;

  /// Whether the code was paid.
  final bool paid;

  final ShopLook look;

  /// Called by "Cancel", while it is not yet paid.
  final VoidCallback onCancel;

  const QrisTicket({
    super.key,
    required this.stage,
    required this.payload,
    required this.total,
    required this.paid,
    required this.look,
    required this.onCancel,
  });

  @override
  State<QrisTicket> createState() => _QrisTicketState();
}

class _QrisTicketState extends State<QrisTicket> {
  late QrImage _code = _make(widget.payload);

  // How many seconds are left to pay the code; it stops once it is paid.
  int _left = qrisValidSeconds;
  Timer? _tick;

  static QrImage _make(String payload) => QrImage(
    QrCode(
      payload: QrPayload.fromString(payload),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    ),
  );

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (widget.paid || _left == 0) return;
      setState(() => _left -= 1);
    });
  }

  @override
  void didUpdateWidget(QrisTicket old) {
    super.didUpdateWidget(old);
    if (old.payload != widget.payload) _code = _make(widget.payload);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String get _clock =>
      '${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final stage = widget.stage;
    final accent = widget.look.accent;
    return DecoratedBox(
      key: const ValueKey<String>('qris ticket'),
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A red band for the shop's look, the scheme's name on it.
          DecoratedBox(
            decoration: BoxDecoration(
              color: accent,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              child: Row(
                children: [
                  const SizedBox.square(
                    dimension: 22,
                    child: CustomPaint(painter: QrisGlyph(color: _paper)),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'QRIS',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: _paper,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Scan to pay',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _paper.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Toy Box',
                  textAlign: TextAlign.center,
                  style: titleStyle(_ink, size: 21),
                ),
                const Text(
                  'NMID $qrisMerchantId',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.4,
                    color: _quiet,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  formatPrice(widget.total),
                  key: const ValueKey<String>('qris amount'),
                  textAlign: TextAlign.center,
                  style: moneyStyle(_ink, size: 28),
                ),
                const SizedBox(height: 10),
                Center(child: _codeBox(stage, accent)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Pay within ',
                      style: TextStyle(fontSize: 13, color: _quiet),
                    ),
                    RollingPrice(
                      _clock,
                      key: const ValueKey<String>('qris left'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 76,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Moved(
                          node: stage.waiting,
                          child: IgnorePointer(
                            ignoring: widget.paid,
                            child: Column(
                              children: [
                                const SizedBox(
                                  height: 28,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox.square(
                                        dimension: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: _quiet,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text(
                                        'Waiting for payment…',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: _ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  key: const ValueKey<String>('qris cancel'),
                                  onPressed: widget.paid
                                      ? null
                                      : widget.onCancel,
                                  style: TextButton.styleFrom(
                                    foregroundColor: accent,
                                  ),
                                  child: const Text('Cancel'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: 28,
                        child: IgnorePointer(
                          child: Moved(
                            node: stage.paidMark,
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox.square(
                                  dimension: 22,
                                  child: CustomPaint(
                                    painter: TickPainter(color: _paid),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Paid. Thank you!',
                                  // As `nameStyle` sets it, kept constant here.
                                  style: TextStyle(
                                    fontFamily: serif,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                    height: 1.2,
                                    color: _paid,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 14, color: _rule),
                const Text(
                  'A pretend code: no money moves, and no app finds this shop.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: _quiet),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The code in a thin frame, under the shutter it prints in from: the shutter's top edge is a
  /// red line, like a printer's.
  Widget _codeBox(CheckoutStage stage, Color accent) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: _rule),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: SizedBox.square(
        dimension: qrisCodeSize,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  key: const ValueKey<String>('qris code'),
                  painter: QrCodePainter(_code, color: _ink),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: qrisShutterTravel,
                child: Moved(
                  node: stage.shutter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.5),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: const SizedBox(height: 2),
                      ),
                      const Expanded(child: ColoredBox(color: _paper)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Draws a QR code's dark modules in [color], on whole pixels and centred in its size.
class QrCodePainter extends CustomPainter {
  final QrImage code;
  final Color color;

  const QrCodePainter(this.code, {required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final count = code.moduleCount;
    final module = math.max(1.0, (size.shortestSide / count).floorToDouble());
    final side = module * count;
    final left = ((size.width - side) / 2).roundToDouble();
    final top = ((size.height - side) / 2).roundToDouble();
    final path = Path();
    for (var row = 0; row < count; row++) {
      var col = 0;
      while (col < count) {
        if (!code.isDark(row, col)) {
          col += 1;
          continue;
        }
        // A run of dark modules along the row, as one rectangle.
        final start = col;
        while (col < count && code.isDark(row, col)) {
          col += 1;
        }
        path.addRect(
          Rect.fromLTWH(
            left + start * module,
            top + row * module,
            (col - start) * module,
            module,
          ),
        );
      }
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(QrCodePainter old) =>
      old.code != code || old.color != color;
}

/// A small QR code's sign: three corner squares and a few modules, in [color].
class QrisGlyph extends CustomPainter {
  final Color color;

  const QrisGlyph({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.shortestSide / 7;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 0.7;
    final fill = Paint()..color = color;
    for (final corner in [Offset.zero, Offset(4 * u, 0), Offset(0, 4 * u)]) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              corner.dx + u * 0.35,
              corner.dy + u * 0.35,
              2.3 * u,
              2.3 * u,
            ),
            Radius.circular(u * 0.4),
          ),
          stroke,
        )
        ..drawRect(Rect.fromLTWH(corner.dx + u, corner.dy + u, u, u), fill);
    }
    for (final (x, y) in [(4.4, 4.4), (5.8, 5.8), (5.8, 4.4), (4.4, 5.8)]) {
      if (x == 5.8 && y == 4.4) continue;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, u * 0.9, u * 0.9), fill);
    }
  }

  @override
  bool shouldRepaint(QrisGlyph old) => old.color != color;
}

/// A payment card's sign: a rounded card with its stripe, in [color].
class CardGlyph extends CustomPainter {
  final Color color;

  const CardGlyph({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = w * 0.7;
    final top = (size.height - h) / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.08;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.04, top, w * 0.92, h),
          Radius.circular(w * 0.12),
        ),
        stroke,
      )
      ..drawRect(
        Rect.fromLTWH(w * 0.04, top + h * 0.26, w * 0.92, h * 0.16),
        Paint()..color = color,
      )
      ..drawRect(
        Rect.fromLTWH(w * 0.18, top + h * 0.64, w * 0.26, h * 0.1),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(CardGlyph old) => old.color != color;
}

/// A white tick on a round badge of [color].
class TickPainter extends CustomPainter {
  final Color color;

  const TickPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas
      ..drawCircle(c, r, Paint()..color = color)
      ..drawPath(
        Path()
          ..moveTo(c.dx - r * 0.42, c.dy + r * 0.02)
          ..lineTo(c.dx - r * 0.1, c.dy + r * 0.34)
          ..lineTo(c.dx + r * 0.46, c.dy - r * 0.3),
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.24
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(TickPainter old) => old.color != color;
}
