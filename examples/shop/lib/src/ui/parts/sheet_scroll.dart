import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Scrolls a list in a sheet that is pulled down from its top: a drag down at the list's top moves
/// the sheet, back up moves the sheet home before the list scrolls, and letting go hands the sheet
/// the finger's speed.
class SheetScrollController extends ScrollController {
  /// Moves the sheet by a finger's step, down when positive, and gives back what it did not use.
  final double Function(double dy) pull;

  /// How far the sheet is pulled down now, in px.
  final double Function() pulled;

  /// The finger let the sheet go at a speed in px a second, down when positive.
  final ValueChanged<double> letGo;

  SheetScrollController({
    required this.pull,
    required this.pulled,
    required this.letGo,
  }) : super(keepScrollOffset: false);

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SheetScrollPosition(
    this,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  final SheetScrollController sheet;

  /// Whether the drag that is going on has moved the sheet.
  bool _pulling = false;

  _SheetScrollPosition(
    this.sheet, {
    required super.physics,
    required super.context,
    super.oldPosition,
  }) : super(keepScrollOffset: false);

  @override
  void applyUserOffset(double delta) {
    var rest = delta;
    final down = delta > 0 && pixels <= minScrollExtent;
    final up = delta < 0 && sheet.pulled() > 0;
    if (down || up) {
      _pulling = true;
      rest = sheet.pull(delta);
    }
    if (rest != 0) super.applyUserOffset(rest);
  }

  @override
  void goBallistic(double velocity) {
    final pulling = _pulling && sheet.pulled() > 0;
    _pulling = false;
    if (!pulling) return super.goBallistic(velocity);
    sheet.letGo(-velocity);
    super.goBallistic(0);
  }
}

/// Tells [onHeight] how tall [child] is, after the frame that laid it out so.
class MeasuredHeight extends SingleChildRenderObjectWidget {
  final ValueChanged<double> onHeight;

  const MeasuredHeight({super.key, required this.onHeight, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasuredHeight(onHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMeasuredHeight).onHeight = onHeight;
}

class _RenderMeasuredHeight extends RenderProxyBox {
  ValueChanged<double> onHeight;
  double? _told;

  _RenderMeasuredHeight(this.onHeight);

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _told) return;
    _told = height;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached && _told == height) onHeight(height);
    });
  }
}
