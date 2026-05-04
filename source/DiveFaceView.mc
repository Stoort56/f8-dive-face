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
        var clipY = (_h * 0.04).toNumber();
        var clipH = (_h * 0.46).toNumber();
        dc.setClip(0, clipY, _w, clipH);
        dc.setColor(COLOR_BG, COLOR_BG);
        dc.clear();
        drawWatchBattery(dc);
        drawTime(dc);
        drawDiveRow(dc);
        dc.clearClip();
    }

    private function drawAll(dc) {
        drawWatchBattery(dc);
        drawTime(dc);
        drawDate(dc);
        drawDiveRow(dc);
        drawPressure(dc);
        drawTemps(dc);
        drawSunRiseSet(dc);
        if (_showBodyBattery) {
            drawBodyBatteryStress(dc);
        }
        drawDiveButton(dc);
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

    // Two-column grid X anchors so labels/values across rows line up.
    // Computed lazily from _w on first use.
    private function colLeftLabelX()  { return (_w * 0.18).toNumber(); }
    private function colLeftValueX()  { return (_w * 0.36).toNumber(); }
    private function colRightLabelX() { return (_w * 0.56).toNumber(); }
    private function colRightValueX() { return (_w * 0.72).toNumber(); }

    // Draw a label+value pair as a single visually-centred block at (cx, cy).
    // Used for the full-width centred rows (SI / NO FLY / PRES).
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

    // Draw a row with two label/value columns anchored on the grid so columns
    // line up vertically across rows. Per-value colour overrides allow rows
    // like SI / NO FLY to recolour their values (red / green / accent) while
    // staying on the same anchors as everything else.
    private function drawTwoColRow(dc, cy, leftLabel, leftValue, rightLabel, rightValue) {
        drawTwoColRowC(dc, cy, leftLabel, leftValue, COLOR_FG, rightLabel, rightValue, COLOR_FG);
    }

    private function drawTwoColRowC(dc, cy, leftLabel, leftValue, leftColor,
                                            rightLabel, rightValue, rightColor) {
        var font = Graphics.FONT_XTINY;
        var off = _burnInOffsetX;
        dc.setColor(_accent, COLOR_BG);
        dc.drawText(colLeftLabelX()  + off, cy, font, leftLabel,  LEFT_VC);
        dc.drawText(colRightLabelX() + off, cy, font, rightLabel, LEFT_VC);
        dc.setColor(leftColor, COLOR_BG);
        dc.drawText(colLeftValueX()  + off, cy, font, leftValue,  LEFT_VC);
        dc.setColor(rightColor, COLOR_BG);
        dc.drawText(colRightValueX() + off, cy, font, rightValue, LEFT_VC);
    }

    private function drawTime(dc) {
        var clock = System.getClockTime();
        var ds = System.getDeviceSettings();
        var hour = clock.hour;
        var suffix = "";
        if (!ds.is24Hour) {
            if (hour == 0) { hour = 12; suffix = "a"; }
            else if (hour < 12) { suffix = "a"; }
            else if (hour == 12) { suffix = "p"; }
            else { hour -= 12; suffix = "p"; }
        }
        var s = Lang.format("$1$:$2$", [hour.format("%02d"), clock.min.format("%02d")]);
        dc.setColor(COLOR_FG, COLOR_BG);
        var ty = py(0.27);
        dc.drawText(cx(), ty, Graphics.FONT_NUMBER_HOT, s, CENTER_VC);
        if (suffix.length() > 0) {
            var w = dc.getTextWidthInPixels(s, Graphics.FONT_NUMBER_HOT);
            dc.setColor(_accent, COLOR_BG);
            dc.drawText(cx() + (w / 2) + py(0.005),
                        ty + py(0.05),
                        Graphics.FONT_XTINY, suffix, LEFT_VC);
        }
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
        dc.drawText(cx(), py(0.40), Graphics.FONT_XTINY, s, CENTER_VC);
    }

    private function drawDiveRow(dc) {
        var diveEndedAt = Storage.getValue("diveEndedAt");
        var diveType = Storage.getValue("diveType");

        var siValue = "--:--";
        if (diveEndedAt != null) {
            var nowSec = Time.now().value();
            var elapsed = nowSec - diveEndedAt;
            if (elapsed < 0) { elapsed = 0; }
            var hours = elapsed / 3600;
            var mins = (elapsed / 60) % 60;
            siValue = Lang.format("$1$:$2$", [hours.format("%02d"), mins.format("%02d")]);
        }

        var noFlyValue = "--:--";
        var noFlyColor = _accent;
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
            var nowSec2 = Time.now().value();
            var remain = clearAt - nowSec2;
            if (remain <= 0) {
                noFlyValue = "CLEAR";
                noFlyColor = COLOR_SAFE;
            } else {
                var h = remain / 3600;
                var m = (remain / 60) % 60;
                noFlyValue = Lang.format("$1$:$2$", [h.format("%02d"), m.format("%02d")]);
                noFlyColor = (remain < 7200) ? COLOR_WARN : COLOR_SAFE;
            }
        }

        var cy = py(0.48);
        drawPair(dc, cx() - (_w * 0.22).toNumber(), cy, "SI",    siValue,    COLOR_FG);
        drawPair(dc, cx() + (_w * 0.22).toNumber(), cy, "NOFLY", noFlyValue, noFlyColor);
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
        drawPair(dc, cx(), py(0.55), "PRES", value, COLOR_FG);
    }

    private function drawTemps(dc) {
        var water = Storage.getValue("lastWaterTemp");
        var air = readComplicationNumber(_airTempId);
        var waterStr = (water != null) ? Lang.format("$1$°", [water.format("%d")]) : "--°";
        var airStr   = (air != null)   ? Lang.format("$1$°", [air.toNumber().format("%d")]) : "--°";
        drawTwoColRow(dc, py(0.62), "H2O", waterStr, "AIR", airStr);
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
        drawTwoColRow(dc, py(0.69), "RISE", momentToHHMM(sr), "SET", momentToHHMM(ss));
    }

    private function drawBodyBatteryStress(dc) {
        var bb = readComplicationNumber(_bodyBatteryId);
        var st = readComplicationNumber(_stressId);
        var bbStr = (bb != null) ? Lang.format("$1$%", [bb.toNumber().format("%d")]) : "--%";
        var stStr = (st != null) ? st.toNumber().format("%d") : "--";
        drawTwoColRow(dc, py(0.76), "BB", bbStr, "STR", stStr);
    }

    private function drawDiveButton(dc) {
        var cy = py(0.86);
        var label = "DIVE ENDED";
        var font = Graphics.FONT_XTINY;
        var textW = dc.getTextWidthInPixels(label, font);
        var dotR = (_h * 0.014).toNumber();
        if (dotR < 3) { dotR = 3; }
        var padX = (_h * 0.075).toNumber();
        var dotGap = (_h * 0.030).toNumber();
        var pillW = padX + dotR * 2 + dotGap + textW + padX;
        var pillH = (_h * 0.095).toNumber();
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
        var pct = System.getSystemStats().battery;
        var pctStr = Lang.format("$1$%", [pct.toNumber().format("%d")]);
        var color = (pct < 15) ? COLOR_WARN : COLOR_FG;
        drawPair(dc, cx(), py(0.12), "BAT", pctStr, color);
    }
}
