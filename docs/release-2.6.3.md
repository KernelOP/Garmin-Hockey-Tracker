# v2.6.3 — the exit window, fitted to a known roster and then made adjustable

2.6.2 moved the bench exit window from 7 seconds to 9 and justified it with a
knee in a curve. Nine new games came off the watch over USB the same day,
taking the replayable set from five games to **fourteen**, and the knee was not
there. This release refits the value against the only ground truth that
exists, and then stops treating it as a constant.

2.6.2 existed for a few hours and was never uploaded, so in practice this
follows 2.6.1.

## The ground truth

The player plays defence and **usually dresses four defencemen**, which is two
spots of four: about a **50 % ice share**. That is one fact no sensor records,
and it is the kind of fact this detector has needed twice before — the 0.27
band was fitted against "the ~33 % a three-line bench implies", which is a
*forward's* share, and being 7 to 17 points too low pushed the band
correspondingly too high.

Mean ice share across the fourteen games:

| window | mean ice share | games over 55 % | shifts |
| --- | --- | --- | --- |
| 7 s (2.6.1) | 44.3 % | 1 of 14 | 392 |
| 9 s (2.6.2) | 47.6 % | 1 of 14 | 372 |
| **11 s** | **49.2 %** | 2 of 14 | 358 |
| 13 s | 51.4 % | 4 of 14 | 344 |
| 14 s | 53.3 % | 5 of 14 | 333 |

Eleven is the match, and it is the last value before games start crossing
55 % — which for a defenceman would mean fewer than four dressed.

## Why a longer window is nearly free

`transition()` sets `_backtrackMs` to the **whole** confirmation window, so the
boundary is dated back to where the stillness actually began. Waiting longer
does not shorten the shift it ends. It only means an exit whose stillness did
not last that long never happens at all — and no genuine bench spell is that
short. `MIN_BENCH_SEC` has asserted exactly that, twenty seconds, while the
detector committed to exits on seven.

**That asymmetry was the real bug.** The app believed a bench spell is never
under twenty seconds, and then committed to one after seven.

It also says where the ceiling is. Benches are not motionless — a player
leans, fidgets, climbs the boards — and the streak is built from consecutive
quiet seconds, so past some window a real bench spell stops accumulating
enough of them and is absorbed into the shift around it. That is what the
climb past 13 is: not artefact removal any more, but genuine rest being eaten.

## "It needs to work universally for all"

It cannot, as a constant. 11 is fitted to one defenceman's fourteen games and
one roster fact. The *direction* generalises — a faceoff is a faceoff for a
forward too, and backdating is free for everybody — but a forward on three
lines, or a rec player whose faceoffs take half a minute, needs a different
number, and nothing in a FIT file reveals which.

So the window is no longer a constant. `setSensitivity()` now sets it
alongside the band:

| setting | band | window | shifts | mean ice | median shift |
| --- | --- | --- | --- | --- | --- |
| Low | 0.24 | 9 s | 369 | 37.0 % | 47 s |
| **Normal** | 0.18 | 11 s | 358 | **49.2 %** | 66 s |
| High | 0.14 | 13 s | 319 | 58.7 % | 99 s |

**The two pull the same way on purpose.** A high band counts less as ice; a
short exit window also counts less as ice. Measured both ways: opposed, the
three settings span 40.6–54.5 % and the shift count is non-monotone
(346 / 358 / 355). Pulling together they span 37.0–58.7 % with the count
monotone (369 / 358 / 319) — nearly twice the range, and a setting that
finally moves one way.

### A setting that was lying

The code said `sensitivity: 0 low (fewer, longer shifts)`. Measured over
fourteen games at the 2.6.1 constants, "low" gives **386 shifts with a 42 s
median** against normal's 392 at 55 s and high's 383 at 64 s. Low is *more*
shifts and *shorter* ones, and the count is not monotone in the setting at
all — something this repo already established under "Self-calibration was
tried and rejected", where shift count is shown to rise and then fall as the
band moves.

The resources have always described it correctly: *"How easily movement counts
as being on the ice."* Only the code said otherwise. The docstring is fixed.

The prompt now adds the sentence that matters to the player who reported this:
**"Choose High if standing still at a faceoff puts you on the bench."** That is
the counterintuitive bit — "too sensitive" is the natural way to describe the
complaint, and turning a thing called *sensitivity* down is the opposite of
what helps.

## Size

41,728 bytes, 42.4 % of the instinct2 limit. Up 50 bytes on 2.6.1.

## Still open

- **Nothing uploaded to the store since 2.5.7.** 2.5.8, 2.6.0, 2.6.1, 2.6.2
  and 2.6.3 are all unreleased.
- The hand-counted game. Fourteen games now carry a motion trace — the set is
  no longer "exactly two" as `docs/detector-tuning.md` still says — but not
  one of them has a human's shift count beside it.
- Five games since 24 November end with a 4–8 minute "shift" that runs to the
  last second of the recording: the activity still running after the final
  whistle. It inflates ice time and the longest-shift figure.
