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
        var clipY = (_h * 0.05).toNumber();
        var clipH = (_h * 0.36).toNumber();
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

    private function py(pct) {
        return (_h * pct).toNumber() + _burnInOffsetY;
    }

    private function cx() {
        return _cx + _burnInOffsetX;
    }

    private const CENTER_VC = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    private const LEFT_VC   = Graphics.TEXT_JUSTIFY_LEFT   | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT_VC  = Graphics.TEXT_JUSTIFY_RIGHT  | Graphics.TEXT_JUSTIFY_VCENTER;

    // Draw a label+value pair as a single visually-centred block at (cx, cy).
    private function drawPair(dc, cx_, cy, label, value, valueColor) {
        var font = Graphics.FONT_XTINY;
        var labelW = dc.getTextWidthInPixels(label, font);
        var valueW = dc.getTextWidthInPixels(value, font);
        var gap    = (_h * 0.012).toNumber();
        if (gap < 4) { gap = 4; }
        var totalW = labelW + gap + valueW;
        var leftX  = cx_ - (totalW / 2);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(leftX, cy, font, label, LEFT_VC);
        dc.setColor(valueColor, COLOR_BG);
        dc.drawText(leftX + labelW + gap, cy, font, value, LEFT_VC);
    }

    private function drawTime(dc) {
        var clock = System.getClockTime();
        var ds = System.getDeviceSettings();
        var hour = clock.hour;
        var ampm = "";
        if (!ds.is24Hour) {
            if (hour == 0) { hour = 12; ampm = "AM"; }
            else if (hour < 12) { ampm = "AM"; }
            else if (hour == 12) { ampm = "PM"; }
            else { hour -= 12; ampm = "PM"; }
        }
        if (ampm.length() > 0) {
            dc.setColor(_accent, COLOR_BG);
            dc.drawText(cx(), py(0.10), Graphics.FONT_XTINY, ampm, CENTER_VC);
        }
        var s = Lang.format("$1$:$2$", [hour.format("%02d"), clock.min.format("%02d")]);
        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(cx(), py(0.22), Graphics.FONT_NUMBER_HOT, s, CENTER_VC);
    }

    private function drawDate(dc) {
        var now = Time.now();
        var info = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var s = Lang.format("$1$ $2$  $3$", [
            info.day.format("%02d"),
            info.month,
            info.day_of_week
        ]);
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(cx(), py(0.37), Graphics.FONT_XTINY, s, CENTER_VC);
    }

    private function drawSurfaceInterval(dc) {
        var diveEndedAt = Storage.getValue("diveEndedAt");
        var value = "--:--";
        if (diveEndedAt != null) {
            var nowSec = Time.now().value();
            var elapsed = nowSec - diveEndedAt;
            if (elapsed < 0) { elapsed = 0; }
            var hours = elapsed / 3600;
            var mins = (elapsed / 60) % 60;
            value = Lang.format("$1$:$2$", [hours.format("%02d"), mins.format("%02d")]);
        }
        drawPair(dc, cx(), py(0.44), "SI", value, COLOR_FG);
    }

    private function drawNoFly(dc) {
        var diveEndedAt = Storage.getValue("diveEndedAt");
        var diveType = Storage.getValue("diveType");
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
        drawPair(dc, cx(), py(0.51), "NO FLY", value, color);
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
        var value;
        if (slp != null) {
            // Complication returns Pa; convert to hPa.
            var hpaF = slp.toFloat() / 100.0;
            var trend = pressureTrend(hpaF);
            value = Lang.format("$1$ hPa $2$", [hpaF.toNumber().format("%d"), trend]);
        } else {
            value = "-- hPa";
        }
        drawPair(dc, cx(), py(0.58), "PRES", value, COLOR_FG);
    }

    private function drawTemps(dc) {
        var water = Storage.getValue("lastWaterTemp");
        var air = readComplicationNumber(_airTempId);
        var waterStr = (water != null) ? Lang.format("$1$°", [water.format("%d")]) : "--°";
        var airStr   = (air != null)   ? Lang.format("$1$°", [air.toNumber().format("%d")]) : "--°";
        var cy = py(0.65);
        drawPair(dc, cx() - (_w * 0.22).toNumber(), cy, "H2O", waterStr, COLOR_FG);
        drawPair(dc, cx() + (_w * 0.22).toNumber(), cy, "AIR", airStr, COLOR_FG);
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
        var cy = py(0.72);
        drawPair(dc, cx() - (_w * 0.22).toNumber(), cy, "RISE", srStr, COLOR_FG);
        drawPair(dc, cx() + (_w * 0.22).toNumber(), cy, "SET",  ssStr, COLOR_FG);
    }

    private function drawBodyBatteryStress(dc) {
        var bb = readComplicationNumber(_bodyBatteryId);
        var st = readComplicationNumber(_stressId);
        var bbStr = (bb != null) ? Lang.format("$1$%", [bb.toNumber().format("%d")]) : "--%";
        var stStr = (st != null) ? st.toNumber().format("%d") : "--";
        var cy = py(0.79);
        drawPair(dc, cx() - (_w * 0.22).toNumber(), cy, "BB",  bbStr, COLOR_FG);
        drawPair(dc, cx() + (_w * 0.22).toNumber(), cy, "STR", stStr, COLOR_FG);
    }

    private function drawDiveButton(dc) {
        var cy = py(0.87);
        var label = "DIVE ENDED";
        var font = Graphics.FONT_XTINY;
        var textW = dc.getTextWidthInPixels(label, font);
        var dotR = (_h * 0.011).toNumber();
        if (dotR < 3) { dotR = 3; }
        var padX = (_h * 0.022).toNumber();
        var pillW = dotR * 2 + (_h * 0.012).toNumber() + textW + padX * 2;
        var pillH = (_h * 0.070).toNumber();
        var pillX = cx() - (pillW / 2);
        var pillY = cy - (pillH / 2);
        _diveButtonRect = [pillX, pillY, pillW, pillH];

        dc.setColor(_accent, COLOR_BG);
        dc.setPenWidth(2);
        dc.drawRoundedRectangle(pillX, pillY, pillW, pillH, pillH / 2);

        var dotX = pillX + padX + dotR;
        dc.fillCircle(dotX, cy, dotR);
        dc.drawText(pillX + pillW - padX, cy, font, label, RIGHT_VC);
    }

    function getDiveButtonRect() {
        return _diveButtonRect;
    }

    private function drawWatchBattery(dc) {
        var stats = System.getSystemStats();
        var pct = stats.battery;
        var pctStr = Lang.format("$1$%", [pct.toNumber().format("%d")]);
        var cy = py(0.94);
        var font = Graphics.FONT_XTINY;
        var pctW = dc.getTextWidthInPixels(pctStr, font);
        var barW = (_w * 0.28).toNumber();
        var barH = (_h * 0.020).toNumber();
        var gap  = (_h * 0.015).toNumber();
        var totalW = barW + gap + pctW;
        var bx = cx() - (totalW / 2);
        var by = cy - (barH / 2);

        dc.setColor(_accent, COLOR_BG);
        dc.setPenWidth(1);
        dc.drawRectangle(bx, by, barW, barH);
        var fillW = ((barW - 2) * pct / 100.0).toNumber();
        if (fillW < 0) { fillW = 0; }
        if (fillW > barW - 2) { fillW = barW - 2; }
        dc.fillRectangle(bx + 1, by + 1, fillW, barH - 2);

        dc.setColor(COLOR_FG, COLOR_BG);
        dc.drawText(bx + barW + gap, cy, font, pctStr, LEFT_VC);
    }
}
