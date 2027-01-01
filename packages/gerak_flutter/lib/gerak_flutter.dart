/// Flutter for gerak: a frame clock, a widget writer, a canvas writer, ways to combine
/// writers, depth order and perspective for 3D scenes, text split into letters or words, scroll-driven values, route-driven values, swipe-back gestures, and a scrubber for timelines.
/// It exports gerak's core too, with its `Element` as [GerakElement] so Flutter's own keeps its name.
library;

export 'package:gerak/gerak.dart' hide Element;
// The moves a route-driven page reaches for most, so it needs no second import.
export 'package:gerak/moves.dart'
    show
        ElementMotionShortcuts,
        GerakMotion,
        MotionSchemeKind,
        MotionSpringGroup,
        SpringOptions,
        decayRateFast,
        decayRateNormal,
        firstLook,
        firstLookOpacity,
        onValue,
        projectedEnd,
        rubberBand,
        unband,
        valueAsPose;

export 'src/as_picture.dart' show AsPicture, FadesApart;
export 'src/canvas.dart'
    show CanvasWriter, GerakCanvas, CanvasDraw, SpriteWriter;
export 'src/clock.dart' show FrameClock, HeldClock;
export 'src/curved/bent_mesh.dart'
    show BentMesh, cardMatrix, nearnessOf, projectPoint;
export 'src/collapsing_header.dart' show CollapsingHeader;
export 'src/curved/snapshot.dart' show Snapshot, SnapshotImage;
export 'src/depth.dart' show DepthStack, Perspective;
export 'src/flight.dart'
    show
        FlightSpot,
        FlightState,
        LandedFlight,
        LocatingFlight,
        RetargetingFlight,
        RouteFlight,
        RouteFlightState,
        ScrubbedFlight,
        TimedFlight;
export 'src/eased.dart' show Eased;
export 'src/eased_value.dart' show EasedValue;
export 'src/fade.dart' show FadeScope, fadeColour, fadeTextStyle;
export 'src/frame_log.dart'
    show FrameLog, FrameLogBinding, FrameNote, FrameReport;
export 'src/tools/frame_lines.dart' show FrameSpread;
export 'src/inspector.dart'
    show
        FrozenPlayback,
        GerakInspector,
        InspectorPlayback,
        InspectorSpeed,
        LivePlayback;
export 'src/morph_box.dart' show MorphBox;
export 'src/motion_scope.dart' show GerakMotionScope;
export 'src/combine.dart' show composeWriters, routeWriters;
export 'src/cue_sink.dart' show GerakHapticCueSink, GerakHapticKind;
export 'src/painted.dart' show Painted, Posed;
export 'src/pause_when_hidden.dart' show PauseWhenHidden;
export 'src/perf_overlay.dart' show GerakPerfOverlay;
export 'src/presence.dart'
    show
        EnteringPresence,
        GerakPresence,
        LeavingPresence,
        PresenceCue,
        PresenceItemBuilder,
        PresenceItemState,
        PresenceKeyOf,
        PresenceLayoutBuilder,
        PresenceMoveRunner,
        PresencePoseBuilder,
        PresentPresence;
export 'src/reorder.dart'
    show
        DraggingReorder,
        DroppingReorder,
        GerakReorder,
        IdleReorder,
        LiftedReorder,
        ReorderCallback,
        ReorderItemBuilder,
        ReorderItemContext,
        ReorderItemLabel,
        ReorderState;
export 'src/rimmed.dart' show Rimmed;
export 'src/route.dart' show GerakPageRoute, RouteValue, routeValue;
export 'src/route_motion.dart'
    show
        CupertinoRouteMotion,
        CustomRouteMotion,
        FadeThroughRouteMotion,
        PredictiveBackRouteMotion,
        RouteMotion,
        RouteMotionEvaluator,
        RouteMotionFrame,
        SharedAxisKind,
        SharedAxisRouteMotion;
export 'src/swipe.dart' show BackGesture, EdgeSwipe, HandSwipe;
export 'src/scroll.dart'
    show
        ScrollSpan,
        ScrollValue,
        ScrollValueRefresh,
        nestedScrollValue,
        reducedMotion,
        scrollShare,
        scrollSpeed,
        scrollValue;
export 'src/signal_listenable.dart' show SignalListenable;
export 'src/sliver_presence.dart' show SliverGerakPresence;
export 'src/owner.dart' show GerakElementNode, GerakOwner;
export 'src/rolling.dart' show RollingCount;
export 'src/scrubber.dart' show Scrubber;
export 'src/stage.dart' show GerakStage, GerakStageScope;
export 'src/text.dart'
    show SplitText, SplitTextBy, TextPiece, TextSplit, splitText;
export 'src/steady_frames.dart' show SteadyBinding, SteadyFrames;
export 'src/swap_text.dart' show SwapText;
export 'src/switcher.dart' show GerakSwitcher;
export 'src/swipe_aside.dart' show SwipeAside, swipedAside;
export 'src/ticker_scope.dart' show GerakTickerScope;
export 'src/transform.dart' show poseTransform, transformKeys;
export 'src/typed_text.dart' show TypedText;
export 'src/veil.dart' show PageVeil, Scrim;
export 'src/widget.dart'
    show
        GerakNode,
        Moved,
        NodeState,
        WidgetWriter,
        place,
        relayout,
        relayoutLane;
