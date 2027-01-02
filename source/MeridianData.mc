import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.Weather;

// The metrics behind the three registers: reads them from the sensors,
// ActivityMonitor, complications and history, in the watch's units, and
// says how full each gauge is. No drawing here (MeridianView does that), so
// the arithmetic can be unit-tested without a screen (MeridianTests.mc).
//
// Only the metrics on the face are read. Live heart rate, battery and the
// ActivityMonitor counters every frame; complication values as they are
// pushed; the slow metrics (altitude and up) and history samples at most
// once a minute.
class MeridianData {

    private const LOW_BATTERY = 20;      // percent, amber + "LOW" label at or below
    // Full-gauge values for the metrics without a goal in the API
    private const ACTIVE_CAL_SCALE = 1000;   // kcal
    private const DISTANCE_SCALE_KM = 100;   // tenths: 10.0 km
    private const DISTANCE_SCALE_MI = 60;    // tenths: 6.0 mi
    private const ALTITUDE_SCALE_M  = 3000.0;
    private const ALTITUDE_SCALE_FT = 10000.0;
    private const PRESSURE_MIN_HPA  = 950.0;     // sea-level pressure gauge: 950-1050 hPa
    private const TEMP_MIN_C        = -20.0;     // temperature gauge: -20-40 °C
    private const FEET_PER_M   = 3.28084;
    private const PA_PER_INHG  = 3386.39;
    private const CM_PER_MI    = 160934.4;
    private const WEATHER_MAX_AGE  = 3 * 3600;    // s, older weather counts as no reading
    // Oldest history sample shown when the live value is missing: Body Battery
    // and stress are sampled every few minutes; Pulse Ox mostly overnight, so
    // last night's reading still counts the next day
    private const HISTORY_MAX_AGE  = 2 * 3600;    // s
    // Heart rate changes by the minute and is sampled every minute or two on
    // the wrist: an older sample means the watch is off it
    private const HEART_RATE_MAX_AGE = 10 * 60;   // s
    private const PULSE_OX_MAX_AGE = 24 * 3600;   // s

    // Device units (Settings > System > Units), re-read once a minute by
    // refreshUnits. The pressure unit follows the temperature unit (inHg
    // with °F, hPa with °C): the API doesn't expose the barometer's own
    // unit setting.
    var statuteDist as Boolean = false;
    var statuteElev as Boolean = false;
    var statuteTemp as Boolean = false;
    private var _unitsRead as Boolean = false;

    // kcal at a full calorie gauge: the CalorieGoal setting (there is no
    // calorie goal API), set by the view with the other settings
    var calorieGoal as Number = Meridian.CALORIE_GOAL_DEFAULT;

    // Metric in each slot (left, right, bottom), from settings
    private var _slots as Array<Number> = [0, 1, 2] as Array<Number>;

    // Indexed by metric (Meridian.M_*)
    private var _val  as Array<Number?> = [] as Array<Number?>;   // value shown
    private var _live as Array<Number?> = [] as Array<Number?>;   // pushed by complications
    private var _hist as Array<Number?> = [] as Array<Number?>;   // per-minute history fallback
    private var _goal as Array<Number?> = [] as Array<Number?>;   // step, floor, intensity goals
    private var _stale as Number = -1;           // bit per metric: history due for a re-read
    // The slow metrics (altitude and up) are read once a minute, not every
    // second in high power; this says a read is due
    private var _slowDue as Boolean = true;
    // Bit per slow metric whose complication pushed a new value since the
    // last update: read at the next one, without the other slow metrics
    private var _pushedDue as Number = 0;

    function initialize() {
        var n = Meridian.METRIC_COUNT;
        _val  = new Array<Number?>[n];
        _live = new Array<Number?>[n];
        _hist = new Array<Number?>[n];
        _goal = new Array<Number?>[n];
        refreshUnits();
    }

    // Value shown for a metric, in the watch's units, or null: no reading
    function value(m as Number) as Number? {
        return _val[m];
    }

    // New slot metrics from settings: live updates for those only, and
    // their history read right away
    function setSlots(slots as Array<Number>) as Void {
        _slots = slots;
        subscribeSlots();
        newMinute();
    }

    // Once a minute: history and the slow metrics are due for a re-read
    function newMinute() as Void {
        _stale = -1;
        _slowDue = true;
    }

    // Re-reads the unit settings; true when one changed (the view's unit
    // labels then need redrawing)
    function refreshUnits() as Boolean {
        var ds = System.getDeviceSettings();
        var d = ds.distanceUnits == System.UNIT_STATUTE;
        var e = ds.elevationUnits == System.UNIT_STATUTE;
        var t = ds.temperatureUnits == System.UNIT_STATUTE;
        if (_unitsRead && d == statuteDist && e == statuteElev && t == statuteTemp) {
            return false;
        }
        _unitsRead = true;
        statuteDist = d;
        statuteElev = e;
        statuteTemp = t;
        return true;
    }

    // Reads the metrics on the face. Returns true when the watch battery is
    // on the face and at LOW_BATTERY or less.
    function update() as Boolean {
        var info = null as ActivityMonitor.Info?;
        var low = false;
        for (var i = 0; i < 3; i++) {
            var m = _slots[i];
            var v = _val[m];
            if (_slowDue || m < Meridian.M_ALTITUDE || (_pushedDue & (1 << m)) != 0) {
                if (info == null && activityMetric(m)) {
                    info = ActivityMonitor.getInfo();
                }
                v = readMetric(m, info);
                _val[m] = v;
            }
            if (m == Meridian.M_BATTERY && v != null && v <= LOW_BATTERY) {
                low = true;
            }
        }
        _slowDue = false;
        _pushedDue = 0;
        return low;
    }

    // A complication pushed a new value
    function onComplicationChanged(id as Complications.Id) as Void {
        var t = id.getType();
        for (var i = 0; i < 3; i++) {
            var m = _slots[i];
            if (pushedMetric(m) && Meridian.COMPLICATIONS[m] == t) {
                _live[m] = complicationNumber(id);
                // VO2 max, recovery and solar are slow metrics, read once a
                // minute: read this one at the next update. The others are
                // read every update anyway.
                if (m >= Meridian.M_VO2MAX) {
                    _pushedDue |= 1 << m;
                }
            }
        }
    }

    // Share of the 270° gauge a metric fills (not clamped: the view does that)
    function fraction(m as Number) as Float {
        var v = _val[m];
        if (v == null) {
            return 0.0;
        }
        if (m == Meridian.M_HEART_RATE) {
            return (v - 40) / 160.0;              // 40-200 bpm
        }
        if (m == Meridian.M_STEPS || m == Meridian.M_FLOORS || m == Meridian.M_INTENSITY) {
            var goal = _goal[m];                  // progress to the user's goal
            return (goal != null && goal > 0) ? v.toFloat() / goal : 0.0;
        }
        if (m == Meridian.M_CALORIES) {
            return (calorieGoal > 0) ? v.toFloat() / calorieGoal : 0.0;
        }
        if (m == Meridian.M_PULSE_OX) {
            return (v - 70) / 30.0;               // 70-100%
        }
        if (m == Meridian.M_RESPIRATION) {
            return v / 30.0;                      // 0-30 breaths per minute
        }
        if (m == Meridian.M_DISTANCE) {
            return v.toFloat() / (statuteDist ? DISTANCE_SCALE_MI : DISTANCE_SCALE_KM);
        }
        if (m == Meridian.M_ACTIVE_CAL) {
            return v.toFloat() / ACTIVE_CAL_SCALE;
        }
        if (m == Meridian.M_ALTITUDE) {
            return v / (statuteElev ? ALTITUDE_SCALE_FT : ALTITUDE_SCALE_M);
        }
        if (m == Meridian.M_PRESSURE) {
            var hpa = statuteTemp ? v * PA_PER_INHG / 10000.0 : v.toFloat();
            return (hpa - PRESSURE_MIN_HPA) / 100.0;
        }
        if (m == Meridian.M_TEMPERATURE) {
            var c = statuteTemp ? (v - 32) / 1.8 : v.toFloat();
            return (c - TEMP_MIN_C) / 60.0;
        }
        if (m == Meridian.M_VO2MAX) {
            return (v - 20) / 50.0;               // 20-70 ml/kg/min
        }
        if (m == Meridian.M_RECOVERY) {
            return v / 96.0;                      // 0-96 h, Garmin's longest
        }
        return v / 100.0;                         // Body Battery, battery, stress, sleep score
    }

    // ---- Pure arithmetic (covered by MeridianTests.mc) ----

    // Resting burn a day, Mifflin-St Jeor, from the user profile's weight
    // (g), height (cm), age and sex
    function restingKcal(weightG as Number, heightCm as Number, age as Number,
                         sex as UserProfile.Gender?) as Number {
        var offset = (sex == UserProfile.GENDER_MALE) ? 5.0
            : ((sex == UserProfile.GENDER_FEMALE) ? -161.0 : -78.0);
        return round(weightG / 100.0 + 6.25 * heightCm - 5.0 * age + offset);
    }

    // Today's total calories minus the resting share so far
    function activeKcal(total as Number, restingPerDay as Number, minuteOfDay as Number) as Number {
        var active = round(total - restingPerDay * (minuteOfDay / 1440.0));
        return (active > 0) ? active : 0;
    }

    // Recovery complication minutes as whole hours, rounded up like the
    // Recovery glance ("1h" until fully recovered)
    function recoveryHours(minutes as Number) as Number {
        return (minutes + 59) / 60;
    }

    // Test hook: a value, goal and unit system without reading the watch
    (:debug)
    function setForTest(m as Number, v as Number?, goal as Number?, statute as Boolean) as Void {
        _val[m] = v;
        _goal[m] = goal;
        statuteDist = statute;
        statuteElev = statute;
        statuteTemp = statute;
        _unitsRead = true;
    }

    // ---- Reading ----

    // Live updates only for the metrics on the face
    private function subscribeSlots() as Void {
        for (var m = 0; m < Meridian.METRIC_COUNT; m++) {
            _live[m] = null;
        }
        if (!(Toybox has :Complications)) {
            return;
        }
        try {
            Complications.unsubscribeFromAllUpdates();
        } catch (e) {
            // nothing subscribed yet
        }
        for (var i = 0; i < 3; i++) {
            var m = _slots[i];
            if (pushedMetric(m)) {
                try {
                    var id = new Complications.Id(Meridian.COMPLICATIONS[m] as Complications.Type);
                    // false: this watch doesn't offer the metric, so the
                    // register shows "--"
                    if (Complications.subscribeToUpdates(id)) {
                        _live[m] = complicationNumber(id);
                    }
                } catch (e) {
                    // A type this firmware doesn't know (sleep score is
                    // given by value): "--" too
                }
            }
        }
    }

    // Metrics whose value comes from a complication push. Heart rate and
    // battery are read directly; the activity counters from ActivityMonitor.
    private function pushedMetric(m as Number) as Boolean {
        return m == Meridian.M_BODY_BATTERY || m == Meridian.M_STRESS || m == Meridian.M_PULSE_OX
            || m == Meridian.M_RESPIRATION || m == Meridian.M_SLEEP
            || m >= Meridian.M_VO2MAX;
    }

    // Counters read from ActivityMonitor.Info
    private function activityMetric(m as Number) as Boolean {
        return m == Meridian.M_STEPS || m == Meridian.M_FLOORS || m == Meridian.M_INTENSITY
            || m == Meridian.M_CALORIES || m == Meridian.M_RESPIRATION
            || m == Meridian.M_DISTANCE || m == Meridian.M_ACTIVE_CAL || m == Meridian.M_RECOVERY;
    }

    private function readMetric(m as Number, info as ActivityMonitor.Info?) as Number? {
        if (m == Meridian.M_BATTERY) {
            return batteryPercent();
        }
        if (m == Meridian.M_HEART_RATE) {
            var hr = liveHeartRate();
            return (hr != null) ? hr : history(m);
        }
        if (m >= Meridian.M_DISTANCE) {
            return unitMetric(m, info);
        }
        if (info != null) {
            var a = activityValue(m, info);
            if (a != null && a >= 0) {
                return a;
            }
        }
        var live = inRange(m, _live[m]);
        return (live != null) ? live : history(m);
    }

    // Metrics 11 and up. Distance, active calories and the sensors are in the
    // watch's units: distance in tenths of a km or mi, pressure in hPa or
    // hundredths of an inHg, temperature in whole degrees. Then the metrics
    // from the Complications API, each "--" where the watch doesn't publish it.
    private function unitMetric(m as Number, info as ActivityMonitor.Info?) as Number? {
        if (m == Meridian.M_DISTANCE) {
            var cm = (info != null) ? info.distance : null;
            // Truncated, so "5.0" means 5 km are done
            return (cm != null && cm >= 0) ? (cm * 10 / (statuteDist ? CM_PER_MI : 100000.0)).toNumber() : null;
        }
        if (m == Meridian.M_ACTIVE_CAL) {
            return activeCalories(info);
        }
        if (m == Meridian.M_ALTITUDE) {
            var alt = altitudeMeters(Activity.getActivityInfo());
            return (alt != null) ? round(statuteElev ? alt * FEET_PER_M : alt) : null;
        }
        if (m == Meridian.M_PRESSURE) {
            var pa = seaLevelPressure();
            if (pa == null) {
                return null;
            }
            return round(statuteTemp ? pa * 100.0 / PA_PER_INHG : pa / 100.0);
        }
        if (m == Meridian.M_TEMPERATURE) {
            var tenths = history(m);      // weather, °C x10
            if (tenths == null) {
                return null;
            }
            return round(statuteTemp ? tenths * 0.18 + 32.0 : tenths / 10.0);
        }
        if (m == Meridian.M_VO2MAX) {
            var vo2 = _live[m];
            if (vo2 == null) {                    // profile value, updated after runs
                var p = UserProfile.getProfile();
                vo2 = (p has :vo2maxRunning) ? p.vo2maxRunning : null;
            }
            return (vo2 != null && vo2 >= 10 && vo2 <= 100) ? vo2 : null;
        }
        if (m == Meridian.M_RECOVERY) {
            // The complication first: the SDK documents it as the minutes
            // remaining (the Recovery glance's figure, counting down), and
            // ActivityMonitor's timeToRecovery only as the time to recovery
            // from the last activity
            var min = _live[m];
            if (min != null && min >= 0) {
                return recoveryHours(min);
            }
            if (info != null && (info has :timeToRecovery)) {
                var h = info.timeToRecovery;      // hours
                if (h != null && h >= 0) {
                    return h;
                }
            }
            return null;
        }
        if (m == Meridian.M_SOLAR) {
            var stats = System.getSystemStats();
            if (stats has :solarIntensity) {
                var si = stats.solarIntensity;
                if (si != null && si >= 0 && si <= 100) {
                    return si;
                }
            }
        }
        // Solar intensity on firmware without the system value: the
        // complication; "--" on watches without a solar lens
        var c = _live[m];
        return (c != null && c >= 0 && c <= 100) ? c : null;
    }

    // Garmin counts resting calories through the day and adds active ones on
    // top; the API only has the total, so this takes off the resting share so
    // far (basal rate from the user profile, Mifflin-St Jeor). An estimate:
    // it can differ from Garmin Connect's active calories by a few percent of
    // the basal rate.
    private function activeCalories(info as ActivityMonitor.Info?) as Number? {
        var total = (info != null) ? info.calories : null;
        var bmr = history(Meridian.M_ACTIVE_CAL);   // kcal a day, re-read once a minute
        if (total == null || bmr == null) {
            return null;
        }
        var clock = System.getClockTime();
        return activeKcal(total, bmr, clock.hour * 60 + clock.min);
    }

    private function restingKcalPerDay() as Number? {
        var p = UserProfile.getProfile();
        var w = p.weight;        // g
        var h = p.height;        // cm
        var born = p.birthYear;
        if (w == null || h == null || born == null || w <= 0 || h <= 0) {
            return null;
        }
        var year = Gregorian.info(Time.now(), Time.FORMAT_SHORT).year as Number;
        return restingKcal(w, h, year - born, p.gender);
    }

    // Barometric altitude: live while the barometer runs, else the newest
    // elevation sample
    private function altitudeMeters(ai as Activity.Info?) as Float? {
        if (ai != null) {
            var a = ai.altitude;
            if (a != null) {
                return a.toFloat();
            }
        }
        var h = history(Meridian.M_ALTITUDE);
        return (h != null) ? h.toFloat() : null;
    }

    // Sea-level pressure in Pa, as weather maps and the Barometer glance's
    // sea-level view give it: the watch's own when it has one, else reduced
    // from the ambient (station) pressure and altitude, standard atmosphere.
    // A value outside 870-1085 hPa (the recorded extremes) is no reading.
    private function seaLevelPressure() as Float? {
        var ai = Activity.getActivityInfo();
        if (ai != null) {
            var slp = ai.meanSeaLevelPressure;
            if (slp != null && slp > 0) {
                return plausiblePressure(slp.toFloat());
            }
        }
        var amb = ambientPressure(ai);
        var alt = altitudeMeters(ai);
        if (amb == null || alt == null) {
            return null;
        }
        return plausiblePressure((amb / Math.pow(1.0 - 2.25577e-5 * alt, 5.25588)).toFloat());
    }

    // Station pressure in Pa: live, else the newest barometer sample
    private function ambientPressure(ai as Activity.Info?) as Float? {
        if (ai != null) {
            var ap = ai.ambientPressure;
            if (ap != null && ap > 0) {
                return ap.toFloat();
            }
        }
        var hp = history(Meridian.M_PRESSURE);
        return (hp != null && hp > 0) ? hp.toFloat() : null;
    }

    private function plausiblePressure(pa as Float) as Float? {
        return (pa >= 87000.0 && pa <= 108500.0) ? pa : null;
    }

    // Outdoor temperature from the phone's weather, in tenths of a °C. The
    // wrist sensor is not used: on the wrist it reads body heat, several
    // degrees above the air.
    private function weatherTemperature() as Number? {
        if (!(Toybox has :Weather)) {
            return null;
        }
        var cc = Weather.getCurrentConditions();
        if (cc == null) {
            return null;
        }
        var t = cc.temperature;
        if (t == null) {
            return null;
        }
        var when = cc.observationTime;
        if (when != null && Time.now().value() - when.value() > WEATHER_MAX_AGE) {
            return null;
        }
        return round(t * 10.0);
    }

    private function round(v as Numeric) as Number {
        return Math.round(v).toNumber();
    }

    // A complication or history value outside the metric's range (a
    // "couldn't measure" code such as -1, or a glitch) counts as no reading
    private function inRange(m as Number, v as Number?) as Number? {
        if (v == null) {
            return null;
        }
        var lo = (m == Meridian.M_PULSE_OX) ? 50 : 0;
        var hi = (m == Meridian.M_RESPIRATION) ? 60 : 100;
        return (v >= lo && v <= hi) ? v : null;
    }

    // Today's counters (intensity minutes: this week), and the goal each
    // gauge fills towards
    private function activityValue(m as Number, info as ActivityMonitor.Info) as Number? {
        if (m == Meridian.M_STEPS) {
            _goal[m] = info.stepGoal;
            return info.steps;
        }
        if (m == Meridian.M_FLOORS && (info has :floorsClimbed)) {
            _goal[m] = info.floorsClimbedGoal;
            return info.floorsClimbed;
        }
        if (m == Meridian.M_INTENSITY && (info has :activeMinutesWeek)) {
            _goal[m] = info.activeMinutesWeekGoal;
            var week = info.activeMinutesWeek;
            return (week != null) ? week.total : null;
        }
        if (m == Meridian.M_CALORIES) {
            return info.calories;
        }
        if (m == Meridian.M_RESPIRATION && (info has :respirationRate)) {
            var r = info.respirationRate;
            return (r != null && r > 0) ? r.toNumber() : null;
        }
        return null;
    }

    // Latest history sample, re-read at most once a minute
    private function history(m as Number) as Number? {
        var bit = 1 << m;
        if ((_stale & bit) != 0) {
            _stale &= ~bit;
            _hist[m] = readHistory(m);
        }
        return _hist[m];
    }

    private function readHistory(m as Number) as Number? {
        if (m == Meridian.M_HEART_RATE) {
            return historyHeartRate();
        }
        if (m == Meridian.M_ACTIVE_CAL) {
            return restingKcalPerDay();
        }
        if (m == Meridian.M_TEMPERATURE) {
            return weatherTemperature();
        }
        if (!(Toybox has :SensorHistory)) {
            return null;
        }
        var opts = { :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST };
        var v = null as Number?;
        if (m == Meridian.M_BODY_BATTERY && (SensorHistory has :getBodyBatteryHistory)) {
            v = newestSample(SensorHistory.getBodyBatteryHistory(opts), HISTORY_MAX_AGE);
        } else if (m == Meridian.M_STRESS && (SensorHistory has :getStressHistory)) {
            v = newestSample(SensorHistory.getStressHistory(opts), HISTORY_MAX_AGE);
        } else if (m == Meridian.M_PULSE_OX && (SensorHistory has :getOxygenSaturationHistory)) {
            v = newestSample(SensorHistory.getOxygenSaturationHistory(opts), PULSE_OX_MAX_AGE);
        } else if (m == Meridian.M_ALTITUDE && (SensorHistory has :getElevationHistory)) {
            return newestSample(SensorHistory.getElevationHistory(opts), HISTORY_MAX_AGE);     // m
        } else if (m == Meridian.M_PRESSURE && (SensorHistory has :getPressureHistory)) {
            return newestSample(SensorHistory.getPressureHistory(opts), HISTORY_MAX_AGE);      // Pa, ambient
        }
        return inRange(m, v);
    }

    // The newest sample's value, or null when there is none or it is older
    // than maxAge seconds (so an old reading never passes for a current one)
    private function newestSample(it as SensorHistory.SensorHistoryIterator, maxAge as Number) as Number? {
        var sample = it.next();
        if (sample == null) {
            return null;
        }
        var when = sample.when;
        if (when != null && Time.now().value() - when.value() > maxAge) {
            return null;
        }
        var d = sample.data;
        return (d != null) ? d.toNumber() : null;
    }

    // Rounded once, so the number shown and the low-battery cues agree
    private function batteryPercent() as Number {
        var p = (System.getSystemStats().battery + 0.5).toNumber();
        return (p < 0) ? 0 : ((p > 100) ? 100 : p);
    }

    private function liveHeartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null) {
            var hr = info.currentHeartRate;
            if (hr != null && hr > 0) {
                return hr;
            }
        }
        return null;
    }

    // Newest heart rate sample, unless it is older than HEART_RATE_MAX_AGE
    // (watch off the wrist): an old reading never passes for a current one
    private function historyHeartRate() as Number? {
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null) {
            var when = sample.when;
            if (when != null && Time.now().value() - when.value() > HEART_RATE_MAX_AGE) {
                return null;
            }
            var hr = sample.heartRate;
            if (hr != null && hr != ActivityMonitor.INVALID_HR_SAMPLE && hr > 0) {
                return hr;
            }
        }
        return null;
    }

    private function complicationNumber(id as Complications.Id) as Number? {
        try {
            var v = Complications.getComplication(id).value;
            if (v != null && !(v instanceof String)) {
                return (v as Numeric).toNumber();
            }
        } catch (e) {
            // complication unavailable on this device/firmware
        }
        return null;
    }
}
