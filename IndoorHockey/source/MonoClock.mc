//
// System.getTimer() arithmetic, kept in one place because getting it wrong
// stops every clock in the app.
//

import Toybox.Lang;
import Toybox.System;

//! The millisecond clock the whole app times from, and the two facts about it
//! that broke a real game on a real watch.
//!
//! System.getTimer() is milliseconds since the device last booted, held in a
//! Number - a 32-bit SIGNED integer. Two consequences:
//!
//!   1. It goes NEGATIVE after 2^31 ms of uptime, which is 24 days 20 hours.
//!      It stays negative for the next 24 days 20 hours and only then rolls
//!      back through zero. So of all uptimes past 25 days, about half read
//!      negative.
//!   2. Charging is not a reboot. A watch that is worn, charged and worn again
//!      keeps counting, so a month of uptime is ordinary rather than exotic -
//!      while the simulator always starts near zero, which is why no amount of
//!      simulator testing ever finds this.
//!
//! The app used to store -1 in its start-of-clock markers to mean "not
//! running", and test `marker < 0`. On a watch 25 days up the real reading is
//! negative too, so every clock in the app read its own valid start marker as
//! "not running" and froze at 0:00 - while ActivityRecording, which the system
//! times and this code does not, wrote a perfectly correct FIT file. That is
//! exactly what a vivoactive 5 owner reported: nothing on the watch,
//! everything in Connect.
//!
//! So markers are now Number? and the sentinel is null, which no clock reading
//! can collide with. Every delta comes through spanMs().
module MonoClock {

    // 2^32: one full trip of the 32-bit clock, in milliseconds. A Long,
    // because it is one larger than the largest Number there is.
    const PERIOD = 4294967296l;

    // The largest span a Number can carry: 24 days 20 hours.
    const MAX_SPAN = 2147483647;

    //! The clock. Every reading in the app comes from here.
    //!
    //! One function, so that the rollover can be TESTED - which is the whole
    //! reason this module exists. The simulator always boots near zero, so no
    //! simulator run can reach the state that broke a real watch, and that is
    //! why a year of simulator testing never found it.
    //!
    //!     git apply tools/rollover-test.patch
    //!
    //! replaces the body below with one that starts the app's clock twenty
    //! seconds short of the 32-bit boundary. An ordinary game then crosses the
    //! boundary while it is being played, so every path in this module runs.
    //! `git apply -R` puts it back. See docs/release-2.6.1.md for what the
    //! screen looks like on either side of that line, with and without the
    //! fix.
    function now() as Number {
        return System.getTimer();
    }

    //! Milliseconds from `marker` to `now`, both clock readings.
    //!
    //! Never negative. `now` can be numerically smaller than `marker` for one
    //! honest reason - the clock rolled over between the two readings - and
    //! the real interval is then their difference plus one full period.
    //!
    //! Garmin's own guidance is that two's-complement subtraction handles the
    //! rollover by itself, which is true only if Number arithmetic wraps
    //! silently on overflow instead of widening. Doing it in Long is correct
    //! either way, and this is not the place to be clever: it costs one 64-bit
    //! subtraction per clock read, and it is the function the entire display
    //! hangs off.
    //!
    //! A corrected span can overflow a Number, but only for a marker taken
    //! more than 24 days before `now`. No marker in this app lives that long -
    //! they are all set when a game or a shift starts and cleared when it ends
    //! - so the clamp below is unreachable in practice. It is there because
    //! "impossibly long" must not come back as "no time at all": every caller
    //! that times a timeout treats a large span as expired, which is the safe
    //! direction, and the one caller that displays a span would show something
    //! visibly absurd rather than a frozen 0:00.
    function spanMs(now as Number, marker as Number) as Number {
        var delta = now.toLong() - marker.toLong();
        if (delta < 0) {
            delta += PERIOD;
        }
        if (delta > MAX_SPAN) {
            return MAX_SPAN;
        }
        return delta.toNumber();
    }
}
