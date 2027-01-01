import 'dart:developer' show CreationLocation;

import 'package:flutter/widgets.dart';

/// A widget as a finding names it: its type, and the place in the app's code that it comes from.
final class WidgetOrigin {
  /// The widget's type, without what is in its `<>`.
  final String widget;

  /// The file and line, such as `toy_tile.dart:120`, or null in a test that keeps no track of it.
  final String? place;

  const WidgetOrigin(this.widget, this.place);

  /// Where [element] comes from. For a widget that Flutter or gerak made, that is the nearest one
  /// above it that the app made.
  factory WidgetOrigin.of(Element element) {
    var place = _placeOf(element.widget);
    if (place == null) {
      element.visitAncestorElements(
        (above) => (place = _placeOf(above.widget)) == null,
      );
    }
    return WidgetOrigin(
      '${element.widget.runtimeType}'.split('<').first,
      place,
    );
  }

  @override
  String toString() => place == null ? widget : '$widget ($place)';
}

/// The files of gerak's own widgets, here or as a package.
final _ownFile = RegExp(r'/gerak_flutter[^/]*/lib/');

String? _placeOf(Widget widget) {
  final place = CreationLocation.of(widget);
  if (place == null || !debugIsWidgetLocalCreation(widget)) return null;
  final file = Uri.parse(place.file).path;
  if (_ownFile.hasMatch(file)) return null;
  return '${file.split('/').last}:${place.line}';
}
