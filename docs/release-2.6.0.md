# v2.6.0 — the season is kept on the watch, and the buzzing is gone

Cut 2026-12-02, not yet uploaded. Two changes, both from players rather than
from the files: one asked where their old games went, and the owner asked for
the buzzing to stop being a setting he had to remember.

Neither touches the detector. 2.5.8's constants are unchanged and no game was
replayed for this release.

## "other than screen shots saved to my phone"

A player on 2.5.7 asked:

> is it possible to store previous game data other than screen shots saved to
> my phone? It would be helpful to see the difference in data from the start of
> the season to the end

The premise was wrong in a way worth recording: nothing was ever lost.
`GameModel.mc` calls `session.save()` on every kept game, so each one is an
ordinary Garmin Connect activity, and `fitfields.xml` declares all eight
summary numbers `displayInActivitySummary="true"`. His whole season was already
in Connect, labelled, with every shift as a row in Splits and the on-ice trace
charted against heart rate. He had not been told where to look.

But the thing he actually asked for does not exist and cannot be made to:
**Garmin Connect charts a developer field within one activity and never across
activities.** There is no view anywhere that puts October beside March. That is
the gap, and it is ours.

### What was added

`source/GameHistory.mc` — seven numbers per game in `Application.Storage`,
newest first, twenty games kept:

    date, shifts, ice, bench, longest shift, on-ice HR, hard time

Anything derivable is derived at read time rather than stored. Average shift is
ice over shifts; work:rest is ice over bench; ice share is ice over the sum.
Only what cannot be recomputed is kept, which is why the row is seven numbers
and not twelve.

Written on both save paths — `endGame(keep)` and `saveIfRecording()`, the one
the system takes when it kills the app mid-game — because a game the system
ended is still a game that was played. A game is only kept if it reached 2
shifts and 60 seconds of ice, so a watch started by accident in a car park
cannot push a real game off the end of the list.

`source/HistoryMenu.mc` — three screens, all built from `Menu2`. That is a
deliberate choice: this app ships to 202 part numbers, round and rectangular,
touch and button, 208x208 up to 454x454, and `Menu2` is the only thing in the
SDK that scrolls a list correctly on all of them without this file knowing
which one it is on. A hand-drawn scrolling list would have been a second layout
problem on every device the app already supports.

Reached by holding the menu key outside a game. That gesture previously opened
a titled menu with nothing in it, because every item `GameMenus.build()`
constructs is gated on a running or paused game. History is deliberately **not**
offered mid-game: reading last month's averages is not something to be doing on
the bench.

The season screen compares the recent half of the list against the earlier
half, and refuses to below four games, where one half is a single game and the
"trend" is that game's noise.

## The buzzing

The owner has been told five times to turn off Lap per shift. He replied:

> please remove the buzzing from the app completly, dont rely on manually
> turning it off

He was right, and the setting's own help text had been carrying the admission
since 2.5.5: the buzz is the watch's own lap alert, fired by `session.addLap()`
at every segment change — about 50 times a game — and **no Connect IQ app can
suppress it**. `Attention` has no API for it. The only way to remove the buzz
is to stop adding laps.

So `autoLap` now defaults to false. Flipping the default is not enough on its
own, because a property default only applies while nothing is stored and anyone
who has ever opened the app's settings in Garmin Connect has a stored `true` —
the players being buzzed are exactly the players a new default would not reach.
`silenceLapAlertOnce()` therefore writes `autoLap = false` once per install and
remembers it, so a player who turns the laps back on afterwards keeps them.
That is the only place this app overrides a stored setting.

### What it costs

The per-shift rows in Garmin Connect's Splits tab. That is a real loss and it
is the same feature this release's other half just told a player to go and look
at, so it is worth being exact about what survives:

- `shifts`, `ice_time`, `bench_time`, `avg_shift`, `max_shift`, `work_rest`,
  `ice_avg_hr` and `hard_time` are session fields. Unaffected.
- The per-second `on_ice` trace is still charted against heart rate, so every
  shift is still visible in Connect as a square wave. Unaffected.
- Only the lap *rows* go, and only for players who leave the new default alone.

And those rows were never quite true. `addLap()` cannot be backdated, so a lap
boundary sits several seconds after the change the detector settled on —
overstating ice time by about 11.5% and a lap's average heart rate by up to 15
bpm. See the note in `setLapFields()`. Defaulting them off is, on balance, also
the more honest setting.

## Size

    ref               total       code       data of 98304
    v2.5.8            34999      29443       5556    35.6%
    v2.6.0            41199      34887       6312    41.9%

6,200 bytes for the history feature, measured on `instinct2` and its four
byte-identical siblings, which are the tightest target the app supports.

## Verified

Driven in the simulator, screenshot at every step, five games played end to
end through the real menus rather than by seeding storage:

- Empty state, before any game existed.
- A game recorded into the list on save. Detail screen's numbers checked by
  hand against the watch's own FINAL card: ice share 74.3% = 168/226, average
  shift 84s = 168/2, longest 102s. They agree.
- On-ice HR renders "not measured" rather than 0 when no strap was worn — the
  same rule the FIT writer follows, that an absent measurement is never
  published as a number.
- Season averages across four games.
- **The early/late comparison was re-tested with a deliberately different
  fifth game**, because four identical games cannot distinguish correct
  slicing from both halves reading the same slice. With the odd game added the
  halves diverge to 3 shifts / 71.0% against 2 shifts / 75.2%, and both match
  hand arithmetic over the stored rows.
- Clear history: safe answer preselected, and the wipe works.
- History is absent from the in-game menu, as intended.

Two bugs were found this way and fixed before the commit: the empty-state
sublabel was being truncated to an ellipsis, and the clear confirmation was
reusing `ConfirmNo`, so a prompt about forgetting old games offered "No, keep
playing" when nothing was being played.

## Still open

- **The vivoactive 5 clock bug is NOT fixed in this release.** Diagnosed, not
  repaired: `System.getTimer()` returns a negative number from ~25 to ~50 days
  of uptime, and `sinceMs()` reads negative as "this clock is not running", so
  the whole display reads 0:00 while the FIT records correctly. Garmin staff
  acknowledged the negative wrap on the developer forum and stated that plain
  subtraction is the correct handling; the two guards in `sinceMs()` are what
  prevent it. Fix is the next commit, not this one.
- Connect IQ's persisted-storage quota per app is not published in
  `compiler.json`. Twenty games was chosen to be comfortably small rather than
  to fill a budget nobody can read, and has not been tested against a real
  device's ceiling.
- `Attention.playTone` does not exist on vivoactive 5 at all — not guarded and
  skipped, absent from its API. There has never been an audible alert on the
  app's most-installed device. Correctly guarded, so nothing crashes, but every
  tone the app thinks it plays there is silent. With laps now off by default,
  vibration is the only alert channel those users have.
- `GameDelegate.mc`'s header documents "hold UP → the menu". On vivoactive 5
  there is no UP key at all; the menu is a hold of BACK. The code is right
  because it hangs off `onMenu()`, but the comment and any user-facing
  instruction are wrong for that device class.
- Storage is erased by uninstalling and survives updates. That is the right
  lifetime, but it means history cannot be moved to a new watch.
- Everything still open from 2.5.8 stands: nobody has hand-counted a game, the
  11-16 ice share still reads ~5 points under prediction, records are being
  dropped, the stride meter reports 0%, and `garmin_events` is still 0 on the
  companion server.
