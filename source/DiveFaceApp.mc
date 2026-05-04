using Toybox.Application;
using Toybox.Application.Storage;
using Toybox.WatchUi;
using Toybox.Lang;
using Toybox.Complications;

(:glance)
class DiveFaceApp extends Application.AppBase {

    private var _view;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        if (Storage.getValue("accentColor") == null) {
            Storage.setValue("accentColor", 0x9B59B6);
        }
        if (Storage.getValue("noFlyOverride") == null) {
            Storage.setValue("noFlyOverride", 0);
        }
        if (Storage.getValue("showBodyBattery") == null) {
            Storage.setValue("showBodyBattery", true);
        }
    }

    function onStop(state) {
        if (Complications has :unsubscribeFromAllUpdates) {
            try {
                Complications.unsubscribeFromAllUpdates();
            } catch (e) {
            }
        }
    }

    function getInitialView() {
        _view = new DiveFaceView();
        var delegate = new DiveFaceDelegate(_view);
        return [_view, delegate];
    }

    function getSettingsView() {
        return [new DiveFaceSettingsMenu(), new DiveFaceSettingsDelegate()];
    }

    function onSettingsChanged() {
        if (_view != null) {
            WatchUi.requestUpdate();
        }
    }
}
