# Connect IQ Store — version 2.6.3, ready to paste

> **The live listing is 2.5.7 (internal 8), approved 2026-11-11.** Type
> `2.6.3` in the App Version box — nothing in the repo carries the store
> version, it is typed at upload.

This upload carries **five** unreleased versions at once: 2.5.8, 2.6.0, 2.6.1,
2.6.2 and 2.6.3. Every complaint the three store reviewers raised is answered
in it, and none of them can see any of it today.

Engineering notes: [2.5.8](release-2.5.8.md) · [2.6.0](release-2.6.0.md) ·
[2.6.1](release-2.6.1.md) · [2.6.2](release-2.6.2.md) ·
[2.6.3](release-2.6.3.md).

Verify the live state before and after with `python3 tools/store-status.py`.

---

## Step 1 — the package

```
./IndoorHockey/package.sh
```

Built 2026-12-19: **202 of 202 devices**, `dist/IndoorHockey.iq`, 13 MB,
build-path check clean on all 812 packaged files.

## Step 2 — tick nothing on Compatible Devices

`store-status.py` prints six DROPPED part numbers (D2 Delta PX, Approach S62
×2, vívoactive 3 ×3). **Ignore it.** The Connect IQ packager never built those
six, so the `.iq` carries no binary for them; offering them would promise an
install that cannot happen. Full reasoning in
[store-2.5.8.md](store-2.5.8.md) Step 2. Unchanged since.

## Step 3 — What's New

> Your watch now keeps your season. Hold the menu button outside a game to see
> every game you have played, with averages and an early-season against
> late-season comparison.
>
> Fixed: on a watch that had been awake for about a month, every clock on
> screen could sit at 0:00 for a whole game while the activity recorded
> perfectly in Garmin Connect. This affected vivoactive 5 most often. If you
> have seen a 0:00 game, this is why, and your data was never lost.
>
> Fixed: the watch no longer buzzes or announces a lap on every line change.
> That also stops the phone reading lap times aloud through audio prompts.
> Nothing to turn off — it is off by default now.
>
> Improved: standing still at a faceoff is no longer mistaken for sitting on
> the bench. If it still happens, set Shift sensitivity to High.
>
> Menu button: hold UP, or hold BACK on a vivoactive, Venu or other watch with
> no UP key. That is where Discard, the shift corrections and the new season
> history live.

## Step 4 — check the internal version ordinal

Live is internal **8**. The upload should become internal **9**. If the portal
shows anything else, something was submitted and forgotten.

## Description

Unchanged from [store-2.5.8.md](store-2.5.8.md) except the controls
paragraph, which named a button a quarter of supported watches do not have:

> BACK is the lap key: a lap here is a line change. For the menu — correct a
> shift, discard a game, see your season — hold UP. On a vivoactive, a Venu or
> any other watch with no UP key, hold BACK instead.

## Before you upload

**Back up the signing key.** `~/.Garmin/ConnectIQ/keys/developer_key.der`,
2,373 bytes, sha256 `f90ad426…7a8b`. Garmin on the record: *"We do not retain
your key — your local copy, and any backups you may make, are all that
exist."* Lose it and this listing can never be updated again; a new key means
a new app, and the 100 installs and the 3.7 rating do not come with it. The
only copy is on one machine, beside a `.pem` of the same key.
