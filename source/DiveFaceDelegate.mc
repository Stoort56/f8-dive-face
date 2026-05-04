using Toybox.WatchUi;
using Toybox.Application.Storage;
using Toybox.Time;
using Toybox.Lang;
using Toybox.System;
using Toybox.Graphics;

// NOTE: WatchFaceDelegate.onTap only fires while the watch is in high-power
// mode. The user must wake the watch (raise wrist or button press) before
// tapping the DIVE ENDED button.
class DiveFaceDelegate extends WatchUi.WatchFaceDelegate {

    private var _view;

    function initialize(view) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onTap(clickEvent) {
        var coords = clickEvent.getCoordinates();
        var rect = _view.getDiveButtonRect();
        if (rect == null) { return false; }
        var bx = rect[0];
        var by = rect[1];
        var bw = rect[2];
        var bh = rect[3];
        var x = coords[0];
        var y = coords[1];
        if (x >= bx && x <= bx + bw && y >= by && y <= by + bh) {
            handleDiveEnded();
            return true;
        }
        return false;
    }

    function onPowerBudgetExceeded(powerInfo) {
    }

    private function handleDiveEnded() {
        Storage.setValue("diveEndedAt", Time.now().value());
        WatchUi.pushView(new DiveTypeMenu(), new DiveTypeMenuDelegate(), WatchUi.SLIDE_UP);
    }
}

class DiveTypeMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Dive Type"});
        addItem(new WatchUi.MenuItem("Single", "12 h no-fly", :diveSingle, null));
        addItem(new WatchUi.MenuItem("Repetitive", "18 h no-fly", :diveRepetitive, null));
        addItem(new WatchUi.MenuItem("Deco", "24 h no-fly", :diveDeco, null));
        addItem(new WatchUi.MenuItem("Set Water Temp", "Last dive °C", :diveWaterTemp, null));
    }
}

class DiveTypeMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :diveWaterTemp) {
            var current = Storage.getValue("lastWaterTemp");
            if (current == null) { current = 24; }
            var picker = new WatchUi.Picker({
                :title => new WatchUi.Text({
                    :text => "Water Temp °C",
                    :font => Graphics.FONT_TINY,
                    :color => 0xFFFFFF,
                    :locX => WatchUi.LAYOUT_HALIGN_CENTER,
                    :locY => WatchUi.LAYOUT_VALIGN_TOP
                }),
                :pattern => [new WatchUi.NumberFactory(-2, 35, 1, { :defaultValue => current })]
            });
            WatchUi.pushView(picker, new WaterTempPickerDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }
        var v = 0;
        if (id == :diveSingle)         { v = 0; }
        else if (id == :diveRepetitive){ v = 1; }
        else if (id == :diveDeco)      { v = 2; }
        Storage.setValue("diveType", v);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        WatchUi.requestUpdate();
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class WaterTempPickerDelegate extends WatchUi.PickerDelegate {
    function initialize() {
        PickerDelegate.initialize();
    }

    function onAccept(values) {
        if (values != null && values.size() > 0 && values[0] != null) {
            Storage.setValue("lastWaterTemp", values[0]);
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        WatchUi.requestUpdate();
        return true;
    }

    function onCancel() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

class DiveFaceSettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Dive Face Settings"});

        var current = Storage.getValue("accentColor");
        if (current == null) { current = 0x9B59B6; }
        addItem(new WatchUi.MenuItem("Accent Color",
            colorLabel(current),
            :settingAccent, null));

        var nfo = Storage.getValue("noFlyOverride");
        if (nfo == null) { nfo = 0; }
        addItem(new WatchUi.MenuItem("No-Fly Override",
            (nfo == 0) ? "Auto by dive type" : Lang.format("$1$ h", [nfo]),
            :settingNoFly, null));

        var sb = Storage.getValue("showBodyBattery");
        if (sb == null) { sb = true; }
        addItem(new WatchUi.ToggleMenuItem("Body Battery",
            {:enabled => "Shown", :disabled => "Hidden"},
            :settingBodyBattery, sb, null));
    }

    static function colorLabel(c) {
        if (c == 0x9B59B6) { return "Purple"; }
        if (c == 0x2ECC71) { return "Green"; }
        if (c == 0xFF3B30) { return "Red"; }
        if (c == 0x3498DB) { return "Blue"; }
        if (c == 0xFFFFFF) { return "White"; }
        return "Custom";
    }
}

class DiveFaceSettingsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :settingAccent) {
            WatchUi.pushView(new AccentColorMenu(), new AccentColorMenuDelegate(item), WatchUi.SLIDE_LEFT);
        } else if (id == :settingNoFly) {
            WatchUi.pushView(new NoFlyMenu(), new NoFlyMenuDelegate(item), WatchUi.SLIDE_LEFT);
        } else if (id == :settingBodyBattery) {
            if (item instanceof WatchUi.ToggleMenuItem) {
                Storage.setValue("showBodyBattery", item.isEnabled());
            }
        }
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class AccentColorMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Accent Color"});
        addItem(new WatchUi.MenuItem("Purple", null, 0x9B59B6, null));
        addItem(new WatchUi.MenuItem("Green",  null, 0x2ECC71, null));
        addItem(new WatchUi.MenuItem("Red",    null, 0xFF3B30, null));
        addItem(new WatchUi.MenuItem("Blue",   null, 0x3498DB, null));
        addItem(new WatchUi.MenuItem("White",  null, 0xFFFFFF, null));
    }
}

class AccentColorMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _parentItem;
    function initialize(parentItem) {
        Menu2InputDelegate.initialize();
        _parentItem = parentItem;
    }
    function onSelect(item) {
        var c = item.getId();
        Storage.setValue("accentColor", c);
        if (_parentItem != null) {
            _parentItem.setSubLabel(DiveFaceSettingsMenu.colorLabel(c));
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class NoFlyMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "No-Fly Override"});
        addItem(new WatchUi.MenuItem("Auto", "Use dive type", 0, null));
        addItem(new WatchUi.MenuItem("12 h", null, 12, null));
        addItem(new WatchUi.MenuItem("18 h", null, 18, null));
        addItem(new WatchUi.MenuItem("24 h", null, 24, null));
    }
}

class NoFlyMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _parentItem;
    function initialize(parentItem) {
        Menu2InputDelegate.initialize();
        _parentItem = parentItem;
    }
    function onSelect(item) {
        var v = item.getId();
        Storage.setValue("noFlyOverride", v);
        if (_parentItem != null) {
            _parentItem.setSubLabel(v == 0 ? "Auto by dive type" : Lang.format("$1$ h", [v]));
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
