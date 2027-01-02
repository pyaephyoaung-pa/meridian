import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;
import Toybox.UserProfile;

// Unit tests: pure helpers (text, values, press areas, Body Battery
// stand-ins, the seconds hand's redraw box, the second time zone's
// daylight saving, the next sun time, labels, hour numerals), the per-metric and city
// tables and MeridianData's arithmetic (gauge fractions, calories,
// recovery). Built only with --unit-test (CI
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
    Test.assert(r1 > 153.9 && r1 < 154.1);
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
    var keys = ["AccentColor", "GaugeColor", "HourMarks", "GaugeLeft", "GaugeRight", "GaugeBottom", "DateSlot",
                "ZoneCity", "ZoneOffset"] as Array<String>;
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
    Test.assert(MeridianSettings.choices("HourMarks")[0].size() == Meridian.HOUR_MARKS_COUNT);
    Test.assert(MeridianSettings.defaultValue("HourMarks") == Meridian.H_BARS);
    Test.assert(MeridianSettings.defaultValue("GaugeLeft") == 0);
    Test.assert(MeridianSettings.defaultValue("GaugeRight") == 1);
    Test.assert(MeridianSettings.defaultValue("GaugeBottom") == 2);
    Test.assert(MeridianSettings.defaultValue("ZoneOffset") == 0);
    // The fixed offset, then one entry per city (setting value i + 1 is city i)
    Test.assert(MeridianSettings.choices("ZoneCity")[0].size() == Meridian.CITY_CODES.size() + 1);
    Test.assert(MeridianSettings.defaultValue("ZoneCity") == 0);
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

// The KCAL gauge fills towards the CalorieGoal setting: 3000 kcal unless
// changed, kept in range, and the on-watch menu's list of goals
(:test)
function testCalorieGoal(logger as Logger) as Boolean {
    var key = MeridianSettings.CALORIE_GOAL;
    var stored = Application.Properties.getValue(key);
    var d = new MeridianData();
    Test.assert(d.calorieGoal == 3000);
    d.calorieGoal = 2000;
    d.setForTest(Meridian.M_CALORIES, 1000, null, false);
    Test.assert(near(d.fraction(Meridian.M_CALORIES), 0.5));
    d.calorieGoal = 0;
    Test.assert(d.fraction(Meridian.M_CALORIES) == 0.0);
    // The setting as the face reads it
    Application.Properties.setValue(key, 2500);
    var typed = Meridian.calorieGoal();
    // The menu: 1000 .. 6000 kcal in steps of 100, a typed goal shown as it
    // is and focused on the nearest choice
    var goals = MeridianSettings.choices(key)[0];
    Application.Properties.setValue(key, 2150);
    MeridianSettings.discard();
    var label = MeridianSettings.currentLabel(key) as String;
    var index = MeridianSettings.currentIndex(key);
    var choice = MeridianSettings.choiceLabel(key, index) as String;
    Application.Properties.setValue(key, (stored instanceof Number) ? stored : Meridian.CALORIE_GOAL_DEFAULT);
    Test.assert(typed == 2500);
    Test.assert(Meridian.calorieGoalOf(2500.6) == 2500);
    Test.assert(Meridian.calorieGoalOf(10) == Meridian.CALORIE_GOAL_MIN);
    Test.assert(Meridian.calorieGoalOf(99999) == Meridian.CALORIE_GOAL_MAX);
    Test.assert(Meridian.calorieGoalOf(null) == Meridian.CALORIE_GOAL_DEFAULT);
    Test.assert(Meridian.calorieGoalOf("2500") == Meridian.CALORIE_GOAL_DEFAULT);
    Test.assert(goals.size() == 51);
    Test.assert(goals[0] == 1000 && goals[goals.size() - 1] == 6000);
    Test.assert(goals.indexOf(Meridian.CALORIE_GOAL_DEFAULT) >= 0);
    Test.assert(MeridianSettings.defaultValue(key) == Meridian.CALORIE_GOAL_DEFAULT);
    Test.assert(label.equals("2150 kcal"));
    Test.assert(goals[index] == 2200);
    Test.assert(choice.equals("2200 kcal"));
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
    return true;
}

// Only in the builds with the editor code: accentIndex is annotated :editor
(:test, :editor)
function testEditorAccent(logger as Logger) as Boolean {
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

// Which hours get a numeral, which are turned around, the watchmakers'
// IIII, and the numerals' strokes: symmetric about the center, within
// ROMAN_H, at most 38.5 px wide (VIII, between two minute ticks), I a
// bar and V and X two strokes
(:test)
function testRomanNumerals(logger as Logger) as Boolean {
    for (var h = 0; h < 12; h++) {
        var want = [0, (h % 6 == 0) ? 1 : 0, (h % 3 == 0) ? 1 : 0, 1, 0] as Array<Number>;
        for (var mode = 0; mode < Meridian.HOUR_MARKS_COUNT; mode++) {
            if (Meridian.isRomanHour(mode, h) != (want[mode] == 1)) {
                logger.debug("mode " + mode + " hour " + h);
                return false;
            }
        }
    }
    Test.assert(Meridian.HOUR_MARKS_COUNT == 5);
    Test.assert(Meridian.H_BARS == 0 && Meridian.H_ROMAN_2 == 1 && Meridian.H_ROMAN_4 == 2
        && Meridian.H_ROMAN_12 == 3 && Meridian.H_ARABIC == 4);
    Test.assert(Meridian.ROMAN.size() == 12);
    Test.assert((Meridian.ROMAN[4] as String).equals("IIII"));
    Test.assert((Meridian.ROMAN[0] as String).equals("XII"));
    Test.assert(!Meridian.isRomanTurned(3) && Meridian.isRomanTurned(4) && Meridian.isRomanTurned(6)
        && Meridian.isRomanTurned(8) && !Meridian.isRomanTurned(9) && !Meridian.isRomanTurned(0));

    var hh = Meridian.ROMAN_H / 2;
    for (var h = 0; h < 12; h++) {
        var text = Meridian.ROMAN[h] as String;
        var quads = Meridian.romanQuads(text);
        var strokes = 0;
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            strokes += (chars[i] == 'I') ? 1 : 2;
        }
        Test.assert(quads.size() == strokes);
        var minX = 1000.0;
        var maxX = -1000.0;
        for (var q = 0; q < quads.size(); q++) {
            var quad = quads[q];
            Test.assert(quad.size() == 8);
            for (var i = 0; i < 4; i++) {
                var x = quad[2 * i];
                var y = quad[2 * i + 1];
                minX = (x < minX) ? x : minX;
                maxX = (x > maxX) ? x : maxX;
                if (y < -hh - 0.001 || y > hh + 0.001) {
                    logger.debug(text + " y " + y);
                    return false;
                }
            }
        }
        if ((minX + maxX).abs() > 0.001 || maxX - minX > 38.501) {
            logger.debug(text + " x " + minX + ".." + maxX);
            return false;
        }
    }
    var viii = Meridian.romanQuads("VIII");
    Test.assert((viii[viii.size() - 1][2] - viii[0][0] - 38.5).abs() < 0.001);
    // On the track, half of VIII stays clear of the next minute tick, 6°
    // away, where it is nearest the numeral's center line: its inner end
    // (drawDial: r 211, pen 1.4)
    var tick = 211.0 * Math.sin(Math.toRadians(6.0)) - 0.7;
    Test.assert(tick - 19.25 > 2.0);
    return true;
}

// Hour numbers: each box's outer edge along the radius is at ARABIC_OUT
(:test)
function testArabicRadius(logger as Logger) as Boolean {
    var out = Meridian.ARABIC_OUT;
    Test.assert((Meridian.arabicRadius(20.0, 13.0, 0) - (out - 13.0)).abs() < 0.001);
    Test.assert((Meridian.arabicRadius(20.0, 13.0, 6) - (out - 13.0)).abs() < 0.001);
    Test.assert((Meridian.arabicRadius(10.0, 13.0, 3) - (out - 10.0)).abs() < 0.001);
    Test.assert((Meridian.arabicRadius(10.0, 13.0, 9) - (out - 10.0)).abs() < 0.001);
    var r10 = out - 20.0 * Math.sin(Math.toRadians(300.0)).abs() - 13.0 * 0.5;
    Test.assert((Meridian.arabicRadius(20.0, 13.0, 10) - r10).abs() < 0.001);
    // A wider box sits further in
    Test.assert(Meridian.arabicRadius(20.0, 13.0, 11) < Meridian.arabicRadius(10.0, 13.0, 1));
    return true;
}

// Minutes since 1970 (UTC) of a date and time, for the DST tests
function utcMinutes(y as Number, m as Number, d as Number, h as Number, min as Number) as Number {
    return Meridian.daysFromCivil(y, m, d) * 1440 + h * 60 + min;
}

(:test)
function testCivilDays(logger as Logger) as Boolean {
    Test.assert(Meridian.daysFromCivil(1970, 1, 1) == 0);
    Test.assert(Meridian.daysFromCivil(1969, 12, 31) == -1);
    Test.assert(Meridian.daysFromCivil(2000, 3, 1) == 11017);
    Test.assert(Meridian.daysFromCivil(2026, 12, 14) == 20801);
    Test.assert(Meridian.weekday(0) == 4);                                      // Thursday
    Test.assert(Meridian.weekday(-1) == 3);
    Test.assert(Meridian.weekday(Meridian.daysFromCivil(2026, 12, 14)) == 1);   // Monday
    // 2026: US DST from March 8, EU's to October 25, Egypt's from April 24
    Test.assert(Meridian.onOrAfter(2026, 3, 8, 0) == Meridian.daysFromCivil(2026, 3, 8));
    Test.assert(Meridian.onOrAfter(2026, 11, 1, 0) == Meridian.daysFromCivil(2026, 11, 1));
    Test.assert(Meridian.lastOf(2026, 3, 0) == Meridian.daysFromCivil(2026, 3, 29));
    Test.assert(Meridian.lastOf(2026, 10, 0) == Meridian.daysFromCivil(2026, 10, 25));
    Test.assert(Meridian.lastOf(2026, 4, 5) == Meridian.daysFromCivil(2026, 4, 24));
    Test.assert(Meridian.lastOf(2026, 10, 4) == Meridian.daysFromCivil(2026, 10, 29));
    Test.assert(Meridian.lastOf(2026, 12, 4) == Meridian.daysFromCivil(2026, 12, 31));
    return true;
}

// Each rule a minute before and at its 2026 changes (UTC), as in the IANA
// time zone database (2026f)
(:test)
function testDstRules(logger as Logger) as Boolean {
    // [city code, start (UTC), end (UTC)]. North and south alike: standard
    // time just before the start, daylight time from it and just before
    // the end, standard time from the end.
    var cases = [
        ["NYC", [2026, 3, 8, 7, 0], [2026, 11, 1, 6, 0]],
        ["LAX", [2026, 3, 8, 10, 0], [2026, 11, 1, 9, 0]],
        ["LON", [2026, 3, 29, 1, 0], [2026, 10, 25, 1, 0]],
        ["ATH", [2026, 3, 29, 1, 0], [2026, 10, 25, 1, 0]],
        ["CAI", [2026, 4, 23, 22, 0], [2026, 10, 29, 21, 0]],
        ["SYD", [2026, 10, 3, 16, 0], [2026, 4, 4, 16, 0]],
        ["ADL", [2026, 10, 3, 16, 30], [2026, 4, 4, 16, 30]],
        ["AKL", [2026, 9, 26, 14, 0], [2026, 4, 4, 14, 0]],
        ["SCL", [2026, 9, 6, 4, 0], [2026, 4, 5, 3, 0]]
    ];
    for (var i = 0; i < cases.size(); i++) {
        var c = cases[i] as Array;
        var city = (Meridian.CITY_CODES as Array<String>).indexOf(c[0] as String);
        var std = Meridian.CITY_STD[city] as Number;
        var a = c[1] as Array<Number>;
        var b = c[2] as Array<Number>;
        var on = utcMinutes(a[0], a[1], a[2], a[3], a[4]);
        var off = utcMinutes(b[0], b[1], b[2], b[3], b[4]);
        var got = [Meridian.cityOffset(city, on - 1, 2026), Meridian.cityOffset(city, on, 2026),
                   Meridian.cityOffset(city, off - 1, 2026), Meridian.cityOffset(city, off, 2026)];
        var want = [std, std + 60, std + 60, std];
        if (!sameNumbers(got as Array<Number>, want as Array<Number>)) {
            logger.debug((c[0] as String) + ": " + got.toString() + ", expected " + want.toString());
            return false;
        }
    }
    // Southern summer across New Year: Sydney on daylight time on both sides
    var syd = (Meridian.CITY_CODES as Array<String>).indexOf("SYD");
    Test.assert(Meridian.cityOffset(syd, utcMinutes(2026, 12, 31, 23, 0), 2026) == 660);
    Test.assert(Meridian.cityOffset(syd, utcMinutes(2027, 1, 1, 1, 0), 2027) == 660);
    // No daylight saving: the standard offset all year
    var rgn = (Meridian.CITY_CODES as Array<String>).indexOf("RGN");
    Test.assert(Meridian.cityOffset(rgn, utcMinutes(2026, 7, 1, 0, 0), 2026) == 390);
    var mex = (Meridian.CITY_CODES as Array<String>).indexOf("MEX");
    Test.assert(Meridian.cityOffset(mex, utcMinutes(2026, 7, 1, 0, 0), 2026) == -360);
    return true;
}

(:test)
function testCityTables(logger as Logger) as Boolean {
    var n = Meridian.CITY_CODES.size();
    Test.assert(Meridian.CITY_STD.size() == n && Meridian.CITY_DST.size() == n);
    for (var i = 0; i < n; i++) {
        var code = Meridian.CITY_CODES[i] as String;
        // Shown as the zone's name: at most 5 characters, capitals
        Test.assert(code.length() >= 1 && code.length() <= 5 && code.equals(code.toUpper()));
        var rule = Meridian.CITY_DST[i] as Number;
        Test.assert(rule >= Meridian.DST_NONE && rule <= Meridian.DST_EGYPT);
        // Every standard offset is one the ZoneOffset list offers
        if ((MeridianSettings.ZONE_OFFSETS as Array<Number>).indexOf(Meridian.CITY_STD[i] as Number) < 0) {
            logger.debug(code + ": offset " + Meridian.CITY_STD[i] + " not in ZONE_OFFSETS");
            return false;
        }
    }
    return true;
}

(:test)
function testSunEvent(logger as Logger) as Boolean {
    var rise = 6 * 3600;
    var set = 18 * 3600;
    Test.assert(Meridian.sunEvent(5 * 3600, rise, set) == Meridian.SUN_RISE);
    Test.assert(Meridian.sunEvent(rise, rise, set) == Meridian.SUN_RISE);         // its own minute
    Test.assert(Meridian.sunEvent(rise + 60, rise, set) == Meridian.SUN_SET);
    Test.assert(Meridian.sunEvent(set - 60, rise, set) == Meridian.SUN_SET);
    Test.assert(Meridian.sunEvent(set + 60, rise, set) == Meridian.SUN_RISE);     // tomorrow's
    Test.assert(Meridian.sunEvent(23 * 3600, rise, set) == Meridian.SUN_RISE);
    // Far north in summer: sunset after midnight, at 0:30, before a 3:00 sunrise
    Test.assert(Meridian.sunEvent(23 * 3600, 3 * 3600, 1800) == Meridian.SUN_SET);
    Test.assert(Meridian.sunEvent(3600, 3 * 3600, 1800) == Meridian.SUN_RISE);
    // Unknown times
    Test.assert(Meridian.sunEvent(12 * 3600, null, null) == Meridian.SUN_NONE);
    Test.assert(Meridian.sunEvent(12 * 3600, rise, null) == Meridian.SUN_RISE);
    Test.assert(Meridian.sunEvent(12 * 3600, null, set) == Meridian.SUN_SET);
    // The list values are the setting's: never renumbered
    Test.assert(Meridian.D_SUN == 4 && Meridian.DATE_SLOT_COUNT == 5);
    return true;
}

(:test)
function testRegisterLabel(logger as Logger) as Boolean {
    Test.assert(Meridian.registerLabel(true, false, "BPM", "LOW").equals("BPM"));
    Test.assert(Meridian.registerLabel(false, false, "BPM", "LOW").equals(""));
    // A low battery is spelled out even with labels off
    Test.assert(Meridian.registerLabel(true, true, "BATTERY", "LOW").equals("LOW"));
    Test.assert(Meridian.registerLabel(false, true, "BATTERY", "LOW").equals("LOW"));
    return true;
}

// Customize menu: choices wait for Save
(:test)
function testSettingsDraft(logger as Logger) as Boolean {
    var key = "HourMarks";
    var before = MeridianSettings.currentIndex(key);
    var stored = Application.Properties.getValue(key);
    var other = (before == 0) ? 1 : 0;
    MeridianSettings.discard();
    Test.assert(!MeridianSettings.hasChanges());
    MeridianSettings.choose(key, other);
    var shown = MeridianSettings.currentIndex(key);
    var changed = MeridianSettings.hasChanges();
    var during = Application.Properties.getValue(key);
    // Picking the saved value again leaves nothing to save
    if (stored instanceof Number) {
        MeridianSettings.choose(key, stored);
        Test.assert(!MeridianSettings.hasChanges());
        MeridianSettings.choose(key, other);
    }
    MeridianSettings.discard();
    Test.assert(shown == other);
    Test.assert(changed);
    Test.assert(("" + during).equals("" + stored));
    Test.assert(MeridianSettings.currentIndex(key) == before);
    return true;
}

// Saved choices reach the next start even if it reads old properties,
// and only that one: a later change in the phone app stays
(:test)
function testSettingsSave(logger as Logger) as Boolean {
    var key = "HourMarks";
    var before = MeridianSettings.currentIndex(key);
    var other = (before == 0) ? 1 : 0;
    MeridianSettings.discard();
    MeridianSettings.choose(key, other);
    MeridianSettings.save();
    var applied = MeridianSettings.currentIndex(key);
    var pending = MeridianSettings.hasChanges();
    Application.Properties.setValue(key, before);    // what a too early start reads
    MeridianSettings.syncAtStart();
    var started = MeridianSettings.currentIndex(key);
    Application.Properties.setValue(key, before);    // changed in the phone app
    MeridianSettings.syncAtStart();
    var later = MeridianSettings.currentIndex(key);
    // Saved twice in one visit: both reach the next start
    var date = MeridianSettings.currentIndex("DateSlot");
    var otherDate = (date == 0) ? 1 : 0;
    MeridianSettings.choose(key, other);
    MeridianSettings.save();
    MeridianSettings.choose("DateSlot", otherDate);
    MeridianSettings.save();
    Application.Properties.setValue(key, before);
    Application.Properties.setValue("DateSlot", date);
    MeridianSettings.syncAtStart();
    var both = MeridianSettings.currentIndex(key) == other
        && MeridianSettings.currentIndex("DateSlot") == otherDate;
    // Changed in the phone app before the next start: the phone's stays
    MeridianSettings.choose(key, before);
    MeridianSettings.save();
    Application.Properties.setValue(key, other);
    (Application.getApp() as MeridianApp).onSettingsChanged();
    MeridianSettings.syncAtStart();
    var phone = MeridianSettings.currentIndex(key);
    Application.Properties.setValue(key, before);
    Application.Properties.setValue("DateSlot", date);
    Test.assert(both);
    Test.assert(phone == other);
    Test.assert(applied == other);
    Test.assert(!pending);
    Test.assert(started == other);
    Test.assert(later == before);
    return true;
}

// The hint to swipe back shows only on the face that the watch face list
// started, once the Customize menu over it has opened
(:test)
function testBehindMenu(logger as Logger) as Boolean {
    var app = Application.getApp() as MeridianApp;
    app.onStart({ :launchedFromWatchFaceSettingsEditor => true });
    var before = app.isBehindMenu();
    app.getSettingsView();
    var fromList = app.isBehindMenu();
    app.onStart(null);
    Test.assert(!before);
    Test.assert(fromList);
    Test.assert(!app.isBehindMenu());
    return true;
}

// The editor's gauges: a complication gives its metric, and only choices
// that changed on the watch replace the phone app's
(:test)
function testEditorGauges(logger as Logger) as Boolean {
    Test.assert(MeridianEditor.metricOf(null) == -1);
    Test.assert(MeridianEditor.metricOf(Complications.COMPLICATION_TYPE_DATE) == -1);
    Test.assert(MeridianEditor.metricOf(Complications.COMPLICATION_TYPE_CALORIES) == Meridian.M_CALORIES);
    Test.assert(MeridianEditor.metricOf(42 as Complications.Type) == Meridian.M_SLEEP);
    Test.assert(MeridianEditor.metricOf(Complications.COMPLICATION_TYPE_SOLAR_INPUT) == Meridian.M_SOLAR);

    var none = [-1, -1, -1, -1, -1];
    var now = [2, 1, 0, 1, 2];
    // First start, and the first after an update from accent and style only
    Test.assert(sameNumbers(MeridianEditor.changes([], MeridianEditor.DEFAULTS), none));
    Test.assert(sameNumbers(MeridianEditor.changes([2, 1], now), none));
    // The editor gives no gauges until it is first opened: its defaults
    // then don't replace the gauges chosen in Customize or the phone app,
    // but a pick does
    Test.assert(sameNumbers(MeridianEditor.changes([2, 1, -1, -1, -1], now), none));
    Test.assert(sameNumbers(MeridianEditor.changes([2, 1, -1, -1, -1], [2, 1, 0, 4, 2]), [-1, -1, -1, 4, -1]));
    // Browsing away from the editor's last choice and back picks it again;
    // settings not browsed in this visit are left alone
    var browsed = MeridianEditor.picked(none, [-1, -1, 5, -1, -1], [2, 1, 5, 1, 2]);
    Test.assert(sameNumbers(browsed, [-1, -1, 5, -1, -1]));
    Test.assert(sameNumbers(MeridianEditor.picked(browsed, none, [2, 1, 0, 1, 2]), [-1, -1, 0, -1, -1]));
    Test.assert(sameNumbers(MeridianEditor.picked(none, none, now), none));
    Test.assert(sameNumbers(MeridianEditor.changes([0, 1], now), [2, -1, -1, -1, -1]));
    // One gauge edited: the others keep the phone app's metric
    Test.assert(sameNumbers(MeridianEditor.changes(now, [2, 1, 4, 1, 2]), [-1, -1, 4, -1, -1]));
    // The editor opened or saved with nothing picked: nothing is copied
    Test.assert(sameNumbers(MeridianEditor.changes(now, now), none));
    // Nothing given: the last choice is remembered
    Test.assert(sameNumbers(MeridianEditor.seen(now, [3, 1, -1, 1, 2]), [3, 1, 0, 1, 2]));
    Test.assert(sameNumbers(MeridianEditor.seen([2, 1], now), now));
    return true;
}

// A choice browsed in the editor shows on the face without being stored:
// dropped when the editor is left without applying
(:test)
function testEditorPreview(logger as Logger) as Boolean {
    var key = Meridian.SLOT_KEYS[0] as String;
    var stored = Application.Properties.getValue(key);
    var saved = Meridian.settingMetric(0);
    var other = (saved == Meridian.M_STEPS) ? Meridian.M_CALORIES : Meridian.M_STEPS;
    Test.assert(MeridianEditor.previewed(MeridianEditor.ACCENT) == -1);
    MeridianEditor._preview = [-1, -1, other, -1, -1] as Array<Number>;
    var shown = Meridian.settingMetric(0);
    var untouched = Meridian.settingMetric(1);
    var after = Application.Properties.getValue(key);
    MeridianEditor._preview = null;
    Test.assert(shown == other);
    Test.assert(untouched == Meridian.settingMetric(1));
    Test.assert(("" + after).equals("" + stored));
    Test.assert(Meridian.settingMetric(0) == saved);
    return true;
}

// The calorie goal's keypad: what the keys do to the number, and which key
// a tap hits
(:test)
function testGoalKeypad(logger as Logger) as Boolean {
    var e = new MeridianGoalEntry(3000);
    Test.assert(e.value == 3000 && e.isValid());
    // The first digit replaces the current goal
    e.type(2);
    Test.assert(e.value == 2 && !e.isValid());
    e.type(1);
    e.type(5);
    e.type(0);
    Test.assert(e.value == 2150 && e.isValid());
    // A fifth digit does nothing
    e.type(7);
    Test.assert(e.value == 2150);
    e.delete();
    Test.assert(e.value == 215 && !e.isValid());
    // Delete first edits the current goal
    e = new MeridianGoalEntry(3000);
    e.delete();
    e.type(5);
    Test.assert(e.value == 3005);
    for (var i = 0; i < 5; i++) {
        e.delete();
    }
    Test.assert(e.value == 0 && e.text().equals("_"));
    e.type(0);
    e.type(6);
    e.type(0);
    e.type(0);
    e.type(1);
    Test.assert(e.value == 6001 && !e.isValid());
    // Every key is hit at its center, on the smallest and a large screen
    var sizes = [218, 454] as Array<Number>;
    var digits = [1, 2, 3, 4, 5, 6, 7, 8, 9, null, 0, null] as Array<Number?>;
    for (var s = 0; s < sizes.size(); s++) {
        var w = sizes[s];
        for (var k = 0; k < MeridianKeypad.KEY_COUNT; k++) {
            Test.assert(MeridianKeypad.keyAt(MeridianKeypad.centerX(k, w), MeridianKeypad.centerY(k, w), w, w) == k);
            Test.assert(MeridianKeypad.digitOf(k) == digits[k]);
        }
        Test.assert(MeridianKeypad.keyAt(w / 2, w / 10, w, w) == null);
        Test.assert(MeridianKeypad.keyAt(w / 2, w - 1, w, w) == 10);
    }
    return true;
}
