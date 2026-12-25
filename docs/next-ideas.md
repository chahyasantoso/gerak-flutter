# Ideas for what gerak could do next

Written on 25 December 2026. None of this is built or decided: it is a list to choose from. What each idea stands on was
checked in the code; sizes and speeds are guesses unless a source is given.

| Idea | What it gives | Main risk |
| --- | --- | --- |
| [Tune motion on the phone](#tune-motion-on-the-phone) | Get a move to feel right without rebuilding | Writing the numbers back into the code |
| [Copy a motion from a video](#copy-a-motion-from-a-video) | The spring or curve behind a motion you like | Real video is messy to track |
| [The same motion on several devices](#the-same-motion-on-several-devices) | Remotes, shared screens, two players, bug reports that replay | Turning calls into messages, matching clocks |
| [Physics](#physics) | Things that collide, bounce and stack | Grabbing things halfway, cost on a phone |
| [Release to the public](#release-to-the-public) | Anyone can add gerak | The API is harder to change afterwards |
| [More from the engine's history](#more-from-the-engines-history) | Ghosts, trails, undo that plays backwards | Small additions to the engine |

Suggested order: tuning first, since it helps every day, then the release, then several devices. Copying from a video is the
most striking and the least certain.

## Tune motion on the phone

Today a card that feels slow means changing a number, building again and trying again. In a test build, a panel would list
the moves on the thing you tap. You drag how long and how bouncy while the move replays, then copy the numbers.

- `SpringOptions.feel(ms:, bounce:)` already describes a spring by those two numbers.
- `GerakInspector` already finds the tapped node and shows its lanes and runs, but changes nothing.
- [Motor](https://pub.dev/documentation/motor/latest/), another Flutter motion package, has a tuner.
- Hard part: putting the numbers back in the source file. Copying them is easy.

## Copy a motion from a video

Record an app whose motion you like and mark the thing that moves. A tool follows it frame by frame and gives the closest
gerak spring or curve, such as "350 ms, a little bounce".

- Start with one solid thing on a plain background. Blur, fades and changing shapes come later, if at all.
- Hard part: tracking real video well enough for the fit to mean something.

## The same motion on several devices

Every pose is a function of the calls made and their times, so `record` and `replay` rebuild a scene from its calls. Devices
could send each other those calls instead of positions, and each would draw the motion smoothly by itself.

### Two players

1. You throw a card. It moves on your phone at once.
2. Your phone sends a small message: card 7, thrown at 12.40 s, this fast, this way.
3. The other phone gets it a little later, say 80 ms. It knows when the throw happened, so it works out where the card should
   be by now and glides it there.
4. The same throw gives the same motion, so the card lands in the same spot on both.

- **While a finger drags,** nobody knows where it goes next, so its position is sent many times a second. The other phone
  smooths it and shows it slightly late.
- **When both grab the same card,** one phone or a small server is the referee. The first grab wins and the other player's
  card springs over, from its current place and speed.
- **When a message comes late,** the engine's rewind could go back, add the call and catch up before drawing, as fast online
  games do (rollback). `rewindTo` and `resume` go back; catching up to now in one step needs an addition.
- It suits cards, board games, whiteboards and taking turns. Fast fighting or racing is much harder, and so are piles of
  physics, where small differences between phones grow.

### Other uses

1. **A phone as remote for a big screen.** A workout runs on a TV and the phone counts reps: the weight plate dips on both at
   the same moment, and a flick moves the big screen at the finger's speed. The easiest live one, as one person is in control.
2. **Working out together.** Each of two people sees the other's reps, and both rest rings end together. Few, small messages,
   so a slow connection is fine.
3. **Shopping together.** Two people see each other's toys fly into one sack. A server keeps what is in the sack; gerak only
   moves it.
4. **Teaching and live help.** Students see the teacher's motion, and can slow it down or go back without affecting others. It
   takes much less data than video.
5. **One picture over several screens.** A ball rolls off one tablet and onto the next. It needs the closest clocks of all.
6. **Bug reports that replay.** A tester taps "report" and sends the last few seconds as a list of calls, which plays back
   slowly on another phone. It needs no live connection.

### What has to be built

- **Calls as text.** A `RunCall` holds its move and parameters as Dart objects, not data, so a recording can't be saved yet.
  Each move needs a name and a way to write and read its parameters, and an app's own moves have to be registered.
- **Nodes by name,** so both sides mean the same card.
- **A shared clock,** a connection (Wi-Fi or a server) and a referee, for the live uses.

Start with the bug report: calls as text is the first step for all the others. Then the remote. The two-player case can first be
tried as two scenes side by side on one phone, with a made-up delay between them.

## Physics

gerak has springs, throws and coasting for one thing at a time. Physics would let things touch: detect the contact, then
bounce, slide, push or come to rest. Knowing about the contact is useful by itself, as for "the card is over the sack".

- **Outside the core.** A `gerak_physics` package, as `gerak_scene` is for 3D. It reads where things are and how fast
  (`inspect`, `speeds`), gives each body's path back as a `Move`, fires cues at contacts, and hears of other calls through
  `onCall`. A hook for "something else took this element over" may be worth adding if building it shows the need.
- **Start from motion5.** [Its physics package](https://github.com/chahyasantoso/motion5/tree/main/packages/physics) has circles and
  boxes that turn, floors, walls and ramps, contact events, snapshots for going back, and one test suite for every engine
  behind the same interface. It is about 600 lines of TypeScript with no native code. Its notes (ADR-164) measured 0.53 ms a
  step for 200 bodies.
- **Step a little each frame,** with a snapshot now and then for the rewind, as motion5 does. Working out the whole motion at the
  throw would give landing times ahead, but puts all the cost at the touch.
- **Other engines behind the same interface:** [Forge2D](https://pub.dev/packages/forge2d) for larger 2D scenes and
  [flutter_scene_rapier](https://pub.dev/packages/flutter_scene_rapier) for 3D. Both add native code. Not tried.
- Missing in motion5: grabbing or throwing a body halfway, and passing it to and from gerak's own moves.
- First demo: coins dropping into a jar, timed with 10, 30 and 100 of them on a phone.

## Release to the public

The packages aren't on pub.dev. A release needs a web page where people can play with the moves, a short getting-started
guide, and names and versions to stand by. After it, a change can break other people's apps, so settle the API first.

## More from the engine's history

The rewind shows one moment at a time for the whole engine.

- **Possible with it now, not built:** an instant replay, going back a few seconds after a mistake, an undo or cancel that plays
  the motion backwards, looking back on a live chart, and stepping through a glitch on a phone.
- **Needs reading a past pose while the engine goes on:** a ghost of an earlier try beside the live one, and motion trails.
- **Harder:** taking back only some elements while the others go on. For now, give them an engine of their own.
- The app puts back its own data, and lists that wait for a removed node (`GerakPresence`, `GerakReorder`) don't suit an engine
  with a history yet.
