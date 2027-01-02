import Toybox.Application;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Meridian — three-register analog face for Venu 4, date at 12.
// Each register (9, 3 and 6 o'clock) shows a metric chosen in settings;
// by default heart rate, Body Battery and watch battery.
//
// All geometry is written in the design's 454 px space (Venu 4 45mm) and
// scaled by w/454 at draw time, so every round screen from 218 px
// (Forerunner 255S) to 466 px gets the same layout.
// Shared with MeridianDelegate for press hit-testing.
module Meridian {
    const SIZE   = 454.0;
    const C      = 227.0;    // center
    const SUB_R  = 58.0;     // subdial gauge radius

    // Register slots: left (9 o'clock), right (3), bottom (6)
    const SLOT_X = [119.0, 335.0, 227.0];
    const SLOT_Y = [227.0, 227.0, 335.0];
    const SLOT_KEYS = ["GaugeLeft", "GaugeRight", "GaugeBottom"];
    const SLOT_DEFAULTS = [0, 1, 2];

    // Metrics a register can show. The values are the settings' list values,
    // so never renumber them; add new metrics at the end.
    const M_HEART_RATE   = 0;
    const M_BODY_BATTERY = 1;
    const M_BATTERY      = 2;
    const M_STRESS       = 3;
    const M_STEPS        = 4;
    const M_FLOORS       = 5;
    const M_INTENSITY    = 6;
    const M_CALORIES     = 7;
    const M_PULSE_OX     = 8;
    const M_RESPIRATION  = 9;
    const M_SLEEP        = 10;
    const M_DISTANCE     = 11;   // today, km or mi
    const M_ACTIVE_CAL   = 12;   // today, total minus resting calories
    const M_ALTITUDE     = 13;   // m or ft
    const M_PRESSURE     = 14;   // sea-level pressure, hPa or inHg
    const M_TEMPERATURE  = 15;   // outdoor (weather), °C or °F
    const M_VO2MAX       = 16;   // running VO2 max, ml/kg/min
    const M_RECOVERY     = 17;   // recovery time, hours
    const M_SOLAR        = 18;   // solar intensity, 0-100%
    const METRIC_COUNT   = 19;
    // No training readiness: Connect IQ (SDK 9.3) has no complication or
    // other API for it.

    // Garmin complication per metric: press-and-hold opens its glance, and
    // for some metrics it also pushes the live value. null: no matching glance.
    const COMPLICATIONS = [
        Complications.COMPLICATION_TYPE_HEART_RATE,
        Complications.COMPLICATION_TYPE_BODY_BATTERY,
        Complications.COMPLICATION_TYPE_BATTERY,
        Complications.COMPLICATION_TYPE_STRESS,
        Complications.COMPLICATION_TYPE_STEPS,
        Complications.COMPLICATION_TYPE_FLOORS_CLIMBED,
        Complications.COMPLICATION_TYPE_INTENSITY_MINUTES,
        Complications.COMPLICATION_TYPE_CALORIES,
        Complications.COMPLICATION_TYPE_PULSE_OX,
        Complications.COMPLICATION_TYPE_RESPIRATION_RATE,
        // COMPLICATION_TYPE_SLEEP_SCORE (API 6.0.2) by value, so watches on
        // older firmware still build; there it isn't offered and shows "--"
        42 as Complications.Type,
        null,                                            // distance: no glance of its own
        Complications.COMPLICATION_TYPE_CALORIES,        // active calories: the Calories glance
        Complications.COMPLICATION_TYPE_ALTITUDE,
        Complications.COMPLICATION_TYPE_SEA_LEVEL_PRESSURE,
        Complications.COMPLICATION_TYPE_CURRENT_TEMPERATURE,
        Complications.COMPLICATION_TYPE_VO2MAX_RUN,
        Complications.COMPLICATION_TYPE_RECOVERY_TIME,
        Complications.COMPLICATION_TYPE_SOLAR_INPUT
    ] as Array<Complications.Type?>;

    // Shown instead of Body Battery on a watch that doesn't have it (the
    // right register's default): the first of these no other register shows
    const BODY_BATTERY_STAND_INS = [M_STEPS, M_CALORIES, M_INTENSITY, M_FLOORS];

    // The line under the date window at 12 (setting DateSlot); the window
    // itself always shows the weekday and date. The values are the
    // settings' list values, so never renumber them.
    const D_DATE  = 0;    // no line: the date window alone
    const D_TIME  = 1;    // digital time
    const D_ZONE  = 2;    // second time zone: label + time there
    const D_EVENT = 3;    // next calendar event, from Garmin's calendar complication
    const D_SUN   = 4;    // the next sunrise or sunset, from Garmin's complications
    const DATE_SLOT_COUNT = 5;
    // Which of the two D_SUN shows (sunEvent)
    const SUN_NONE = -1;
    const SUN_RISE = 0;
    const SUN_SET  = 1;

    // Second time zone cities (setting ZoneCity; 0 is "Fixed UTC offset",
    // ZoneOffset, and city i is value i + 1, so never reorder them; add new
    // ones at the end). Each has a short code, shown when the zone has no
    // name of its own, its standard offset in minutes from UTC, and the
    // daylight saving rule it follows (DST_*). The codes are IATA city or
    // airport codes, in capitals, which the Forerunner 255's label fonts
    // have (tools/check_resources.py checks them).
    const DST_NONE  = 0;
    const DST_US    = 1;   // US and Canada: 2nd Sunday of March to 1st Sunday of November, 2:00 local
    const DST_EU    = 2;   // EU and UK: last Sunday of March to last Sunday of October, 1:00 UTC
    const DST_AU    = 3;   // south-east Australia: 1st Sunday of October to 1st Sunday of April, 2:00 standard
    const DST_NZ    = 4;   // New Zealand: last Sunday of September to 1st Sunday of April, 2:00 standard
    const DST_CHILE = 5;   // Chile: 1st Sunday from September 2 (4:00 UTC) to 1st Sunday from April 2 (3:00 UTC)
    const DST_EGYPT = 6;   // Egypt: last Friday of April, 0:00, to last Thursday of October, 24:00 local
    const CITY_CODES = [
        "HNL", "ANC", "LAX", "DEN", "PHX", "CHI", "MEX", "NYC", "SCL", "SAO",
        "BUE", "LON", "PAR", "BER", "CAI", "ATH", "JNB", "IST", "MOW", "DXB",
        "KHI", "DEL", "KTM", "DAC", "RGN", "BKK", "JKT", "SIN", "HKG", "BJS",
        "TPE", "PER", "SEL", "TYO", "ADL", "BNE", "SYD", "AKL"
    ];
    const CITY_STD = [
        -600, -540, -480, -420, -420, -360, -360, -300, -240, -180,
        -180, 0, 60, 60, 120, 120, 120, 180, 180, 240,
        300, 330, 345, 360, 390, 420, 420, 480, 480, 480,
        480, 480, 540, 540, 570, 600, 600, 720
    ];
    const CITY_DST = [
        DST_NONE, DST_US, DST_US, DST_US, DST_NONE, DST_US, DST_NONE, DST_US, DST_CHILE, DST_NONE,
        DST_NONE, DST_EU, DST_EU, DST_EU, DST_EGYPT, DST_EU, DST_NONE, DST_NONE, DST_NONE, DST_NONE,
        DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_NONE,
        DST_NONE, DST_NONE, DST_NONE, DST_NONE, DST_AU, DST_NONE, DST_AU, DST_NZ
    ];
    // Color of the registers' gauge arcs and icons (setting GaugeColor);
    // the values are the setting's list values, so never renumber them
    const G_METRIC = 0;   // each metric its own color (METRIC_COLORS)
    const G_ACCENT = 1;   // the accent color
    const G_IVORY  = 2;   // ivory, like the values
    const GAUGE_COLOR_COUNT = 3;
    // Hour markers (setting HourMarks); the values are the setting's list
    // values, so never renumber them
    const H_BARS     = 0;   // bars, the double accent bar at 12
    const H_ROMAN_2  = 1;   // Roman XII and VI, bars at the other hours
    const H_ROMAN_4  = 2;   // Roman XII, III, VI and IX
    const H_ROMAN_12 = 3;   // Roman at every hour
    const H_ARABIC   = 4;   // 1 to 12 at every hour, upright
    const HOUR_MARKS_COUNT = 5;
    // The numerals, 12 first, with the watchmakers' IIII for 4
    const ROMAN = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"];
    // Numeral geometry, design px: centered at ROMAN_R from the dial center,
    // in place of its hour's mark on the minute track (r 211-219), like the
    // numbers: r 193-221; letters ROMAN_H tall, V and X ROMAN_W wide,
    // strokes ROMAN_STROKE wide (as heavy as the bars), and ROMAN_GAP
    // between letters. VIII, the widest, is 38.5 px: the minute ticks on
    // either side start 22 px from its center line (r 211), so it clears
    // them by about 2 px.
    const ROMAN_R      = 207.0;
    const ROMAN_H      = 28.0;
    const ROMAN_W      = 16.0;
    const ROMAN_STROKE = 5.0;
    const ROMAN_GAP    = 2.5;
    // Date window center and height in design px, shared with the
    // delegate's hit test
    const DATE_Y = 119.0;
    const DATE_H = 44.0;
    // The line under the window: gap below the window, text size (design px
    // at the default text size). Its center is lineY() below.
    const LINE_GAP = 6.0;
    const LINE_PX  = 30.0;
    // The line's widest, where the gauges leave it room (small text sits
    // high, above them); and the room kept between it and a gauge ring
    const LINE_W_MAX  = 180.0;
    const LINE_MARGIN = 4.0;

    // Seconds hand, design y with the hand at 12: tip, tail (past the
    // center) and the counterweight ring's center; ring and center cap radii
    const SEC_TIP    = 27.0;
    const SEC_TAIL   = 275.0;
    const SEC_RING   = 258.0;
    const SEC_RING_R = 7.0;
    const CAP_R      = 9.0;

    var _bbChecked as Boolean = false;
    var _bbOffered as Boolean = true;

    // Screen box [x0, y0, x1, y1] (x1, y1 exclusive) that holds everything
    // the seconds hand draws at second s on a screen scaled by k: the line
    // from tail to tip, the counterweight ring and the center cap over it.
    // MIP low power redraws only this box each second (onPartialUpdate).
    function secondsBox(s as Number, k as Float) as Array<Number> {
        var a = Math.toRadians(s * 6.0);
        var sn = Math.sin(a);
        var cs = Math.cos(a);
        var tip = C - SEC_TIP;
        var tail = SEC_TAIL - C;
        var ax = C + tip * sn;
        var bx = C - tail * sn;
        var ay = C - tip * cs;
        var by = C + tail * cs;
        // The cap is the widest part; 2 px more for the line's pen and
        // anti-aliasing
        var m = CAP_R * k + 2;
        return [
            Math.floor(((ax < bx) ? ax : bx) * k - m).toNumber(),
            Math.floor(((ay < by) ? ay : by) * k - m).toNumber(),
            Math.ceil(((ax > bx) ? ax : bx) * k + m).toNumber() + 1,
            Math.ceil(((ay > by) ? ay : by) * k + m).toNumber() + 1
        ] as Array<Number>;
    }

    // Metric shown in a slot, from settings
    function slotMetric(slot as Number) as Number {
        return slotMetrics()[slot] as Number;
    }

    // Metrics of all three slots: an unknown value falls back to that slot's
    // default, and Body Battery gets a stand-in where the watch lacks it
    function slotMetrics() as Array<Number> {
        return withStandIns([settingMetric(0), settingMetric(1), settingMetric(2)] as Array<Number>,
            bodyBatteryOffered());
    }

    // Without Body Battery, each slot set to it gets the first of
    // BODY_BATTERY_STAND_INS that no slot shows. Changes ms and returns it.
    function withStandIns(ms as Array<Number>, bbOffered as Boolean) as Array<Number> {
        if (!bbOffered) {
            for (var i = 0; i < ms.size(); i++) {
                if (ms[i] == M_BODY_BATTERY) {
                    for (var j = 0; j < BODY_BATTERY_STAND_INS.size(); j++) {
                        var c = BODY_BATTERY_STAND_INS[j] as Number;
                        if (ms.indexOf(c) < 0) {
                            ms[i] = c;
                            break;
                        }
                    }
                }
            }
        }
        return ms;
    }

    function settingMetric(slot as Number) as Number {
        var preview = MeridianEditor.previewed(MeridianEditor.GAUGES + slot);
        if (preview >= 0) {
            return preview;
        }
        var v = Application.Properties.getValue(SLOT_KEYS[slot] as String);
        if (v instanceof Number && v >= 0 && v < METRIC_COUNT) {
            return v;
        }
        return SLOT_DEFAULTS[slot] as Number;
    }

    // Design y of the line's center: under the window, which grows with
    // Font Scale above 1.0 (clamped to 0.8-1.4 by the view); lineH is the
    // line's font height in design px
    function lineY(scale as Float, lineH as Float) as Float {
        var grow = (scale > 1.0) ? scale : 1.0;
        return DATE_Y + DATE_H * grow / 2 + LINE_GAP + lineH / 2;
    }

    // Width in design px the line under the window may take when its text
    // reaches down to design y: the gap between the 9 and 3 o'clock gauge
    // rings (radius SUB_R plus half the gauge pen) at that height, less
    // LINE_MARGIN on each side, at most LINE_W_MAX. The lower the line (the
    // larger the text), the narrower.
    function lineRoom(y as Float) as Float {
        var r = SUB_R + 2 + LINE_MARGIN;
        var dy = (SLOT_Y[0] as Float) - y;
        if (dy >= r) {
            return LINE_W_MAX;
        }
        var w = 2 * (C - (SLOT_X[0] as Float) - Math.sqrt(r * r - dy * dy));
        return (w < 0.0) ? 0.0 : ((w > LINE_W_MAX) ? LINE_W_MAX : w.toFloat());
    }

    // A time as the line under the window shows it ("22:08", "9:41"):
    // digits and colons only, so any font with digits can draw it
    function isTimeText(s as String) as Boolean {
        var chars = s.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var cp = chars[i].toNumber();
            if (!((cp >= 0x30 && cp <= 0x39) || cp == 0x3A)) {
                return false;
            }
        }
        return chars.size() > 0;
    }

    function dateSlot() as Number {
        var v = Application.Properties.getValue("DateSlot");
        return (v instanceof Number && v >= 0 && v < DATE_SLOT_COUNT) ? v : D_DATE;
    }

    // 0 for the fixed UTC offset, else the city's index + 1 (CITY_CODES)
    function zoneCity() as Number {
        var v = Application.Properties.getValue("ZoneCity");
        return (v instanceof Number && v >= 0 && v <= CITY_CODES.size()) ? v : 0;
    }

    function gaugeColorMode() as Number {
        var v = Application.Properties.getValue("GaugeColor");
        return (v instanceof Number && v >= 0 && v < GAUGE_COLOR_COUNT) ? v : G_METRIC;
    }

    function hourMarksMode() as Number {
        var v = Application.Properties.getValue("HourMarks");
        return (v instanceof Number && v >= 0 && v < HOUR_MARKS_COUNT) ? v : H_BARS;
    }

    // The KCAL gauge is full at the CalorieGoal setting, in kcal. Connect IQ
    // has no calorie goal (ActivityMonitor.Info has step, floor and
    // intensity goals only), so this is the face's own. The phone app takes
    // any whole number from MIN to MAX; the on-watch menu offers them in
    // steps of STEP. Before 1.11.0 the gauge was always full at 3000 kcal,
    // which stays the default.
    const CALORIE_GOAL_DEFAULT = 3000;
    const CALORIE_GOAL_MIN     = 1000;
    const CALORIE_GOAL_MAX     = 6000;
    const CALORIE_GOAL_STEP    = 100;

    function calorieGoal() as Number {
        return calorieGoalOf(Application.Properties.getValue("CalorieGoal"));
    }

    // A CalorieGoal value as the face uses it. Unset or not a number: the
    // default. Out of range: the nearest end. Garmin Connect has been seen
    // to send a numeric setting as a Float, or as null after a non-number
    // was typed, so both are handled.
    function calorieGoalOf(v as Object?) as Number {
        var n = null as Number?;
        if (v instanceof Number) {
            n = v;
        } else if (v instanceof Float) {
            n = v.toNumber();
        }
        if (n == null) {
            return CALORIE_GOAL_DEFAULT;
        }
        return (n < CALORIE_GOAL_MIN) ? CALORIE_GOAL_MIN
            : ((n > CALORIE_GOAL_MAX) ? CALORIE_GOAL_MAX : n);
    }

    // Hour numbers (H_ARABIC): upright, ARABIC_PX the font size in design
    // px. Each takes the place of its hour's mark on the minute track
    // (r 211-219): its center moves in until its box, at its hour's angle,
    // reaches no further out than ARABIC_OUT, just past the track.
    const ARABIC_PX  = 36.0;
    const ARABIC_OUT = 221.0;

    // Distance from the dial center to the center of an upright box
    // halfW by halfH (design px) at hour h, so that its outer edge along
    // the radius is at ARABIC_OUT: wide numbers ("10", "11") sit further
    // in than narrow ones
    function arabicRadius(halfW as Float, halfH as Float, h as Number) as Float {
        var a = Math.toRadians(h * 30.0);
        return (ARABIC_OUT - halfW * Math.sin(a).abs() - halfH * Math.cos(a).abs()).toFloat();
    }

    // Whether hour h (0 for 12) has a Roman numeral rather than a bar
    function isRomanHour(mode as Number, h as Number) as Boolean {
        if (mode == H_ROMAN_12) {
            return true;
        }
        if (mode == H_ROMAN_4) {
            return h % 3 == 0;
        }
        return mode == H_ROMAN_2 && h % 6 == 0;
    }

    // The numerals turn with the dial, top toward the bezel, as on a watch;
    // IIII to VIII are turned around, top toward the center, so they don't
    // read upside down
    function isRomanTurned(h as Number) as Boolean {
        return h >= 4 && h <= 8;
    }

    // A numeral's strokes, upright and centered on 0,0 (y down), as quads
    // [x0, y0, x1, y1, x2, y2, x3, y3] in design px, all convex: I is a
    // bar, V two strokes meeting at the foot, X two crossing strokes. Drawn
    // as polygons, they turn to any angle and need no font, so they look
    // the same on every watch.
    function romanQuads(text as String) as Array<Array<Float>> {
        var chars = text.toCharArray();
        var st = ROMAN_STROKE;
        var hh = ROMAN_H / 2;
        var total = -ROMAN_GAP;
        for (var i = 0; i < chars.size(); i++) {
            total += ((chars[i] == 'I') ? st : ROMAN_W) + ROMAN_GAP;
        }
        var quads = [] as Array<Array<Float>>;
        var x = -total / 2;
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i];
            var w = (c == 'I') ? st : ROMAN_W;
            var m = x + w / 2;
            var a = w / 2;
            if (c == 'I') {
                quads.add([m - a, -hh, m + a, -hh, m + a, hh, m - a, hh]);
            } else if (c == 'V') {
                quads.add([m - a, -hh, m - a + st, -hh, m + st / 2, hh, m - st / 2, hh]);
                quads.add([m + a - st, -hh, m + a, -hh, m + st / 2, hh, m - st / 2, hh]);
            } else {
                // X: wider at the ends, so the slanted strokes are as heavy as I
                var sx = st * 1.15;
                quads.add([m - a, -hh, m - a + sx, -hh, m + a, hh, m + a - sx, hh]);
                quads.add([m + a - sx, -hh, m + a, -hh, m - a + sx, hh, m - a, hh]);
            }
            x += w + ROMAN_GAP;
        }
        return quads;
    }

    // A register's gauge and icon color: its metric's own, or one color
    // for all three (GaugeColor). The low-battery amber is applied on top.
    function gaugeColor(mode as Number, metricColor as Number, accent as Number,
                        ivory as Number) as Number {
        if (mode == G_ACCENT) {
            return accent;
        }
        return (mode == G_IVORY) ? ivory : metricColor;
    }

    // ---- Press hit areas (screen px; k = screen px per design px) ----

    // The register under a press: 0 left, 1 right, 2 bottom, -1 none. Hit
    // area: the gauge plus a small margin (the registers don't overlap).
    function pressedRegister(x as Numeric, y as Numeric, k as Float) as Number {
        var r = (SUB_R + 8) * k;
        for (var i = 0; i < 3; i++) {
            var dx = x - (SLOT_X[i] as Float) * k;
            var dy = y - (SLOT_Y[i] as Float) * k;
            if (dx * dx + dy * dy <= r * r) {
                return i;
            }
        }
        return -1;
    }

    // The date window and the line under it: from the window's top to
    // below the line at the largest text size. It overlaps the tops of the
    // side registers, which take precedence (see MeridianDelegate).
    function inDateArea(x as Numeric, y as Numeric, k as Float) as Boolean {
        return (x - C * k).abs() <= 100 * k
            && y >= (DATE_Y - DATE_H / 2 - 6) * k
            && y <= (DATE_Y + DATE_H * 0.7 + 2 * LINE_PX) * k;
    }

    // Every watch with Body Battery offers it as a complication. Checked once.
    function bodyBatteryOffered() as Boolean {
        if (!_bbChecked) {
            _bbChecked = true;
            try {
                _bbOffered = Complications.getComplication(
                    new Complications.Id(Complications.COMPLICATION_TYPE_BODY_BATTERY)) != null;
            } catch (e) {
                _bbOffered = false;
            }
        }
        return _bbOffered;
    }

    // The watch's Font Scale setting, clamped to what the layout fits.
    // The delegate's date hit area doesn't follow it: inDateArea covers
    // the line at the largest text size.
    const SCALE_MIN = 0.8;
    const SCALE_MAX = 1.4;

    function fontScale() as Float {
        var ds = System.getDeviceSettings();
        var s = 1.0;
        if (ds has :fontScale) {
            s = ds.fontScale;
        }
        return clampScale(s);
    }

    function clampScale(s as Float) as Float {
        return (s < SCALE_MIN) ? SCALE_MIN : ((s > SCALE_MAX) ? SCALE_MAX : s);
    }

    // ---- Text helpers (pure; covered by MeridianTests.mc) ----

    // "UTC", "UTC+8", "UTC-3:30"
    function utcText(min as Number) as String {
        if (min == 0) {
            return "UTC";
        }
        var a = (min < 0) ? -min : min;
        var t = "UTC" + ((min < 0) ? "-" : "+") + (a / 60).toString();
        return (a % 60 == 0) ? t : t + ":" + (a % 60).format("%02d");
    }

    // ---- Second time zone and sun times (pure; covered by MeridianTests.mc) ----

    // Days from 1970-01-01 to a date (proleptic Gregorian; month 1-12)
    function daysFromCivil(y as Number, m as Number, d as Number) as Number {
        var yy = (m <= 2) ? y - 1 : y;
        var era = ((yy >= 0) ? yy : yy - 399) / 400;
        var yoe = yy - era * 400;
        var doy = (153 * ((m + 9) % 12) + 2) / 5 + d - 1;
        return era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468;
    }

    // Day of the week of a day from daysFromCivil: 0 Sunday .. 6 Saturday
    function weekday(days as Number) as Number {
        return (days % 7 + 11) % 7;
    }

    // The first weekday wd on or after day d of a month, as daysFromCivil
    function onOrAfter(y as Number, m as Number, d as Number, wd as Number) as Number {
        var days = daysFromCivil(y, m, d);
        return days + (wd - weekday(days) + 7) % 7;
    }

    // The last weekday wd of a month, as daysFromCivil
    function lastOf(y as Number, m as Number, wd as Number) as Number {
        var next = (m == 12) ? daysFromCivil(y + 1, 1, 1) : daysFromCivil(y, m + 1, 1);
        return next - 7 + (wd - weekday(next - 7) + 7) % 7;
    }

    // Whether daylight saving is on under a DST_* rule at utcMin (minutes
    // since 1970, UTC) in year y (UTC; every rule's changes are well away
    // from New Year). std: the zone's standard offset in minutes.
    function isDst(rule as Number, std as Number, utcMin as Number, y as Number) as Boolean {
        var on;    // start and end, minutes since 1970 UTC
        var off;
        if (rule == DST_US) {
            on = onOrAfter(y, 3, 8, 0) * 1440 + 120 - std;
            off = onOrAfter(y, 11, 1, 0) * 1440 + 60 - std;
        } else if (rule == DST_EU) {
            on = lastOf(y, 3, 0) * 1440 + 60;
            off = lastOf(y, 10, 0) * 1440 + 60;
        } else if (rule == DST_EGYPT) {
            on = lastOf(y, 4, 5) * 1440 - std;
            off = lastOf(y, 10, 4) * 1440 + 1440 - std - 60;
        } else if (rule == DST_AU || rule == DST_NZ || rule == DST_CHILE) {
            // Southern hemisphere: on from the start to the end of the next
            // year, so off between this year's end and start
            if (rule == DST_CHILE) {
                on = onOrAfter(y, 9, 2, 0) * 1440 + 240;
                off = onOrAfter(y, 4, 2, 0) * 1440 + 180;
            } else {
                on = ((rule == DST_AU) ? onOrAfter(y, 10, 1, 0) : lastOf(y, 9, 0)) * 1440 + 120 - std;
                off = onOrAfter(y, 4, 1, 0) * 1440 + 120 - std;
            }
            return utcMin < off || utcMin >= on;
        } else {
            return false;
        }
        return utcMin >= on && utcMin < off;
    }

    // A city's offset from UTC in minutes at utcMin (see isDst)
    function cityOffset(city as Number, utcMin as Number, y as Number) as Number {
        var std = CITY_STD[city] as Number;
        return isDst(CITY_DST[city] as Number, std, utcMin, y) ? std + 60 : std;
    }

    // Which sun time comes next after now (all seconds since local
    // midnight; rise and set are today's, null when unknown): SUN_RISE,
    // SUN_SET or SUN_NONE. The one due soonest, counting past midnight, so
    // after sunset it is the sunrise (tomorrow's is within a minute or two
    // of today's) and a sunset after midnight still comes before it.
    function sunEvent(now as Number, rise as Number?, set as Number?) as Number {
        if (rise == null) {
            return (set == null) ? SUN_NONE : SUN_SET;
        }
        if (set == null) {
            return SUN_RISE;
        }
        return ((rise - now + 86400) % 86400 <= (set - now + 86400) % 86400) ? SUN_RISE : SUN_SET;
    }

    // A register's label (setting ShowLabels): with labels off, only a low
    // battery's (it isn't shown in color alone)
    function registerLabel(show as Boolean, low as Boolean, label as String, lowLabel as String) as String {
        if (low) {
            return lowLabel;
        }
        return show ? label : "";
    }

    // Spaces, tabs and line breaks off both ends
    function trimText(t as String) as String {
        var chars = t.toCharArray();
        var a = 0;
        var b = chars.size();
        while (a < b && isSpace(chars[a])) { a++; }
        while (b > a && isSpace(chars[b - 1])) { b--; }
        return t.substring(a, b) as String;
    }

    function isSpace(c as Char) as Boolean {
        var cp = c.toNumber();
        return cp == 32 || cp == 9 || cp == 10 || cp == 13;
    }

    // Thousands: "12.3k" (one decimal, truncated; sep is "," in languages
    // that write a decimal comma) or "12k"; 100,000 and up always "123k"
    function kText(v as Number, decimal as Boolean, sep as String) as String {
        if (!decimal || v >= 100000) {
            return (v / 1000).toString() + "k";
        }
        var t = v / 100;
        return (t / 10).toString() + sep + (t % 10).toString() + "k";
    }

    // A count as precisely as it may be shown, most precise first; the view
    // shows the first that fits: "8432", "8.4k", "8k"; 10,000 and up
    // "12.3k", "12k". Under 1000 always whole.
    function valueOptions(v as Number, sep as String) as Array<String> {
        if (v < 1000) {
            return [v.toString()] as Array<String>;
        }
        if (v >= 10000) {
            return [kText(v, true, sep), kText(v, false, sep)] as Array<String>;
        }
        return [v.toString(), kText(v, true, sep), kText(v, false, sep)] as Array<String>;
    }

    // Tenths (distance): "5.2"; from 100 whole, "123"
    function tenthsText(v as Number, sep as String) as String {
        return (v >= 1000) ? (v / 10).toString()
            : (v / 10).toString() + sep + (v % 10).toString();
    }

    // Hundredths (pressure in inHg): "29.92", or "29.9" when not full
    function hundredthsText(v as Number, sep as String, full as Boolean) as String {
        var whole = (v / 100).toString() + sep;
        return full ? whole + (v % 100).format("%02d") : whole + (v % 100 / 10).toString();
    }

    // Hours and minutes: 24-hour "14:05", 12-hour "2:05"
    function timeText(h as Number, m as Number, is24 as Boolean) as String {
        if (!is24) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
            return h.toString() + ":" + m.format("%02d");
        }
        return h.format("%02d") + ":" + m.format("%02d");
    }

    // Day of month and short month name, the month as the watch language
    // gives it: "1 Dec"; Chinese and Japanese "12月1日", Korean "12월 1일"
    function dateText(day as Number, month as String, lang as System.Language) as String {
        if (lang == System.LANGUAGE_JPN || lang == System.LANGUAGE_CHS || lang == System.LANGUAGE_CHT) {
            return month + day.toString() + "日";
        }
        if (lang == System.LANGUAGE_KOR) {
            return month + " " + day.toString() + "일";
        }
        return day.toString() + " " + month;
    }

    // True when every character is CJK: kana, ideographs, Hangul, CJK punctuation
    function isCjkText(s as String) as Boolean {
        var chars = s.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var cp = chars[i].toNumber();
            var cjk = (cp >= 0x3000 && cp <= 0x30FF) || (cp >= 0x3130 && cp <= 0x318F)
                || (cp >= 0x3400 && cp <= 0x9FFF) || (cp >= 0xAC00 && cp <= 0xD7AF)
                || (cp >= 0xFF00 && cp <= 0xFFEF);
            if (!cjk) {
                return false;
            }
        }
        return chars.size() > 0;
    }

    // True when Roboto has glyphs for every character: Latin (incl.
    // Vietnamese), Greek, Cyrillic, and General Punctuation (curly quotes,
    // dashes, the ellipsis), which calendar event titles often contain.
    function isRobotoText(s as String) as Boolean {
        var chars = s.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var cp = chars[i].toNumber();
            if (cp >= 0x0500 && !(cp >= 0x1E00 && cp <= 0x1EFF) && !(cp >= 0x2000 && cp <= 0x206F)) {
                return false;
            }
        }
        return true;
    }

    typedef Font as Graphics.VectorFont or Graphics.FontType;
}

class MeridianView extends WatchUi.WatchFace {

    // ---- Palette (see design "States & tokens") ----
    // Contrast on black: text >= 6:1; graphics needed to read the face >= 3:1.
    // These are the AMOLED colors; on MIP screens loadPalette() swaps the main
    // face's colors for ones from the 64-color palette.
    private const C_BLACK     = 0x000000;  // ground, pixels off
    private const C_IVORY     = 0xEDE6D6;  // indices, values
    private const C_HAND      = 0xFFF8EC;  // hour + minute hands, brighter than the indices
    private const C_FACET     = 0xD9CFBC;  // hand facets, light so the whole hand reads bright
    private const C_GRAPHITE  = 0x2B2925;  // gauge tracks (decorative; the scale ends are marked)
    private const C_ASH       = 0x8F897D;  // labels
    private const C_AMBER     = 0xF29A45;  // battery at 20% or less
    private const C_TICK_MIN  = 0x8A8478;  // minute ticks (5.7:1; 3:1 was near-invisible on device)
    private const C_TICK_5    = 0xA39C8E;  // gauge end-of-scale tick
    private const C_TICK_HOUR = 0xD6CEBD;  // 5-minute marks on the minute track
    private const C_SUB_RING  = 0x1C1B18;  // subdial inner hairline (decorative)
    private const C_CHAMPAGNE = 0xD4B37A;
    // Always-on
    private const C_AOD_DOT   = 0x6B665C;
    private const C_AOD_AMBER = 0xC27E3D;  // low battery in the metrics row, dimmed like the rest
    private const C_AOD_MARK  = 0x9C8559;
    private const C_AOD_LINE  = 0xA39C8E;

    // Accent (setting AccentColor): Champagne, Ivory, Sky, Rose, Sage, Gold,
    // Lavender, Silver. All at least 7:1 on black (the date number is text).
    // New accents go at the end: the setting stores the index.
    private const ACCENTS = [0xD4B37A, 0xEDE6D6, 0x6DB5E3, 0xE8735E,
                             0x9CCB8F, 0xE8C15A, 0xB79CE6, 0xB9BEC6];
    private const ACCENT_IVORY = 1;

    // Gauge and icon color per metric (Meridian.M_*), all >= 3:1 on black
    private const METRIC_COLORS = [
        0xE8735E,  // heart rate: rose
        0x6DB5E3,  // Body Battery: sky
        0xA8CF96,  // watch battery: sage (amber when low)
        0xB79CE6,  // stress: lavender
        0x6CC4B0,  // steps: teal
        0xC9B48A,  // floors: khaki
        0xE6C35C,  // intensity minutes: gold
        0xF0885A,  // calories: orange
        0xE87A9A,  // Pulse Ox: pink
        0x7DD3E8,  // respiration: aqua
        0x8E9CF0,  // sleep score: indigo
        0x9ED36A,  // distance: lime
        0xFF9F80,  // active calories: peach
        0xD69A6B,  // altitude: copper
        0xA4B8CC,  // pressure: steel
        0xF07F7F,  // temperature: coral
        0x66D9C2,  // VO2 max: mint
        0xC48FE0,  // recovery time: orchid
        0xFFD24D   // solar intensity: sun yellow
    ];

    // MIP screens (fēnix 7, fēnix 8 Solar, Enduro, Forerunner 255/955) show
    // 64 colors, two bits per channel (00, 55, AA, FF). Any other color is
    // rounded to the nearest one, which turns the warm grays above olive or
    // pink and merges several metric colors, so there the face uses these,
    // picked from that palette (see loadPalette).
    private const MIP_ACCENTS = [0xFFAA55, 0xFFFFFF, 0x55AAFF, 0xFF5555,
                                 0x55FF55, 0xFFFF55, 0xAAAAFF, 0xAAAAAA];
    private const MIP_METRIC_COLORS = [
        0xFF5555,  // heart rate: rose
        0x55AAFF,  // Body Battery: sky
        0x55FF55,  // watch battery: green
        0xAAAAFF,  // stress: lavender
        0x55AAAA,  // steps: teal
        0xAAAA55,  // floors: khaki
        0xFFFF55,  // intensity minutes: yellow
        0xFFAA55,  // calories: orange
        0xFF55AA,  // Pulse Ox: pink
        0x55FFFF,  // respiration: aqua
        0x5555FF,  // sleep score: indigo
        0xAAFF55,  // distance: lime
        0xFFAAAA,  // active calories: peach
        0xAA5500,  // altitude: copper
        0xAAFFFF,  // pressure: steel
        0xFF5500,  // temperature: coral
        0x55FFAA,  // VO2 max: mint
        0xAA55FF,  // recovery time: orchid
        0xFFFF00   // solar intensity: sun yellow
    ];

    // Icons per metric in a 24-unit viewBox, as drawing ops:
    // [0, x0, y0, ...] polygon (filled on the main face, outlined in always-on),
    // [1, x0, y0, ...] polyline, [2, cx, cy, r] circle. The battery icon is
    // drawn separately (it shows the charge level). Heart sampled from the
    // design's SVG path.
    private const ICONS = [
        [[0.0, 12.0, 20.5, 10.8, 19.7, 8.0, 17.6, 4.9, 14.7, 2.7, 11.3, 2.3, 8.8,
          3.0, 6.6, 4.7, 5.1, 7.0, 4.5, 8.4, 4.7, 9.7, 5.3, 10.9, 6.2,
          12.0, 7.4, 13.1, 6.2, 14.3, 5.3, 15.6, 4.7, 17.0, 4.5, 19.3, 5.1,
          21.0, 6.6, 21.7, 8.8, 21.3, 11.3, 19.1, 14.7, 16.0, 17.6, 13.2, 19.7]],
        [[0.0, 13.5, 2.0, 5.0, 13.5, 11.2, 13.5, 10.0, 22.0, 18.5, 10.5, 12.3, 10.5]],
        [],
        // stress: jagged line
        [[1.0, 2.0, 12.0, 6.0, 5.0, 10.0, 19.0, 14.0, 5.0, 18.0, 19.0, 22.0, 12.0]],
        // steps: two footprints (sole + heel each)
        [[0.0, 11.0, 6.4, 11.1, 9.2, 10.2, 11.4, 8.5, 12.5, 6.6, 12.2, 4.8, 10.5, 3.8, 8.0, 3.7, 5.2, 4.6, 3.0, 6.3, 1.9, 8.2, 2.2, 10.0, 3.9],
         [0.0, 9.2, 15.8, 9.0, 17.3, 7.8, 18.5, 6.1, 18.8, 4.6, 18.3, 3.8, 17.0, 4.0, 15.5, 5.2, 14.3, 6.9, 14.0, 8.4, 14.5],
         [0.0, 20.2, 11.4, 19.2, 13.9, 17.4, 15.6, 15.5, 15.9, 13.8, 14.8, 12.9, 12.6, 13.0, 9.8, 14.0, 7.3, 15.8, 5.6, 17.7, 5.3, 19.4, 6.4, 20.3, 8.6],
         [0.0, 20.2, 20.4, 19.4, 21.7, 17.9, 22.2, 16.2, 21.9, 15.0, 20.7, 14.8, 19.2, 15.6, 17.9, 17.1, 17.4, 18.8, 17.7, 20.0, 18.9]],
        // floors: stairs
        [[0.0, 3.0, 21.0, 3.0, 16.5, 8.0, 16.5, 8.0, 12.0, 13.0, 12.0, 13.0, 7.5, 18.0, 7.5, 18.0, 3.0, 21.0, 3.0, 21.0, 21.0]],
        // intensity minutes: stopwatch
        [[2.0, 12.0, 13.5, 7.5], [1.0, 12.0, 13.5, 12.0, 9.0], [1.0, 12.0, 13.5, 15.0, 15.5],
         [1.0, 9.5, 3.0, 14.5, 3.0], [1.0, 12.0, 3.0, 12.0, 6.0]],
        // calories: flame, with a side tongue so it doesn't read as the Pulse Ox drop
        [[0.0, 13.0, 1.5, 16.5, 6.5, 19.0, 11.0, 19.5, 15.0, 17.5, 19.5, 13.5, 22.0, 10.5, 22.0,
          6.5, 19.5, 4.5, 15.5, 5.0, 11.5, 7.0, 7.5, 9.0, 12.5, 10.5, 7.5, 12.0, 4.5]],
        // Pulse Ox: drop
        [[0.0, 12.0, 2.5, 15.5, 8.0, 18.5, 12.5, 19.0, 16.0, 17.0, 19.8, 12.0, 21.8,
          7.0, 19.8, 5.0, 16.0, 5.5, 12.5, 8.5, 8.0]],
        // respiration: air waves
        [[1.0, 3.0, 8.0, 6.0, 6.5, 9.0, 8.0, 12.0, 9.5, 15.0, 8.0],
         [1.0, 3.0, 13.0, 7.0, 11.0, 11.0, 13.0, 15.0, 15.0, 19.0, 13.0, 21.0, 12.0],
         [1.0, 3.0, 18.0, 6.0, 16.5, 9.0, 18.0, 12.0, 19.5, 15.0, 18.0]],
        // sleep score: crescent moon
        [[0.0, 20.7, 14.3, 19.8, 16.5, 18.4, 18.4, 16.5, 19.8, 14.3, 20.7, 12.0, 21.0, 9.7, 20.7,
          7.5, 19.8, 5.6, 18.4, 4.2, 16.5, 3.3, 14.3, 3.0, 12.0, 3.3, 9.7, 4.2, 7.5, 5.6, 5.6,
          7.5, 4.2, 9.7, 3.3, 9.8, 4.4, 9.0, 6.1, 8.8, 8.0, 9.0, 9.9, 9.8, 11.6, 10.9, 13.1,
          12.4, 14.2, 14.1, 15.0, 16.0, 15.2, 17.9, 15.0, 19.6, 14.2]],
        // distance: winding route between two waypoints
        [[2.0, 5.0, 19.0, 2.5], [2.0, 19.0, 5.0, 2.5],
         [1.0, 7.5, 19.0, 14.0, 19.0, 17.0, 16.0, 14.0, 12.5, 10.0, 12.5, 7.0, 9.5, 10.0, 5.0, 16.5, 5.0]],
        // active calories: smaller flame with a plus
        [[0.0, 10.3, 5.6, 13.1, 9.6, 15.1, 13.2, 15.5, 16.4, 13.9, 20.0, 10.7, 22.0, 8.3, 22.0,
          5.1, 20.0, 3.5, 16.8, 3.9, 13.6, 5.5, 10.4, 7.1, 14.4, 8.3, 10.4, 9.5, 8.0],
         [1.0, 18.5, 2.5, 18.5, 9.5], [1.0, 15.0, 6.0, 22.0, 6.0]],
        // altitude: two peaks
        [[0.0, 1.5, 20.0, 8.5, 6.0, 12.5, 13.0, 15.5, 9.0, 22.5, 20.0]],
        // pressure: barometer dial and needle
        [[2.0, 12.0, 13.0, 8.5], [1.0, 12.0, 13.0, 16.0, 8.5], [1.0, 12.0, 2.5, 12.0, 4.5]],
        // temperature: thermometer
        [[1.0, 10.0, 14.5, 10.0, 5.0, 11.0, 3.5, 13.0, 3.5, 14.0, 5.0, 14.0, 14.5],
         [2.0, 12.0, 17.5, 3.5], [1.0, 12.0, 17.5, 12.0, 9.0]],
        // VO2 max: lungs and windpipe
        [[0.0, 10.5, 8.0, 10.5, 19.5, 8.5, 21.0, 4.5, 21.0, 3.0, 19.0, 3.5, 13.0, 6.0, 8.5, 8.5, 7.0],
         [0.0, 13.5, 8.0, 15.5, 7.0, 18.0, 8.5, 20.5, 13.0, 21.0, 19.0, 19.5, 21.0, 15.5, 21.0, 13.5, 19.5],
         [1.0, 12.0, 2.5, 12.0, 10.0]],
        // recovery time: hourglass
        [[0.0, 6.0, 2.5, 18.0, 2.5, 18.0, 4.5, 13.5, 12.0, 18.0, 19.5, 18.0, 21.5, 6.0, 21.5,
          6.0, 19.5, 10.5, 12.0, 6.0, 4.5]],
        // solar intensity: sun
        [[2.0, 12.0, 12.0, 4.0], [1.0, 12.0, 2.0, 12.0, 4.5], [1.0, 12.0, 19.5, 12.0, 22.0],
         [1.0, 2.0, 12.0, 4.5, 12.0], [1.0, 19.5, 12.0, 22.0, 12.0],
         [1.0, 4.9, 4.9, 6.7, 6.7], [1.0, 17.3, 17.3, 19.1, 19.1],
         [1.0, 4.9, 19.1, 6.7, 17.3], [1.0, 17.3, 6.7, 19.1, 4.9]]
    ];

    // Status icons near 12 (setting ShowStatusIcons), same 24-unit ops as
    // ICONS plus [3, x0, y0, x1, y1]: a slash cut out of the icon under it
    // with a black margin. In order along the arc: phone disconnected,
    // unread notifications (with the count beside it), Do Not Disturb, alarm.
    private const STATUS_ICONS = [
        // phone disconnected: handset, struck through
        [[1.0, 8.0, 2.5, 16.0, 2.5, 17.5, 4.0, 17.5, 20.0, 16.0, 21.5, 8.0, 21.5, 6.5, 20.0, 6.5, 4.0, 8.0, 2.5],
         [3.0, 3.5, 3.5, 20.5, 20.5]],
        // notifications: speech bubble
        [[0.0, 3.0, 4.0, 21.0, 4.0, 21.0, 16.0, 11.0, 16.0, 5.5, 21.0, 6.5, 16.0, 3.0, 16.0]],
        // Do Not Disturb: circle with a bar
        [[2.0, 12.0, 12.0, 9.0], [1.0, 7.5, 12.0, 16.5, 12.0]],
        // alarm: clock face, hands, bells and feet
        [[2.0, 12.0, 13.0, 7.5], [1.0, 12.0, 13.0, 12.0, 9.5], [1.0, 12.0, 13.0, 14.5, 15.0],
         [1.0, 3.0, 6.5, 6.5, 3.0], [1.0, 21.0, 6.5, 17.5, 3.0],
         [1.0, 7.0, 19.5, 5.5, 21.5], [1.0, 17.0, 19.5, 18.5, 21.5]]
    ];
    private const ST_PHONE  = 0;
    private const ST_NOTIFY = 1;
    private const ST_DND    = 2;
    private const ST_ALARM  = 3;

    // Sword hands, design space, clockwise from the tip:
    // [tip, right shoulder, right base, tail, left base, left shoulder].
    // Hour 22 px wide reaching r130; minute 16 px wide reaching the minute track.
    private const HOUR_HAND   = [227.0,  97.0, 238.0, 134.0, 234.5, 212.0, 227.0, 249.0, 219.5, 212.0, 216.0, 134.0];
    private const MINUTE_HAND = [227.0,  23.0, 235.0,  66.0, 233.0, 212.0, 227.0, 251.0, 221.0, 212.0, 219.0,  66.0];

    // ---- Layout, design px ----
    // Gauge: 270° opening at the bottom. Dc.drawArc degrees (0 = 3 o'clock,
    // counter-clockwise), so it starts at 7:30 and runs clockwise to 4:30.
    private const GAUGE_START = 225;
    private const GAUGE_END   = 315;
    private const GAUGE_PEN   = 4.0;
    private const RING_R      = 48.0;    // subdial inner hairline
    private const ICON_DY     = -33.0;   // register icon, value and label offsets
    private const ICON_SIZE   = 20.0;    // fits inside the inner ring, clear of the value at 1.4x text
    private const VALUE_DY    = 1.0;
    private const VALUE_MAX_W = 84.0;    // widest value inside the gauge ring, with a margin
    private const AOD_VALUE_MAX_W = 64.0;  // per value in the always-on row
    private const LABEL_DY    = 54.0;    // just below the gauge's bottom opening, clear of its end caps
    private const LABEL_MAX_W = 96.0;    // widest label before it is tightened (BATTERY fits as is)
    private const DATE_Y      = Meridian.DATE_Y;
    private const DATE_GAP    = 8.0;
    // Where the line under the window has its lowest ink, below its center,
    // as a share of its font's height (digits and capitals, no descenders):
    // the line's room is measured there (Meridian.lineRoom)
    private const LINE_INK    = 0.3;
    // Second time zone offsets the setting offers, minutes from UTC
    private const ZONE_MIN    = -720;
    private const ZONE_MAX    = 840;
    private const AOD_DOT_Y   = 27.0;
    private const AOD_ROW_Y   = 329.0;
    private const AOD_STEP    = 5.0;     // always-on shift grid spacing
    private const HALO        = 2.0;     // black margin around the hands
    // Status icons: a short arc centered on 12, between the hour indices and
    // the date window (whose top is at y 88 at the largest text size)
    private const STATUS_R    = 158.0;   // arc radius from the dial center
    private const STATUS_SIZE = 18.0;    // icon size, a little under the register icons
    private const STATUS_GAP  = 10.0;    // between items, along the arc
    private const STATUS_TEXT_GAP = 3.0; // between the notification icon and its count

    // Font sizes, design px at the watch's default text size. The Venu 4 is
    // 326 ppi (~13 px per mm), so these are sized for the wrist rather than
    // copied from the design's px. All text follows the watch's Font Scale
    // setting; labels only up to LABEL_SCALE_MAX so they still fit between
    // the registers and the hour indices.
    private const VALUE_PX = 36.0;
    private const LABEL_PX = 24.0;
    private const DAY_PX   = 26.0;
    private const DATE_PX  = 32.0;
    private const AOD_PX   = 26.0;
    private const LABEL_SCALE_MAX = 1.15;

    private const MODE_ON  = 0;
    private const MODE_LOW = 1;   // low power: always-on on AMOLED, a minute tick on MIP
    private const MODE_OFF = 2;

    private var _lowPower as Boolean = false;
    // MIP (transflective) screen: always on, no burn-in, 64 colors
    private var _mip as Boolean = false;

    // Main face colors for this screen, set in loadPalette()
    private var _cIvory     as Number = 0;
    private var _cHand      as Number = 0;
    private var _cFacet     as Number = 0;
    private var _cGraphite  as Number = 0;
    private var _cAsh       as Number = 0;
    private var _cAmber     as Number = 0;
    private var _cTickMin   as Number = 0;
    private var _cTick5     as Number = 0;
    private var _cTickHour  as Number = 0;
    private var _cChampagne as Number = 0;
    private var _accents      as Array<Number> = [] as Array<Number>;
    private var _metricColors as Array<Number> = [] as Array<Number>;

    private var _accent as Number = 0xD4B37A;
    private var _handAccent as Number = 0xD4B37A;   // seconds hand + cap: never ivory-on-ivory
    private var _showSeconds as Boolean = true;
    private var _showStatus as Boolean = true;
    private var _gaugeMode as Number = 0;          // Meridian.G_*
    private var _hourMarks as Number = 0;          // Meridian.H_*
    private var _arabicFont as Meridian.Font = Graphics.FONT_TINY;   // hour numbers (H_ARABIC)
    private var _aodMetrics as Boolean = true;     // always-on row of the three metrics
    // Status icons shown: bit per ST_*, and the unread notification count
    private var _status as Number = 0;
    private var _notifyCount as Number = 0;

    // Per-frame transform: design px -> screen px (scale + always-on shift)
    private var _k as Float = 1.0;
    private var _ox as Float = 0.0;
    private var _oy as Float = 0.0;

    // Vector fonts (API 4.2+, drawn via drawAngledText); bitmap fallbacks otherwise
    private var _vectorFonts as Boolean = false;
    private var _fontScale as Float = 1.0;
    private var _valueFont as Meridian.Font = Graphics.FONT_SMALL;
    private var _labelFont as Meridian.Font = Graphics.FONT_XTINY;
    private var _labelFontSmall as Meridian.Font = Graphics.FONT_XTINY;   // for labels too wide at full size
    private var _dayFont   as Meridian.Font = Graphics.FONT_XTINY;
    private var _dateFont  as Meridian.Font = Graphics.FONT_TINY;
    private var _lineFont  as Meridian.Font = Graphics.FONT_TINY;   // the line under the date window
    private var _aodFont   as Meridian.Font = Graphics.FONT_TINY;
    // Label fonts where there is no vector font: the system's smallest, or
    // bundled bitmap fonts on watches where that is too wide (loadLabelFonts)
    private var _labelBitmap as Meridian.Font = Graphics.FONT_XTINY;
    private var _labelBitmapSmall as Meridian.Font = Graphics.FONT_XTINY;
    // CJK faces at label/weekday size, so translated labels match the Latin ones
    private var _cjkLabelFont as Graphics.VectorFont? = null;
    private var _cjkDayFont   as Graphics.VectorFont? = null;

    // Register labels per metric, from string resources so they follow the
    // watch language
    private var _labels as Array<String> = [] as Array<String>;
    private var _lblLow as String = "LOW";
    private var _decimalSep as String = ".";    // "12.3k" / "12,3k", from the watch language

    // Metric in each slot (left, right, bottom), from settings
    private var _slots as Array<Number> = [0, 1, 2] as Array<Number>;

    // Static parts of the main face (dial, gauge tracks, labels, date window,
    // status icons), rendered once and redrawn only when the accent, the date,
    // the text size, the low-battery state or a status icon changes.
    private var _layer as Graphics.BufferedBitmap? = null;
    private var _layerDirty as Boolean = true;

    // MIP low power with the seconds hand (setting LowPowerSeconds, offered
    // on MIP watches only: resources-mip). onUpdate draws the face without
    // it into _frame once a minute; onPartialUpdate then redraws, each
    // second, only the box around the old and new hand from _frame.
    private var _lowSeconds as Boolean = false;
    // Cleared for good when the watch says the partial updates use too
    // much power (it stops calling them), or no frame can be made
    private var _lowSecondsOk as Boolean = true;
    private var _frame as Graphics.BufferedBitmap? = null;
    private var _frameValid as Boolean = false;   // the screen shows _frame and a hand
    private var _wayBack as Boolean = false;      // left on screen by the Customize menu
    private var _secBox as Array<Number> = [0, 0, 0, 0] as Array<Number>;

    // The metrics on the face, their units and gauge fractions
    private var _data as MeridianData;
    // The status icons are read every 5 seconds and when the wrist is
    // raised, not every second in high power; this says a read is due
    private var _statusDue as Boolean = true;
    // Last fitText result, so an unchanged event title isn't re-measured
    private var _fitIn as String = "";
    private var _fitFont as Meridian.Font? = null;
    private var _fitW as Float = -1.0;
    private var _fitOut as String = "";
    private var _battLow as Boolean = false;
    private var _minute as Number = -1;          // clock minute of the last refresh
    private var _dayText as String = "";
    private var _numText as String = "";
    // Line under the window (setting DateSlot): label in ash (zone name,
    // "NEXT"; empty for the time) and text. Empty text: no line.
    private var _lineLabel as String = "";
    private var _lineText as String = "";
    // Date window contents (setting DateSlot) and its data
    private var _dateSlot as Number = 0;
    private var _zoneOffset as Number = 0;       // minutes from UTC
    private var _zoneLabel as String = "UTC";
    private var _zoneCity as Number = 0;         // ZoneCity: 0 the fixed offset, else city index + 1
    private var _zoneUntil as Number = 0;        // the city's offset is good until this minute (UTC)
    private var _lblNext as String = "NEXT";
    private var _lblSunrise as String = "SUNRISE";
    private var _lblSunset as String = "SUNSET";
    private var _eventText as String? = null;    // next calendar event, as Garmin formats it
    private var _sunrise as Number? = null;      // today's sun times, seconds after local midnight
    private var _sunset as Number? = null;
    private var _showLabels as Boolean = true;   // the registers' labels (setting ShowLabels)

    // Sizes of the per-metric tables, which must each have METRIC_COUNT
    // entries (a short one crashes on the watch), then of the two accent
    // tables. For the unit tests; left out of release (Store) builds.
    (:debug)
    function tableSizes() as Array<Number> {
        return [METRIC_COLORS.size(), MIP_METRIC_COLORS.size(), ICONS.size(), _labels.size(),
                ACCENTS.size(), MIP_ACCENTS.size()] as Array<Number>;
    }

    function initialize() {
        WatchFace.initialize();
        _data = new MeridianData();
        _labels = [
            WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String,
            WatchUi.loadResource(Rez.Strings.LabelBodyBattery) as String,
            WatchUi.loadResource(Rez.Strings.LabelBattery) as String,
            WatchUi.loadResource(Rez.Strings.LabelStress) as String,
            WatchUi.loadResource(Rez.Strings.LabelSteps) as String,
            WatchUi.loadResource(Rez.Strings.LabelFloors) as String,
            WatchUi.loadResource(Rez.Strings.LabelIntensity) as String,
            WatchUi.loadResource(Rez.Strings.LabelCalories) as String,
            WatchUi.loadResource(Rez.Strings.LabelPulseOx) as String,
            WatchUi.loadResource(Rez.Strings.LabelRespiration) as String,
            WatchUi.loadResource(Rez.Strings.LabelSleep) as String,
            "",   // distance, altitude and pressure: unit labels, see refreshUnits
            WatchUi.loadResource(Rez.Strings.LabelActiveCalories) as String,
            "",
            "",
            WatchUi.loadResource(Rez.Strings.LabelTemperature) as String,
            WatchUi.loadResource(Rez.Strings.LabelVo2Max) as String,
            WatchUi.loadResource(Rez.Strings.LabelRecovery) as String,
            WatchUi.loadResource(Rez.Strings.LabelSolar) as String
        ] as Array<String>;
        _lblLow = WatchUi.loadResource(Rez.Strings.LabelBatteryLow) as String;
        _decimalSep = WatchUi.loadResource(Rez.Strings.DecimalSeparator) as String;
        _lblNext = WatchUi.loadResource(Rez.Strings.LabelNext) as String;
        _lblSunrise = WatchUi.loadResource(Rez.Strings.LabelSunrise) as String;
        _lblSunset = WatchUi.loadResource(Rez.Strings.LabelSunset) as String;
        setUnitLabels();
        loadLabelFonts();
        _fontScale = Meridian.fontScale();
        if (Toybox has :Complications) {
            try {
                Complications.registerComplicationChangeCallback(method(:onComplicationChanged));
            } catch (e) {
                // complications unavailable on this device/firmware
            }
        }
        loadPalette();
        loadSettings();
    }

    // AMOLED watches report that they need burn-in protection; MIP ones don't.
    private function loadPalette() as Void {
        var ds = System.getDeviceSettings();
        _mip = !((ds has :requiresBurnInProtection) && ds.requiresBurnInProtection);
        if (_mip) {
            // Flat white hands (a light facet would only dim them on a
            // reflective screen), grays from the palette's two steps
            _cIvory     = 0xFFFFFF;
            _cHand      = 0xFFFFFF;
            _cFacet     = 0xFFFFFF;
            _cGraphite  = 0x555555;
            _cAsh       = 0xAAAAAA;
            _cAmber     = 0xFFAA00;
            _cTickMin   = 0xAAAAAA;
            _cTick5     = 0xAAAAAA;
            _cTickHour  = 0xFFFFFF;
            _cChampagne = MIP_ACCENTS[0] as Number;
            _accents      = MIP_ACCENTS as Array<Number>;
            _metricColors = MIP_METRIC_COLORS as Array<Number>;
        } else {
            _cIvory     = C_IVORY;
            _cHand      = C_HAND;
            _cFacet     = C_FACET;
            _cGraphite  = C_GRAPHITE;
            _cAsh       = C_ASH;
            _cAmber     = C_AMBER;
            _cTickMin   = C_TICK_MIN;
            _cTick5     = C_TICK_5;
            _cTickHour  = C_TICK_HOUR;
            _cChampagne = C_CHAMPAGNE;
            _accents      = ACCENTS as Array<Number>;
            _metricColors = METRIC_COLORS as Array<Number>;
        }
    }

    function loadSettings() as Void {
        // Browsed in the watch face editor, not applied yet (-1: nothing)
        var accent = MeridianEditor.previewed(MeridianEditor.ACCENT);
        var style = MeridianEditor.previewed(MeridianEditor.STYLE);
        var idx = (accent >= 0) ? accent : Application.Properties.getValue("AccentColor");
        if (!(idx instanceof Number) || idx < 0 || idx >= _accents.size()) {
            idx = 0;
        }
        _accent = _accents[idx as Number];
        // An ivory seconds hand would match the ivory hour and minute hands
        _handAccent = (idx == ACCENT_IVORY) ? _cChampagne : _accent;
        var secs = Application.Properties.getValue("ShowSeconds");
        _showSeconds = (style >= 0) ? MeridianEditor.showsSeconds(style)
            : (!(secs instanceof Boolean) || secs);
        var lowSecs = Application.Properties.getValue("LowPowerSeconds");
        _lowSeconds = _mip && _showSeconds && (lowSecs instanceof Boolean) && lowSecs;
        if (!_lowSeconds) {
            _frame = null;    // give the memory back
        }
        _frameValid = false;
        var status = Application.Properties.getValue("ShowStatusIcons");
        _showStatus = (style >= 0) ? MeridianEditor.showsIcons(style)
            : (!(status instanceof Boolean) || status);
        _gaugeMode = Meridian.gaugeColorMode();
        _hourMarks = Meridian.hourMarksMode();
        var labels = Application.Properties.getValue("ShowLabels");
        _showLabels = !(labels instanceof Boolean) || labels;
        // Offered on AMOLED watches only (resources-amoled); MIP watches
        // keep the full face in low power and never draw the always-on view
        var aodMetrics = Application.Properties.getValue("AodMetrics");
        _aodMetrics = !(aodMetrics instanceof Boolean) || aodMetrics;
        _status = 0;
        _notifyCount = 0;

        _data.calorieGoal = Meridian.calorieGoal();
        _slots = Meridian.slotMetrics();
        _data.setSlots(_slots);   // subscribes to their complications, reads them right away
        _statusDue = true;
        _battLow = false;
        _layerDirty = true;
        loadDateSlot();
    }

    // Date window setting, the second time zone and, for the next event
    // and the sun times, their complications (after MeridianData.setSlots,
    // which unsubscribes from all)
    private function loadDateSlot() as Void {
        _dateSlot = Meridian.dateSlot();
        _zoneCity = Meridian.zoneCity();
        _zoneUntil = 0;
        var off = Application.Properties.getValue("ZoneOffset");
        _zoneOffset = (off instanceof Number && off >= ZONE_MIN && off <= ZONE_MAX) ? off : 0;
        var name = "";
        var lbl = Application.Properties.getValue("ZoneLabel");
        if (lbl instanceof String) {
            name = Meridian.trimText(lbl).toUpper();
            if (name.length() > 5) {
                name = name.substring(0, 5) as String;
            }
        }
        if (name.length() > 0) {
            _zoneLabel = name;
        } else if (_zoneCity > 0) {
            _zoneLabel = Meridian.CITY_CODES[_zoneCity - 1] as String;
        } else {
            _zoneLabel = Meridian.utcText(_zoneOffset);
        }

        _eventText = null;
        _sunrise = null;
        _sunset = null;
        if (_dateSlot == Meridian.D_SUN && (Toybox has :Complications)) {
            // Each is null when the watch has no such complication or no
            // time for it yet (it needs to know where you are)
            _sunrise = subscribeSeconds(Complications.COMPLICATION_TYPE_SUNRISE);
            _sunset = subscribeSeconds(Complications.COMPLICATION_TYPE_SUNSET);
        }
        if (_dateSlot == Meridian.D_EVENT && (Toybox has :Complications)) {
            // false or a throw: no calendar complication on this
            // device/firmware, so the window shows "--"
            try {
                var id = new Complications.Id(Complications.COMPLICATION_TYPE_CALENDAR_EVENTS);
                if (Complications.subscribeToUpdates(id)) {
                    _eventText = complicationText(id);
                }
            } catch (e) {
            }
        }
        _lineText = "-";      // rebuild the line now, not at the next minute
        refreshDate();
    }

    function onLayout(dc as Dc) as Void {
        _k = dc.getWidth() / Meridian.SIZE;
        // VectorFont is documented for drawAngledText, so only use vector fonts
        // where that exists (see drawStr).
        _vectorFonts = (Graphics has :getVectorFont) && (dc has :drawAngledText);
        buildFonts();

        // Offscreen layer from the graphics pool; without one, drawStatic()
        // draws straight to the screen every frame.
        _layer = null;
        if (Graphics has :createBufferedBitmap) {
            try {
                _layer = Graphics.createBufferedBitmap({
                    :width => dc.getWidth(),
                    :height => dc.getHeight()
                }).get() as Graphics.BufferedBitmap?;
            } catch (e) {
                _layer = null;
            }
        }
        _layerDirty = true;
        _frame = null;
        _frameValid = false;
    }

    function onShow() as Void {
        var app = Application.getApp();
        _wayBack = (app instanceof MeridianApp) && app.isBehindMenu();
        refreshFontScale();
    }

    // The way out of the face left on screen when the Customize menu closes
    // (see MeridianSettings.mc)
    private function drawWayBack(dc as Dc) as Void {
        var text = WatchUi.loadResource(Rez.Strings.WayBack) as String;
        var font = Graphics.FONT_XTINY;
        var x = dc.getWidth() / 2;
        var y = dc.getHeight() / 2;
        var h = dc.getFontHeight(font) * 3 / 2;
        var w = dc.getTextWidthInPixels(text, font) + h;
        dc.setColor(C_IVORY, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x - w / 2, y - h / 2, w, h, h / 2);
        dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Re-reads the watch's Font Scale setting; rebuilds fonts when it changed.
    // Called from MeridianApp.onDeviceSettingChanged, onShow and once a minute.
    function refreshFontScale() as Void {
        var s = Meridian.fontScale();
        if (s != _fontScale) {
            _fontScale = s;
            buildFonts();
            _layerDirty = true;
        }
    }

    // Unit labels follow the watch's unit settings (read by MeridianData);
    // they are in the static layer, so a change redraws it
    private function refreshUnits() as Void {
        if (_data.refreshUnits()) {
            setUnitLabels();
        }
    }

    private function setUnitLabels() as Void {
        _labels[Meridian.M_DISTANCE] = WatchUi.loadResource(_data.statuteDist ? Rez.Strings.LabelMi : Rez.Strings.LabelKm) as String;
        _labels[Meridian.M_ALTITUDE] = WatchUi.loadResource(_data.statuteElev ? Rez.Strings.LabelFeet : Rez.Strings.LabelMeters) as String;
        _labels[Meridian.M_PRESSURE] = WatchUi.loadResource(_data.statuteTemp ? Rez.Strings.LabelInHg : Rez.Strings.LabelHpa) as String;
        _layerDirty = true;
    }

    // Forerunner 255 family (see monkey.jungle): Roboto Condensed bitmaps
    (:labelFonts)
    private function loadLabelFonts() as Void {
        _labelBitmap = WatchUi.loadResource(Rez.Fonts.LabelFont) as WatchUi.FontResource;
        _labelBitmapSmall = WatchUi.loadResource(Rez.Fonts.LabelFontSmall) as WatchUi.FontResource;
    }

    (:systemLabelFonts)
    private function loadLabelFonts() as Void {
    }

    private function buildFonts() as Void {
        if (!_vectorFonts) {
            _labelFont = _labelBitmap;
            _labelFontSmall = _labelBitmapSmall;
            return;
        }
        var s = _fontScale;
        var ls = (s > LABEL_SCALE_MAX) ? LABEL_SCALE_MAX : s;
        _valueFont = vectorFont(["RobotoRegular"], VALUE_PX * s, Graphics.FONT_SMALL);
        _labelFont = vectorFont(["RobotoCondensedRegular", "RobotoRegular"], LABEL_PX * ls, _labelBitmap);
        _labelFontSmall = vectorFont(["RobotoCondensedRegular", "RobotoRegular"], LABEL_PX * ls * 0.82, _labelBitmapSmall);
        _dayFont   = vectorFont(["RobotoRegular"], DAY_PX * s, Graphics.FONT_XTINY);
        _dateFont  = vectorFont(["RobotoMedium", "RobotoRegular"], DATE_PX * s, Graphics.FONT_TINY);
        _lineFont  = vectorFont(["RobotoMedium", "RobotoRegular"], Meridian.LINE_PX * s, Graphics.FONT_TINY);
        _aodFont   = vectorFont(["RobotoRegular"], AOD_PX * s, Graphics.FONT_TINY);
        // Hour numbers: part of the dial, so not scaled with the text
        _arabicFont = vectorFont(["RobotoCondensedBold", "RobotoMedium", "RobotoRegular"],
            Meridian.ARABIC_PX, Graphics.FONT_TINY);

        var cjk = cjkFaces();
        _cjkLabelFont = Graphics.getVectorFont({ :face => cjk, :size => (LABEL_PX * ls * _k + 0.5).toNumber() });
        _cjkDayFont   = Graphics.getVectorFont({ :face => cjk, :size => (DAY_PX * s * _k + 0.5).toNumber() });
    }

    // Device CJK faces, preferring the one for the watch language (kanji take
    // Japanese shapes in Kosugi, Chinese shapes in Noto Sans SC)
    private function cjkFaces() as Array<String> {
        var lang = System.getDeviceSettings().systemLanguage;
        if (lang == System.LANGUAGE_JPN) {
            return ["KosugiRegular", "NotoSansSCMedium"];
        }
        if (lang == System.LANGUAGE_KOR) {
            return ["NanumGothicBold"];
        }
        return ["NotoSansSCMedium", "KosugiRegular"];
    }

    private function vectorFont(faces as Array<String>, designPx as Float, fallback as Meridian.Font) as Meridian.Font {
        var f = Graphics.getVectorFont({ :face => faces, :size => (designPx * _k + 0.5).toNumber() });
        return (f != null) ? f : fallback;
    }

    function onEnterSleep() as Void {
        _lowPower = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _lowPower = false;
        _frameValid = false;
        _statusDue = true;    // wrist raised: show new notifications right away
        WatchUi.requestUpdate();
    }

    // Complication pushes: the calendar for the date window, the metrics on
    // the face (see MeridianData.setSlots)
    function onComplicationChanged(id as Complications.Id) as Void {
        var type = id.getType();
        if (_dateSlot == Meridian.D_EVENT && type == Complications.COMPLICATION_TYPE_CALENDAR_EVENTS) {
            _eventText = complicationText(id);
            refreshDate();
        } else if (_dateSlot == Meridian.D_SUN && type == Complications.COMPLICATION_TYPE_SUNRISE) {
            _sunrise = complicationSeconds(id);
            refreshDate();
        } else if (_dateSlot == Meridian.D_SUN && type == Complications.COMPLICATION_TYPE_SUNSET) {
            _sunset = complicationSeconds(id);
            refreshDate();
        }
        _data.onComplicationChanged(id);
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(C_BLACK, C_BLACK);
        dc.clear();

        var mode = displayMode();
        if (mode == MODE_OFF) {
            return;
        }
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        _k = dc.getWidth() / Meridian.SIZE;
        var clock = System.getClockTime();
        updateData(clock);

        // A MIP screen stays on and can't burn in, so in low power it keeps
        // the full face. It is only redrawn once a minute, so no seconds
        // hand, unless the setting keeps it (onPartialUpdate).
        if (mode == MODE_LOW && !_mip) {
            drawAlwaysOn(dc, clock);
            return;
        }

        _ox = 0.0;
        _oy = 0.0;
        _frameValid = false;
        if (mode == MODE_LOW && _lowSeconds && _lowSecondsOk && !_wayBack) {
            var frame = frameBuffer(dc);
            if (frame != null) {
                var fdc = frame.getDc();
                fdc.setColor(C_BLACK, C_BLACK);
                fdc.clear();
                if (fdc has :setAntiAlias) {
                    fdc.setAntiAlias(true);
                }
                drawStaticLayer(fdc);
                drawSubdialValues(fdc);
                drawHands(fdc, clock, false);
                dc.drawBitmap(0, 0, frame);
                drawSecondsHand(dc, clock.sec);
                _secBox = Meridian.secondsBox(clock.sec, _k);
                _frameValid = true;
                return;
            }
        }
        drawStaticLayer(dc);
        drawSubdialValues(dc);
        drawHands(dc, clock, mode == MODE_ON);
        if (_wayBack) {
            drawWayBack(dc);
        }
    }

    // MIP low power with the seconds hand on: called each second. Redraws
    // the box that holds both the hand drawn last and the new one from the
    // saved frame (the face without the hand), then the hand. The watch
    // limits the average time these calls take, so it draws as little as
    // it can: one clipped bitmap copy, a line and four circles.
    function onPartialUpdate(dc as Dc) as Void {
        var frame = _frame;
        if (!_frameValid || !_lowSecondsOk || frame == null) {
            return;
        }
        var s = System.getClockTime().sec;
        var box = Meridian.secondsBox(s, _k);
        var old = _secBox;
        var x0 = (old[0] < box[0]) ? old[0] : box[0];
        var y0 = (old[1] < box[1]) ? old[1] : box[1];
        var x1 = (old[2] > box[2]) ? old[2] : box[2];
        var y1 = (old[3] > box[3]) ? old[3] : box[3];
        dc.setClip(x0, y0, x1 - x0, y1 - y0);
        dc.drawBitmap(0, 0, frame);
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        drawSecondsHand(dc, s);
        dc.clearClip();
        _secBox = box;
    }

    // The watch stopped the partial updates (too much power, see
    // MeridianDelegate): the next minute's redraw has no seconds hand
    function onPowerBudgetExceeded() as Void {
        _lowSecondsOk = false;
        _frame = null;
        _frameValid = false;
        WatchUi.requestUpdate();
    }

    // The low-power frame, made when first needed. Graphics pool memory:
    // 8 bits per pixel on MIP, 78 kB at most (280 px).
    private function frameBuffer(dc as Dc) as Graphics.BufferedBitmap? {
        if (_frame == null) {
            if (Graphics has :createBufferedBitmap) {
                try {
                    _frame = Graphics.createBufferedBitmap({
                        :width => dc.getWidth(),
                        :height => dc.getHeight()
                    }).get() as Graphics.BufferedBitmap?;
                } catch (e) {
                    _frame = null;
                }
            }
            if (_frame == null) {
                _lowSecondsOk = false;   // don't try again every minute
            }
        }
        return _frame;
    }

    // Low power when either the sleep callbacks or the system say so: a face
    // (re)started while the screen is already in always-on gets no
    // onEnterSleep. Nothing is drawn while the display is off.
    private function displayMode() as Number {
        var low = _lowPower;
        if (System has :getDisplayMode) {
            var m = System.getDisplayMode();
            if (m == System.DISPLAY_MODE_OFF) {
                return MODE_OFF;
            }
            low = low || (m == System.DISPLAY_MODE_LOW_POWER);
        }
        return low ? MODE_LOW : MODE_ON;
    }

    // =====================================================================
    // Main face
    // =====================================================================

    private function drawStaticLayer(dc as Dc) as Void {
        var layer = _layer;
        if (layer == null) {
            drawStatic(dc);
            return;
        }
        if (_layerDirty) {
            var ldc = layer.getDc();
            ldc.setColor(C_BLACK, C_BLACK);
            ldc.clear();
            if (ldc has :setAntiAlias) {
                ldc.setAntiAlias(true);
            }
            drawStatic(ldc);
            _layerDirty = false;
        }
        dc.drawBitmap(0, 0, layer);
    }

    private function drawStatic(dc as Dc) as Void {
        drawDial(dc);
        for (var i = 0; i < 3; i++) {
            var m = _slots[i];
            // Low battery is spelled out, not only shown in amber
            var low = _battLow && m == Meridian.M_BATTERY;
            drawSubdialFrame(dc, Meridian.SLOT_X[i] as Float, Meridian.SLOT_Y[i] as Float,
                Meridian.registerLabel(_showLabels, low, _labels[m], _lblLow), low ? _cAmber : _cAsh);
        }
        drawDateWindow(dc);
        drawStatusIcons(dc, true, _cAsh, _cIvory);
    }

    // Minute track, 5-minute marks, hour indices: bars and the double
    // accent bar at 12, or Roman numerals (setting HourMarks)
    private function drawDial(dc as Dc) as Void {
        var numbers = (_hourMarks == Meridian.H_ARABIC);
        for (var i = 0; i < 60; i++) {
            var five = (i % 5 == 0);
            // Numbers and numerals take their hours' places on the track
            if (five && (numbers || Meridian.isRomanHour(_hourMarks, i / 5))) {
                continue;
            }
            dc.setColor(five ? _cTickHour : _cTickMin, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(pen(five ? 3.0 : 1.4));
            radialLine(dc, i * 6.0, 211.0, 219.0);
        }

        if (_hourMarks == Meridian.H_ARABIC) {
            for (var h = 0; h < 12; h++) {
                dc.setColor((h == 0) ? _accent : _cIvory, Graphics.COLOR_TRANSPARENT);
                drawArabic(dc, h);
            }
            dc.setPenWidth(1);
            return;
        }

        // 12 o'clock: two accent bars, or XII in the accent color
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        if (Meridian.isRomanHour(_hourMarks, 0)) {
            drawRoman(dc, 0);
        } else {
            fillDesignRect(dc, 217.5, 20.0, 6.0, 32.0, 0.0);
            fillDesignRect(dc, 230.5, 20.0, 6.0, 32.0, 0.0);
        }

        // 1..11 o'clock: ivory indices, 7 px wide, or numerals on the minute
        // track. The indices can't grow in length: inward they'd touch the
        // label under the 6 o'clock register, outward the minute track.
        dc.setColor(_cIvory, Graphics.COLOR_TRANSPARENT);
        for (var h = 1; h < 12; h++) {
            if (Meridian.isRomanHour(_hourMarks, h)) {
                drawRoman(dc, h);
            } else {
                fillDesignRect(dc, 223.5, 20.0, 7.0, 30.0, h * 30.0);
            }
        }
        dc.setPenWidth(1);
    }

    // Hour h's number, upright, in its hour's place on the minute track
    // (Meridian.arabicRadius). The box is the digits' width by their
    // height: 0.72 of a vector font's size (Roboto's figures), or the
    // ascent of a system font, where a vector font is missing.
    private function drawArabic(dc as Dc, h as Number) as Void {
        var text = (h == 0) ? "12" : h.toString();
        var font = _arabicFont;
        var w = dc.getTextWidthInPixels(text, font) / _k;
        var ht = Meridian.ARABIC_PX * 0.72;
        if (!((Graphics has :VectorFont) && font instanceof Graphics.VectorFont)) {
            ht = Graphics.getFontAscent(font as Graphics.FontType) * 0.75 / _k;
        }
        var r = Meridian.arabicRadius((w / 2) as Float, (ht / 2) as Float, h);
        var a = Math.toRadians(h * 30.0);
        drawStr(dc, X(Meridian.C + r * Math.sin(a)), Y(Meridian.C - r * Math.cos(a)), font, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Hour h's numeral (Meridian.romanQuads), built at 12 o'clock and
    // turned to its hour; IIII to VIII also turned around their center
    private function drawRoman(dc as Dc, h as Number) as Void {
        var quads = Meridian.romanQuads(Meridian.ROMAN[h] as String);
        var turn = Meridian.isRomanTurned(h) ? -1 : 1;
        var deg = h * 30.0;
        for (var q = 0; q < quads.size(); q++) {
            var quad = quads[q];
            var pts = new Array<Graphics.Point2D>[4];
            for (var i = 0; i < 4; i++) {
                pts[i] = rot(Meridian.C + turn * quad[2 * i],
                             Meridian.C - Meridian.ROMAN_R + turn * quad[2 * i + 1], deg);
            }
            dc.fillPolygon(pts);
        }
    }

    // Static part of a register: hairline ring, gauge track, end-of-scale
    // tick, label (none when empty: setting ShowLabels)
    private function drawSubdialFrame(dc as Dc, dx as Float, dy as Float, label as String,
                                      labelColor as Number) as Void {
        var cx = X(dx);
        var cy = Y(dy);

        // The near-black hairline would round to black on MIP; skipped there
        if (!_mip) {
            dc.setColor(C_SUB_RING, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawCircle(cx, cy, RING_R * _k);
        }

        var r = Meridian.SUB_R * _k;
        var p = pen(GAUGE_PEN);
        dc.setPenWidth(p);
        dc.setColor(_cGraphite, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, GAUGE_START, GAUGE_END);
        arcCap(dc, cx, cy, r, GAUGE_END.toFloat(), p / 2.0);

        // The dim track is decorative; this tick marks the end of the scale at
        // 3:1+ (the start always carries the value's colored dot).
        var a = Math.toRadians(GAUGE_END);
        var c = Math.cos(a);
        var s = -Math.sin(a);
        var r0 = r - 5 * _k;
        var r1 = r + 5 * _k;
        dc.setColor(_cTick5, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen(2.0));
        dc.drawLine(cx + r0 * c, cy + r0 * s, cx + r1 * c, cy + r1 * s);
        dc.setPenWidth(1);
        if (label.length() == 0) {
            return;
        }

        // A label wider than the register (long metric names, translations)
        // loses its letter-spacing first, then drops to the smaller font
        var font = _labelFont;
        var track = LABEL_PX * 0.05 * _k;
        var maxW = LABEL_MAX_W * _k;
        if (trackedWidth(dc, font, _cjkLabelFont, label, track) > maxW) {
            track = 0.0;
            if (trackedWidth(dc, font, _cjkLabelFont, label, track) > maxW) {
                font = _labelFontSmall;
            }
        }
        dc.setColor(labelColor, Graphics.COLOR_TRANSPARENT);
        drawTracked(dc, cx, cy + LABEL_DY * _k, font, _cjkLabelFont, label, track);
    }

    private function drawSubdialValues(dc as Dc) as Void {
        for (var i = 0; i < 3; i++) {
            var m = _slots[i];
            var frac = _data.fraction(m);
            // Watch battery: amber (and the "LOW" label) at 20% or less of the value shown
            var low = _battLow && m == Meridian.M_BATTERY;
            drawSubdialValue(dc, Meridian.SLOT_X[i] as Float, Meridian.SLOT_Y[i] as Float, frac,
                low ? _cAmber : Meridian.gaugeColor(_gaugeMode, _metricColors[m], _accent, _cIvory), m,
                valueText(dc, m, _valueFont, VALUE_MAX_W * _k), low ? _cAmber : _cIvory,
                (m == Meridian.M_BATTERY) ? frac : 0.0);
        }
    }

    // Live part of a register: gauge value, icon, value text
    private function drawSubdialValue(dc as Dc, dx as Float, dy as Float, frac as Float, color as Number,
                                      metric as Number, value as String, valueColor as Number,
                                      battFrac as Float) as Void {
        var cx = X(dx);
        var cy = Y(dy);

        drawGaugeValue(dc, cx, cy, Meridian.SUB_R * _k, pen(GAUGE_PEN), frac, color);
        drawIcon(dc, metric, cx, cy + ICON_DY * _k, ICON_SIZE * _k, color, true, battFrac);

        dc.setColor(valueColor, Graphics.COLOR_TRANSPARENT);
        drawStr(dc, cx, cy + VALUE_DY * _k, _valueFont, value,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Value arc over the track, round caps (a zero value still shows a dot, as in the design)
    private function drawGaugeValue(dc as Dc, cx as Float, cy as Float, r as Float, p as Number,
                                    frac as Float, color as Number) as Void {
        if (frac < 0.0) { frac = 0.0; }
        if (frac > 1.0) { frac = 1.0; }
        var capR = p / 2.0;

        dc.setPenWidth(p);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        var sweep = (270 * frac).toNumber();
        if (sweep >= 1) {
            var end = GAUGE_START - sweep;
            if (end < 0) { end += 360; }
            dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, GAUGE_START, end);
        }
        arcCap(dc, cx, cy, r, GAUGE_START.toFloat(), capR);
        arcCap(dc, cx, cy, r, GAUGE_START - 270.0 * frac, capR);
        dc.setPenWidth(1);
    }

    private function arcCap(dc as Dc, cx as Float, cy as Float, r as Float, deg as Float, capR as Float) as Void {
        var a = Math.toRadians(deg);
        dc.fillCircle(cx + r * Math.cos(a), cy - r * Math.sin(a), capR);
    }

    // The date at 12, "TUE" (ash, tracked) and "1 Dec" (accent), and the
    // line under it, without a frame (until 1.9.0 a rounded box was drawn
    // around the date; the always-on view never had one). The window's
    // height (Meridian.DATE_H) still places the line and the date's press
    // area.
    private function drawDateWindow(dc as Dc) as Void {
        drawLine(dc, [_lineFont, _dayFont] as Array<Meridian.Font>,
            [Meridian.LINE_PX * _fontScale, DAY_PX * _fontScale] as Array<Float>, _cIvory);
        drawDateText(dc, DATE_Y, _dateFont, _accent);
    }

    // The window's text centered at design y: the weekday tracked in ash,
    // then the day and month ("1 Dec") in numColor. Returns the total width.
    private function drawDateText(dc as Dc, dy as Float, numFont as Meridian.Font, numColor as Number) as Float {
        return drawPair(dc, dy, _dayText, _dayFont, _cjkDayFont, DAY_PX * 0.18 * _k, _numText, numFont, numColor);
    }

    // The line under the window (setting DateSlot), no frame: the digital
    // time, or a label in ash (zone name, "NEXT") and the time or event.
    // It sits between the 9 and 3 o'clock gauges, whose rings leave less
    // room the lower (the larger) the text. The value stays whole and the
    // label gives way: first its letter-spacing, then the smaller label
    // font; then the value takes the next, smaller font in fonts, and a time
    // also the label font. The label never goes unannounced (a time alone
    // would read as the local time): if nothing fits, the time stays whole
    // and the label is cut ("UTC+…"). Only an event too long for all of
    // that is cut instead, after the label.
    // fonts: the value's fonts, largest first, with their size in design px
    // in px (for vector fonts; system fonts are measured).
    private function drawLine(dc as Dc, fonts as Array<Meridian.Font>, px as Array<Float>,
                              color as Number) as Void {
        var text = _lineText;
        if (text.length() == 0) {
            return;
        }
        if (!Meridian.isRobotoText(text)) {
            // An event's text can be in any script
            fonts = [scriptFont(text, _cjkDayFont)] as Array<Meridian.Font>;
            px = [DAY_PX * _fontScale] as Array<Float>;
        } else if (Meridian.isTimeText(text)) {
            // Digits and a colon: the label font has them (the Forerunner
            // 255's bundled one only has capitals, digits and some marks)
            // Copies, so the caller's arrays stay as they were
            fonts = fonts.slice(0, null).add(_labelFont);
            px = px.slice(0, null).add(LABEL_PX * labelScale());
        }
        var label = _lineLabel;
        var labelFonts = [_labelFont, _labelFont, _labelFontSmall] as Array<Meridian.Font>;
        var tracks = [LABEL_PX * 0.05 * _k, 0.0, 0.0] as Array<Float>;
        var gap = DATE_GAP * _k;
        for (var i = 0; i < fonts.size(); i++) {
            var fit = lineFit(dc, fonts[i], px[i]);
            var w = dc.getTextWidthInPixels(text, fonts[i]);
            for (var j = 0; j < 3; j++) {
                var lw = (label.length() > 0)
                    ? trackedWidth(dc, labelFonts[j], _cjkLabelFont, label, tracks[j]) + gap : 0.0;
                if (lw + w <= fit[1]) {
                    drawPair(dc, fit[0], label, labelFonts[j], _cjkLabelFont, tracks[j], text, fonts[i], color);
                    return;
                }
            }
        }
        // Nothing fits whole. In the smallest font: a value that fits keeps
        // all of it and the label is cut to the rest; an event too long even
        // alone is cut after the label in its smallest font.
        var last = fonts.size() - 1;
        var fit = lineFit(dc, fonts[last], px[last]);
        var w = dc.getTextWidthInPixels(text, fonts[last]);
        if (label.length() > 0 && w + gap < fit[1]) {
            drawPair(dc, fit[0], fitText(dc, label, _labelFontSmall, fit[1] - w - gap),
                _labelFontSmall, _cjkLabelFont, 0.0, text, fonts[last], color);
            return;
        }
        var lw = (label.length() > 0)
            ? trackedWidth(dc, _labelFontSmall, _cjkLabelFont, label, 0.0) + gap : 0.0;
        drawPair(dc, fit[0], label, _labelFontSmall, _cjkLabelFont, 0.0,
            fitText(dc, text, fonts[last], fit[1] - lw), fonts[last], color);
    }

    // Font Scale for labels, which only grow up to LABEL_SCALE_MAX
    private function labelScale() as Float {
        return (_fontScale > LABEL_SCALE_MAX) ? LABEL_SCALE_MAX : _fontScale;
    }

    // Where the line goes with this value font: its center (design y, below
    // the window) and its room in px at its lowest ink. Vector fonts are
    // sized in design px (designPx, Font Scale included); the system fonts
    // of watches without them (Venu 2, Forerunner 255...) are measured.
    private function lineFit(dc as Dc, font as Meridian.Font, designPx as Float) as [Float, Float] {
        var h = designPx;
        if (!((Graphics has :VectorFont) && font instanceof Graphics.VectorFont)) {
            h = dc.getFontHeight(font as Graphics.FontType) / _k;
        }
        var y = Meridian.lineY(_fontScale, h);
        return [y, Meridian.lineRoom(y + LINE_INK * h) * _k];
    }

    // An ash label (may be empty, letter-spaced by track) and a text after
    // it, centered as a pair at design y. Returns the width.
    private function drawPair(dc as Dc, dy as Float, label as String, labelFont as Meridian.Font,
                              cjkLabelFont as Graphics.VectorFont?, track as Float,
                              text as String, font as Meridian.Font, color as Number) as Float {
        var labelW = (label.length() > 0) ? trackedWidth(dc, labelFont, cjkLabelFont, label, track) : 0.0;
        var gap = (label.length() > 0) ? DATE_GAP * _k : 0.0;
        // Text in another script (the date in CJK languages, an event)
        if (!Meridian.isRobotoText(text)) {
            font = scriptFont(text, _cjkDayFont);
        }
        var total = labelW + gap + dc.getTextWidthInPixels(text, font);
        var left = X(Meridian.C) - total / 2;
        var cy = Y(dy);

        if (labelW > 0.0) {
            dc.setColor(_cAsh, Graphics.COLOR_TRANSPARENT);
            drawTracked(dc, left + labelW / 2, cy, labelFont, cjkLabelFont, label, track);
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        drawStr(dc, left + labelW + gap, cy, font, text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        return total;
    }

    // Text cut to maxW px, ending in "…" when cut. Binary search on the
    // length (about log2(n) measurements), and the last result is kept, so
    // always-on doesn't re-measure an unchanged event title every minute.
    private function fitText(dc as Dc, t as String, font as Meridian.Font, maxW as Float) as String {
        if (t.equals(_fitIn) && font == _fitFont && maxW == _fitW) {
            return _fitOut;
        }
        var out = t;
        if (dc.getTextWidthInPixels(t, font) > maxW) {
            // Longest prefix n (1..length-1) that fits with the ellipsis; 0: none
            var lo = 0;
            var hi = t.length() - 1;
            while (lo < hi) {
                var mid = (lo + hi + 1) / 2;
                if (dc.getTextWidthInPixels((t.substring(0, mid) as String) + "…", font) <= maxW) {
                    lo = mid;
                } else {
                    hi = mid - 1;
                }
            }
            out = (lo > 0) ? (t.substring(0, lo) as String) + "…" : "…";
        }
        _fitIn = t;
        _fitFont = font;
        _fitW = maxW;
        _fitOut = out;
        return out;
    }

    // Faceted hour/minute hands, accent seconds hand with counterweight ring
    // (when the setting is on and the face redraws every second)
    private function drawHands(dc as Dc, clock as System.ClockTime, seconds as Boolean) as Void {
        var h = clock.hour % 12;
        var m = clock.min;
        var s = clock.sec;
        var hourDeg = (h + m / 60.0 + s / 3600.0) * 30.0;
        var minDeg = (m + s / 60.0) * 6.0;

        drawFacetedHand(dc, HOUR_HAND, hourDeg);
        drawFacetedHand(dc, MINUTE_HAND, minDeg);

        if (_showSeconds && seconds) {
            drawSecondsHand(dc, s);
        } else {
            drawCap(dc);
        }
    }

    // Seconds hand at second s, then the center cap over it. Everything it
    // draws is inside Meridian.secondsBox.
    private function drawSecondsHand(dc as Dc, s as Number) as Void {
        var secDeg = s * 6.0;
        var tail = rot(Meridian.C, Meridian.SEC_TAIL, secDeg);
        var tip = rot(Meridian.C, Meridian.SEC_TIP, secDeg);
        var ring = rot(Meridian.C, Meridian.SEC_RING, secDeg);
        dc.setColor(_handAccent, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen(3.0));
        dc.drawLine(tail[0], tail[1], tip[0], tip[1]);
        dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(ring[0], ring[1], Meridian.SEC_RING_R * _k);
        dc.setColor(_handAccent, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(ring[0], ring[1], Meridian.SEC_RING_R * _k);
        drawCap(dc);
    }

    private function drawCap(dc as Dc) as Void {
        dc.setColor(_handAccent, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(X(Meridian.C), Y(Meridian.C), Meridian.CAP_R * _k);
        dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(X(Meridian.C), Y(Meridian.C), 3 * _k);
        dc.setPenWidth(1);
    }

    // Near-white sword, light facet on the left half, on a black halo. The halo is
    // the design's black keyline drawn under the fill instead of over it (over
    // the fill it aliased into a sawtooth on device); only its outer half
    // shows, and it keeps register digits under a hand from merging into it.
    private function drawFacetedHand(dc as Dc, shape as Array<Float>, deg as Float) as Void {
        var pts = handPoints(shape, deg);
        dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen(HALO * 2));
        outline(dc, pts);
        dc.setPenWidth(1);
        dc.setColor(_cHand, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        if (_cFacet != _cHand) {
            dc.setColor(_cFacet, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([pts[0], pts[5], pts[4], pts[3]]);   // tip, left shoulder, left base, tail
        }
    }

    // =====================================================================
    // Always-on: dim outlines, few pixels, whole layout shifted each minute
    // =====================================================================
    // Each minute the layout moves to the next of 25 offsets on a 5x5 grid
    // (AOD_STEP apart, within ±2 steps), so no offset repeats for 25 minutes.
    // Consecutive minutes move at least 2 steps on both axes (y can stay put
    // once a day, at midnight) and the direction changes from minute to
    // minute, which spreads wear. A thin stroke that happens to lie along one
    // jump can still overlap itself for that one minute.
    private function drawAlwaysOn(dc as Dc, clock as System.ClockTime) as Void {
        var slot = (clock.hour * 60 + clock.min) % 25;
        var step = AOD_STEP * _k;
        _ox = ((3 * slot) % 5 - 2) * step;
        _oy = ((2 * slot + slot / 5) % 5 - 2) * step;

        // Hour dots, champagne mark at 12
        dc.setColor(C_AOD_DOT, Graphics.COLOR_TRANSPARENT);
        for (var i = 1; i < 12; i++) {
            var p = rot(Meridian.C, AOD_DOT_Y, i * 30.0);
            dc.fillCircle(p[0], p[1], 2 * _k);
        }
        dc.setColor(C_AOD_MARK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(X(Meridian.C), Y(AOD_DOT_Y), 3 * _k);

        // Date, no window, and the line under it
        drawDateText(dc, DATE_Y, _aodFont, C_AOD_LINE);
        drawLine(dc, [_aodFont] as Array<Meridian.Font>, [AOD_PX * _fontScale] as Array<Float>, C_AOD_LINE);
        drawStatusIcons(dc, false, C_ASH, C_ASH);

        // Metrics row (setting AodMetrics)
        if (_aodMetrics) {
            drawAodMetrics(dc);
        }

        // Outlined hands, no seconds
        var hourDeg = (clock.hour % 12 + clock.min / 60.0) * 30.0;
        var minDeg = clock.min * 6.0;
        dc.setColor(C_AOD_LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen(1.5));
        outline(dc, handPoints(HOUR_HAND, hourDeg));
        outline(dc, handPoints(MINUTE_HAND, minDeg));
        dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(X(Meridian.C), Y(Meridian.C), 4 * _k);
        dc.setColor(C_AOD_LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(X(Meridian.C), Y(Meridian.C), 4 * _k);
        dc.setPenWidth(1);
    }

    // Always-on row of the three registers' metrics, in their order (left,
    // right, bottom): icon and value each, centered
    private function drawAodMetrics(dc as Dc) as Void {
        var iconSize = 20 * _k;
        var iconGap = 8 * _k;
        var itemGap = 26 * _k;
        var texts = new Array<String>[3];
        var iconW = new Array<Float>[3];
        var textW = new Array<Number>[3];
        var total = itemGap * 2;
        for (var j = 0; j < 3; j++) {
            var m = _slots[j];
            var pct = (m == Meridian.M_BATTERY || m == Meridian.M_PULSE_OX) && _data.value(m) != null;
            texts[j] = valueText(dc, m, _aodFont, AOD_VALUE_MAX_W * _k) + (pct ? "%" : "");
            // battery viewBox is 26 wide
            iconW[j] = (m == Meridian.M_BATTERY) ? iconSize * 26 / 24 : iconSize;
            textW[j] = dc.getTextWidthInPixels(texts[j] as String, _aodFont);
            total += (iconW[j] as Float) + iconGap + (textW[j] as Number);
        }
        var x = X(Meridian.C) - total / 2;
        var y = Y(AOD_ROW_Y);
        for (var j = 0; j < 3; j++) {
            // Low watch battery stands out here too (the main face also says "LOW")
            var color = (_battLow && _slots[j] == Meridian.M_BATTERY) ? C_AOD_AMBER : C_ASH;
            drawIcon(dc, _slots[j], x + iconW[j] / 2, y, iconSize, color, false, 0.0);
            x += iconW[j] + iconGap;
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            drawStr(dc, x, y, _aodFont, texts[j], Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            x += textW[j] + itemGap;
        }
    }

    // =====================================================================
    // Icons
    // =====================================================================
    // Icon of a metric; size = rendered px of the 24-unit viewBox height.
    // filled: main face (solid shapes); otherwise always-on (outlines).
    private function drawIcon(dc as Dc, metric as Number, cx as Float, cy as Float, size as Float,
                              color as Number, filled as Boolean, battFrac as Float) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        var sc = size / 24.0;
        if (metric == Meridian.M_BATTERY) {
            // viewBox 26x24: body (2,6,19,12) stroke 2, nub (22.5,9.5,2.2,5), level (4.5,8.5,<=14,7)
            var ox = cx - 13 * sc;
            var oy = cy - 12 * sc;
            dc.setPenWidth(pen(2 * sc / _k));
            dc.drawRoundedRectangle(ox + 2 * sc, oy + 6 * sc, 19 * sc, 12 * sc, 2.5 * sc);
            dc.fillRectangle(ox + 22.5 * sc, oy + 9.5 * sc, 2.2 * sc, 5 * sc);
            if (filled && battFrac > 0.0) {
                var f = (battFrac > 1.0) ? 1.0 : battFrac;
                dc.fillRectangle(ox + 4.5 * sc, oy + 8.5 * sc, 14 * f * sc, 7 * sc);
            }
            dc.setPenWidth(1);
            return;
        }
        drawOps(dc, ICONS[metric] as Array<Array<Float>>, cx, cy, sc, filled, color);
    }

    // Icon drawing ops (see ICONS) at scale sc px per viewBox unit
    private function drawOps(dc as Dc, ops as Array<Array<Float>>, cx as Float, cy as Float,
                             sc as Float, filled as Boolean, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        // Strokes: 3 units on the main face so line icons match the solid
        // ones in weight, 2 units in always-on like the outlines
        var stroke = pen((filled ? 3 : 2) * sc / _k);
        for (var o = 0; o < ops.size(); o++) {
            var op = ops[o];
            var kind = op[0].toNumber();
            if (kind == 2) {
                dc.setPenWidth(stroke);
                dc.drawCircle(cx + (op[1] - 12) * sc, cy + (op[2] - 12) * sc, op[3] * sc);
                continue;
            }
            if (kind == 3) {
                // Slash: black first, wider, so it cuts a gap in the icon
                var x0 = cx + (op[1] - 12) * sc;
                var y0 = cy + (op[2] - 12) * sc;
                var x1 = cx + (op[3] - 12) * sc;
                var y1 = cy + (op[4] - 12) * sc;
                dc.setColor(C_BLACK, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(stroke + 2 * pen(1.5 * sc / _k));
                dc.drawLine(x0, y0, x1, y1);
                dc.setColor(color, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(stroke);
                dc.drawLine(x0, y0, x1, y1);
                continue;
            }
            var n = (op.size() - 1) / 2;
            var pts = new Array<Graphics.Point2D>[n];
            for (var i = 0; i < n; i++) {
                pts[i] = [cx + (op[1 + 2 * i] - 12) * sc, cy + (op[2 + 2 * i] - 12) * sc];
            }
            if (kind == 0 && filled) {
                dc.fillPolygon(pts);
            } else {
                dc.setPenWidth(stroke);
                for (var i = 0; i < n - 1; i++) {
                    dc.drawLine(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]);
                }
                if (kind == 0) {    // close the outline
                    dc.drawLine(pts[n - 1][0], pts[n - 1][1], pts[0][0], pts[0][1]);
                }
            }
        }
        dc.setPenWidth(1);
    }

    // Status icons on a short arc centered on 12: phone disconnected, unread
    // notifications with their count, Do Not Disturb, alarm set; only the
    // ones that apply, so the arc stays centered. In the static layer on the
    // main face (filled), outlined in always-on, where X/Y carry the shift.
    private function drawStatusIcons(dc as Dc, filled as Boolean, iconColor as Number,
                                     textColor as Number) as Void {
        if (_status == 0) {
            return;
        }
        var size = STATUS_SIZE * _k;
        // The weekday's font: the bundled label fonts (Forerunner 255) have no "+"
        var font = filled ? _dayFont : _aodFont;
        var count = (_notifyCount > 99) ? "99+" : _notifyCount.toString();
        var countW = dc.getTextWidthInPixels(count, font) + STATUS_TEXT_GAP * _k;
        var gap = STATUS_GAP * _k;

        var total = -gap;
        for (var b = 0; b < 4; b++) {
            if ((_status & (1 << b)) != 0) {
                total += size + gap + ((b == ST_NOTIFY) ? countW : 0.0);
            }
        }
        // Items laid out by arc length, upright; each at its own angle
        var r = STATUS_R * _k;
        var s = -total / 2;
        for (var b = 0; b < 4; b++) {
            if ((_status & (1 << b)) == 0) {
                continue;
            }
            var w = size + ((b == ST_NOTIFY) ? countW : 0.0);
            var deg = Math.toDegrees((s + w / 2) / r).toFloat();
            var p = rot(Meridian.C, Meridian.C - STATUS_R, deg);
            var ix = (p[0] - (w - size) / 2).toFloat();      // icon left of its count
            var iy = p[1].toFloat();
            drawOps(dc, STATUS_ICONS[b] as Array<Array<Float>>, ix, iy, size / 24.0, filled, iconColor);
            if (b == ST_NOTIFY) {
                dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
                drawStr(dc, ix + size / 2 + STATUS_TEXT_GAP * _k, iy, font, count,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            s += w + gap;
        }
        dc.setPenWidth(1);
    }

    // =====================================================================
    // Geometry + text helpers
    // =====================================================================
    private function X(v as Numeric) as Float { return (v * _k + _ox).toFloat(); }
    private function Y(v as Numeric) as Float { return (v * _k + _oy).toFloat(); }

    // Pen width from a design-space stroke width
    private function pen(designW as Float) as Number {
        var p = (designW * _k + 0.5).toNumber();
        return (p < 1) ? 1 : p;
    }

    // Design point rotated clockwise about the center, in screen px
    private function rot(x as Float, y as Float, deg as Float) as Graphics.Point2D {
        var a = Math.toRadians(deg);
        var c = Math.cos(a);
        var s = Math.sin(a);
        var dx = x - Meridian.C;
        var dy = y - Meridian.C;
        return [X(Meridian.C + dx * c - dy * s), Y(Meridian.C + dx * s + dy * c)];
    }

    // Line along a radius at clock angle deg (0 = 12 o'clock), design radii
    private function radialLine(dc as Dc, deg as Float, r0 as Float, r1 as Float) as Void {
        var a = Math.toRadians(deg);
        var sx = Math.sin(a);
        var cy = -Math.cos(a);
        dc.drawLine(X(Meridian.C + r0 * sx), Y(Meridian.C + r0 * cy),
                    X(Meridian.C + r1 * sx), Y(Meridian.C + r1 * cy));
    }

    // Design-space rect, rotated clockwise about the dial center
    private function fillDesignRect(dc as Dc, x as Float, y as Float, w as Float, h as Float, deg as Float) as Void {
        dc.fillPolygon([rot(x, y, deg), rot(x + w, y, deg), rot(x + w, y + h, deg), rot(x, y + h, deg)]);
    }

    // Hand outline in screen px; shape is flat [x0, y0, x1, y1, ...] design px
    private function handPoints(shape as Array<Float>, deg as Float) as Array<Graphics.Point2D> {
        var n = shape.size() / 2;
        var pts = new Array<Graphics.Point2D>[n];
        for (var i = 0; i < n; i++) {
            pts[i] = rot(shape[2 * i], shape[2 * i + 1], deg);
        }
        return pts;
    }

    private function outline(dc as Dc, pts as Array<Graphics.Point2D>) as Void {
        var n = pts.size();
        for (var i = 0; i < n; i++) {
            var a = pts[i];
            var b = pts[(i + 1) % n];
            dc.drawLine(a[0], a[1], b[0], b[1]);
        }
    }

    // Vector fonts go through drawAngledText (angle 0), bitmap fonts through drawText.
    // Watches without vector fonts (Venu 2, vivoactive 5...) have no VectorFont
    // class at all, so check it exists before testing against it.
    private function drawStr(dc as Dc, x as Numeric, y as Numeric, font as Meridian.Font,
                             text as String, just as Number) as Void {
        if ((Graphics has :VectorFont) && font instanceof Graphics.VectorFont) {
            dc.drawAngledText(x, y, font, text, just, 0);
        } else {
            dc.drawText(x, y, font, text, just);
        }
    }

    // Letter-spaced text (the design's tracked labels), centered on cx.
    // Text Roboto cannot render is drawn whole and untracked: CJK in the
    // device's CJK vector face at the same size, anything else (Arabic,
    // Hebrew, Thai...) in the system font, which follows the device language
    // and keeps letter shaping and right-to-left order.
    private function drawTracked(dc as Dc, cx as Float, cy as Float, font as Meridian.Font,
                                 cjkFont as Graphics.VectorFont?, text as String, track as Float) as Void {
        if (!Meridian.isRobotoText(text)) {
            drawStr(dc, cx, cy, scriptFont(text, cjkFont), text,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var x = cx - trackedWidth(dc, font, cjkFont, text, track) / 2;
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i].toString();
            drawStr(dc, x, cy, font, ch, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            x += dc.getTextWidthInPixels(ch, font) + track;
        }
    }

    // Width of text as drawTracked draws it
    private function trackedWidth(dc as Dc, font as Meridian.Font, cjkFont as Graphics.VectorFont?,
                                  text as String, track as Float) as Float {
        if (!Meridian.isRobotoText(text)) {
            return dc.getTextWidthInPixels(text, scriptFont(text, cjkFont)).toFloat();
        }
        var chars = text.toCharArray();
        var w = 0.0;
        for (var i = 0; i < chars.size(); i++) {
            w += dc.getTextWidthInPixels(chars[i].toString(), font);
        }
        if (chars.size() > 1) {
            w += track * (chars.size() - 1);
        }
        return w;
    }

    private function scriptFont(text as String, cjkFont as Graphics.VectorFont?) as Meridian.Font {
        return (cjkFont != null && Meridian.isCjkText(text)) ? cjkFont : Graphics.FONT_XTINY;
    }

    // =====================================================================
    // Data
    // =====================================================================
    // The metrics (MeridianData decides how often each is read); the date,
    // the Font Scale and unit settings once a minute; the status icons every
    // 5 seconds and when the wrist is raised.
    private function updateData(clock as System.ClockTime) as Void {
        var minute = clock.hour * 60 + clock.min;
        if (minute != _minute) {
            _minute = minute;
            _data.newMinute();
            _statusDue = true;
            refreshDate();
            refreshFontScale();
            refreshUnits();
        }

        var low = _data.update();
        if (low != _battLow) {
            _battLow = low;
            _layerDirty = true;   // the battery label is in the static layer
        }
        if (_statusDue || clock.sec % 5 == 0) {
            _statusDue = false;
            refreshStatus();
        }
    }

    // Phone connection, notifications, Do Not Disturb and alarms from the
    // device settings; no permission needed. The icons are in the static
    // layer, so only a change redraws it.
    private function refreshStatus() as Void {
        var bits = 0;
        var count = 0;
        if (_showStatus) {
            var ds = System.getDeviceSettings();
            if (!ds.phoneConnected) {
                bits |= 1 << ST_PHONE;
            }
            if (ds.notificationCount > 0) {
                bits |= 1 << ST_NOTIFY;
                count = ds.notificationCount;
            }
            if ((ds has :doNotDisturb) && ds.doNotDisturb) {
                bits |= 1 << ST_DND;
            }
            if (ds.alarmCount > 0) {
                bits |= 1 << ST_ALARM;
            }
        }
        if (bits != _status || count != _notifyCount) {
            _status = bits;
            _notifyCount = count;
            _layerDirty = true;
        }
    }

    // The date window's text, re-made once a minute and when the calendar
    // complication pushes. It is in the static layer, so the layer is
    // redrawn only when the text changes (each minute with a time shown).
    private function refreshDate() as Void {
        var now = Time.now();
        var info = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var day = info.day_of_week.toString().toUpper();
        var ds = System.getDeviceSettings();
        var num = Meridian.dateText(info.day as Number, info.month.toString(), ds.systemLanguage);
        var label = "";
        var line = "";
        if (_dateSlot == Meridian.D_TIME) {
            line = Meridian.timeText(info.hour as Number, info.min as Number, ds.is24Hour);
        } else if (_dateSlot == Meridian.D_ZONE) {
            // A city's offset follows its daylight saving rule; it is worked
            // out again at the next quarter hour (every change is on one).
            // The fixed offset never changes.
            if (_zoneCity > 0) {
                var utcMin = now.value() / 60;
                if (utcMin >= _zoneUntil) {
                    var year = Gregorian.utcInfo(now, Time.FORMAT_SHORT).year as Number;
                    _zoneOffset = Meridian.cityOffset(_zoneCity - 1, utcMin, year);
                    _zoneUntil = (utcMin / 15 + 1) * 15;
                }
            }
            var z = Gregorian.utcInfo(now.add(new Time.Duration(_zoneOffset * 60)), Time.FORMAT_SHORT);
            label = _zoneLabel;
            line = Meridian.timeText(z.hour as Number, z.min as Number, ds.is24Hour);
        } else if (_dateSlot == Meridian.D_EVENT) {
            label = _lblNext;
            var ev = _eventText;
            line = (ev != null) ? ev : "--";
        } else if (_dateSlot == Meridian.D_SUN) {
            var sun = Meridian.sunEvent((info.hour as Number) * 3600 + (info.min as Number) * 60
                + (info.sec as Number), _sunrise, _sunset);
            var t = (sun == Meridian.SUN_SET) ? _sunset : _sunrise;
            label = (sun == Meridian.SUN_SET) ? _lblSunset : _lblSunrise;
            line = (t != null) ? Meridian.timeText(t / 3600, (t % 3600) / 60, ds.is24Hour) : "--";
        }
        if (!day.equals(_dayText) || !num.equals(_numText)
                || !label.equals(_lineLabel) || !line.equals(_lineText)) {
            _dayText = day;
            _numText = num;
            _lineLabel = label;
            _lineText = line;
            _layerDirty = true;
        }
    }

    // A value as precise as fits in maxW px: "8432", else "8.4k", else "8k";
    // 10,000 and up "12.3k", else "12k". "--" when there is no reading.
    private function valueText(dc as Dc, m as Number, font as Meridian.Font, maxW as Float) as String {
        var v = _data.value(m);
        if (v == null) {
            return "--";
        }
        if (m == Meridian.M_DISTANCE) {           // tenths: "5.2", from 100 "123"
            return Meridian.tenthsText(v, _decimalSep);
        }
        if (m == Meridian.M_TEMPERATURE) {
            return v.toString() + "°";
        }
        if (m == Meridian.M_RECOVERY) {
            return v.toString() + "h";
        }
        if (m == Meridian.M_PRESSURE) {           // "1013" hPa, "29.92" inHg (else "29.9")
            if (!_data.statuteTemp) {
                return v.toString();
            }
            var full = Meridian.hundredthsText(v, _decimalSep, true);
            return (dc.getTextWidthInPixels(full, font) <= maxW) ? full
                : Meridian.hundredthsText(v, _decimalSep, false);
        }
        var options = Meridian.valueOptions(v, _decimalSep);
        var last = options.size() - 1;
        for (var i = 0; i < last; i++) {
            if (dc.getTextWidthInPixels(options[i], font) <= maxW) {
                return options[i];
            }
        }
        return options[last];
    }

    // Subscribes to a sun time's complication and returns its value now
    private function subscribeSeconds(type as Complications.Type) as Number? {
        try {
            var id = new Complications.Id(type);
            if (Complications.subscribeToUpdates(id)) {
                return complicationSeconds(id);
            }
        } catch (e) {
            // no such complication on this device/firmware
        }
        return null;
    }

    // A sun time's complication value: seconds after local midnight, or null
    private function complicationSeconds(id as Complications.Id) as Number? {
        try {
            var v = Complications.getComplication(id).value;
            if (v instanceof Number || v instanceof Float || v instanceof Long) {
                var n = v.toNumber();
                return (n >= 0 && n < 86400) ? n : null;
            }
        } catch (e) {
            // complication unavailable on this device/firmware
        }
        return null;
    }

    // A complication's value as text (the calendar's next event), or null
    private function complicationText(id as Complications.Id) as String? {
        try {
            var v = Complications.getComplication(id).value;
            if (v != null) {
                var t = Meridian.trimText(v.toString());
                return (t.length() > 0) ? t : null;
            }
        } catch (e) {
            // complication unavailable on this device/firmware
        }
        return null;
    }

}
