import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Press and hold a subdial to open the native glance/widget of the metric
// it shows (chosen in settings), or the date to open the calendar when
// the line under it shows the next event (or the sunrise glance, on a
// watch that has one, when it shows the sun times).
// onPress is the touch-and-hold event; a running watch face gets no plain
// taps (WatchFaceDelegate.onTap only fires in watch face config mode).
class MeridianDelegate extends WatchUi.WatchFaceDelegate {

    private var _view as MeridianView;

    function initialize(view as MeridianView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    // MIP low power with the seconds hand: the partial updates took more
    // than the watch allows, so it stops them; the view drops the hand
    function onPowerBudgetExceeded(powerInfo as WatchUi.WatchFacePowerInfo) as Void {
        _view.onPowerBudgetExceeded();
    }

    // Garmin's watch face editor (MeridianEditor.mc): a style, accent color
    // or gauge metric picked there shows on the face right away, as it is
    // browsed, and is saved once it is applied
    (:editor)
    function onWatchFaceConfigEdited(options as {
                :configId as Application.WatchFaceConfig.Id,
                :type as WatchUi.WatchFaceConfigType?,
                :committed as Boolean
            }) as Void {
        var id = options[:configId] as Application.WatchFaceConfig.Id?;
        if (id != null && MeridianEditor.edited(id, options[:type] == null, options[:committed] == true)) {
            MeridianSettings.apply();
        }
    }

    // In the editor: a tap on a gauge selects it
    (:editor)
    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var xy = evt.getCoordinates();
        var slot = Meridian.pressedRegister(xy[0], xy[1], System.getDeviceSettings().screenWidth / Meridian.SIZE);
        if (slot < 0) {
            return false;
        }
        try {
            setSelectedComplication(slot + 1);
            return true;
        } catch (e) {
            return false;    // not in the editor
        }
    }

    // In the editor: what to highlight for the gauge being edited
    (:editor)
    function getComplicationDrawable(ref as Application.WatchFaceConfig.ComplicationRef)
            as WatchUi.Drawable or WatchUi.ComplicationDrawableRef or Null {
        var id = ref.uniqueIdentifier;
        if (id == null || id < 1 || id > 3) {
            return null;
        }
        return new MeridianGaugeRing(id - 1, System.getDeviceSettings().screenWidth / Meridian.SIZE);
    }

    function onPress(evt as WatchUi.ClickEvent) as Boolean {
        var xy = evt.getCoordinates();
        var k = System.getDeviceSettings().screenWidth / Meridian.SIZE;

        var type = null as Complications.Type?;
        var slot = Meridian.pressedRegister(xy[0], xy[1], k);
        if (slot >= 0) {
            // A register takes the press even when its metric has no glance
            // (distance): the date area overlaps the side registers' tops
            type = Meridian.COMPLICATIONS[Meridian.slotMetric(slot)] as Complications.Type?;
        } else if (Meridian.inDateArea(xy[0], xy[1], k)) {
            var line = Meridian.dateSlot();
            if (line == Meridian.D_EVENT) {
                type = Complications.COMPLICATION_TYPE_CALENDAR_EVENTS;
            } else if (line == Meridian.D_SUN) {
                type = Complications.COMPLICATION_TYPE_SUNRISE;
            }
        }

        // Not on a register or the date, a metric without a glance
        // (distance), or the watch doesn't offer that metric's glance
        if (type == null) {
            return false;
        }
        try {
            Complications.exitTo(new Complications.Id(type));
            return true;
        } catch (e) {
            return false;
        }
    }
}
