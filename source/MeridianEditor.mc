import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Garmin's own watch face editor (API 5.1: fēnix 8, Venu 4 and other newer
// watches), which these watches use instead of the Customize menu in
// MeridianSettings.mc. resources/configs/watchface.xml offers a style
// (seconds hand and status icons) and the accent color. A choice made there
// is copied into the same properties as the phone app, so the face reads
// one set of settings and the Connect IQ app shows what the watch shows.
//
// The last editor choice copied is kept in storage, so a choice is copied
// only when it changes: a later change in the phone app stays until the
// next edit on the watch, and updating Meridian keeps the phone choices.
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

    // When the face starts: copy a choice made in the editor since the
    // last start (or while another copy of the face ran)
    (:editor)
    function syncAtStart() as Void {
        if (!(Application has :WatchFaceConfig)) {
            return;
        }
        try {
            sync(null, false);
        } catch (e) {
        }
    }

    // Watches without the editor (monkey.jungle excludes :editor code for
    // them, since their SDK files lack WatchFaceConfig)
    (:noEditor)
    function syncAtStart() as Void {
    }

    // Copies the editor's choice for a configuration (null: the active one)
    // into the properties. Without force, only when it differs from the
    // last one copied, and the first time only notes it, so updating keeps
    // the phone-app settings. Returns whether a property changed.
    (:editor)
    function sync(id as Application.WatchFaceConfig.Id?, force as Boolean) as Boolean {
        var settings = Application.WatchFaceConfig.getSettings(id);
        if (settings == null) {
            return false;
        }
        var accent = accentIndex(settings.accentColor);
        var style = styleOf(settings.styleId);

        var last = Application.Storage.getValue(SEEN_KEY);
        if (!force) {
            if (!(last instanceof Array)) {
                Application.Storage.setValue(SEEN_KEY, [accent, style]);
                return false;
            }
            var prev = last as Array<Number>;
            if (prev.size() == 2 && prev[0] == accent && prev[1] == style) {
                return false;
            }
        }
        Application.Storage.setValue(SEEN_KEY, [accent, style]);
        return copy(accent, style);
    }

    // Writes an accent index and a style id (-1: not chosen) into the
    // properties the face and the phone app use
    function copy(accent as Number, style as Number) as Boolean {
        var changed = false;
        if (accent >= 0) {
            Application.Properties.setValue("AccentColor", accent);
            changed = true;
        }
        if (style >= 0) {
            Application.Properties.setValue("ShowSeconds", showsSeconds(style));
            Application.Properties.setValue("ShowStatusIcons", showsIcons(style));
            changed = true;
        }
        return changed;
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
