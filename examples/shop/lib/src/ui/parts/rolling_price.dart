import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// A price whose characters roll like an odometer's when it changes: gerak_flutter's
/// [RollingCount] on the ambient [GerakStageScope], still under reduced motion.
class RollingPrice extends StatelessWidget {
  final String text;
  final TextStyle style;

  /// What its characters' nodes are called, so the scene check says which price a finding is in.
  final String name;

  const RollingPrice(
    this.text, {
    super.key,
    required this.style,
    this.name = 'price',
  });

  @override
  Widget build(BuildContext context) =>
      RollingCount(text, style: style, name: name);
}
