# v2.6.2 — three complaints from one player, in order of how long they took

A player who had used the app for several weeks wrote in with three things.
All three were real. One was already fixed and unreleased, one was a
documentation error, and one was a detector bug.

> There's no option to discard a workout, I'm forced to end and save
>
> There's no option to turn off the voice over that sends to my phone. This is
> my biggest complaint
>
> The shifts are too sensitive. I'll be standing at a face off and it thinks
> I'm on the bench

## "No option to discard"

There is one, and there has been since 2.4.0. It is in the menu, next to End
& Save.

It is deliberately **not** in the menu that STOP raises, and that stays true.
On 2026-11-09 a player's glove rubbed a button inside it, paused his game
repeatedly, and eventually ended *and discarded* it. The two-press guard on
STOP stops one stray press and does nothing at all about a button being
rubbed, which produces two presses inside three seconds every time. So the
only destructive item in the app lives behind a long press, which a glove
cannot produce.

What was wrong is the instructions. The README and the store listing both
said **"Hold UP for the menu"**, and `MENU` is a *behaviour*, not a button:
the system decides which press raises it. On a five-button watch it is a long
press on UP. On a watch with no UP key it is a long press on **BACK**.

**34 of the 126 products this app supports have no UP key** — every
vivoactive, every Venu, the Approach S series, the Legacy Hero and Saga
watches. vivoactive 5 is in that list, and it is the single most common watch
this app is installed on.

So for about a quarter of supported products, and for a good share of actual
installs, the printed instructions sent the player to a button their watch
does not have. Discard was never missing; it was behind a gesture nobody had
told them about. The same gesture opens the season history added in 2.6.0,
which was equally invisible for the same reason.

Every place that named the button is corrected. What is **not** done, and is
the real fix: nothing in the app itself ever mentions the menu. Correcting the
documentation only helps a player who goes back and reads it.

## "The voice over that sends to my phone"

Already fixed in **2.6.0**, which has never been uploaded.

The app called `session.addLap()` on every change between ice and bench —
around fifty times a game. A lap is an event the watch announces, and if the
player has Garmin Connect's audio prompts switched on, the phone says the lap
time out loud. Fifty times. There is no Connect IQ API that can suppress it,
because the alert belongs to the watch, not to the app.

2.6.0 turned `autoLap` off by default and added a one-time migration that
writes it off for anyone who already had it on, so nobody has to find a
setting. This player is on the store build, 2.5.7, where it is on.

One stale line went with it: `GameModel.autoLap` still initialised to `true`
in the class body. Harmless — `loadSettings()` overwrites it before any game
can start — but it was the last line in the app claiming laps are on by
default, and an initializer that only happens to be overwritten is a trap for
whoever reorders that call.

## "Standing at a face off and it thinks I'm on the bench"

This one was a real bug, and the mechanism is specific.

Leaving the ice is confirmed over a window of seconds of below-threshold
motion: `CONFIRM_BENCH` = 14 normally, or `CONFIRM_BENCH_FAST` = **7** when
heart rate or GPS agrees with the motion. `corroboratesBench()` agrees when
the heart rate is *falling*.

Standing at a faceoff is stillness with a falling heart rate, because the
player has just finished skating. It is arithmetically indistinguishable from
skating to the bench and sitting down. Seven seconds of standing was enough,
and faceoffs routinely last longer than that.

It then costs more than it looks. `MIN_BENCH_SEC` blocks re-entry for twenty
seconds, so a single faceoff produces a shift that ends early, twenty seconds
of ice time recorded as bench, and a fresh shift when the puck drops —
inflating the shift count and deflating the ice share. Before 2.6.0 it also
fired a lap, which is to say a buzz and one of the voice prompts above.

### The sweep

Replayed over all five recorded games at the shipped constant set, varying
nothing but this window:

| window | shifts | ice share | bench spells ≤ 35 s |
| --- | --- | --- | --- |
| **7 s** (shipped) | 128 | 37.8 – 43.0 % | 19 |
| **9 s** (this release) | 119 | 40.4 – 49.5 % | 14 |
| 11 s | 117 | 41.2 – 53.3 % | 12 |
| 14 s | 109 | 48.8 – 58.1 % | 9 |

Nine, not more. 7 → 9 removes five of the nineteen short spells and is the
largest single step in the table; 9 → 11 removes two more and 11 → 14 only
three.

> **Corrected the same day.** Nine more games came off the watch on 2026-12-19,
> tripling the dataset, and the paragraph above does not survive them. See
> [the correction](#correction-2026-12-19) below. The constant stays at 9; the
> reasoning that chose it was wrong.

### Why this is safe

Both of the harness's own rules, which say a window is only a candidate if it
survives both:

- **No stall.** The longest bench spell across all five games stays 273–336 s
  at every window. That is an intermission, not a detector that has stopped.
- **The dropout case cannot get worse.** With heart rate stripped out, all
  five games give **the same 106 shifts at 7, 9, 11 and 14**.
  `corroboratesBench()` needs a fresh rate or a GPS fix to return true at all,
  so this constant is inert in exactly the condition a wrist sensor under a
  glove and an elbow pad spends its time in.

`tools/replay_detector.py` gains era `262` and its class default moves to 9,
keeping the harness describing what actually ships — the drift that comment
already warns about having happened once before.

## Size

Unchanged at 41,678 bytes, 42.4 % of the instinct2 limit. Constants and
comments only.

## Still open

- **Nothing has been uploaded to the store since 2.5.7.** 2.5.8, 2.6.0, 2.6.1
  and now 2.6.2 are all unreleased. Every one of this player's three
  complaints is either fixed or improved in code he cannot get.
- Nothing in the app tells a player the menu exists. A hint on the ready
  screen is the obvious fix and is not done here.
- The hand-counted game. Every ice-share figure in this document is measured
  against the detector's own output, not against a human counting shifts from
  the bench.


---

## Correction, 2026-12-19

Nine games recorded between 21 November and 18 December were pulled off the
watch the same day this release was written, taking the dataset from five
games to fourteen. The sweep above was re-run on all of them.

**There is no knee.** Over fourteen games:

| window | shifts | bench spells ≤ 35 s | mean ice share |
| --- | --- | --- | --- |
| 7 s | 392 | 71 | 44.3 % |
| 9 s | 372 | 60 | 47.6 % |
| 11 s | 358 | 50 | 49.2 % |
| 14 s | 333 | 42 | 53.3 % |

Every two seconds of window costs about ten short spells and about twenty
shifts, in a straight line from 7 to 14. On five games the first step looked
like a knee; on fourteen it is simply the first step of a ramp. **This metric
cannot choose the value**, and the release notes above claimed it had — the
same flattering mistake `ShiftDetector.mc` already warns about three times.

### What does hold up

The case for moving off seven at all, which rests on a measurement not in the
original notes. Median absolute motion inside each segment the shipped
detector called, over all fourteen games:

| segment | median motion | quartiles |
| --- | --- | --- |
| confirmed shifts | **142 mg** | 120 / 196 |
| bench spells ≤ 25 s | **54 mg** | 9 / 82 |
| first 25 s of bench spells ≥ 2 min | 26 mg | — |
| the rest of those spells | 18 mg | — |

The third row is the confound that had to be ruled out: the start of *any*
bench spell contains skating to the bench and climbing over the boards, so a
short spell might be nothing but that settling period. It is not — a short
spell carries about twice the motion of the matched head of a long one.

But 54 mg is nowhere near a shift's 142, and it sits below `MOTION_FLOOR`.
That is a player standing up and moving a little, which is a faceoff, exactly
as reported. Nineteen spells with heavily overlapping quartiles: support, not
proof.

### Where that leaves the constant

Nine stays, but for an honest reason: it is the **smallest step that answers
the report**, not a value the data selected. Eleven is equally defensible.
Fourteen is not — it puts the mean ice share at 53 % and several games near
60 %, which for a defenceman implies about three defencemen dressed.

Choosing properly between 9 and 11 needs either the hand-counted game, or just
**the number of defencemen dressed each night** — which is one number per game
and would pin the true ice share immediately.
