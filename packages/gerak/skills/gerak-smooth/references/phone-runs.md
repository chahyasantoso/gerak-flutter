# Comparing builds on a phone, with automatic taps

Read this before you let a script tap a phone, or when two builds have to be compared by numbers. It comes from the
runs of the shop example and of an app with a 3D figure on one Android phone (a Poco X6) in December 2026.

## Before the first tap

- **Ask the phone's owner,** and say for how many minutes. Leave the phone unlocked, untouched and off the charger, with
  its screen on and Do Not Disturb on. Say when it is free again. A phone that has locked itself is asked for again,
  never opened.
- **A script that plays the app writes in the user's data,** as soon as the app keeps any. Let the measured build open
  on a database of its own that is thrown away at each start.
- **Close every mirror of the screen,** such as scrcpy: it costs frames. *Measured:* 14 of 43 frames late with a mirror,
  and 1 in 42 without, in the same change. Its window may be gone while it runs on: `adb shell ps -A | grep scrcpy`. The
  command below warns of it.
- **Give the test build an app id of its own,** so that it installs beside the real app and can be cleared or removed
  without touching anyone's data. `pm clear` and `adb uninstall` erase an app's data: never run them on the real app.
- **Check before every tap that the app is in front.** *Seen:* one run without that check opened a notification, and
  later taps landed in the app behind it.
- **Keep taps away from the top of the screen.** A notification can slide in there while your app stays in front, and
  the check can't see it.
- **Use the command below and no script of your own.** One that goes on when the phone is taken out of its hands taps
  whatever is there instead.

## The command

`dart run gerak_flutter:phone phone.json` starts the app, taps through it, and makes one table of what it reports. The
app needs a `FrameLog(onReport: FrameLog.printJson)` and a profile or release build. What is the app's own goes in the
file:

```json
{
  "app": "your.test.app.id",
  "settle": 6000,
  "ways": {
    "as it was": {"properties": {"debug.myapp.old": "1"}},
    "new": {"properties": {"debug.myapp.old": "0"}}
  },
  "steps": [
    {"tap": [0.5, 0.6], "wait": 2500},
    {"back": true, "wait": 2500},
    {"swipe": [0.5, 0.8, 0.5, 0.3], "ms": 250, "wait": 1500}
  ]
}
```

- Places are shares of the screen, from 0 to 1, and times are in ms. `settle` is how long the app gets after it starts.
- `ways` are what is compared, in turns. A way sets system properties, which are put back afterwards, or has an
  `"apk"` of its own; then all of them need one.
- Before each touch it looks, in the same call to the phone, whether the app is in front and Do Not Disturb is on. If
  not, it stops for good, puts the properties back and closes the app. Ctrl-C does the same.
- **Test that first all the same:** open another app while it runs. It must stop without a tap.

`--dry-run` shows what it would do and touches nothing. `--starts 5` starts each way five times, `--slow` lists the slow
frames, and `--json runs.json` keeps all the numbers.

## What to read from a run

- `FrameLog` is enough for most hunts: compare the `middle` lines. For a median, give it an `onReport`: each frame in
  `report.frames` has its `since`, `ui` and `gpu` (the raster thread's time).
- The shop's numbers came from a probe of its own: the times `addTimingsCallback` gives for each frame, with
  `Timeline.now` noted as each motion started, on the same clock. It counted the frames in a fixed time after each
  start, 800 ms for a page and 1200 ms for an effect.
- **Late:** a frame whose `since` is more than 20 ms, for an app held to 60 frames a second. At 120, about 12 ms (a
  guess, not tried). `FrameLog` goes by the frames' time stamps. Do so in a probe of your own too
  (`currentSystemFrameTimeStamp`), and not by the vsync: with `SteadyFrames`, a frame that makes up for a long one
  begins on another refresh, so its vsyncs read 8.3 and 25.0 ms where the motion moves on by an even 16.7.
- **A row for each change and each calm state,** all runs together. Then the row that is out of line says where to look.
- **When in a change the late ones came,** and what the frame *before* each was busy with: that is the one that took too
  long.
- **Pictures of a 3D scene that were skipped** (`Scene.pacedFrameCount`). They are late in no list.
- **UI time** has flutter_scene's own work in it. **Raster time** is not the GPU's own time, which wasn't measured. Take
  the median, the 90th percentile and the worst of each.
- **Check the time between frames** in the log. *Seen:* a phone held a test build at 60 Hz while the real app ran at
  120, and the same phone ran at 60 in the morning and at 120 in the evening. "Late" means something else at each, so
  write the rate above the table. The time that the UI thread needs for a frame can still be compared.
- **A line of Android's log holds about 1000 characters,** and the rest is gone. Cut long ones into several.
- **Is it the build that you think?** Compare the hash of the APK with that of the installed one (`adb shell pm path`,
  `sha256sum`). Two builds can have the same number of bytes.

## When to believe a difference

- **Identical code varies a lot.** *Measured:* three runs of one build had 28, 37 and 70% late frames as a toy's page
  opened. One run of each build says nothing.
- **One build with a switch for the old way** beats two builds: nothing else can be different, nothing has to be
  installed in between, and the switch is one `setprop` before each start.
- **Take turns** (A B A B A B), with at least three runs of each. A phone slows down as it warms up, and some time after
  an app opens.
- **Believe a change only if every run with it beats every run without it.**
- **The median raster time is the steadier number.** *Measured:* in those same runs it stayed between 3.8 and 5.3 ms,
  and with the change being tried it was 2.3 and 2.5.
- Write down how many runs a result rests on. A result that is only just there needs more runs, not a better story.
