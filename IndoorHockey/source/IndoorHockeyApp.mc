//
// Ice Hockey Shifts - a hands-free game tracker for Garmin watches.
//
// Records a hockey activity to Garmin Connect, timing the whole session and
// working out every shift and every spell on the bench by itself. One press
// starts the game; nothing else needs to be touched until it ends.
//

import Toybox.Application;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

class IndoorHockeyApp extends Application.AppBase {

    private var _model as GameModel?;
    private var _view as GameView?;
    private var _timer as Timer.Timer?;

    //! Constructor.
    public function initialize() {
        AppBase.initialize();
    }

    //! Handle app startup. The game clock is owned here, not by the view, so
    //! that shift detection, alerts and the per-second FIT fields keep running
    //! while a menu or a confirmation is covering the screen.
    //! @param state Startup arguments
    public function onStart(state as Dictionary?) as Void {
        var timer = new Timer.Timer();
        timer.start(method(:onTick), 1000, true);
        _timer = timer;
    }

    //! Handle app shutdown. A game in progress is saved rather than lost.
    //! @param state Shutdown arguments
    public function onStop(state as Dictionary?) as Void {
        var timer = _timer;
        if (timer != null) {
            timer.stop();
            _timer = null;
        }
        var model = _model;
        if (model != null) {
            model.saveIfRecording();
        }
    }

    //! The system has given the app the screen again.
    //!
    //! onActive and onInactive arrived in API 4.2.3 and exist only on
    //! multitasking products; vivoactive 5, the single most common watch this
    //! app is installed on, is one of them. On every other product these are
    //! simply never called, which is why they are safe to define everywhere.
    //!
    //! The per-second timer above is deliberately NOT touched by either of
    //! these. It is what keeps the game being tracked, and the whole promise
    //! of this app is that a game runs to its end without being touched - so
    //! backgrounding the app must not stop timing it. Only the things that
    //! need a player looking at the screen are suspended.
    //! @param state Reserved by the system, null for now
    public function onActive(state as Dictionary?) as Void {
        var view = _view;
        if (view != null) {
            view.onAppActive();
        }
    }

    //! The system has taken the screen away, without stopping the app.
    //! @param state Reserved by the system, null for now
    public function onInactive(state as Dictionary?) as Void {
        var view = _view;
        if (view != null) {
            view.onAppInactive();
        }
    }

    //! One second of game time.
    public function onTick() as Void {
        var model = _model;
        if (model != null) {
            model.onTick();
        }
    }

    //! The only screen the app has.
    //! @return The initial view and its input delegate
    public function getInitialView() as [Views] or [Views, InputDelegates] {
        var model = new $.GameModel();
        _model = model;
        var view = new $.GameView(model);
        _view = view;
        return [view, new $.GameDelegate(model)];
    }

    //! Pick up changes made in Garmin Connect without restarting the app.
    public function onSettingsChanged() as Void {
        var model = _model;
        if (model != null) {
            model.loadSettings();
            WatchUi.requestUpdate();
        }
    }
}
