using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Lang;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Application;
using Toybox.Application.Storage;
using Toybox.Activity;
using Toybox.Complications;
using Toybox.Math;

class DiveFaceView extends WatchUi.WatchFace {

    private const COLOR_BG       = 0x000000;
    private const COLOR_FG       = 0xFFFFFF;
    private const COLOR_ACCENT_DEFAULT = 0x9B59B6;
    private const COLOR_WARN     = 0xFF3B30;
    private const COLOR_SAFE     = 0x2ECC71;

    private const PRESSURE_BUFFER_KEY = "pressureBuffer";
    private const PRESSURE_BUFFER_SIZE = 10;

    private var _w;
    private var _h;
    private var _cx;
    private var _cy;
    private var _scale;
    private var _isLowPower;
    private var _isAlwaysOn;
    private var _burnInProtect;
    private var _burnInOffsetX;
    private var _burnInOffsetY;

    private var _accent;
    private var _showBodyBattery;
    private var _noFlyOverride;

    private var _bodyBatteryId;
    private var _stressId;
    private var _slpId;
    private var _airTempId;
    private var _sunriseId;
    private var _sunsetId;

    private var _diveButtonRect;

    function initialize() {
        WatchFace.initialize();
        _isLowPower = false;
        _burnInOffsetX = 0;
        _burnInOffsetY = 0;
        loadSettings();
        initComplications();
    }

    function loadSettings() {
        var a = Storage.getValue("accentColor");
        _accent = (a != null) ? a : COLOR_ACCENT_DEFAULT;
        var s = Storage.getValue("showBodyBattery");
        _showBodyBattery = (s != null) ? s : true;
        var n = Storage.getValue("noFlyOverride");
        _noFlyOverride = (n != null) ? n : 0;
    }

    function initComplications() {
        try {
            _bodyBatteryId = new Complications.Id(Complications.COMPLICATION_TYPE_BODY_BATTERY);
            _stressId     = new Complications.Id(Complications.COMPLICATION_TYPE_STRESS);
            _slpId        = new Complications.Id(Complications.COMPLICATION_TYPE_SEA_LEVEL_PRESSURE);
            _airTempId    = new Complications.Id(Complications.COMPLICATION_TYPE_CURRENT_TEMPERATURE);
            _sunriseId    = new Complications.Id(Complications.COMPLICATION_TYPE_SUNRISE);
            _sunsetId     = new Complications.Id(Complications.COMPLICATION_TYPE_SUNSET);

            Complications.registerComplicationChangeCallback(self.method(:onComplicationUpdate));
            Complications.subscribeToUpdates(_bodyBatteryId);
            Complications.subscribeToUpdates(_stressId);
            Complications.subscribeToUpdates(_slpId);
            Complications.subscribeToUpdates(_airTempId);
            Complications.subscribeToUpdates(_sunriseId);
            Complications.subscribeToUpdates(_sunsetId);
        } catch (e) {
        }
    }

    function onComplicationUpdate(id as Complications.Id) as Void {
        if (id != null && id.equals(_slpId)) {
            updatePressureBuffer();
        }
        WatchUi.requestUpdate();
    }

    function onLayout(dc) {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _scale = _w / 416.0;
        if (_scale < 0.6) { _scale = 0.6; }

        var ds = System.getDeviceSettings();
        _burnInProtect = (ds has :requiresBurnInProtection) ? ds.requiresBurnInProtection : false;
    }

    function onShow() {
        loadSettings();
    }

    function onHide() {
    }

    function onExitSleep() {
        _isLowPower = false;
        _burnInOffsetX = 0;
        _burnInOffsetY = 0;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() {
        _isLowPower = true;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        loadSettings();
        updatePressureBuffer();

        if (_burnInProtect && _isLowPower) {
            _burnInOffsetX = (Math.rand() % 5) - 2;
            _burnInOffsetY = (Math.rand() % 5) - 2;
        } else {
            _burnInOffsetX = 0;
            _burnInOffsetY = 0;
        }

        dc.setColor(COLOR_FG, COLOR_BG);
        dc.clear();

        drawAll(dc);
    }

    function onPartialUpdate(dc) {
        if (_burnInProtect) {
            _burnInOffsetX = (Math.rand() % 5) - 2;
            _burnInOffsetY = (Math.rand() % 5) - 2;
        }
        var clipY = scaleY(0.04);
        var clipH = scaleY(0.30);
        dc.setClip(0, clipY, _w, clipH);
        dc.setColor(COLOR_BG, COLOR_BG);
        dc.clear();
        drawTime(dc);
        drawSurfaceInterval(dc);
        dc.clearClip();
    }

    private function drawAll(dc) {
        drawTime(dc);
        drawDate(dc);
        drawSurfaceInterval(dc);
        drawNoFly(dc);
        drawPressure(dc);
        drawTemps(dc);
        drawSunRiseSet(dc);
        if (_showBodyBattery) {
            drawBodyBatteryStress(dc);
        }
        drawDiveButton(dc);
        drawWatchBattery(dc);
    }

    private function scaleY(pct) {
        return (_h * pct).toNumber() + _burnInOffsetY;
    }

    private function cx() {
        return _cx + _burnInOffsetX;
    }

    private function drawTime(dc) {
        var clock = System.getClockTime();
        var ds = System.getDeviceSettings();
        var hour = clock.hour;
        var ampm = "";
        if (!ds.is24Hour) {
            if (hour == 0) { hour = 12; ampm = " AM"; }
            else if (hour < 12) { ampm = " AM"; }
            else if (hour == 12) { ampm = " PM"; }
            else { hour -= 12; ampm = " PM"; }
        }
        var s = Lang.format("$1$:$2$", [hour.format("%02d"), clock.min.format("%02d")]);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx(), scaleY(0.06), Graphics.FONT_NUMBER_HOT, s, Graphics.TEXT_JUSTIFY_CENTER);
        if (ampm.length() > 0) {
            dc.setColor(_accent, COLOR_BG);
            dc.drawText(cx() + scaleY(0.18), scaleY(0.10), Graphics.FONT_TINY, ampm, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    private function drawDate(dc) {
        var now = Time.now();
        var info = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var s = Lang.format("$1$ $2$  |  $3$", [
            info.day.format("%02d"),
            info.month,
            info.day_of_week
        ]);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx(), scaleY(0.27), Graphics.FONT_TINY, s, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawSurfaceInterval(dc) {
        var diveEndedAt = Storage.getValue("diveEndedAt");
        var label = "SI";
        var value = "--:--";
        if (diveEndedAt != null) {
            var nowSec = Time.now().value();
            var elapsed = nowSec - diveEndedAt;
            if (elapsed < 0) { elapsed = 0; }
            var hours = elapsed / 3600;
            var mins = (elapsed / 60) % 60;
            value = Lang.format("$1$:$2$", [hours.format("%02d"), mins.format("%02d")]);
        }
        var y = scaleY(0.34);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() - scaleY(0.06), y, Graphics.FONT_SMALL, label, Graphics.TEXT_JUSTIFY_RIGHT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() - scaleY(0.04), y, Graphics.FONT_SMALL, value, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawNoFly(dc) {
        var diveEndedAt = Storage.getValue("diveEndedAt");
        var diveType = Storage.getValue("diveType");
        var label = "NO FLY";
        var value = "--:--";
        var color = _accent;

        if (diveEndedAt != null) {
            var hoursReq;
            if (_noFlyOverride != null && _noFlyOverride > 0) {
                hoursReq = _noFlyOverride;
            } else if (diveType == null || diveType == 0) {
                hoursReq = 12;
            } else if (diveType == 1) {
                hoursReq = 18;
            } else {
                hoursReq = 24;
            }
            var clearAt = diveEndedAt + (hoursReq * 3600);
            var nowSec = Time.now().value();
            var remain = clearAt - nowSec;
            if (remain <= 0) {
                value = "CLEAR";
                color = COLOR_SAFE;
            } else {
                var h = remain / 3600;
                var m = (remain / 60) % 60;
                value = Lang.format("$1$:$2$", [h.format("%02d"), m.format("%02d")]);
                color = (remain < 7200) ? COLOR_WARN : COLOR_SAFE;
            }
        }

        var y = scaleY(0.41);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() - scaleY(0.06), y, Graphics.FONT_SMALL, label, Graphics.TEXT_JUSTIFY_RIGHT);
        dc.setColor(color, COLOR_BG);
        dc.drawText(cx() - scaleY(0.04), y, Graphics.FONT_SMALL, value, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function readComplicationNumber(id) {
        if (id == null) { return null; }
        try {
            var c = Complications.getComplication(id);
            if (c == null) { return null; }
            var v = c.value;
            if (v == null) { return null; }
            if (v instanceof Lang.Number || v instanceof Lang.Float || v instanceof Lang.Long || v instanceof Lang.Double) {
                return v;
            }
            return null;
        } catch (e) {
            return null;
        }
    }

    private function readComplicationMoment(id) {
        if (id == null) { return null; }
        try {
            var c = Complications.getComplication(id);
            if (c == null) { return null; }
            return c.value;
        } catch (e) {
            return null;
        }
    }

    private function updatePressureBuffer() {
        var slp = readComplicationNumber(_slpId);
        if (slp == null) { return; }
        var nowSec = Time.now().value();
        var buf = Storage.getValue(PRESSURE_BUFFER_KEY);
        if (buf == null || !(buf instanceof Lang.Array)) {
            buf = [];
        }
        var doStore = true;
        if (buf.size() > 0) {
            var lastEntry = buf[buf.size() - 1];
            if (lastEntry instanceof Lang.Array && lastEntry.size() == 2) {
                if (nowSec - lastEntry[0] < 60) {
                    doStore = false;
                }
            }
        }
        if (doStore) {
            buf.add([nowSec, slp.toFloat()]);
            while (buf.size() > PRESSURE_BUFFER_SIZE) {
                buf = buf.slice(1, buf.size());
            }
            Storage.setValue(PRESSURE_BUFFER_KEY, buf);
        }
    }

    private function pressureTrend(currentHpa) {
        var buf = Storage.getValue(PRESSURE_BUFFER_KEY);
        if (buf == null || !(buf instanceof Lang.Array) || buf.size() < 2) {
            return "->";
        }
        var nowSec = Time.now().value();
        var oldVal = null;
        for (var i = 0; i < buf.size(); i += 1) {
            var entry = buf[i];
            if (entry instanceof Lang.Array && entry.size() == 2) {
                if (nowSec - entry[0] >= 600) {
                    oldVal = entry[1];
                }
            }
        }
        if (oldVal == null) {
            var first = buf[0];
            if (first instanceof Lang.Array && first.size() == 2) {
                oldVal = first[1];
            } else {
                return "->";
            }
        }
        var diff = currentHpa - oldVal;
        if (diff > 0.5)  { return "^"; }
        if (diff < -0.5) { return "v"; }
        return "->";
    }

    private function drawPressure(dc) {
        var slp = readComplicationNumber(_slpId);
        var label = "PRESSURE";
        var value;
        if (slp != null) {
            var hpa = slp.toNumber();
            var trend = pressureTrend(slp.toFloat());
            value = Lang.format("$1$ hPa $2$", [hpa.format("%d"), trend]);
        } else {
            value = "-- hPa";
        }
        var y = scaleY(0.49);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() - scaleY(0.02), y, Graphics.FONT_TINY, label, Graphics.TEXT_JUSTIFY_RIGHT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx(), y, Graphics.FONT_TINY, value, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawTemps(dc) {
        var water = Storage.getValue("lastWaterTemp");
        var air = readComplicationNumber(_airTempId);
        var waterStr = (water != null) ? Lang.format("$1$°C", [water.format("%d")]) : "--°C";
        var airStr   = (air != null)   ? Lang.format("$1$°C", [air.toNumber().format("%d")]) : "--°C";
        var y = scaleY(0.55);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() - scaleY(0.30), y, Graphics.FONT_TINY, "WATER", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() - scaleY(0.07), y, Graphics.FONT_TINY, waterStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() + scaleY(0.06), y, Graphics.FONT_TINY, "AIR", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() + scaleY(0.20), y, Graphics.FONT_TINY, airStr, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function momentToHHMM(m) {
        if (m == null) { return "--:--"; }
        try {
            if (!(m instanceof Time.Moment)) {
                if (m instanceof Lang.Number || m instanceof Lang.Long) {
                    m = new Time.Moment(m);
                } else {
                    return "--:--";
                }
            }
            var info = Gregorian.info(m, Time.FORMAT_SHORT);
            return Lang.format("$1$:$2$", [info.hour.format("%02d"), info.min.format("%02d")]);
        } catch (e) {
            return "--:--";
        }
    }

    private function drawSunRiseSet(dc) {
        var sr = readComplicationMoment(_sunriseId);
        var ss = readComplicationMoment(_sunsetId);
        var srStr = momentToHHMM(sr);
        var ssStr = momentToHHMM(ss);
        var y = scaleY(0.62);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() - scaleY(0.30), y, Graphics.FONT_TINY, "SUNRISE", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() - scaleY(0.07), y, Graphics.FONT_TINY, srStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() + scaleY(0.06), y, Graphics.FONT_TINY, "SUNSET", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() + scaleY(0.22), y, Graphics.FONT_TINY, ssStr, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawBodyBatteryStress(dc) {
        var bb = readComplicationNumber(_bodyBatteryId);
        var st = readComplicationNumber(_stressId);
        var bbStr = (bb != null) ? Lang.format("$1$%", [bb.toNumber().format("%d")]) : "--%";
        var stStr = (st != null) ? st.toNumber().format("%d") : "--";
        var y = scaleY(0.69);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() - scaleY(0.30), y, Graphics.FONT_TINY, "BODY BAT", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() - scaleY(0.05), y, Graphics.FONT_TINY, bbStr, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx() + scaleY(0.06), y, Graphics.FONT_TINY, "STRESS", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx() + scaleY(0.24), y, Graphics.FONT_TINY, stStr, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawDiveButton(dc) {
        var y = scaleY(0.78);
        var label = "  DIVE ENDED";
        var w = (_w * 0.55).toNumber();
        var h = (_h * 0.07).toNumber();
        var bx = cx() - (w / 2);
        var by = y - (h / 2);
        _diveButtonRect = [bx, by, w, h];

        dc.setColor(_accent, COLOR_BG);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(bx, by, w, h, h / 2);

        var cxBtn = cx() - (dc.getTextWidthInPixels(label, Graphics.FONT_TINY) / 2);
        dc.fillCircle(cxBtn - scaleY(0.005), y, scaleY(0.012));
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx(), y - (dc.getFontHeight(Graphics.FONT_TINY) / 2), Graphics.FONT_TINY, label, Graphics.TEXT_JUSTIFY_CENTER);
    }

    function getDiveButtonRect() {
        return _diveButtonRect;
    }

    private function drawWatchBattery(dc) {
        var stats = System.getSystemStats();
        var pct = stats.battery;
        var y = scaleY(0.88);
        var barW = (_w * 0.40).toNumber();
        var barH = (_h * 0.025).toNumber();
        var bx = cx() - (barW / 2) - scaleY(0.06);
        var by = y - (barH / 2);

        dc.setColor(_accent, COLOR_BG);
        dc.drawRectangle(bx, by, barW, barH);
        var fillW = ((barW - 2) * pct / 100.0).toNumber();
        if (fillW < 0) { fillW = 0; }
        if (fillW > barW - 2) { fillW = barW - 2; }
        dc.fillRectangle(bx + 1, by + 1, fillW, barH - 2);

        var pctStr = Lang.format("$1$%", [pct.toNumber().format("%d")]);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(bx + barW + scaleY(0.02), y - (dc.getFontHeight(Graphics.FONT_TINY) / 2), Graphics.FONT_TINY, pctStr, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
