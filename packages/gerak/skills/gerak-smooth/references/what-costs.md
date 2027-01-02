# Finding what the slow frames are busy with

Read this once you know that frames are late and in which change (the `FrameLog` in [SKILL.md](../SKILL.md)), and before
you change any code. It goes from the cheapest question to the dearest. All of it was done on one phone, a Poco X6.

| What the table says | Go to |
| --- | --- |
| The UI thread is slow | [The processor](#the-processor-a-profile-with-a-name-for-each-change) |
| The raster thread is slow, or a 3D picture stands still | [The graphics chip](#the-graphics-chip-leave-one-part-out) |
| Neither, only the first frames of a change | [The phone's speed](#the-phones-own-speed) |
| All is well, and it still doesn't look even | [The screen](#the-screen-when-each-picture-was-there) |

## The processor: a profile with a name for each change

A profile over a whole run says what the app does. You want to know what it does in the frames that come late.

1. Build with `flutter build apk --profile`. A release build can't be looked into, a debug build does other work. A
   profile build is a bit slower than a release one, so read shares and not times.
2. Name each stretch with `UserTag(what).makeCurrent()`, from `dart:developer`: every sample then says in which change
   it was.
3. Start the app, take the address of its VM service from the log, and `adb forward` that port. With
   `package:vm_service`: `setFlag('profiler', 'true')` first, as it is off by default and says only "Feature is
   disabled"; `clearCpuSamples`; play the gestures by script; `getCpuSamples` for that time.
4. **Look at the slow frames only.** Put the samples into frames (one begins at `handleBeginFrame`), and keep those over
   14 ms. A function that costs 5 ms in 30 frames of 6,000 is at the bottom of any list of the whole run.
5. **Read it twice:** by function of your own, sorted by phase (tick, build, layout, paint), and as the way down from
   the frame. The first says where in your code, the second says why it is called.
6. **Look at the holes.** Where nothing was sampled for 3 to 10 ms in the middle of a frame, native code was at work,
   and it is in no list. What is sampled just after the hole tells what called it. *Measured:* the largest single cost
   of one change was such a hole, a new vertex buffer of 1.2 MB.

A function that turns up with a share of the *whole* thing (a third for drawing 3D, say) is no news. Look for work that
has no reason to be there in this change: a list being built while it only fades, a value compared with itself.

## The graphics chip: leave one part out

A release build tells how long the raster thread was busy, and not what the chip did. A normal phone doesn't let its
shell read the traces of the chip. But this works:

1. Hold nothing back: let the app draw as fast as it can, without a pace keeper, and with no limit on the pictures of a
   scene that are on their way.
2. Take the **mean** time from one frame to the next, in a state where nothing changes. Where the chip is the slowest of
   all, that is what the chip needs for a frame.
3. Leave one part of the page out, take it again, and do that for each part. All in one build with switches, in turns:
   the phone gets warm.

*Measured* in the third app, in a state that should have been cheap:

| | ms a frame |
| --- | --- |
| Everything | 16.0 |
| Without a full-size sheet that lies hidden behind the page | 11.1 |
| 3D at half the sharpness | 12.6 |
| Without the shader for the figure's rim | 14.7 |
| Without a small panel on the page | 15.8 |
| Without the 3D figure | 8.3 or less |

The hidden sheet was on nobody's mind. It had been read past more than once while the code was searched for suspects,
since painting a sheet is a reasonable thing to do.

Then ask three questions: is the same thing drawn more than once, is anything drawn that something opaque lies over, and
is anything drawn much larger than what can be seen of it?

## The phone's own speed

A phone runs slower when there is little to do. Between two changes the third app needed 5 ms a frame, and the phone
lowered its speed until that filled most of the time. So the first frames of a change, with two or three times as much
to do, come late, and after a moment the speed goes up and they don't. *Measured:* the same code took 1.7 times as long
after a quiet minute as it did right after the start of the app.

- Compare two builds only from the same start and in turns.
- Move work away from the first 150 ms: have it done before, or later, or spread it.
- Less work for the calm frames doesn't help the first ones of a change.
- Android's hints for this (`PerformanceHintManager`) weren't supported on that phone.

## The cores: which one runs the app?

A phone has slow cores and fast ones, and Android moves a busy thread to a fast one within some ms. So a whole frame that
is suddenly two to five times as slow, in every part, asks for another question than "what costs so much": **where did it
run, and why there?**

*Measured* on a Poco X6 with HyperOS: for about a second after a touch the phone makes the app's main thread, where
Flutter runs Dart, a *real-time* thread, to answer faster. It does the opposite. Linux moves only normal threads for
their load, so a real-time one stays on whichever core it woke up on. It filled a slow core for up to 270 ms at a stretch
while the fast ones were 5 to 15% busy, and the same frame took 17.5 ms in place of 3.2.

An app may give the class back, and `SteadyFrames` (so `SteadyBinding` too) does at the start of each frame: one question
to the system, and an answer only when it is needed, three times in a trip through the shop. What the screen then showed,
with the release build, 5 starts each in turns (uneven: pictures that stayed for more or less than 1/60 s):

| | Without | With |
| --- | --- | --- |
| Swipe to the next toy | 44% uneven | 6% |
| Swipe back | 53% uneven | 4% |
| Scroll a toy's page | 12% uneven, 56 pictures a second | 5%, 60 |
| Open a toy's page (two toys) | 14 and 12% uneven, 55 and 56 a second | 12 and 12%, 58 and 59 |
| Leave it, with the back key | 9% uneven | 18% (12% in another 5 starts) |

- **The last line isn't the fix's doing:** after a key the thread stays normal, with and without it. One build alone ran
  from 6 to 33% there.
- **In a profile build it mattered more:** swipes went from 46 to 51 pictures a second to 60, and scrolling from 45 to 60.
- Lighter 3D models on top of it gave no gain that could be measured. So **look for this first**, before you make
  anything cheaper.

How to see it, in any build: touch the app and ask for its main thread at once, a few times.

```sh
adb shell 'input swipe 900 2200 300 2200 160 & P=$(pidof <app>); for i in 1 2 3 4 5 6; do ps -T -p $P -o TID,SCH,CPU,CMD | sed -n 2p; done'
```

`SCH` 1 or 2 is real-time and 0 normal, and `CPU` is the core: on that phone 0 to 3 are the slow ones. Without the fix it
said 1 for a whole second, on a slow core 29 times out of 31; after the back key, 0 on a fast one. What the thread does in
that time is in a system trace, of a profile build:

```sh
adb shell am start -n <app>/.MainActivity --ez trace-systrace true      # Flutter's own parts go into the trace too
adb shell perfetto -t 6s -o /data/misc/perfetto-traces/touch.pftrace sched freq gfx view input      # touch the app meanwhile
adb pull /data/misc/perfetto-traces/touch.pftrace
```

[ui.perfetto.dev](https://ui.perfetto.dev) reads the file in the browser and shows each slice's core and priority. Below
100 is real-time; a normal thread in front has about 110.

What didn't work on that phone: choosing the cores (`sched_setaffinity` is refused about a second after the start), a
higher priority, and asking for a faster clock (`uclamp`). In a pace keeper of your own, mind that the class comes with a
mark, "a new thread starts out normal" (`SCHED_RESET_ON_FORK`): a wish that leaves it out is refused.

Other makers' phones weren't tried. Where a phone never does this, nothing changes.

## The pace: is it asking too late?

If an app is held to 60 on a screen of 120, put each late frame beside the one before it. *Measured*: after 3,167 of
3,169 frames of up to 15 ms the next came on time, and after 149 of 151 frames of over 16 ms it came a whole turn late.
Such a sharp edge isn't work, it is a rule in the code. Here the refresh in between was offered only when the frame was
done, and by then it was too late to ask for the next. `SteadyFrames` begins the next frame at once in that case. In a
pace keeper of your own, mind that a phone offers its refreshes some microseconds early or late: a refresh just before
the last frame's time stamp is that frame's own, not a new one.

## The screen: when each picture was there

What the app writes down is when it was done. What the eye gets is another list, and Android has it:

```sh
adb shell dumpsys SurfaceFlinger --list | grep '(BLAST)'          # the name of the app's layer
adb shell "dumpsys SurfaceFlinger --latency '<that name>'"        # three times a picture; the middle one is when it was shown
```

- It keeps the last 128 pictures only: ask again every 0.8 s, and put them together.
- The times are on the monotonic clock. `adb logcat -v monotonic` is too, so each picture finds its change.
- A picture that isn't shown yet has 0 or a number near 2^63.
- Leave out what stays for a quarter of a second and more: nothing moved, so nothing was drawn.

*Measured* in the finished app, whose time stamps are even: while nothing changed 0 to 7% of the pictures did not stay
for 1/60 s (in one state up to 36), in the changes 14 to 49%. The app holds 60, the screen runs at 120 and shows a light
picture after one refresh and a heavy one after two.

So a picture that is done early has to wait for its turn, and `SteadyFrames` lets it: up to one refresh, 8 ms. *Measured*
in the shop, with the app off the slow cores, 5 starts each in turns: uneven pictures in swipes went from 7 and 4% to
under 1%, in every start. Scrolling (16 to 11%), leaving a page (12 to 8%) and opening one (20 and 9% to 20 and 14%)
showed no clear difference. `FrameLog` gives the wait as `held`, and `ui` leaves it out.

**Together with "The cores",** in a second app (Playlift, a workout tracker with a 3D figure), old and new in turns, 4
starts each: uneven pictures went from 37 to 4% in the change to a rest, from 27 to 4% at its end, from 18 to 6% when a
workout opens, and from 16 to 4% in a scroll. Seven of nine steps were better in every start, and none was worse. Its own
log had shown nearly all of that as on time.

**Mind the heat.** The shop's numbers above come from a phone at 37 to 41 °C. The same shop at 31 °C, 3 starts: 0 to 2%
uneven in every step, opening a page included. At 41 °C the phone held its fast cores at half their speed
(`adb shell cat /sys/devices/system/cpu/cpu4/cpufreq/scaling_max_freq`). So compare in turns, and note the temperature
beside each number.

## The tools

The numbers above came from small scripts of the app that was measured. They aren't in gerak, so write the ones you
need. What was worth having, each the size of a page or two:

| What | What it says |
| --- | --- |
| A log in the app, on `FrameLog` | A line in the phone's log for each change and each rest: late frames by their time stamps, pictures of the 3D scene that were skipped, and what the frame before each late one was busy with |
| A script that plays the app with taps | The table, a row for each state and each change; also two or more ways of starting it, in turns |
| A script that takes the profile | The profile, by change, with the holes |
| A script that reads that profile | Only the slow frames, by phase or as the way down |
| A script that asks for the screen's times | When each picture was on the screen, by change |
| A script that puts mistakes in, one by one | Which of them the tests notice. It runs the tests without a mistake first |
