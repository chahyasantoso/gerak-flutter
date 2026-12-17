import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scene_script.dart';

/// The text field a type step types into: the target itself, or the one field inside it.
Finder? typingField(SceneTarget target) {
  final found = target.finder.hitTestable();
  if (found.evaluate().isEmpty) return null;
  final field = find.descendant(
    of: found.first,
    matching: find.byType(EditableText),
    matchRoot: true,
  );
  return field.evaluate().isEmpty ? null : field.first;
}

/// Taps [field] and opens the test keyboard on it, as a person tapping into a field; returns
/// the text it already holds, which typing adds to.
Future<String> startTyping(WidgetTester tester, Finder field) async {
  await tester.tapAt(tester.getCenter(field));
  await tester.showKeyboard(field);
  return tester.widget<EditableText>(field).controller.text;
}

/// The text typed so far after each of [count] frames: [text]'s letters spread evenly over the
/// frames, so the last frame has all of it.
List<String> typedByFrame(String text, int count) {
  final letters = text.characters.toList();
  return [
    for (var i = 1; i <= count; i += 1)
      letters.take((letters.length * i / count).round()).join(),
  ];
}
