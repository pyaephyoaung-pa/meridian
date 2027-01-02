import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Digits-only keypad for the calorie goal, opened by "Type a number" in
// Customize. Garmin's own keyboard (WatchUi.TextPicker) has letters and
// can't be told to show digits only.
//
// Touch: tap the keys. Buttons: UP and DOWN move the outline, START presses
// the key in it. It starts on OK, so on a watch with no UP and DOWN the
// START button confirms.
module MeridianKeypad {

    // Keys by index, row by row: 1 2 3 / 4 5 6 / 7 8 9 / delete 0 OK
    const KEY_COUNT  = 12;
    const KEY_DELETE = 9;
    const KEY_OK     = 11;

    const MAX_DIGITS = 4;

    // Layout as fractions of the screen size (every supported watch is round)
    const COL_X    = [0.27, 0.50, 0.73];
    const ROW_Y    = [0.355, 0.505, 0.655, 0.805];
    const KEY_W    = 0.21;
    const KEY_H    = 0.135;
    const VALUE_Y  = 0.135;
    const RANGE_Y  = 0.235;

    function centerX(key as Number, width as Number) as Number {
        return ((COL_X as Array<Float>)[key % 3] * width).toNumber();
    }

    function centerY(key as Number, height as Number) as Number {
        return ((ROW_Y as Array<Float>)[key / 3] * height).toNumber();
    }

    // The key at a tap, or null above the keys. Gaps and the screen's edge
    // belong to the nearest key.
    function keyAt(x as Number, y as Number, width as Number, height as Number) as Number? {
        var top = ((ROW_Y as Array<Float>)[0] - KEY_H / 2) * height;
        if (y < top) {
            return null;
        }
        var step = ((ROW_Y as Array<Float>)[1] - (ROW_Y as Array<Float>)[0]) * height;
        var row = ((y - top) / step).toNumber();
        var left = ((COL_X as Array<Float>)[0] + (COL_X as Array<Float>)[1]) / 2 * width;
        var right = ((COL_X as Array<Float>)[1] + (COL_X as Array<Float>)[2]) / 2 * width;
        var col = (x < left) ? 0 : ((x < right) ? 1 : 2);
        return ((row > 3) ? 3 : row) * 3 + col;
    }

    // The digit a key types, or null for delete and OK
    function digitOf(key as Number) as Number? {
        if (key == KEY_DELETE || key == KEY_OK) {
            return null;
        }
        return (key == 10) ? 0 : key + 1;
    }
}

// The number being typed. It starts as the current goal, which the first
// digit replaces; delete edits it instead.
class MeridianGoalEntry {

    var value as Number;
    private var _fresh as Boolean = true;

    function initialize(goal as Number) {
        value = goal;
    }

    function type(digit as Number) as Void {
        if (_fresh) {
            value = 0;
            _fresh = false;
        }
        var next = value * 10 + digit;
        if (next.toString().length() <= MeridianKeypad.MAX_DIGITS) {
            value = next;
        }
    }

    function delete() as Void {
        _fresh = false;
        value = value / 10;
    }

    // OK works only within the setting's range
    function isValid() as Boolean {
        return value >= Meridian.CALORIE_GOAL_MIN && value <= Meridian.CALORIE_GOAL_MAX;
    }

    function text() as String {
        return (value == 0) ? "_" : value.toString();
    }
}

class MeridianKeypadView extends WatchUi.View {

    var entry as MeridianGoalEntry;
    var focus as Number = MeridianKeypad.KEY_OK;
    var width as Number = 0;
    var height as Number = 0;

    function initialize(goal as Number) {
        View.initialize();
        entry = new MeridianGoalEntry(goal);
    }

    function onLayout(dc as Dc) as Void {
        width = dc.getWidth();
        height = dc.getHeight();
    }

    // The largest text font that fits a height
    private function fontFor(dc as Dc, room as Number) as FontDefinition {
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY]
            as Array<FontDefinition>;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getFontHeight(fonts[i]) <= room) {
                return fonts[i];
            }
        }
        return Graphics.FONT_XTINY;
    }

    function onUpdate(dc as Dc) as Void {
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var valid = entry.isValid();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var kw = (MeridianKeypad.KEY_W * width).toNumber();
        var kh = (MeridianKeypad.KEY_H * height).toNumber();
        var font = fontFor(dc, (kh * 1.1).toNumber());

        dc.drawText(width / 2, (MeridianKeypad.VALUE_Y * height).toNumber(), font, entry.text(), center);
        // Amber while the number is out of range
        dc.setColor(valid ? 0xAAAAAA : 0xFFAA00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(width / 2, (MeridianKeypad.RANGE_Y * height).toNumber(), Graphics.FONT_XTINY,
            Meridian.CALORIE_GOAL_MIN + "-" + Meridian.CALORIE_GOAL_MAX + " kcal", center);

        for (var key = 0; key < MeridianKeypad.KEY_COUNT; key++) {
            var x = MeridianKeypad.centerX(key, width);
            var y = MeridianKeypad.centerY(key, height);
            dc.setColor(0x2A2A2A, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x - kw / 2, y - kh / 2, kw, kh, kh / 2);
            if (key == focus) {
                dc.setPenWidth(2);
                dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
                dc.drawRoundedRectangle(x - kw / 2, y - kh / 2, kw, kh, kh / 2);
            }
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            var digit = MeridianKeypad.digitOf(key);
            if (digit != null) {
                dc.drawText(x, y, font, digit.toString(), center);
                continue;
            }
            // Signs rather than words, so there is nothing to translate
            var r = kh / 5;
            dc.setPenWidth((kh / 12 > 2) ? kh / 12 : 2);
            if (key == MeridianKeypad.KEY_OK) {
                dc.setColor(valid ? 0x55FF55 : 0x555555, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(x - r * 3 / 2, y, x - r / 2, y + r);
                dc.drawLine(x - r / 2, y + r, x + r * 3 / 2, y - r);
            } else {
                dc.drawLine(x - r * 3 / 2, y, x + r * 3 / 2, y);
                dc.drawLine(x - r * 3 / 2, y, x - r / 2, y - r);
                dc.drawLine(x - r * 3 / 2, y, x - r / 2, y + r);
            }
        }
        dc.setPenWidth(1);
    }
}

class MeridianKeypadDelegate extends WatchUi.InputDelegate {

    private var _view as MeridianKeypadView;
    private var _item as WatchUi.MenuItem;
    private var _parent as MeridianSettingsMenu;

    function initialize(view as MeridianKeypadView, item as WatchUi.MenuItem, parent as MeridianSettingsMenu) {
        InputDelegate.initialize();
        _view = view;
        _item = item;
        _parent = parent;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var at = evt.getCoordinates();
        var key = MeridianKeypad.keyAt(at[0], at[1], _view.width, _view.height);
        if (key != null) {
            press(key);
        }
        return true;
    }

    // Back (KEY_ESC) and a swipe right stay the watch's own: they close the
    // keypad and change nothing
    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        var key = evt.getKey();
        if (key == WatchUi.KEY_ENTER) {
            press(_view.focus);
        } else if (key == WatchUi.KEY_DOWN) {
            _view.focus = (_view.focus + 1) % MeridianKeypad.KEY_COUNT;
        } else if (key == WatchUi.KEY_UP) {
            _view.focus = (_view.focus + MeridianKeypad.KEY_COUNT - 1) % MeridianKeypad.KEY_COUNT;
        } else {
            return false;
        }
        WatchUi.requestUpdate();
        return true;
    }

    private function press(key as Number) as Void {
        var digit = MeridianKeypad.digitOf(key);
        if (digit != null) {
            _view.entry.type(digit);
        } else if (key == MeridianKeypad.KEY_DELETE) {
            _view.entry.delete();
        } else if (_view.entry.isValid()) {
            MeridianSettings.choose(MeridianSettings.CALORIE_GOAL, _view.entry.value);
            _item.setSubLabel(MeridianSettings.currentLabel(MeridianSettings.CALORIE_GOAL));
            _parent.refreshSubLabel(MeridianSettings.CALORIE_GOAL);
            _parent.showPending();
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }
        WatchUi.requestUpdate();
    }
}
