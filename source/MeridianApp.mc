import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class MeridianApp extends Application.AppBase {

    // Created only when the face is shown, not in every app context
    private var _view as MeridianView?;

    // Started by the watch face list of a watch with Garmin's editor
    private var _fromList as Boolean = false;
    private var _menuOpened as Boolean = false;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        _fromList = (state != null) && state.hasKey(:launchedFromWatchFaceSettingsEditor);
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        // Choices made in the Customize menu or in Garmin's watch face
        // editor, before the face reads its settings
        MeridianSettings.syncAtStart();
        MeridianEditor.syncAtStart();
        var view = new MeridianView();
        _view = view;
        return [ view, new MeridianDelegate(view) ];
    }

    // On-watch settings: press and hold the face (or hold UP) and choose
    // Customize. Same choices as the phone app; see MeridianSettings.mc.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        _menuOpened = true;
        var menu = new MeridianSettingsMenu();
        return [ menu, new MeridianSettingsDelegate(menu) ];
    }

    // Whether the face is only on screen because the Customize menu over it
    // was closed (see MeridianSettings.mc), when it is shown again
    function isBehindMenu() as Boolean {
        return _fromList && _menuOpened;
    }

    // Changed in the phone app
    function onSettingsChanged() as Void {
        MeridianSettings.forgetSaved();
        reloadSettings();
    }

    function reloadSettings() as Void {
        var view = _view;
        if (view != null) {
            view.loadSettings();
        }
        WatchUi.requestUpdate();
    }

    // Font Scale changed in the watch's settings (API 5.1+; the view also
    // re-checks it once a minute for older firmware)
    function onDeviceSettingChanged(aSymbol as Symbol, aValue as Object) as Void {
        var view = _view;
        if (aSymbol == :fontScale && view != null) {
            view.refreshFontScale();
            WatchUi.requestUpdate();
        }
    }
}
