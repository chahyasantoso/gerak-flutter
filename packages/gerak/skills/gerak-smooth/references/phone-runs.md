# Comparing builds on a phone, with automatic taps

Read this before you let a script tap a phone, or when two builds have to be compared by numbers. It comes from the
shop example's runs on one Android phone (a Poco X6) in December 2026.

## Before the first tap

- **Ask the phone's owner,** and say for how many minutes. Leave the phone unlocked, untouched and off the charger.
- **Give the test build an app id of its own,** so that it installs beside the real app and can be cleared or removed
  without touching anyone's data. `pm clear` and `adb uninstall` erase an app's data: never run them on the real app.
- **Check before every tap that the app is in front.** *Seen:* one run without that check opened a notification, and
  later taps landed in the app behind it.
- **Keep taps away from the top of the screen.** A notification can slide in there while your app stays in front, and
  the check can't see it.
- **Stopping the script on the computer doesn't stop it on the phone.** The script needs a way to stop there: here, a
  file it looks for.

## The tap script

It runs on the phone. The check passed at every tap of four measured runs. The stop file and the halt were only tried on
a computer, with stand-ins for the phone's commands, so **test the guard first: open another app and start the script. It
must stop without a tap.**

```sh
app=your.test.app.id
stop=/data/local/tmp/stop_taps
halt() { echo "ABORT $1"; am force-stop $app; exit 1; }
press() { # the check before every tap and key
  [ -e $stop ] && halt "asked to stop"
  front=$(dumpsys window 2>/dev/null | grep -m1 mCurrentFocus)
  case "$front" in *$app/*) input "$@" ;; *) halt "in front: $front" ;; esac
}
p=$(pidof $app); [ -n "$p" ] || halt "not running"
for round in 1 2 3; do
  sleep 6
  press tap 540 1500 # the gesture to measure, in the screen's own pixels
  sleep 2.5
  press keyevent KEYCODE_BACK
done
am force-stop $app; echo DONE
```

```sh
adb push taps.sh /data/local/tmp/taps.sh
adb shell rm -f /data/local/tmp/stop_taps     # left from an earlier stop, it would end this run at once
adb shell sh /data/local/tmp/taps.sh
adb shell touch /data/local/tmp/stop_taps     # from another terminal: stops it before its next tap
```

Throw away any run that ended in `ABORT`, or in which someone touched the phone.

## What to read from a run

- `FrameLog` is enough for most hunts: compare the `middle` lines. For a median, give it an `onReport`: each frame in
  `report.frames` has its `since`, `ui` and `gpu` (the raster thread's time).
- The shop's numbers came from a probe of its own: the times `addTimingsCallback` gives for each frame, with `Timeline.now`
  noted as each motion started, on the same clock. It counted the frames in a fixed time after each start, 800 ms for a
  page and 1200 ms for an effect.
- **Late:** a frame whose vsync comes more than 20 ms after the last one, for an app held to 60 frames a second. At 120,
  about 12 ms (a guess, not tried).
- **UI time** has flutter_scene's own work in it. **Raster time** is not the GPU's own time, which wasn't measured. Take the
  median, the 90th percentile and the worst of each.
- **Check the time between frames** in the log. *Seen:* a phone held a test build at 60 Hz while the real app ran at 120.

## When to believe a difference

- **Identical code varies a lot.** *Measured:* three runs of one build had 28, 37 and 70% late frames as a toy's page
  opened. One run of each build says nothing.
- **Take turns** (A B A B A B), with at least three runs of each. A phone slows down as it warms up, and some time after
  an app opens.
- **Believe a change only if every run with it beats every run without it.**
- **The median raster time is the steadier number.** *Measured:* in those same runs it stayed between 3.8 and 5.3 ms,
  and with the change being tried it was 2.3 and 2.5.
- Write down how many runs a result rests on. A result that is only just there needs more runs, not a better story.
