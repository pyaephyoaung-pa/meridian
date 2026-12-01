import Toybox.Lang;
import Toybox.Test;

// Unit tests: pure helpers and the per-metric tables. Built only with
// --unit-test (CI type-checks them); run them in the simulator, see README.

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
    // _stale keeps one bit per metric in a 32-bit Number
    Test.assert(n <= 31);
    return true;
}
