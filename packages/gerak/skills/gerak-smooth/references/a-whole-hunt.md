# A whole hunt, from start to finish

An app with a 3D figure on a page with many states. Between any two states things are carried over. It was made on the
web and looked smooth there. On a Poco X6 the figure moved as if in stop motion, and its owner saw it at once. In the
end they called it smooth. This is what was done in between, in one day in December 2026. Steps 2 to 6 took four and a
half hours, with the measuring.

## What each step gained

Late frames, held to 60. Up to step 4 it is the time from one vsync to the next; in the last two columns, where the pace
itself was the question, it is from one time stamp to the next. Three starts of the app with two runs through it each.
The first column is from after step 1. The states are called A to F here.

| Change | At first | 2. Painted and built only what changed | 3. The figure's colours, one buffer | 4. Smaller 3D, nothing hidden painted | Lists carried along, old pace | 5. New pace |
| --- | --- | --- | --- | --- | --- | --- |
| Swipe to another item in A | 11% | 7% | 6% | 9% | 5% | 0% |
| A > B | 37 | 20 | 15 | 17 | 12 | 3 |
| B > C | 34 | 14 | 11 | 7 | 10 | 0 |
| C > D | 16 | 1 | 1 | 1 | 1 | 0 |
| D > E | 49 | 32 | 27 | 22 | 24 | 2 |
| E > B | 37 | 24 | 22 | 26 | 19 | 3 |
| B > F | 25 | 19 | 13 | 18 | 11 | 1 |
| F > A | 32 | 18 | 20 | 17 | 13 | 3 |
| In between, nothing changes | 0 to 15 | 0 | 0 | 0 | 0 to 1 | 0 |
| The figure's picture stood still, in C | not counted | not counted | 15 | 0 | 0 | 0 |

The numbers go up and down by some points between columns where nothing was done for that row (17, 7, 26, 18). That is
how much three starts can vary, and why the last step was compared in turns in one build.

## The steps

**1. Nineteen pictures of the figure.** Before all this about 60% of the frames came late in nearly every state, also
while it only stood there. The rows for "nothing changes" were as bad as the others, so it couldn't be the choreography.
The raster thread needed 25 ms. The figure's rim was twelve copies of its picture in a circle, its shadow six more. One
shader does both now.

**2. Everything was painted when anything moved.** The figure breathes, so something moves on every frame. A test that
counts painters named eleven kinds at rest. After that: painters that know what they read, a layer for each thing, rows
that are carried instead of built, numbers that are text until they are tapped, and a "time went by" message four times
a second that nobody needed. See [paint-what-changed.md](paint-what-changed.md).

**3. The figure's surface.** Half of what was left in the worst change was the figure itself: a colour for each of its
points on every step of a part that lights up, in a new buffer of 1.2 MB each time. Now it writes over a buffer that is
there, and only the points of the parts that changed. The quick way is compared bit for bit with the plain one in a
test.

**4. The graphics chip.** No frame came late any more in the calm states, and the figure still stood still in up to 15%
of them. The scene shows its last picture again when the chip isn't done with it. Allowing two pictures on their way
brought that to 7%, but then the raster thread waited 14 ms in each frame: the chip simply had too much to do. So the
figure got a window of 65% of the page's height in place of the whole page, and in D the raster thread went from 14.9 to
4.6 ms. In C it stayed at 13.7. One part left out at a time gave the price of each (see
[what-costs.md](what-costs.md)), and the largest was a full-size sheet painted whole, with its soft shadows, behind a
page that hides all but its edge. Without that: 4.6 ms there too, and the figure moves in every picture.

**5. The pace.** The changes stayed at 10 to 24%, whatever was made cheaper. Each late frame put beside the one before
showed a sharp edge at 16 ms: the code that holds the app to 60 asked for its next refresh too late. With that put right
they went to 0 to 3%, with nothing made any cheaper.

**6. The screen.** Android's own list says that in the changes 14 to 49% of the pictures still come 8 ms early or late,
because the screen runs at 120. Four ways of asking for 60 did nothing on this phone. That is where it was left, and the
hands were content.

## Wrong turns

- **"The 3D isn't the cause."** Said from the UI thread's numbers, before anything had been taken out. It was the cause
  of step 1, 3 and half of 4. Say "I don't know yet, the page is late too".
- **A mirror of the screen** was still running on the phone after its window was closed. It costs frames, and it
  confused the check of which app is in front.
- **A comparison from morning to evening.** The screen ran at 60 in the morning and at 120 in the evening, so "late"
  meant something else.
- **Removing the tick hid nothing, it uncovered something:** a note stayed on a page it didn't belong to. The tick had
  repainted it away, a quarter of a second late, for as long as the page existed.
- **A smaller 3D view that looked different,** by up to 0.4 dots at the figure's feet. The mistake was looked for in the
  new code for a long time. It was the old one that had been wrong: sizes are rounded up to whole dots, and the scale of
  the width had been used for the height, so the figure was squeezed by 0.08%. When an exact comparison fails, ask which
  of the two is right.
- **More pictures on their way to the chip** looked like the cure for step 4 and wasn't: the wait only moved to the
  raster thread. First less to do, then two pictures.
- **Two mistakes that seemed to be noticed by the tests** weren't: the test file had been moved and did not load.
- **A log line of more than 1000 characters** is cut by Android. One run was for nothing.

## What was left open

- Single frames of 85 to 125 ms on the raster thread, three in six runs, each time in the very first frame after a tap.
  The cause isn't known. Nobody has noticed them, as nothing has moved yet at that moment.
- As F opens, one frame has up to 47 ms on the UI thread: it lays out the whole page once.
- The engine goes through all its elements on every frame, also those at rest: about 5% of the UI thread's time when
  nothing changes.
- In E, where little moves, 23 to 36% of the pictures don't stay on the screen for 1/60 s, against 0 to 7% in the other
  calm states. Why that one, isn't known.
