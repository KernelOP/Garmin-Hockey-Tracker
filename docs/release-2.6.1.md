# v2.6.1 — the watch clock survives a watch that has been awake a month

A player on a vivoactive 5 wrote in:

> I started to try this out last night but no data was displayed on my
> Garmin… like the timer stayed at 0:00 and when I ended the activity it
> also showed 0:00. When I got back to my phone I noticed it had tracked
> the time and the data in my phone is cool, but it was weird that nothing
> displayed on the Garmin itself.

Everything in that report is accurate, including the part that sounds
contradictory. The activity really was recorded in full, and the watch
really did show nothing, because the recording and the display were timed by
two different clocks and only one of them was broken.

## The bug

`System.getTimer()` returns milliseconds since the device last booted, in a
`Number` — a **32-bit signed** integer. So:

| Uptime | What `System.getTimer()` returns |
| --- | --- |
| 0 – 24 d 20 h | a positive number, climbing |
| 24 d 20 h – 49 d 17 h | **a negative number**, climbing toward zero |
| 49 d 17 h | back to zero, and round again |

Roughly half of all uptimes past 25 days read negative. And charging is not a
reboot: a watch that is worn, charged and worn again just keeps counting, so a
month of uptime is ordinary rather than exotic.

Every clock in this app was stored as a start marker plus banked time, and
every marker used `-1` to mean "not running":

```monkeyc
private function sinceMs(marker as Number) as Number {
    if (marker < 0) {
        return 0;          // "not running"
    }
    ...
}
```

On a watch 25 days up, a perfectly valid marker **is** negative. So the game
clock, the shift clock, the bench clock, the ice total and the shift ring all
read their own correct start markers as "not running" and froze at zero —
while `ActivityRecording`, which the system times and this code does not,
wrote a flawless FIT file. Nothing on the watch, everything in Connect.

It was never a vivoactive 5 bug. That watch was simply the one that had been
up long enough, and it is the most common watch this app is installed on.

### Why it survived a year of testing

The simulator always boots near zero. No simulator run could reach the state
that breaks a real watch, so no amount of simulator testing was ever going to
find this — which is the actual lesson, and the reason for the two new files
below.

## The fix

**`source/MonoClock.mc`** is new, and is now the only place in the app that
reads or subtracts the millisecond clock.

- The sentinel is `null`, not `-1`. Markers are `Number?`. No clock reading
  can collide with null, which is the entire point — `-1` was a legal reading
  and null never will be.
- `spanMs(now, marker)` does the subtraction in a `Long` and adds one full
  period back when the clock rolled over between the two readings. Garmin's
  own guidance is that two's-complement subtraction handles the rollover by
  itself, which is true only if `Number` arithmetic wraps silently on overflow
  rather than widening. Doing it in `Long` is correct either way, and this is
  not the place to be clever.
- `now()` exists so that the rollover can be **tested**; see below.

Six markers shared the habit and all six changed: `_gameSince`,
`_segmentSince`, `_pauseHoldSince`, `_endArmedAt`, `_frameNow`, and
`GameDelegate._lastKeyAt`. Five "the clock wrapped, give up" guards went with
them — in `sinceMs()`, `endPauseHold()`, `fromButton()`, `advanceIdle()` and
`endArmRemainingMs()`. Each was papering over the same arithmetic, and each
silently lost something real: a second of play, a deliberate pause, a key
press, or thirty seconds of warning before a game saved itself.

### The backstop

`gameElapsedMs()` now falls back to `Activity.Info.timerTime` when the app's
own clock claims a **running** game has taken no time at all.

Before this release, `grep -rn "timerTime" source/` returned **nothing**. The
app never read the system's own activity timer anywhere, and that is precisely
why the display could be wrong on its own while the FIT file was perfect:
there was no shared source of truth, so nothing in the app was in a position
to notice the disagreement. Now the one number the player stares at degrades
to the system's figure instead of to a frozen screen, whatever future
arithmetic mistake is made above it.

## Multitasking

A second, unrelated gap the investigation turned up: vivoactive 5 is a
multitasking product, where the system can background a running app without
taking its view off the stack — so `View.onHide()` is not necessarily called.
The app implemented neither `AppBase.onActive()` nor `onInactive()`, which
meant the auto-end countdown could keep running while the player had no way to
see it or cancel it.

Both are now wired through to the view, and `GameModel.appActive` is a second
gate on the auto-end alongside `viewVisible` — deliberately separate flags,
because a menu covering the game and the system backgrounding the whole app
are different events that can overlap, and leaving one does not mean the other
has ended.

The per-second game timer is deliberately **not** touched by either handler.
The promise of this app is that a game runs to its end without being touched,
so being backgrounded must not stop it being timed.

This part is wired but **unverified on hardware** — the simulator has no way
to background an app. What is verified is that it compiles for every product
and does nothing on the ones that never call it.

## Verified

The useful thing to come out of this is that the bug is now reproducible on
demand:

```
git apply tools/rollover-test.patch
cd IndoorHockey && TYPECHECK=3 ./build.sh
```

That patch replaces the body of `MonoClock.now()` with one that starts the
app's clock twenty seconds short of the 32-bit boundary, so an ordinary
simulator game crosses it while being played. `git apply -R` puts it back.
It touches one function in one file and ships nothing.

With that patch applied and the old `marker < 0` guard temporarily restored,
25 seconds into a running game:

<p align="center">
  <img src="screenshots/rollover-bug.png" width="45%" alt="Every clock frozen at 0:00" />
  <img src="screenshots/rollover-fixed.png" width="45%" alt="Every clock running" />
</p>

Left is the reporter's screen, reproduced: game clock, ice total and shift
clock all at `0:00`, no shift ring, 25 seconds into a game that the FIT file
would have recorded perfectly. Right is the same build, same clock, with the
fix — `0:24` on all three, ring drawn.

Then, with the boundary set to fall **during** play rather than before it:

| Wall clock | Game | Ice | Shift |
| --- | --- | --- | --- |
| 4 s in (before the boundary) | 0:03 | 0:03 | 0:03 |
| 20 s in (after the boundary) | 0:19 | 0:19 | 0:19 |

No freeze and no jump across the rollover itself, which is the branch that
actually does the arithmetic. The same game then ran to a normal finish past
the boundary — two shifts, a bench spell, and a correct summary:

```
FINAL   Game 1:42   Shifts 2   Ice 1:19   Avg Shift 0:39   Work:Rest 1:0.2
```

`1:19` of ice over 2 shifts is `0:39` each; `1:42` game less `1:19` ice is
`0:23` on the bench, and `79:23` is `1:0.29`. The game was then recorded to
the season history with the same figures.

On the ordinary clock, a separate regression game: the long-shift alert still
turns the screen red at 2:00, holding START still pauses and opens the stop
menu, resuming still continues the clock rather than restarting it, and a
controlled measurement put **60 seconds of clock against 60 seconds of wall
time, exactly**.

Builds clean at `TYPECHECK=3` for `fr57042mm`, `vivoactive5` and `instinct2`.

## Size

```
ref               total       code       data of 98304
v2.6.0            41199      34887       6312  41.9%
(this)            41678      35215       6463  42.4%
```

479 bytes for the fix, the backstop, the multitasking handlers and the new
module. Measured on instinct2 and its four byte-identical siblings, the
tightest products the app supports.

## Still open

- **Nothing has been uploaded to the store since 2.5.7.** 2.5.8, 2.6.0 and now
  2.6.1 all sit unuploaded, and the store version is typed at upload — pushing
  to git ships nothing to anybody. Every player on the store build still has
  this bug.
- The multitasking handlers are untested on hardware.
- Four questions for the reporter, most useful first: did Connect show real
  shift counts and ice time, or zeros? Did the FINAL screen's `Ice` row also
  read `0:00`? Did the shift count show `0` or `1`? One activity in Connect,
  or two?
- A reboot is a complete workaround until the fix ships, and costs nothing —
  the uptime counter starts again from zero.
