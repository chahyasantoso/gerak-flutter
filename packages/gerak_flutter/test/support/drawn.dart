import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// The first render object of type [T] in the wrappers of the [index]th [Moved], where its pose
/// is drawn: a `Moved` without a builder reads its pose in its render objects, so there are no
/// `Transform` or `Opacity` widgets to find.
T movedRender<T extends RenderObject>(WidgetTester tester, {int index = 0}) {
  RenderObject? at = tester
      .renderObjectList(find.byType(Moved))
      .elementAt(index);
  while (at != null && at is! T) {
    at = at is RenderObjectWithChildMixin ? at.child : null;
  }
  if (at == null) throw StateError('no $T in that Moved');
  return at as T;
}

/// The transform the [index]th [Moved] draws its child with.
Matrix4 movedTransform(WidgetTester tester, {int index = 0}) {
  final render = movedRender<RenderTransform>(tester, index: index);
  final matrix = Matrix4.identity();
  final child = render.child;
  if (child != null) render.applyPaintTransform(child, matrix);
  return matrix;
}

/// The opacity the [index]th [Moved] draws its child at.
double movedOpacity(WidgetTester tester, {int index = 0}) =>
    movedRender<RenderOpacity>(tester, index: index).opacity;

/// Whether the [index]th [Moved] keeps its child offstage.
bool movedOffstage(WidgetTester tester, {int index = 0}) =>
    movedRender<RenderOffstage>(tester, index: index).offstage;
