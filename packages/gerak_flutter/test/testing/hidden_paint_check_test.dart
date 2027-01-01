import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// A large repainting box covered by an overlay.
final class _CoveredScene extends StatefulWidget {
  final Color coverColor;
  final BorderRadius coverRadius;
  final bool repaints;
  final bool liftCoverEarly;

  const _CoveredScene({
    this.coverColor = const Color(0xFF000000),
    this.coverRadius = BorderRadius.zero,
    this.repaints = true,
    this.liftCoverEarly = false,
  });

  @override
  State<_CoveredScene> createState() => _CoveredSceneState();
}

final class _CoveredSceneState extends State<_CoveredScene> {
  final GerakStage _stage = GerakStage();
  final GerakNode _node = GerakNode(name: 'under');
  final GerakNode _cover = GerakNode(name: 'cover');

  @override
  void initState() {
    super.initState();
    _stage.engine
        .element(_node, const {'v': 0})
        .run(easeTo, const EaseToParams(to: {'v': 1}, ms: 600));
    if (widget.liftCoverEarly) {
      _stage.engine
          .element(_cover, const {'y': 0})
          .run(easeTo, const EaseToParams(to: {'y': 600}, ms: 200));
    } else {
      _stage.engine.element(_cover, const {'y': 0});
    }
  }

  @override
  void dispose() {
    _stage.dispose();
    _node.dispose();
    _cover.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget under = widget.repaints
        ? Painted(
            node: _node,
            size: const Size(500, 400),
            paint: (canvas, size, numbers) {
              final v = numbers['v'] ?? 0;
              canvas.drawRect(
                Offset.zero & size,
                Paint()
                  ..color = Color.fromARGB(
                    255,
                    (v * 255).round().clamp(0, 255),
                    120,
                    200,
                  ),
              );
            },
          )
        : const SizedBox(
            width: 500,
            height: 400,
            child: ColoredBox(color: Color(0xFF2E7D32)),
          );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Moved(node: _node, repaintBoundary: true, child: under),
          Moved(
            node: _cover,
            child: ClipRRect(
              borderRadius: widget.coverRadius,
              child: SizedBox(
                width: 500,
                height: 400,
                child: ColoredBox(color: widget.coverColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  final waitScript = SceneScript.parse(
    '{"steps": [{"wait": 650}], "settle": 100}',
  );

  group('HiddenPaintFinding', () {
    testWidgets(
      'flags large RepaintBoundary painted every frame under an opaque cover',
      (tester) async {
        final report = await checkScene(
          tester,
          () => const _CoveredScene(),
          waitScript,
          checkCost: true,
          loadFonts: false,
        );

        final findings = report.structuredFindings
            .whereType<HiddenPaintFinding>()
            .toList();
        expect(findings, hasLength(1), reason: '$report');
        final finding = findings.single;
        expect(finding.label, 'under');
        expect(finding.frames, greaterThanOrEqualTo(20));
        expect(finding.screenShare, greaterThan(0.25));
      },
    );

    testWidgets('passes when the cover is semi-transparent', (tester) async {
      final report = await checkScene(
        tester,
        () => const _CoveredScene(coverColor: Color(0xCC000000)),
        waitScript,
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<HiddenPaintFinding>(),
        isEmpty,
        reason: '$report',
      );
    });

    testWidgets(
      'passes when the cover has rounded corners that let pixels peek out',
      (tester) async {
        final report = await checkScene(
          tester,
          () => const _CoveredScene(
            coverRadius: BorderRadius.all(Radius.circular(32)),
          ),
          waitScript,
          checkCost: true,
          loadFonts: false,
        );

        expect(
          report.structuredFindings.whereType<HiddenPaintFinding>(),
          isEmpty,
          reason: '$report',
        );
      },
    );

    testWidgets('passes when the hidden widget is only painted once', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _CoveredScene(repaints: false),
        waitScript,
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<HiddenPaintFinding>(),
        isEmpty,
        reason: '$report',
      );
    });

    testWidgets('passes when the cover lifts after a short time', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _CoveredScene(liftCoverEarly: true),
        waitScript,
        checkCost: true,
        loadFonts: false,
      );

      expect(
        report.structuredFindings.whereType<HiddenPaintFinding>(),
        isEmpty,
        reason: '$report',
      );
    });
  });
}
