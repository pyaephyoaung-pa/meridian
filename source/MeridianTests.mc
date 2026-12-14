import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;
import Toybox.UserProfile;

// Unit tests: pure helpers (text, values, press areas, Body Battery
// stand-ins, the seconds hand's redraw box), the per-metric tables and MeridianData's arithmetic (gauge
// fractions, calories, recovery). Built only with --unit-test (CI
// type-checks them); run them with tools/run_tests.sh, see README.

function sameStrings(a as Array<String>, b as Array<String>) as Boolean {
    if (a.size() != b.size()) {
        return false;
    }
    for (var i = 0; i < a.size(); i++) {
        if (!a[i].equals(b[i])) {
            return false;
        }
    }
    return true;
}

function sameNumbers(a as Array<Number>, b as Array<Number>) as Boolean {
    if (a.size() != b.size()) {
        return false;
    }
    for (var i = 0; i < a.size(); i++) {
        if (a[i] != b[i]) {
            return false;
        }
    }
    return true;
}

(:test)
function testValueText(logger as Logger) as Boolean {
    // Counts: whole under 1000, then as precise as fits
    Test.assert(sameStrings(Meridian.valueOptions(999, "."), ["999"]));
    Test.assert(sameStrings(Meridian.valueOptions(-430, "."), ["-430"]));
    Test.assert(sameStrings(Meridian.valueOptions(8432, "."), ["8432", "8.4k", "8k"]));
    Test.assert(sameStrings(Meridian.valueOptions(12345, ","), ["12,3k", "12k"]));
    // Distance in tenths
    Test.assert(Meridian.tenthsText(52, ".").equals("5.2"));
    Test.assert(Meridian.tenthsText(5, ",").equals("0,5"));
    Test.assert(Meridian.tenthsText(999, ".").equals("99.9"));
    Test.assert(Meridian.tenthsText(1234, ".").equals("123"));
    // Pressure in hundredths of an inHg
    Test.assert(Meridian.hundredthsText(2992, ".", true).equals("29.92"));
    Test.assert(Meridian.hundredthsText(2992, ".", false).equals("29.9"));
    Test.assert(Meridian.hundredthsText(3005, ",", true).equals("30,05"));
    Test.assert(Meridian.hundredthsText(3005, ".", false).equals("30.0"));
    return true;
}

(:test)
function testTimeAndDate(logger as Logger) as Boolean {
    Test.assert(Meridian.timeText(14, 5, true).equals("14:05"));
    Test.assert(Meridian.timeText(0, 7, true).equals("00:07"));
    Test.assert(Meridian.timeText(14, 5, false).equals("2:05"));
    Test.assert(Meridian.timeText(0, 0, false).equals("12:00"));
    Test.assert(Meridian.timeText(12, 30, false).equals("12:30"));
    Test.assert(Meridian.dateText(1, "Dec", System.LANGUAGE_ENG).equals("1 Dec"));
    Test.assert(Meridian.dateText(1, "12月", System.LANGUAGE_JPN).equals("12月1日"));
    Test.assert(Meridian.dateText(1, "12月", System.LANGUAGE_CHT).equals("12月1日"));
    Test.assert(Meridian.dateText(1, "12월", System.LANGUAGE_KOR).equals("12월 1일"));
    return true;
}

(:test)
function testStandIns(logger as Logger) as Boolean {
    var hr = Meridian.M_HEART_RATE;
    var bb = Meridian.M_BODY_BATTERY;
    var batt = Meridian.M_BATTERY;
    var steps = Meridian.M_STEPS;
    var kcal = Meridian.M_CALORIES;
    var im = Meridian.M_INTENSITY;
    // Watch with Body Battery: unchanged
    Test.assert(sameNumbers(Meridian.withStandIns([hr, bb, batt], true), [hr, bb, batt]));
    // Without: steps, or the next stand-in no other slot shows
    Test.assert(sameNumbers(Meridian.withStandIns([hr, bb, batt], false), [hr, steps, batt]));
    Test.assert(sameNumbers(Meridian.withStandIns([steps, bb, bb], false), [steps, kcal, im]));
    Test.assert(sameNumbers(Meridian.withStandIns([steps, bb, kcal], false), [steps, im, kcal]));
    Test.assert(sameNumbers(Meridian.withStandIns([bb, bb, bb], false), [steps, kcal, im]));
    return true;
}

// Times the line under the date window may draw in the label font
(:test)
function testIsTimeText(logger as Logger) as Boolean {
    Test.assert(Meridian.isTimeText("22:08"));
    Test.assert(Meridian.isTimeText("9:41"));
    Test.assert(!Meridian.isTimeText("15:30 Lunch"));
    Test.assert(!Meridian.isTimeText("3:30 PM"));
    Test.assert(!Meridian.isTimeText("--"));
    Test.assert(!Meridian.isTimeText(""));
    return true;
}

// Room for the line under the date window, design px, by how low its text
// reaches: between the 9 and 3 o'clock gauge rings (outer radius 60) with a
// 4 px margin each side
(:test)
function testLineRoom(logger as Logger) as Boolean {
    // Above the gauges: the widest
    Test.assert(Meridian.lineRoom(150.0) == Meridian.LINE_W_MAX);
    // Default text size on the 454 px design (ink down to y 171)
    var r1 = Meridian.lineRoom(171.0);
    logger.debug("room at 171: " + r1);
    Test.assert(near(r1, 154.0) || (r1 > 153.9 && r1 < 154.1));
    // 1.4x text sits lower: narrower, still room for a time (90 px there)
    var r2 = Meridian.lineRoom(189.4);
    logger.debug("room at 189.4: " + r2);
    Test.assert(r2 < r1 && r2 > 110.0);
    // At the gauges' center height: the 88 px between the rings, less margins
    Test.assert(Meridian.lineRoom(227.0) > 87.9 && Meridian.lineRoom(227.0) < 88.1);
    return true;
}

// Press areas in design px (k = 1): each register, the date, and the date
// area's overlap with the side registers, which the registers win
(:test)
function testPressAreas(logger as Logger) as Boolean {
    Test.assert(Meridian.pressedRegister(119, 227, 1.0) == 0);
    Test.assert(Meridian.pressedRegister(335, 227, 1.0) == 1);
    Test.assert(Meridian.pressedRegister(227, 335, 1.0) == 2);
    Test.assert(Meridian.pressedRegister(227, 227, 1.0) == -1);     // center
    Test.assert(Meridian.pressedRegister(227, 119, 1.0) == -1);     // date
    Test.assert(Meridian.inDateArea(227, 119, 1.0));
    Test.assert(!Meridian.inDateArea(227, 300, 1.0));
    // Top of the left register, inside the date area too
    Test.assert(Meridian.pressedRegister(150, 190, 1.0) == 0);
    Test.assert(Meridian.inDateArea(150, 190, 1.0));
    // Scaled to a 260 px screen
    var k = 260 / Meridian.SIZE;
    Test.assert(Meridian.pressedRegister(119 * k, 227 * k, k) == 0);
    Test.assert(Meridian.inDateArea(227 * k, 119 * k, k));
    return true;
}

// The box MIP low power redraws each second holds the whole seconds hand
// (tip, tail and the cap around the center) at every second, and stays
// small enough to redraw quickly
(:test)
function testSecondsBox(logger as Logger) as Boolean {
    var ks = [1.0, 260 / Meridian.SIZE, 218 / Meridian.SIZE] as Array<Float>;
    for (var j = 0; j < ks.size(); j++) {
        var k = ks[j];
        var c = Meridian.C * k;
        var capR = Meridian.CAP_R * k;
        var tip = (Meridian.C - Meridian.SEC_TIP) * k;
        var tail = (Meridian.SEC_TAIL - Meridian.C) * k;
        for (var s = 0; s < 60; s++) {
            var b = Meridian.secondsBox(s, k);
            var a = Math.toRadians(s * 6.0);
            var pts = [
                [c + tip * Math.sin(a), c - tip * Math.cos(a)],
                [c - tail * Math.sin(a), c + tail * Math.cos(a)],
                [c - capR, c - capR],
                [c + capR, c + capR]
            ];
            for (var i = 0; i < pts.size(); i++) {
                var p = pts[i] as Array<Float>;
                if (!(p[0] > b[0] && p[0] < b[2] && p[1] > b[1] && p[1] < b[3])) {
                    logger.debug("k " + k + " s " + s + ": point " + i + " outside " + b);
                    return false;
                }
            }
        }
    }
    // At 12 the box is a narrow strip, cap-wide: 18 px plus the margins
    var b0 = Meridian.secondsBox(0, 1.0);
    logger.debug("box at 0 s: " + b0);
    Test.assert(b0[2] - b0[0] <= 26);
    Test.assert(b0[1] < 27 && b0[3] > 275);
    return true;
}

// The on-watch Customize menu: every list has a label per value, the
// gauges offer every metric, and an unset property shows the face's
// default (check_resources.py compares the lists with settings.xml)
(:test)
function testSettingsMenuLists(logger as Logger) as Boolean {
    var keys = ["AccentColor", "GaugeColor", "GaugeLeft", "GaugeRight", "GaugeBottom", "DateSlot", "ZoneOffset"] as Array<String>;
    for (var i = 0; i < keys.size(); i++) {
        var c = MeridianSettings.choices(keys[i]);
        if (c[0].size() != c[1].size() || c[0].size() == 0) {
            logger.debug(keys[i] + ": " + c[0].size() + " values, " + c[1].size() + " labels");
            return false;
        }
    }
    Test.assert(MeridianSettings.choices("GaugeLeft")[0].size() == Meridian.METRIC_COUNT);
    Test.assert(MeridianSettings.choices("DateSlot")[0].size() == Meridian.DATE_SLOT_COUNT);
    Test.assert(MeridianSettings.choices("AccentColor")[0].size() == 8);
    Test.assert(MeridianSettings.choices("GaugeColor")[0].size() == Meridian.GAUGE_COLOR_COUNT);
    Test.assert(MeridianSettings.defaultValue("GaugeColor") == Meridian.G_METRIC);
    Test.assert(MeridianSettings.defaultValue("GaugeLeft") == 0);
    Test.assert(MeridianSettings.defaultValue("GaugeRight") == 1);
    Test.assert(MeridianSettings.defaultValue("GaugeBottom") == 2);
    Test.assert(MeridianSettings.defaultValue("ZoneOffset") == 0);
    // UTC is in the offsets, so an unset ZoneOffset has a choice to show
    Test.assert((MeridianSettings.ZONE_OFFSETS as Array<Number>).indexOf(0) >= 0);
    return true;
}

(:test)
function testUtcText(logger as Logger) as Boolean {
    Test.assert(Meridian.utcText(0).equals("UTC"));
    Test.assert(Meridian.utcText(480).equals("UTC+8"));
    Test.assert(Meridian.utcText(-210).equals("UTC-3:30"));
    Test.assert(Meridian.utcText(345).equals("UTC+5:45"));
    Test.assert(Meridian.utcText(-720).equals("UTC-12"));
    return true;
}

(:test)
function testTrimText(logger as Logger) as Boolean {
    Test.assert(Meridian.trimText("  Lunch ").equals("Lunch"));
    Test.assert(Meridian.trimText("\t10:00 Standup\n").equals("10:00 Standup"));
    Test.assert(Meridian.trimText("a b").equals("a b"));
    Test.assert(Meridian.trimText("   ").equals(""));
    Test.assert(Meridian.trimText("").equals(""));
    return true;
}

(:test)
function testKText(logger as Logger) as Boolean {
    Test.assert(Meridian.kText(12345, true, ".").equals("12.3k"));
    Test.assert(Meridian.kText(12399, true, ".").equals("12.3k"));    // truncated
    Test.assert(Meridian.kText(12345, false, ".").equals("12k"));
    Test.assert(Meridian.kText(8432, true, ",").equals("8,4k"));
    Test.assert(Meridian.kText(123456, true, ".").equals("123k"));
    return true;
}

(:test)
function testScripts(logger as Logger) as Boolean {
    // Roboto: Latin, Vietnamese, Cyrillic and General Punctuation
    Test.assert(Meridian.isRobotoText("Mom’s birthday"));
    Test.assert(Meridian.isRobotoText("Standup – team…"));
    Test.assert(Meridian.isRobotoText("Tiếng Việt"));
    Test.assert(Meridian.isRobotoText("Привет"));
    Test.assert(!Meridian.isRobotoText("会議"));
    Test.assert(!Meridian.isRobotoText("שלום"));
    // CJK: every character
    Test.assert(Meridian.isCjkText("会議"));
    Test.assert(Meridian.isCjkText("회의"));
    Test.assert(!Meridian.isCjkText("会議 3F"));
    Test.assert(!Meridian.isCjkText(""));
    return true;
}

(:test)
function testClampScale(logger as Logger) as Boolean {
    Test.assert(Meridian.clampScale(0.5) == Meridian.SCALE_MIN);
    Test.assert(Meridian.clampScale(2.0) == Meridian.SCALE_MAX);
    Test.assert(Meridian.clampScale(1.1) == 1.1);
    return true;
}

(:test)
function testMetricTables(logger as Logger) as Boolean {
    var n = Meridian.METRIC_COUNT;
    Test.assert(Meridian.COMPLICATIONS.size() == n);
    Test.assert(Meridian.SLOT_X.size() == 3 && Meridian.SLOT_Y.size() == 3);
    Test.assert(Meridian.SLOT_KEYS.size() == 3 && Meridian.SLOT_DEFAULTS.size() == 3);
    var sizes = new MeridianView().tableSizes();
    for (var i = 0; i < 4; i++) {
        logger.debug("per-metric table " + i + ": " + sizes[i]);
        Test.assert(sizes[i] == n);
    }
    // Accent setting has 8 entries; AMOLED and MIP tables must match it
    Test.assert(sizes[4] == 8 && sizes[5] == 8);
    // MeridianData's _stale keeps one bit per metric in a 32-bit Number
    Test.assert(n <= 31);
    return true;
}

function near(a as Float, b as Float) as Boolean {
    var d = a - b;
    return d > -0.005 && d < 0.005;
}

// Each metric at the middle of its gauge, in metric and statute units
(:test)
function testGaugeFractions(logger as Logger) as Boolean {
    var d = new MeridianData();
    var mid = [
        [Meridian.M_HEART_RATE, 120], [Meridian.M_BODY_BATTERY, 50], [Meridian.M_BATTERY, 50],
        [Meridian.M_STRESS, 50], [Meridian.M_CALORIES, 1500], [Meridian.M_PULSE_OX, 85],
        [Meridian.M_RESPIRATION, 15], [Meridian.M_SLEEP, 50], [Meridian.M_DISTANCE, 50],
        [Meridian.M_ACTIVE_CAL, 500], [Meridian.M_ALTITUDE, 1500], [Meridian.M_PRESSURE, 1000],
        [Meridian.M_TEMPERATURE, 10], [Meridian.M_VO2MAX, 45], [Meridian.M_RECOVERY, 48],
        [Meridian.M_SOLAR, 50]
    ] as Array<[Number, Number]>;
    for (var i = 0; i < mid.size(); i++) {
        var m = mid[i][0];
        d.setForTest(m, mid[i][1], null, false);
        logger.debug("metric " + m + ": " + d.fraction(m));
        Test.assert(near(d.fraction(m), 0.5));
    }
    // Statute: 3.0 mi, 5000 ft, 29.53 inHg, 50 °F
    d.setForTest(Meridian.M_DISTANCE, 30, null, true);
    Test.assert(near(d.fraction(Meridian.M_DISTANCE), 0.5));
    d.setForTest(Meridian.M_ALTITUDE, 5000, null, true);
    Test.assert(near(d.fraction(Meridian.M_ALTITUDE), 0.5));
    d.setForTest(Meridian.M_PRESSURE, 2953, null, true);
    Test.assert(near(d.fraction(Meridian.M_PRESSURE), 0.5));
    d.setForTest(Meridian.M_TEMPERATURE, 50, null, true);
    Test.assert(near(d.fraction(Meridian.M_TEMPERATURE), 0.5));
    // Goal metrics fill towards the goal; no goal or no reading: empty
    d.setForTest(Meridian.M_STEPS, 5000, 10000, false);
    Test.assert(near(d.fraction(Meridian.M_STEPS), 0.5));
    d.setForTest(Meridian.M_STEPS, 5000, null, false);
    Test.assert(d.fraction(Meridian.M_STEPS) == 0.0);
    d.setForTest(Meridian.M_FLOORS, 5, 0, false);
    Test.assert(d.fraction(Meridian.M_FLOORS) == 0.0);
    d.setForTest(Meridian.M_HEART_RATE, null, null, false);
    Test.assert(d.fraction(Meridian.M_HEART_RATE) == 0.0);
    return true;
}

(:test)
function testCalories(logger as Logger) as Boolean {
    var d = new MeridianData();
    // Mifflin-St Jeor: 10 x kg + 6.25 x cm - 5 x age, +5 men, -161 women
    Test.assert(d.restingKcal(70000, 175, 30, UserProfile.GENDER_MALE) == 1649);
    Test.assert(d.restingKcal(60000, 165, 40, UserProfile.GENDER_FEMALE) == 1270);
    Test.assert(d.restingKcal(70000, 175, 30, null) == 1566);
    // Total minus the resting share so far; never below 0
    Test.assert(d.activeKcal(2000, 1440, 720) == 1280);
    Test.assert(d.activeKcal(2000, 1440, 0) == 2000);
    Test.assert(d.activeKcal(500, 1440, 720) == 0);
    return true;
}

(:test)
function testRecoveryHours(logger as Logger) as Boolean {
    var d = new MeridianData();
    Test.assert(d.recoveryHours(0) == 0);
    Test.assert(d.recoveryHours(1) == 1);
    Test.assert(d.recoveryHours(60) == 1);
    Test.assert(d.recoveryHours(61) == 2);
    Test.assert(d.recoveryHours(96 * 60) == 96);
    return true;
}

// Garmin's watch face editor: one color per accent, and the styles map to
// the seconds hand and status icons (check_resources.py compares the
// colors and style ids with watchface.xml)
(:test)
function testEditorMapping(logger as Logger) as Boolean {
    Test.assert(MeridianEditor.COLORS.size() == MeridianSettings.accentNames().size());
    Test.assert(MeridianEditor.styleOf(null) == -1);
    Test.assert(MeridianEditor.styleOf(0) == -1);
    Test.assert(MeridianEditor.styleOf(5) == -1);
    Test.assert(MeridianEditor.showsSeconds(MeridianEditor.STYLE_SECONDS_ICONS));
    Test.assert(MeridianEditor.showsIcons(MeridianEditor.STYLE_SECONDS_ICONS));
    Test.assert(MeridianEditor.showsSeconds(MeridianEditor.STYLE_SECONDS));
    Test.assert(!MeridianEditor.showsIcons(MeridianEditor.STYLE_SECONDS));
    Test.assert(!MeridianEditor.showsSeconds(MeridianEditor.STYLE_ICONS));
    Test.assert(MeridianEditor.showsIcons(MeridianEditor.STYLE_ICONS));
    Test.assert(!MeridianEditor.showsSeconds(MeridianEditor.STYLE_HANDS_ONLY));
    Test.assert(!MeridianEditor.showsIcons(MeridianEditor.STYLE_HANDS_ONLY));
    Test.assert(MeridianEditor.accentIndex(null) == -1);
    return true;
}

(:test)
function testGaugeColor(logger as Logger) as Boolean {
    var metric = 0x6DB5E3;
    var accent = 0xD4B37A;
    var ivory = 0xEDE6D6;
    Test.assert(Meridian.gaugeColor(Meridian.G_METRIC, metric, accent, ivory) == metric);
    Test.assert(Meridian.gaugeColor(Meridian.G_ACCENT, metric, accent, ivory) == accent);
    Test.assert(Meridian.gaugeColor(Meridian.G_IVORY, metric, accent, ivory) == ivory);
    // The list values are the setting's: never renumbered
    Test.assert(Meridian.G_METRIC == 0 && Meridian.G_ACCENT == 1 && Meridian.G_IVORY == 2);
    return true;
}
