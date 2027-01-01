/// Checks for Flutter apps that gerak moves, run inside `flutter test`: [checkScene] plays a
/// script of taps, drags and waits on the test's fake clock and reports jumps, a second owner of
/// a node's transform or opacity, and motion that comes to rest over text, with a contact sheet;
/// [renderReel] renders a scene frame by frame to PNG and MP4 and can verify it renders the same
/// twice; [RepaintTracker] and [fractionalOpacityLayerCount] guard against unnecessary repaints
/// and offscreen opacity layers in smoothness tests. [loadSdkFonts] loads Roboto for a test that
/// measures text, as both of them do. Import it from tests only: it depends on flutter_test.
library;

export 'src/testing/approved_pictures.dart'
    show
        ChangedPicture,
        MissingPicture,
        NewPicture,
        PictureDifference,
        ResizedPicture;
export 'src/testing/capture.dart' show loadSdkFonts;
export 'src/testing/paint_probe.dart'
    show RepaintTracker, fractionalOpacityLayerCount, repaintBoundaryOf;
export 'src/testing/reel.dart' show ReelReport, renderReel;
export 'src/testing/scene_check.dart' show SceneReport, checkScene;
export 'src/testing/scene_finding.dart'
    show
        AutoMotionFinding,
        AwakeAtRestFinding,
        CostlyOpacityFinding,
        DroppedKeysFinding,
        DrawnDiffersFinding,
        DrawnUnmovedFinding,
        HeldOverTextFinding,
        HiddenPaintFinding,
        OldPictureFinding,
        ReducedTravelFinding,
        ResizedTextFinding,
        SameBuildFinding,
        SamePictureFinding,
        SceneFinding;
export 'src/testing/scene_script.dart'
    show
        CalmStep,
        DragStep,
        FlingStep,
        FrameStep,
        HoldStep,
        SceneScript,
        SceneStep,
        SceneTarget,
        TapStep,
        TypeStep,
        WaitStep;
