import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// On-watch settings: press and hold the face (or hold UP on watches
// without a touchscreen) and choose Customize. The menu offers the same
// choices as the Connect IQ app (resources/settings/settings.xml) and
// writes the same properties, so both stay in step. Choices are kept in
// memory until Save, the menu's first item, is chosen; leaving without it
// drops them (the next menu starts afresh). It isn't called Apply: the
// watch's own list, one level up, has an Apply that sets the watch face.
// The second time zone name needs typing, so it stays in the phone app.
// The calorie goal is a number in the phone app (any whole number in
// range); here it is a list of them in steps of Meridian.CALORIE_GOAL_STEP,
// with an item above it that opens the watch's keyboard for any other.
//
// Watches with Garmin's watch face editor (MeridianEditor.mc) run the menu
// in an app of its own, with the face under it. Closing the menu leaves
// that face on screen, and the app can't close it: on a Venu 4, System.exit
// does nothing and a second popView isn't allowed. One more swipe right
// goes back to the watch's list, so the face says so (MeridianView).
// Offering no menu is worse: these watches show Customize all the same.
//
// tools/check_resources.py checks the lists below against settings.xml
// (the labels, in the same order, and ZONE_OFFSETS against its values),
// and that every setting there has an item in MeridianSettingsMenu.
module MeridianSettings {

    // The one number setting: its choices are numbers, labelled "2500 kcal"
    const CALORIE_GOAL = "CalorieGoal";

    // Values of the ZoneOffset list: minutes from UTC
    const ZONE_OFFSETS = [
        -720, -660, -600, -570, -540, -480, -420, -360, -300, -240,
        -210, -180, -120, -60, 0, 60, 120, 180, 210, 240,
        270, 300, 330, 345, 360, 390, 420, 480, 525, 540,
        570, 600, 630, 660, 720, 765, 780, 840
    ];

    // settings.xml: AccentColor
    function accentNames() as Array<ResourceId> {
        return [
            Rez.Strings.AccentChampagne,
            Rez.Strings.AccentIvory,
            Rez.Strings.AccentSky,
            Rez.Strings.AccentRose,
            Rez.Strings.AccentSage,
            Rez.Strings.AccentGold,
            Rez.Strings.AccentLavender,
            Rez.Strings.AccentSilver
        ] as Array<ResourceId>;
    }

    // settings.xml: GaugeColor
    function gaugeColorNames() as Array<ResourceId> {
        return [
            Rez.Strings.GaugeColorMetric,
            Rez.Strings.GaugeColorAccent,
            Rez.Strings.GaugeColorIvory
        ] as Array<ResourceId>;
    }

    // settings.xml: HourMarks
    function hourMarksNames() as Array<ResourceId> {
        return [
            Rez.Strings.HourMarksBars,
            Rez.Strings.HourMarksRoman2,
            Rez.Strings.HourMarksRoman4,
            Rez.Strings.HourMarksRoman12,
            Rez.Strings.HourMarksArabic
        ] as Array<ResourceId>;
    }

    // settings.xml: GaugeLeft
    function metricNames() as Array<ResourceId> {
        return [
            Rez.Strings.MetricHeartRate,
            Rez.Strings.MetricBodyBattery,
            Rez.Strings.MetricBattery,
            Rez.Strings.MetricStress,
            Rez.Strings.MetricSteps,
            Rez.Strings.MetricFloors,
            Rez.Strings.MetricIntensity,
            Rez.Strings.MetricCalories,
            Rez.Strings.MetricPulseOx,
            Rez.Strings.MetricRespiration,
            Rez.Strings.MetricSleep,
            Rez.Strings.MetricDistance,
            Rez.Strings.MetricActiveCalories,
            Rez.Strings.MetricAltitude,
            Rez.Strings.MetricPressure,
            Rez.Strings.MetricTemperature,
            Rez.Strings.MetricVo2Max,
            Rez.Strings.MetricRecovery,
            Rez.Strings.MetricSolar
        ] as Array<ResourceId>;
    }

    // settings.xml: DateSlot
    function dateSlotNames() as Array<ResourceId> {
        return [
            Rez.Strings.DateSlotDate,
            Rez.Strings.DateSlotTime,
            Rez.Strings.DateSlotZone,
            Rez.Strings.DateSlotEvent,
            Rez.Strings.DateSlotSun
        ] as Array<ResourceId>;
    }

    // settings.xml: ZoneCity
    function cityNames() as Array<ResourceId> {
        return [
            Rez.Strings.ZoneCityFixed,
            Rez.Strings.CityHNL,
            Rez.Strings.CityANC,
            Rez.Strings.CityLAX,
            Rez.Strings.CityDEN,
            Rez.Strings.CityPHX,
            Rez.Strings.CityCHI,
            Rez.Strings.CityMEX,
            Rez.Strings.CityNYC,
            Rez.Strings.CitySCL,
            Rez.Strings.CitySAO,
            Rez.Strings.CityBUE,
            Rez.Strings.CityLON,
            Rez.Strings.CityPAR,
            Rez.Strings.CityBER,
            Rez.Strings.CityCAI,
            Rez.Strings.CityATH,
            Rez.Strings.CityJNB,
            Rez.Strings.CityIST,
            Rez.Strings.CityMOW,
            Rez.Strings.CityDXB,
            Rez.Strings.CityKHI,
            Rez.Strings.CityDEL,
            Rez.Strings.CityKTM,
            Rez.Strings.CityDAC,
            Rez.Strings.CityRGN,
            Rez.Strings.CityBKK,
            Rez.Strings.CityJKT,
            Rez.Strings.CitySIN,
            Rez.Strings.CityHKG,
            Rez.Strings.CityBJS,
            Rez.Strings.CityTPE,
            Rez.Strings.CityPER,
            Rez.Strings.CitySEL,
            Rez.Strings.CityTYO,
            Rez.Strings.CityADL,
            Rez.Strings.CityBNE,
            Rez.Strings.CitySYD,
            Rez.Strings.CityAKL
        ] as Array<ResourceId>;
    }

    // settings.xml: ZoneOffset
    function zoneNames() as Array<ResourceId> {
        return [
            Rez.Strings.ZoneUtcM720,
            Rez.Strings.ZoneUtcM660,
            Rez.Strings.ZoneUtcM600,
            Rez.Strings.ZoneUtcM570,
            Rez.Strings.ZoneUtcM540,
            Rez.Strings.ZoneUtcM480,
            Rez.Strings.ZoneUtcM420,
            Rez.Strings.ZoneUtcM360,
            Rez.Strings.ZoneUtcM300,
            Rez.Strings.ZoneUtcM240,
            Rez.Strings.ZoneUtcM210,
            Rez.Strings.ZoneUtcM180,
            Rez.Strings.ZoneUtcM120,
            Rez.Strings.ZoneUtcM60,
            Rez.Strings.ZoneUtcP0,
            Rez.Strings.ZoneUtcP60,
            Rez.Strings.ZoneUtcP120,
            Rez.Strings.ZoneUtcP180,
            Rez.Strings.ZoneUtcP210,
            Rez.Strings.ZoneUtcP240,
            Rez.Strings.ZoneUtcP270,
            Rez.Strings.ZoneUtcP300,
            Rez.Strings.ZoneUtcP330,
            Rez.Strings.ZoneUtcP345,
            Rez.Strings.ZoneUtcP360,
            Rez.Strings.ZoneUtcP390,
            Rez.Strings.ZoneUtcP420,
            Rez.Strings.ZoneUtcP480,
            Rez.Strings.ZoneUtcP525,
            Rez.Strings.ZoneUtcP540,
            Rez.Strings.ZoneUtcP570,
            Rez.Strings.ZoneUtcP600,
            Rez.Strings.ZoneUtcP630,
            Rez.Strings.ZoneUtcP660,
            Rez.Strings.ZoneUtcP720,
            Rez.Strings.ZoneUtcP765,
            Rez.Strings.ZoneUtcP780,
            Rez.Strings.ZoneUtcP840
        ] as Array<ResourceId>;
    }

    // 0 .. n-1
    function range(n as Number) as Array<Number> {
        var a = [] as Array<Number>;
        for (var i = 0; i < n; i++) {
            a.add(i);
        }
        return a;
    }

    // The calorie goals the menu offers: CALORIE_GOAL_MIN .. MAX
    function calorieGoals() as Array<Number> {
        var a = [] as Array<Number>;
        for (var v = Meridian.CALORIE_GOAL_MIN; v <= Meridian.CALORIE_GOAL_MAX; v += Meridian.CALORIE_GOAL_STEP) {
            a.add(v);
        }
        return a;
    }

    function kcalText(v as Number) as String {
        return v.format("%d") + " kcal";
    }

    // The calorie goal in a text typed on the watch's keyboard, which has
    // letters too: its digits ("2,150 kcal" is 2150), moved into range.
    // Null without any digit.
    function typedGoal(text as String) as Number? {
        var n = null as Number?;
        var chars = text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var digit = "0123456789".find(chars[i].toString());
            // Past the top of the range more digits change nothing
            if (digit != null && (n == null || n <= Meridian.CALORIE_GOAL_MAX)) {
                n = ((n == null) ? 0 : n) * 10 + digit;
            }
        }
        return (n == null) ? null : Meridian.calorieGoalOf(n);
    }

    // The calorie goal the menu shows, as the face reads it: the unsaved
    // choice, else the property
    function calorieGoalValue() as Number {
        return Meridian.calorieGoalOf(valueOf(CALORIE_GOAL));
    }

    // The values and labels a list setting offers, in settings.xml order.
    // The calorie goal has no label resources: see kcalText.
    function choices(key as String) as [Array<Number>, Array<ResourceId>] {
        if (key.equals(CALORIE_GOAL)) {
            return [calorieGoals(), [] as Array<ResourceId>];
        }
        if (key.equals("AccentColor")) {
            var names = accentNames();
            return [range(names.size()), names];
        }
        if (key.equals("GaugeColor")) {
            return [range(Meridian.GAUGE_COLOR_COUNT), gaugeColorNames()];
        }
        if (key.equals("HourMarks")) {
            return [range(Meridian.HOUR_MARKS_COUNT), hourMarksNames()];
        }
        if (key.equals("DateSlot")) {
            return [range(Meridian.DATE_SLOT_COUNT), dateSlotNames()];
        }
        if (key.equals("ZoneCity")) {
            return [range(Meridian.CITY_CODES.size() + 1), cityNames()];
        }
        if (key.equals("ZoneOffset")) {
            return [ZONE_OFFSETS as Array<Number>, zoneNames()];
        }
        // GaugeLeft, GaugeRight, GaugeBottom
        return [range(Meridian.METRIC_COUNT), metricNames()];
    }

    // The value a list setting has when its property is unset or invalid,
    // as the face reads it (Meridian.settingMetric, dateSlot, loadSettings)
    function defaultValue(key as String) as Number {
        var slot = (Meridian.SLOT_KEYS as Array<String>).indexOf(key);
        if (slot >= 0) {
            return (Meridian.SLOT_DEFAULTS as Array<Number>)[slot];
        }
        if (key.equals(CALORIE_GOAL)) {
            return Meridian.CALORIE_GOAL_DEFAULT;
        }
        return 0;    // AccentColor champagne, GaugeColor each metric's, HourMarks bars, DateSlot date only,
                     // ZoneCity the fixed offset, ZoneOffset UTC
    }

    // Choices made in the open menu and not saved yet, by property
    var _draft as Dictionary<String, Number or Boolean> = {} as Dictionary<String, Number or Boolean>;

    // The value the menu shows: the unsaved choice, else the property
    function valueOf(key as String) as Object? {
        var d = _draft[key];
        return (d != null) ? d : Application.Properties.getValue(key);
    }

    // Keeps a choice until Save or until the menu is left; back to the
    // saved value is no change
    function choose(key as String, value as Number or Boolean) as Void {
        var saved = Application.Properties.getValue(key);
        if (saved != null && value.equals(saved)) {
            _draft.remove(key);
        } else {
            _draft.put(key, value);
        }
    }

    function hasChanges() as Boolean {
        return _draft.size() > 0;
    }

    function discard() as Void {
        _draft = {} as Dictionary<String, Number or Boolean>;
    }

    // Saved choices the next start still has to read (see save)
    const SAVED_KEY = "MenuSaved";

    // Writes the choices into the properties. The watch may start the
    // face again before it has stored the properties of this run (seen on a
    // Venu 4: the old color after Save), so they also go to storage, for
    // syncAtStart.
    function save() as Void {
        // Together with those saved before that no start has read yet
        var saved = Application.Storage.getValue(SAVED_KEY);
        var all = (saved instanceof Dictionary) ? saved as Dictionary<String, Number or Boolean>
            : {} as Dictionary<String, Number or Boolean>;
        var keys = _draft.keys();
        for (var i = 0; i < keys.size(); i++) {
            all.put(keys[i] as String, _draft[keys[i]] as Number or Boolean);
        }
        Application.Storage.setValue(SAVED_KEY, all as Application.Storage.ValueType);
        writeAll(_draft);
        discard();
        apply();
    }

    // When the face starts: the last choices saved in the menu, once
    function syncAtStart() as Void {
        var saved = Application.Storage.getValue(SAVED_KEY);
        if (saved instanceof Dictionary) {
            writeAll(saved as Dictionary<String, Number or Boolean>);
            forgetSaved();
        }
    }

    // A change in the phone app is newer than what the menu saved
    function forgetSaved() as Void {
        Application.Storage.deleteValue(SAVED_KEY);
    }

    function writeAll(choices as Dictionary<String, Number or Boolean>) as Void {
        var keys = choices.keys();
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i] as String;
            Application.Properties.setValue(key, choices[key] as Number or Boolean);
        }
    }

    // Index in choices(key) of the current value. A calorie goal typed in
    // the phone app that isn't on the menu's list: the nearest one.
    function currentIndex(key as String) as Number {
        if (key.equals(CALORIE_GOAL)) {
            return (calorieGoalValue() - Meridian.CALORIE_GOAL_MIN + Meridian.CALORIE_GOAL_STEP / 2)
                / Meridian.CALORIE_GOAL_STEP;
        }
        var values = choices(key)[0];
        var v = valueOf(key);
        var i = (v instanceof Number) ? values.indexOf(v) : -1;
        if (i < 0) {
            i = values.indexOf(defaultValue(key));
        }
        return (i < 0) ? 0 : i;
    }

    // Label of the current value, for the menu item's sub-label. The
    // calorie goal shows its own value, also one typed in the phone app.
    function currentLabel(key as String) as String or ResourceId {
        if (key.equals(CALORIE_GOAL)) {
            return kcalText(calorieGoalValue());
        }
        return choices(key)[1][currentIndex(key)];
    }

    // Label of choice i of a list setting
    function choiceLabel(key as String, i as Number) as String or ResourceId {
        if (key.equals(CALORIE_GOAL)) {
            return kcalText(Meridian.CALORIE_GOAL_MIN + i * Meridian.CALORIE_GOAL_STEP);
        }
        return choices(key)[1][i];
    }

    // A boolean setting as the face reads it: unset means the default
    function isOn(key as String, dflt as Boolean) as Boolean {
        var v = valueOf(key);
        return (v instanceof Boolean) ? v : dflt;
    }

    // MIP watches (no burn-in protection) get the Wrist down setting, as
    // in resources-mip/settings/settings.xml; AMOLED watches the Always-on
    // one, as in resources-amoled/settings/settings.xml
    function isMip() as Boolean {
        var ds = System.getDeviceSettings();
        return !((ds has :requiresBurnInProtection) && ds.requiresBurnInProtection);
    }

    // The face reloads its settings, as after a change in the phone app.
    // While the menu is open the face may not be running; it then reads
    // the new values when it starts again.
    function apply() as Void {
        var app = Application.getApp();
        if (app instanceof MeridianApp) {
            app.reloadSettings();
        }
    }
}

// The Customize menu: a list setting opens its choices (MeridianPickMenu),
// a toggle switches in place
class MeridianSettingsMenu extends WatchUi.Menu2 {

    // The Save item's id; the others have their property's name
    static const SAVE_ID = "Save";

    function initialize() {
        Menu2.initialize({ :title => Rez.Strings.AppName });
        MeridianSettings.discard();
        addItem(new WatchUi.MenuItem(Rez.Strings.SaveTitle, Rez.Strings.SaveNone, SAVE_ID, null));
        addPick("AccentColor", Rez.Strings.AccentTitle);
        addPick("GaugeColor", Rez.Strings.GaugeColorTitle);
        addToggle("ShowLabels", Rez.Strings.ShowLabelsTitle, true);
        addPick("HourMarks", Rez.Strings.HourMarksTitle);
        addToggle("ShowSeconds", Rez.Strings.ShowSecondsTitle, true);
        if (MeridianSettings.isMip()) {
            addToggle("LowPowerSeconds", Rez.Strings.WristDownTitle, false);
        }
        addToggle("ShowStatusIcons", Rez.Strings.StatusIconsTitle, true);
        if (!MeridianSettings.isMip()) {
            addToggle("AodMetrics", Rez.Strings.AodMetricsTitle, true);
        }
        addPick("GaugeLeft", Rez.Strings.GaugeLeftTitle);
        addPick("GaugeRight", Rez.Strings.GaugeRightTitle);
        addPick("GaugeBottom", Rez.Strings.GaugeBottomTitle);
        addPick(MeridianSettings.CALORIE_GOAL, Rez.Strings.CalorieGoalTitle);
        addPick("DateSlot", Rez.Strings.DateSlotTitle);
        addPick("ZoneCity", Rez.Strings.ZoneCityTitle);
        addPick("ZoneOffset", Rez.Strings.ZoneOffsetTitle);
    }

    private function addPick(key as String, title as ResourceId) as Void {
        addItem(new WatchUi.MenuItem(title, MeridianSettings.currentLabel(key), key, null));
    }

    private function addToggle(key as String, title as ResourceId, dflt as Boolean) as Void {
        addItem(new WatchUi.ToggleMenuItem(title, null, key, MeridianSettings.isOn(key, dflt), null));
    }

    // After a choice: Save says whether something waits for it, and comes
    // into focus so that it isn't missed
    function showPending() as Void {
        setFocus(0);
        showSave(MeridianSettings.hasChanges() ? Rez.Strings.SavePending : Rez.Strings.SaveNone);
    }

    function showSave(state as ResourceId) as Void {
        var item = getItem(0);
        if (item != null) {
            item.setSubLabel(state);
        }
        WatchUi.requestUpdate();
    }

    // After a pick: show the new value under the setting's name
    function refreshSubLabel(key as String) as Void {
        var idx = findItemById(key);
        if (idx >= 0) {
            var item = getItem(idx);
            if (item != null) {
                item.setSubLabel(MeridianSettings.currentLabel(key));
            }
        }
        WatchUi.requestUpdate();
    }
}

class MeridianSettingsDelegate extends WatchUi.Menu2InputDelegate {

    private var _menu as MeridianSettingsMenu;

    function initialize(menu as MeridianSettingsMenu) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var key = item.getId() as String;
        if (key.equals(MeridianSettingsMenu.SAVE_ID)) {
            if (MeridianSettings.hasChanges()) {
                MeridianSettings.save();
            }
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }
        if (item instanceof WatchUi.ToggleMenuItem) {
            // The item has already switched
            MeridianSettings.choose(key, (item as WatchUi.ToggleMenuItem).isEnabled());
            _menu.showPending();
            return;
        }
        var pick = new MeridianPickMenu(key, item.getLabel());
        WatchUi.pushView(pick, new MeridianPickDelegate(key, _menu), WatchUi.SLIDE_LEFT);
    }
}

// One list setting's choices, with the current one in focus. The calorie
// goal's start with the item for typing one, which shows the current goal
// and has the focus: the list is long, and nobody would scroll up to it.
class MeridianPickMenu extends WatchUi.Menu2 {

    // The typing item's id; the choices have their index
    static const TYPE_ID = -1;

    function initialize(key as String, title as String) {
        Menu2.initialize({ :title => title });
        var typing = key.equals(MeridianSettings.CALORIE_GOAL) && (WatchUi has :TextPicker);
        if (typing) {
            addItem(new WatchUi.MenuItem(Rez.Strings.CalorieGoalType,
                MeridianSettings.currentLabel(key), TYPE_ID, null));
        }
        var n = MeridianSettings.choices(key)[0].size();
        for (var i = 0; i < n; i++) {
            addItem(new WatchUi.MenuItem(MeridianSettings.choiceLabel(key, i), null, i, null));
        }
        // Opens at the top by itself; setFocus(0) would scroll the title away
        if (!typing) {
            setFocus(MeridianSettings.currentIndex(key));
        }
    }
}

class MeridianPickDelegate extends WatchUi.Menu2InputDelegate {

    private var _key as String;
    private var _parent as MeridianSettingsMenu;

    function initialize(key as String, parent as MeridianSettingsMenu) {
        Menu2InputDelegate.initialize();
        _key = key;
        _parent = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var i = item.getId() as Number;
        if (i == MeridianPickMenu.TYPE_ID) {
            WatchUi.pushView(new WatchUi.TextPicker(MeridianSettings.calorieGoalValue().toString()),
                new MeridianGoalDelegate(item, _parent), WatchUi.SLIDE_LEFT);
            return;
        }
        var values = MeridianSettings.choices(_key)[0];
        if (i >= 0 && i < values.size()) {
            MeridianSettings.choose(_key, values[i]);
            _parent.refreshSubLabel(_key);
            _parent.showPending();
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// The keyboard for a calorie goal. The watch closes it itself, back to the
// list, where the typing item then shows the new goal.
class MeridianGoalDelegate extends WatchUi.TextPickerDelegate {

    private var _item as WatchUi.MenuItem;
    private var _parent as MeridianSettingsMenu;

    function initialize(item as WatchUi.MenuItem, parent as MeridianSettingsMenu) {
        TextPickerDelegate.initialize();
        _item = item;
        _parent = parent;
    }

    function onTextEntered(text as String, changed as Boolean) as Boolean {
        var key = MeridianSettings.CALORIE_GOAL;
        var goal = MeridianSettings.typedGoal(text);
        if (goal != null) {
            MeridianSettings.choose(key, goal);
            _item.setSubLabel(MeridianSettings.currentLabel(key));
            _parent.refreshSubLabel(key);
            _parent.showPending();
        }
        return true;
    }
}
