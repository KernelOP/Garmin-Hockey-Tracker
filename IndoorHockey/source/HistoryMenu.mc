//
// The season screens: a list of past games, one game's numbers, and the
// early-half/late-half comparison that is the whole point of keeping them.
//
// Built out of Menu2 rather than a custom View on purpose. This app ships to
// 202 device part numbers - round and rectangular, touch and five-button,
// 208x208 up to 454x454 - and Menu2 is the only thing in the SDK that scrolls
// a list correctly on all of them without this file knowing which one it is
// on. A hand-drawn scrolling list would be a second layout problem on every
// device the app already supports.
//
// Every row below is inert: these menus are a table that happens to scroll,
// so onSelect does nothing except where an item is explicitly a destination.
//

import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

module HistoryMenus {

    //! "Nov 16" in the watch's own language, from a stored epoch second.
    function dateLabel(sec as Number) as String {
        var info = Gregorian.info(new Time.Moment(sec), Time.FORMAT_MEDIUM);
        return Lang.format("$1$ $2$", [info.month, info.day]);
    }

    //! Seconds as m:ss. Fmt.clock works in milliseconds; history is stored in
    //! whole seconds, and this is the one place the two meet.
    function secs(s as Number) as String {
        return $.Fmt.clock(s * 1000);
    }

    //! A percentage held as tenths: 447 reads as "44.7%".
    function pct(x10 as Number) as String {
        return Lang.format("$1$.$2$%", [x10 / 10, x10 % 10]);
    }

    //! An inert row: a label on the left, a value under it.
    function row(label as String, value as String) as WatchUi.MenuItem {
        return new WatchUi.MenuItem(label, value, :row, null);
    }

    //! The list of games, newest first.
    function historyMenu() as WatchUi.Menu2 {
        var games = $.GameHistory.load();
        var menu = new WatchUi.Menu2({
            :title => WatchUi.loadResource($.Rez.Strings.MenuHistory) as String
        });

        if (games.size() < 1) {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource($.Rez.Strings.HistEmpty) as String,
                WatchUi.loadResource($.Rez.Strings.HistEmptySub) as String,
                :row, null));
            return menu;
        }

        // The season summary first: it is the reason the list exists, and on a
        // watch the top item is the only one reachable without scrolling.
        if (games.size() >= 2) {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource($.Rez.Strings.HistSeason) as String,
                Lang.format("$1$ $2$", [games.size(),
                    WatchUi.loadResource($.Rez.Strings.HistGames) as String]),
                :season, null));
        }

        for (var i = 0; i < games.size(); i++) {
            var g = games[i];
            menu.addItem(new WatchUi.MenuItem(
                dateLabel(g[$.GameHistory.F_DATE]),
                Lang.format("$1$ $2$  $3$", [
                    g[$.GameHistory.F_SHIFTS],
                    WatchUi.loadResource($.Rez.Strings.HistShiftsShort) as String,
                    secs(g[$.GameHistory.F_ICE])]),
                i, null));
        }

        // Last, never first. The same reasoning as confirmMenu(): the press
        // that opens a menu must not be able to land on the item that throws
        // something away, and a glove on a button produces repeat presses.
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource($.Rez.Strings.HistClear) as String, null, :clear, null));
        return menu;
    }

    //! One game, in the order the watch itself shows a finished game.
    function gameMenu(games as Array< Array<Number> >, i as Number) as WatchUi.Menu2 {
        var g = games[i];
        var ice = g[$.GameHistory.F_ICE];
        var bench = g[$.GameHistory.F_BENCH];
        var shifts = g[$.GameHistory.F_SHIFTS];
        var menu = new WatchUi.Menu2({ :title => dateLabel(g[$.GameHistory.F_DATE]) });

        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistShifts) as String,
            shifts.toString()));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistIce) as String,
            secs(ice)));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistBench) as String,
            secs(bench)));

        var total = ice + bench;
        if (total > 0) {
            menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistShare) as String,
                pct(((2000 * ice + total) / (2 * total)).toNumber())));
        }
        if (shifts > 0) {
            menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistAvgShift) as String,
                secs(((2 * ice + shifts) / (2 * shifts)).toNumber())));
        }
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistLongest) as String,
            secs(g[$.GameHistory.F_LONGEST])));

        // 0 is "no strap, no reading" rather than a heart rate of zero, so the
        // row says so instead of printing it. Same rule the FIT writer follows:
        // an absent measurement is never published as a number.
        var hr = g[$.GameHistory.F_HR];
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistIceHr) as String,
            hr > 0 ? Lang.format("$1$ $2$", [hr,
                        WatchUi.loadResource($.Rez.Strings.UnitBpm) as String])
                   : WatchUi.loadResource($.Rez.Strings.HistNoData) as String));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistHard) as String,
            secs(g[$.GameHistory.F_HARD])));
        return menu;
    }

    //! The season: averages, then the early/late comparison.
    function seasonMenu(games as Array< Array<Number> >) as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({
            :title => WatchUi.loadResource($.Rez.Strings.HistSeason) as String
        });
        var n = games.size();

        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistGamesLabel) as String,
            n.toString()));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistShifts) as String,
            $.GameHistory.meanAll(games, $.GameHistory.F_SHIFTS, false).toString()));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistIce) as String,
            secs($.GameHistory.meanAll(games, $.GameHistory.F_ICE, false))));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistShare) as String,
            pct($.GameHistory.shareX10(games, 0, n))));
        menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistAvgShift) as String,
            secs($.GameHistory.avgShift(games, 0, n))));

        var hr = $.GameHistory.meanAll(games, $.GameHistory.F_HR, true);
        if (hr > 0) {
            menu.addItem(row(WatchUi.loadResource($.Rez.Strings.HistIceHr) as String,
                Lang.format("$1$ $2$", [hr,
                    WatchUi.loadResource($.Rez.Strings.UnitBpm) as String])));
        }

        // The comparison the whole feature was asked for. half() returns 0
        // below four games, where one half would be a single game and the
        // "trend" would be that game's noise rather than a season's shape.
        var h = $.GameHistory.half(games);
        if (h > 0) {
            menu.addItem(row(
                WatchUi.loadResource($.Rez.Strings.HistRecent) as String,
                summary(games, 0, h)));
            menu.addItem(row(
                WatchUi.loadResource($.Rez.Strings.HistEarlier) as String,
                summary(games, h, n)));
        }
        return menu;
    }

    //! "26 shifts  43.1%" - one half of the season on one line.
    function summary(games as Array< Array<Number> >,
                     from as Number, to as Number) as String {
        return Lang.format("$1$ $2$  $3$", [
            $.GameHistory.mean(games, $.GameHistory.F_SHIFTS, from, to, false),
            WatchUi.loadResource($.Rez.Strings.HistShiftsShort) as String,
            pct($.GameHistory.shareX10(games, from, to))]);
    }

    //! Yes/no on clearing, safe answer first - as everywhere else in the app.
    function clearConfirm() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({
            :title => WatchUi.loadResource($.Rez.Strings.HistClearAsk) as String
        });
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource($.Rez.Strings.HistClearNo) as String, null, :no, null));
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource($.Rez.Strings.HistClearYes) as String, null, :yes, null));
        return menu;
    }
}

//! The list. Games open, Season opens, Clear asks, rows do nothing.
class HistoryMenuDelegate extends WatchUi.Menu2InputDelegate {

    //! Read once, at construction, so the indices the menu items carry cannot
    //! drift from the list they index into.
    private var _games as Array< Array<Number> >;

    //! Constructor.
    public function initialize() {
        Menu2InputDelegate.initialize();
        _games = $.GameHistory.load();
    }

    //! Dispatch on the item's id: a Number is a game, a symbol is an action.
    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();

        if (id instanceof Lang.Number) {
            var i = id as Number;
            if (i >= 0 && i < _games.size()) {
                WatchUi.pushView(HistoryMenus.gameMenu(_games, i),
                    new $.HistoryRowsDelegate(), WatchUi.SLIDE_LEFT);
            }
            return;
        }
        if (id == :season) {
            WatchUi.pushView(HistoryMenus.seasonMenu(_games),
                new $.HistoryRowsDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        if (id == :clear) {
            WatchUi.pushView(HistoryMenus.clearConfirm(),
                new $.HistoryClearDelegate(), WatchUi.SLIDE_UP);
        }
        // :row falls through: a table row is not a button.
    }
}

//! A screen that is only a table. BACK is the way out; nothing selects.
class HistoryRowsDelegate extends WatchUi.Menu2InputDelegate {

    //! Constructor.
    public function initialize() {
        Menu2InputDelegate.initialize();
    }

    //! Rows are inert.
    public function onSelect(item as WatchUi.MenuItem) as Void {
    }
}

//! Yes/no on forgetting the season.
class HistoryClearDelegate extends WatchUi.Menu2InputDelegate {

    //! Constructor.
    public function initialize() {
        Menu2InputDelegate.initialize();
    }

    //! On yes, clear and unwind both this question and the list behind it -
    //! the list is now wrong, and popping back onto a stale season would show
    //! games that no longer exist.
    public function onSelect(item as WatchUi.MenuItem) as Void {
        var yes = (item.getId() == :yes);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (yes) {
            $.GameHistory.clear();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
        WatchUi.requestUpdate();
    }

    //! BACK is a no, as it is on every other question in the app.
    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        WatchUi.requestUpdate();
    }
}
