import 'package:flutter/widgets.dart';

import 'look.dart';

/// How big the gift sack shows in the middle of the phone's launch screen, in logical px. The
/// loading page draws it there at this size, so it takes over from the launch screen with no jump.
/// `tool/launch_art_test.dart` draws the launch screens' and the app icons' pictures by it.
const launchSackSize = 112.0;

/// The colour behind the launch screen in the night look and by day: the top of each look's sky.
const launchNight = Color(0xFF0F1B3D);
const launchDay = Color(0xFF86B5E3);

/// The launch screen's colour for [look].
Color launchColourOf(ShopLook look) => look.night ? launchNight : launchDay;
