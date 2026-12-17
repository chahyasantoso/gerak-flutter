/// One chapter of the story: a full-height section with a card on the left or the right.
final class Chapter {
  final String eyebrow;
  final String title;
  final String body;

  /// Whether the card sits on the right of the view.
  final bool right;

  /// Whether the eyebrow takes the horizon's amber rather than the night's cyan.
  final bool warm;

  /// The words of the card's button, if it has one.
  final String? action;

  const Chapter({
    required this.eyebrow,
    required this.title,
    required this.body,
    this.right = false,
    this.warm = false,
    this.action,
  });
}

/// The chapter whose arrival lands the stickman with a bump.
const landingChapter = 2;

const chapters = [
  Chapter(
    eyebrow: '01 // Continuous subject',
    title: 'Motion that carries its momentum.',
    body:
        'Scroll down to drive the character forward. Every stride, joint angle and scarf trail '
        'follows your scroll position exactly, forwards or backwards.',
    action: null,
  ),
  Chapter(
    eyebrow: '02 // Anticipation and leap',
    title: 'Crouch, launch, and cross worlds.',
    body:
        'As you scroll into the second chapter, the walk blends into a crouch and launches into a '
        'flip in mid-air, opening a portal across the whole view.',
    right: true,
  ),
  Chapter(
    eyebrow: '03 // Autonomous impact',
    title: 'Scrubbed paths meet live physics.',
    body:
        'Reaching the golden horizon fires a spring kick on an add lane, so the landing has weight '
        'and keeps bouncing even if you stop scrolling.',
    warm: true,
  ),
  Chapter(
    eyebrow: '04 // Path trace and interaction',
    title: 'Tap him, hover him.',
    body:
        'Tap the stickman for a gust of wind. Hover him or this card and a replace lane blends over '
        'the scroll pose, then hands back smoothly when you leave.',
    right: true,
    warm: true,
    action: 'Back to top',
  ),
];
