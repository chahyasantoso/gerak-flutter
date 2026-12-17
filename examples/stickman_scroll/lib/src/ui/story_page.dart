import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../domain/chapters.dart';
import '../domain/story_poses.dart';
import '../motion/story_stage.dart';
import '../state/story_controller.dart';
import 'palette.dart';
import 'parts/chapter_card.dart';
import 'parts/scenery.dart';
import 'parts/stickman.dart';

/// The page: the scenery behind, the chapters scrolling over it, the progress bar on top, and a
/// tap target that follows the stickman wherever he is drawn.
class StoryPage extends StatefulWidget {
  const StoryPage({super.key});

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  final ScrollController _scroll = ScrollController();
  final List<GlobalKey> _chapterKeys = [for (final _ in chapters) GlobalKey()];
  late final StoryStage _stage;
  late final StoryController _controller;
  List<ScrollValue> _values = const [];

  @override
  void initState() {
    super.initState();
    _stage = context.read<StoryStage>();
    _controller = context.read<StoryController>();
    _values = _stage.followScroll(
      _scroll,
      _chapterKeys,
      _controller.chapterSeen,
    );
    // The chapters already in view never cross into it: report them once they are laid out.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _stage.reportInView(_controller.chapterSeen);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    _stage.resize(StoryFrame(size.width, size.height));
  }

  @override
  void dispose() {
    _stage.unfollow();
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() => _scroll.animateTo(
    0,
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeInOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final frame = StoryFrame(size.width, size.height);
    return ColoredBox(
      color: Palette.night,
      child: Stack(
        children: [
          Positioned.fill(
            child: Scenery(stage: _stage, frame: frame),
          ),
          Positioned.fill(
            child: ScrollValueRefresh(
              scroll: _values,
              child: SingleChildScrollView(
                controller: _scroll,
                child: Column(
                  children: [
                    for (final (index, chapter) in chapters.indexed)
                      _ChapterSection(
                        key: _chapterKeys[index],
                        chapter: chapter,
                        height: size.height,
                        child: ChapterCard(
                          chapter: chapter,
                          node: _stage.cards[index].node,
                          viewWidth: size.width,
                          onHover: (over) => _controller.hoverCard(index, over),
                          onAction: chapter.action == null ? null : _toTop,
                        ),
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
            height: 3,
            child: IgnorePointer(
              child: Moved(
                node: _stage.progress.node,
                alignment: Alignment.centerLeft,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Palette.cyan, Palette.amber, Palette.gold],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: -RigBox.hip.dx,
            top: frame.hip - RigBox.hip.dy,
            width: RigBox.size.width,
            height: RigBox.size.height,
            child: _RigTarget(stage: _stage, controller: _controller),
          ),
        ],
      ),
    );
  }
}

/// A chapter one view high at least, its card on the left or the right.
class _ChapterSection extends StatelessWidget {
  final Chapter chapter;
  final double height;
  final Widget child;

  const _ChapterSection({
    super.key,
    required this.chapter,
    required this.height,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: height),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: height * 0.12,
            horizontal: MediaQuery.sizeOf(context).width * 0.06,
          ),
          child: Align(
            alignment: chapter.right
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// An invisible box over the stickman that moves, turns and squashes with him, so a tap or a hover
/// lands where he is drawn. It sits above the chapters, since a scroll view takes every touch below
/// it.
class _RigTarget extends StatelessWidget {
  final StoryStage stage;
  final StoryController controller;

  const _RigTarget({required this.stage, required this.controller});

  @override
  Widget build(BuildContext context) {
    final node = stage.rig.node;
    return ListenableBuilder(
      listenable: node,
      builder: (context, child) {
        final transform = node.transform;
        return transform == null
            ? child!
            : Transform(
                transform: transform,
                alignment: RigBox.alignment,
                child: child,
              );
      },
      child: Semantics(
        button: true,
        label: 'Stickman',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => controller.hoverRig(true),
          onExit: (_) => controller.hoverRig(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.tapRig,
          ),
        ),
      ),
    );
  }
}
