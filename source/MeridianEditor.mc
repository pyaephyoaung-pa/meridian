import Toybox.Application;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Garmin's own watch face editor (API 5.1: fēnix 8, Venu 4 and other newer
// watches), which these watches offer next to the Customize menu in
// MeridianSettings.mc. resources/configs/watchface.xml offers a style
// (seconds hand and status icons), the accent color and the metric of each
// gauge, except distance and active calories: the editor only lists Garmin's
// complications, and those two have none. A choice shows on the face while
// it is browsed, but only in memory (_preview); once it is applied, it is
// copied into the same properties as the phone app, so the face reads
// one set of settings and the Connect IQ app shows what the watch shows.
//
// The last editor choices are kept in storage, and each one is copied only
// when it changes: a later change in the phone app stays until that setting
// is edited on the watch (picking a color leaves the gauges alone), and
// updating Meridian keeps the phone choices.
//
// Only the watches with Connect IQ 6.0.3 device files have the editor and
// WatchFaceConfig; monkey.jungle excludes the :editor code for the others
// (the :noEditor stub instead), so their builds don't reference it.
module MeridianEditor {

    // Accent colors in watchface.xml, in the order of the AccentColor list
    const COLORS = [0xD4B37A, 0xEDE6D6, 0x6DB5E3, 0xE8735E,
                    0x9CCB8F, 0xE8C15A, 0xB79CE6, 0xB9BEC6];

    // Style ids in watchface.xml
    const STYLE_SECONDS_ICONS = 1;
    const STYLE_SECONDS = 2;
    const STYLE_ICONS = 3;
    const STYLE_HANDS_ONLY = 4;

    const SEEN_KEY = "EditorSeen";

    // Choices browsed in the editor and not applied yet (see changes), or
    // null. Never stored: leaving the editor without applying drops them.
    var _preview as Array<Number>? = null;

    // When the face starts: copy a choice made in the editor since the
    // last start (or while another copy of the face ran)
    (:editor)
    function syncAtStart() as Void {
        if (!(Application has :WatchFaceConfig)) {
            return;
        }
        try {
            sync(null);
        } catch (e) {
        }
    }

    // Watches without the editor (monkey.jungle excludes :editor code for
    // them, since their SDK files lack WatchFaceConfig)
    (:noEditor)
    function syncAtStart() as Void {
    }

    // Copies the editor's choices for a configuration (null: the active one)
    // into the properties, only those that differ from the last ones seen:
    // the editor also reports the style and color as edited when it opens and
    // when it saves, with nothing picked, and copying those would undo a
    // choice made in the phone app. Returns whether a property changed.
    (:editor)
    function sync(id as Application.WatchFaceConfig.Id?) as Boolean {
        var now = choicesOf(id);
        if (now == null) {
            return false;
        }
        var prev = lastSeen();
        remember(prev, now);
        return copy(changes(prev, now));
    }

    // Stores the editor's choices as the last ones seen
    function remember(prev as Array<Number>, now as Array<Number>) as Void {
        var next = seen(prev, now);
        if (!sameChoices(prev, next)) {
            Application.Storage.setValue(SEEN_KEY, next as Application.Storage.ValueType);
        }
    }

    // An edit in the editor: applied (committed), it is copied into the
    // properties; until then the face only previews it, and drops it when
    // the editor closes (an edit without a type). Returns whether the face
    // may look different: the editor also reports edits that change nothing,
    // such as when it opens, and reloading for each would only slow it down.
    (:editor)
    function edited(id as Application.WatchFaceConfig.Id, closing as Boolean, committed as Boolean) as Boolean {
        var now = choicesOf(id);
        if (now == null) {
            return false;
        }
        var none = NONE as Array<Number>;
        var p = _preview;
        var old = (p != null) ? p : none;
        var prev = lastSeen();
        var next = picked(old, changes(prev, now), now);
        if (committed) {
            _preview = null;
            remember(prev, now);
            return copy(next) || !sameChoices(old, none);
        }
        if (closing) {
            next = none;
        }
        _preview = next;
        return !sameChoices(old, next);
    }

    // What to preview: the changes, and any setting already browsed in this
    // visit, even when it is back at the editor's last choice. The face may
    // have another one, set in Customize or the phone app, and going away
    // and back is how to pick the editor's own again.
    function picked(old as Array<Number>, changed as Array<Number>, now as Array<Number>) as Array<Number> {
        var out = changed.slice(0, null) as Array<Number>;
        for (var i = 0; i < out.size(); i++) {
            if (old[i] >= 0) {
                out[i] = now[i];
            }
        }
        return out;
    }

    // The choice being previewed at a position (ACCENT, STYLE, GAUGES + slot),
    // or -1: the face then reads the property
    function previewed(at as Number) as Number {
        var p = _preview;
        return (p != null) ? p[at] : -1;
    }

    // The choices sync last stored, empty before the first start
    function lastSeen() as Array<Number> {
        var last = Application.Storage.getValue(SEEN_KEY);
        return (last instanceof Array) ? last as Array<Number> : [] as Array<Number>;
    }

    // What a configuration has chosen (null: the active one)
    (:editor)
    function choicesOf(id as Application.WatchFaceConfig.Id?) as Array<Number>? {
        var settings = Application.WatchFaceConfig.getSettings(id);
        if (settings == null) {
            return null;
        }
        var now = [accentIndex(settings.accentColor), styleOf(settings.styleId), -1, -1, -1] as Array<Number>;
        var refs = settings.complicationSettings;
        if (refs != null) {
            for (var i = 0; i < refs.size(); i++) {
                var slot = refs[i].uniqueIdentifier;
                var comp = refs[i].complicationId;
                if (slot != null && slot >= 1 && slot <= 3 && comp != null) {
                    now[GAUGES + slot - 1] = metricOf(comp.getType());
                }
            }
        }
        return now;
    }

    // Positions in the arrays of choices: accent index, style id, then the
    // metric of the left, right and bottom gauge. -1: not chosen or unknown.
    const ACCENT = 0;
    const STYLE = 1;
    const GAUGES = 2;

    const NONE = [-1, -1, -1, -1, -1];

    // The editor's defaults in watchface.xml (check_resources.py compares)
    const DEFAULTS = [0, 1, 0, 1, 2];

    // The choices to copy (-1: leave the property alone). For one never seen
    // (first start, a version that added it, or an editor that gives no
    // gauges until it is first opened), only something else than the
    // editor's default is the user's choice.
    function changes(prev as Array<Number>, now as Array<Number>) as Array<Number> {
        var out = [-1, -1, -1, -1, -1] as Array<Number>;
        for (var i = 0; i < now.size(); i++) {
            var last = (i < prev.size() && prev[i] >= 0) ? prev[i] : DEFAULTS[i];
            if (now[i] != last) {
                out[i] = now[i];
            }
        }
        return out;
    }

    // The choices to remember: the new ones, or the last known where the
    // editor gives none
    function seen(prev as Array<Number>, now as Array<Number>) as Array<Number> {
        var out = now.slice(0, null) as Array<Number>;
        for (var i = 0; i < out.size(); i++) {
            if (out[i] < 0 && i < prev.size()) {
                out[i] = prev[i];
            }
        }
        return out;
    }

    function sameChoices(a as Array<Number>, b as Array<Number>) as Boolean {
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

    // Writes choices (see ACCENT, STYLE, GAUGES) into the properties the
    // face and the phone app use
    function copy(choices as Array<Number>) as Boolean {
        var changed = false;
        var accent = choices[ACCENT];
        if (accent >= 0) {
            Application.Properties.setValue("AccentColor", accent);
            changed = true;
        }
        var style = choices[STYLE];
        if (style >= 0) {
            Application.Properties.setValue("ShowSeconds", showsSeconds(style));
            Application.Properties.setValue("ShowStatusIcons", showsIcons(style));
            changed = true;
        }
        for (var i = 0; i < 3; i++) {
            var metric = choices[GAUGES + i];
            if (metric >= 0) {
                Application.Properties.setValue(Meridian.SLOT_KEYS[i] as String, metric);
                changed = true;
            }
        }
        return changed;
    }

    // The metric a complication stands for, or -1. Calories comes before
    // active calories, which only borrows its glance.
    function metricOf(type as Complications.Type?) as Number {
        return (type != null) ? Meridian.COMPLICATIONS.indexOf(type) : -1;
    }

    function showsSeconds(style as Number) as Boolean {
        return style == STYLE_SECONDS_ICONS || style == STYLE_SECONDS;
    }

    function showsIcons(style as Number) as Boolean {
        return style == STYLE_SECONDS_ICONS || style == STYLE_ICONS;
    }

    // The style id, or -1 when none or unknown
    function styleOf(id as Number?) as Number {
        return (id != null && id >= STYLE_SECONDS_ICONS && id <= STYLE_HANDS_ONLY) ? id : -1;
    }

    // The AccentColor index of an editor color, or -1
    (:editor)
    function accentIndex(c as Application.WatchFaceConfig.Color?) as Number {
        if (c == null) {
            return -1;
        }
        var value = c.color;
        if (!(value instanceof Number)) {
            return -1;
        }
        return COLORS.indexOf(value);
    }
}

// The ring the editor animates around the gauge being edited
(:editor)
class MeridianGaugeRing extends WatchUi.Drawable {

    private var _k as Float;

    function initialize(slot as Number, k as Float) {
        _k = k;
        var r = (Meridian.SUB_R + 8) * k;
        Drawable.initialize({
            :locX => (Meridian.SLOT_X[slot] as Float) * k - r,
            :locY => (Meridian.SLOT_Y[slot] as Float) * k - r,
            :width => 2 * r,
            :height => 2 * r
        });
    }

    function draw(dc as Dc) as Void {
        var r = width / 2;
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(Math.ceil(2 * _k).toNumber());
        dc.drawCircle(locX + r, locY + r, r - 2 * _k);
        dc.setPenWidth(1);
    }
}
