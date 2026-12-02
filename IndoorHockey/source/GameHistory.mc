//
// Season history - what every game before this one looked like.
//
// A player asked for this in 2.5.7: "is it possible to store previous game
// data other than screen shots saved to my phone? It would be helpful to see
// the difference in data from the start of the season to the end."
//
// The data was never actually lost - every game is a saved FIT activity in
// Garmin Connect, with the eight summary fields declared in fitfields.xml -
// but Garmin Connect charts a developer field only WITHIN one activity. There
// is no view anywhere that puts October beside March, and that is the question
// a season is actually asked. So the watch keeps its own short ledger.
//
// Deliberately small. Seven numbers per game and twenty games, because this
// has to fit beside a running detector on a watch whose tightest build target
// has 98,304 bytes for everything. Anything derivable is derived at read time
// rather than stored: average shift is ice over shifts, work:rest is ice over
// bench. Only what cannot be recomputed is kept.
//
// Storage survives app updates and is erased by uninstalling, which is the
// right lifetime for this: a player who reinstalls to fix something should not
// silently inherit a half season, and a player who updates should not lose one.
//

import Toybox.Application;
import Toybox.Lang;

module GameHistory {

    //! The Storage key. Short because the key is stored alongside the value.
    const KEY = "hist";

    //! How many games are kept. The oldest falls off the end.
    //!
    //! Twenty is about a season of weekly hockey, and it is also about as far
    //! as a list on a watch stays navigable with a thumb. The cost is roughly
    //! two kilobytes of persisted storage, whose per-device quota Garmin does
    //! not publish in compiler.json - so this number is chosen to be
    //! comfortably small rather than to fill a budget nobody can read.
    const MAX_GAMES = 20;

    // Column order inside one stored game. These indices are written into
    // persisted storage, so they are append-only: a new field goes on the end
    // and load() keeps tolerating rows of the old width.
    const F_DATE = 0;      //!< Time.now().value() when the game was saved.
    const F_SHIFTS = 1;
    const F_ICE = 2;       //!< Seconds.
    const F_BENCH = 3;     //!< Seconds.
    const F_LONGEST = 4;   //!< Seconds.
    const F_HR = 5;        //!< On-ice average, or 0 for "not measured".
    const F_HARD = 6;      //!< Seconds above 85% of max heart rate.
    const FIELDS = 7;

    // What makes a game worth remembering. A watch started by accident in a
    // car park should not push a real game off the end of the list.
    const MIN_SHIFTS = 2;
    const MIN_ICE_SEC = 60;

    //! Every stored game, newest first, junk silently dropped.
    //!
    //! Nothing here trusts what it reads. This value has survived app updates
    //! and possibly a schema older than the current one, so each row is
    //! checked field by field and a row that fails is skipped rather than
    //! allowed to throw on a watch in a dressing room.
    function load() as Array< Array<Number> > {
        var out = [] as Array< Array<Number> >;
        var raw = null;
        try {
            raw = Application.Storage.getValue(KEY);
        } catch (ex) {
            return out;      // Storage unavailable: an empty season, not an error.
        }
        if (!(raw instanceof Lang.Array)) {
            return out;
        }
        var list = raw as Array;
        for (var i = 0; i < list.size() && out.size() < MAX_GAMES; i++) {
            var row = list[i];
            if (!(row instanceof Lang.Array)) {
                continue;
            }
            var r = row as Array;
            if (r.size() < FIELDS) {
                continue;
            }
            var copy = [] as Array<Number>;
            for (var j = 0; j < FIELDS; j++) {
                var v = r[j];
                if (!(v instanceof Lang.Number)) {
                    break;
                }
                copy.add(v as Number);
            }
            if (copy.size() == FIELDS) {
                out.add(copy);
            }
        }
        return out;
    }

    //! Remember one finished game. Returns false if it was not worth keeping
    //! or could not be stored; nothing upstream should care either way, since
    //! the activity itself has already been saved by then.
    function record(dateSec as Number, shifts as Number, iceSec as Number,
                    benchSec as Number, longestSec as Number,
                    iceHr as Number, hardSec as Number) as Boolean {
        if (shifts < MIN_SHIFTS || iceSec < MIN_ICE_SEC) {
            return false;
        }
        var out = [[dateSec, shifts, iceSec, benchSec, longestSec, iceHr, hardSec]
                   as Array<Number>] as Array< Array<Number> >;
        var games = load();
        for (var i = 0; i < games.size() && out.size() < MAX_GAMES; i++) {
            out.add(games[i]);
        }
        try {
            // The cast is required, not cosmetic: Storage.setValue takes a
            // PolyType whose array member is Array<Storage.ValueType>, and
            // Array<Array<Number>> is not that type by name even though every
            // value in it is a legal one. TYPECHECK=3 rejects it without this.
            Application.Storage.setValue(KEY,
                out as Array<Application.Storage.ValueType>);
        } catch (ex) {
            return false;
        }
        return true;
    }

    //! Forget everything. Offered in the menu because persisted storage is
    //! otherwise only clearable by uninstalling the app.
    function clear() as Void {
        try {
            Application.Storage.deleteValue(KEY);
        } catch (ex) {
            // Nothing to do, and nothing was promised.
        }
    }

    //! Mean of one column across games[from] up to but not including games[to].
    //!
    //! `skipZero` is for heart rate, where 0 is not a measurement but the
    //! absence of one - a game played without a strap must not drag the
    //! season average down toward zero. Returns 0 when nothing qualified,
    //! which every caller has to treat as "no answer" rather than as a value.
    function mean(games as Array< Array<Number> >, field as Number,
                  from as Number, to as Number, skipZero as Boolean) as Number {
        var sum = 0;
        var n = 0;
        for (var i = from; i < to && i < games.size(); i++) {
            var v = games[i][field];
            if (skipZero && v <= 0) {
                continue;
            }
            sum += v;
            n++;
        }
        if (n < 1) {
            return 0;
        }
        return ((2 * sum + n) / (2 * n)).toNumber();     // rounded, not truncated
    }

    //! Mean over the whole list.
    function meanAll(games as Array< Array<Number> >, field as Number,
                     skipZero as Boolean) as Number {
        return mean(games, field, 0, games.size(), skipZero);
    }

    //! Average shift length in seconds across a slice: total ice over total
    //! shifts, NOT the mean of each game's average. A game with 30 shifts and
    //! one with 8 are not equal evidence about how long a shift is.
    function avgShift(games as Array< Array<Number> >,
                      from as Number, to as Number) as Number {
        var ice = 0;
        var shifts = 0;
        for (var i = from; i < to && i < games.size(); i++) {
            ice += games[i][F_ICE];
            shifts += games[i][F_SHIFTS];
        }
        if (shifts < 1) {
            return 0;
        }
        return ((2 * ice + shifts) / (2 * shifts)).toNumber();
    }

    //! Ice time as a percentage of the games in a slice, to one decimal's
    //! worth of integer: 447 means 44.7%. Share is the number a defenceman
    //! can actually check against the bench - two of four D is 50% - and it
    //! is comparable across games of different lengths, which raw minutes
    //! are not.
    function shareX10(games as Array< Array<Number> >,
                      from as Number, to as Number) as Number {
        var ice = 0;
        var total = 0;
        for (var i = from; i < to && i < games.size(); i++) {
            ice += games[i][F_ICE];
            total += games[i][F_ICE] + games[i][F_BENCH];
        }
        if (total < 1) {
            return 0;
        }
        return ((2000 * ice + total) / (2 * total)).toNumber();
    }

    //! Where to cut the list for an early-season/late-season comparison.
    //!
    //! The list is newest first, so games [0, half) are the recent ones and
    //! [half, size) are the older ones. Returns 0 when there is not enough
    //! season to compare, which is fewer than four games: with three, one
    //! half is a single game and the "trend" is just that game's noise.
    function half(games as Array< Array<Number> >) as Number {
        if (games.size() < 4) {
            return 0;
        }
        return games.size() / 2;
    }
}
