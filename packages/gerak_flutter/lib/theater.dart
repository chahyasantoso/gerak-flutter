/// Widgets for screens with several states: [GerakTheater] puts each [Prop] in its place for the
/// current state, and [Shared] holds numbers that have no widget of their own.
///
/// A library of its own, since names as short as `Back` and `Jump` don't belong in every app.
library;

export 'package:gerak/theater.dart';

export 'src/theater/prop.dart' show Prop;
export 'src/theater/shared.dart' show Shared;
export 'src/theater/theater.dart' show GerakTheater;
