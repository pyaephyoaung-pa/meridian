# Meridian

A three-register analog watch face for round-screen Garmin watches, AMOLED and MIP (Venu, vivoactive, Forerunner, fēnix, epix, Enduro, MARQ and more; see [Supported watches](#supported-watches)), written in Monkey C for Connect IQ.

## Face

The date window ("TUE 1 Dec": weekday in the label color, day and short month in the accent color) sits at 12. The month name follows the watch language; Chinese and Japanese read "12月1日", Korean "12월 1일". A line under it can show the digital time, a second time zone, your next calendar event or the next sunrise or sunset (see [Date window](#date-window)). The three registers at 9, 3 and 6 o'clock each show a metric chosen in settings (see [Settings](#settings)); by default heart rate, Body Battery and watch battery. `--` means no reading yet, or a metric the watch doesn't offer.

| Metric | Label | Gauge | Color |
|---|---|---|---|
| Heart rate | BPM | 40–200 bpm | Rose |
| Body Battery | ENERGY | 0–100 | Sky |
| Watch battery | BATTERY | 0–100%; at 20% or less amber, with the label switching to "LOW" | Sage |
| Stress | STRESS | 0–100 | Lavender |
| Steps | STEPS | progress to the step goal | Teal |
| Floors climbed | FLOORS | progress to the floors goal | Khaki |
| Intensity minutes (this week; the setting and help text say so) | INTENSITY | progress to the weekly goal | Gold |
| Calories | KCAL | progress to the **Calorie goal** setting, 1,000–6,000 kcal, 3,000 by default (there is no calorie-goal API) | Orange |
| Pulse Ox | SPO2 | 70–100% | Pink |
| Respiration | BRPM | 0–30 breaths per minute | Aqua |
| Sleep score | SLEEP | 0–100 | Indigo |
| Distance (today) | KM or MI | 0–10 km or 0–6 mi (there is no distance-goal API) | Lime |
| Active calories | ACTIVE | 0–1,000 kcal | Peach |
| Altitude | M or FT | 0–3,000 m or 0–10,000 ft | Copper |
| Barometric pressure (sea level) | HPA or INHG | 950–1,050 hPa | Steel |
| Temperature (weather) | TEMP | −20–40 °C | Coral |
| VO2 max (running) | VO2MAX | 20–70 ml/kg/min | Mint |
| Recovery time | RECOVERY | 0–96 h, shown as "18h" | Orchid |
| Solar intensity | SOLAR | 0–100% | Sun yellow |

Distance, altitude and temperature follow the watch's unit settings (Settings → System → Units). The API doesn't expose the barometer's own unit setting, so pressure follows the temperature unit: inHg with °F, hPa with °C. Distance shows one decimal ("5.2", from 100 "123"), inHg two ("29.92", or "29.9" when that doesn't fit) and temperature whole degrees ("21°"). Distance has no glance of its own, so press-and-hold does nothing on it; active calories opens the Calories glance.

The colors are for AMOLED; MIP screens get their own from their 64-color palette (see [MIP screens](#mip-screens)).

Values are shown as precisely as fits the register at the current text size: "8432", or "8.4k" at the largest text sizes; 10,000 and up as "12.3k", or "12k" when that doesn't fit. The decimal separator follows the watch language ("12,3k" in German, French, Spanish, Italian, Portuguese and Dutch). A label wider than the register (long translations such as "INTENSIDADE") first loses its letter-spacing, then drops to a smaller font.

- Faceted near-white sword hands (hour 22 px, minute 16 px wide in the 454 px design), 3 px accent seconds hand with counterweight ring
- Minute track with bright 5-minute marks, 7 px ivory hour indices, double accent bar at 12; or Roman numerals at some or all hours, or the numbers 1 to 12 (Hour markers setting)
- Each register is a 270° gauge opening at the bottom, with icon, value and label
- On touchscreen watches, press and hold a register to open the Garmin glance for the metric it shows. Connect IQ watch faces receive touch-and-hold only, not plain taps. The Forerunner 255 family has no touchscreen, so there the registers only display.
- Status icons on a short arc above the date window: phone disconnected, unread notifications with their count ("99+" from 100), Do Not Disturb and alarm set. Only the icons that apply are shown, centered on 12; with none, the arc is empty. They can be turned off in settings.
- Black ground, so most AMOLED pixels stay off

**Always-on mode:** outlined hands, hour dots, the date, outlined status icons and a dim row of the three registers' metrics (unless **Always-on metrics** is off), in register order (battery and Pulse Ox with %; a battery at 20% or less is drawn in dim amber). No seconds hand. Every minute the whole layout jumps to the next of 25 positions on a 5×5 grid (±10 px), moving at least 10 px on each axis in a changing direction, so wear is spread out and no position repeats within 25 minutes. The face checks the system display mode as well as the sleep callbacks, so it never draws the full face in always-on, and it draws nothing while the display is off.

**Low power on MIP screens:** a MIP screen never turns off and can't burn in, so it keeps the full face in low power instead of the always-on view above. The face is only redrawn once a minute there, so by default the seconds hand shows only while the watch is awake (a few seconds after you raise your wrist or press a button).

The **Wrist down → Seconds hand** setting (MIP watches only) keeps it moving in low power. Once a minute `onUpdate` draws the face without the seconds hand into a second offscreen buffer (`_frame`, 8 bits per pixel on MIP: 78 kB at 280 px, made only when the setting is on) and copies it to the screen. Each second `onPartialUpdate` sets the clip to the box that holds both the last hand and the new one (`Meridian.secondsBox`: the line, its counterweight ring and the center cap), copies that part of the buffer back and draws the new hand. That keeps each call to a clipped copy, a line and a few circles, since the watch limits how long partial updates may take on average. If the watch reports the limit was exceeded (`onPowerBudgetExceeded` in `MeridianDelegate`), it stops calling them, and the face drops the hand from the next minute's redraw until it is restarted, rather than leave a hand that doesn't move. The setting needs **Seconds hand** on, and it uses more battery.

## Supported watches

Every **round color** watch on Connect IQ 4.2 or newer: 69 device profiles in all, 50 AMOLED and 19 MIP, from 218 px (Forerunner 255S) to 466 px (fēnix 9 Pro 51mm). The layout is drawn in a 454 px design space and scaled to the screen, so every size gets the same layout.

### AMOLED

| Family | Models |
|---|---|
| Venu | 2, 2 Plus, 2S, 3, 3S, 4 41mm, 4 45mm / D2 Air X15 |
| vívoactive | 5, 6 |
| Forerunner | 70, 165, 165 Music, 170, 170 Music, 265, 265S, 570 42mm/47mm, 965, 970 |
| fēnix | 8 43mm, 8 47mm/51mm (and tactix 8, quatix 8), 8 Pro, 9 43mm, 9 47mm/51mm, 9 Pro 43mm/47mm/51mm, E |
| epix | Gen 2 (and quatix 7 Sapphire), Pro 42mm, Pro 47mm (and quatix 7 Pro), Pro 51mm (and D2 Mach 1 Pro, tactix 7 AMOLED) |
| MARQ | Gen 2, Gen 2 Aviator, Gen 3 |
| Others | Approach S50, S70 42mm/47mm, S72 43mm/47mm; Descent G2, Mk3 43mm, Mk3i 51mm; D2 Air X10, Mach 1, Mach 2, Mach 2 Pro; Instinct 3 AMOLED 45mm/50mm |

**Fonts differ by watch.** The face asks for Roboto and Roboto Condensed by name. Watches that lack them use their own system fonts instead:
- No Roboto at all (Venu 2/2 Plus/2S, vívoactive 5, D2 Air X10, Descent G2, Approach S50, Instinct 3 AMOLED): labels come out a little larger, and the always-on row may show "8k" where other watches show "8.4k".
- Roboto Condensed only (epix, MARQ Gen 2, Approach S70, Descent Mk3, D2 Mach 1): numbers and the date are in the watch's bold system font.

Everything still fits. Watches without vector fonts have no `Graphics.VectorFont` class at all, so `drawStr` checks that the class exists before testing a font against it. The sleep-score complication is referenced by its number (42) because it was added in API 6.0.2; on older firmware the face builds and shows `--` for it.

### MIP screens

Every round MIP (memory-in-pixel, transflective) watch on Connect IQ 4.2 or newer: 19 device profiles, all with 64-color screens, at 218, 240, 260 and 280 px.

| Family | Models |
|---|---|
| fēnix | 7 (and quatix 7), 7S, 7X (and tactix 7, quatix 7X Solar, Enduro 2), 7 Pro / 7S Pro / 7X Pro (with and without Wi-Fi), 8 Solar 47mm, 8 Solar 51mm (and tactix 8 Solar), 9 Pro Solar 47mm / 51mm |
| Enduro | 3, 4 (Enduro 2 uses the fēnix 7X profile) |
| Forerunner | 255, 255 Music, 255S, 255S Music, 955 / Solar |

The other round MIP watches (fēnix 5/6, Forerunner 245/745/945, vívoactive 3/4, MARQ Gen 1, Descent Mk2, Enduro, Approach S62...) are below Connect IQ 4.2, which the face's complications need.

What changes on MIP (the face checks `DeviceSettings.requiresBurnInProtection`, which is false there):
- **Palette.** These screens show 64 colors, two bits per channel (`00`, `55`, `AA`, `FF`), and round every other color to the nearest one, which would turn the face's warm grays olive or pink and merge several metric colors. So the face uses colors from that palette: white hands, indices and values; `#AAAAAA` labels and minute ticks; `#555555` gauge tracks; accents Champagne `#FFAA55`, Ivory `#FFFFFF`, Sky `#55AAFF`, Rose `#FF5555`, Sage `#55FF55`, Gold `#FFFF55`, Lavender `#AAAAFF`, Silver `#AAAAAA`; low battery `#FFAA00`. Metric colors: heart rate `#FF5555`, Body Battery `#55AAFF`, battery `#55FF55`, stress `#AAAAFF`, steps `#55AAAA`, floors `#AAAA55`, intensity `#FFFF55`, calories `#FFAA55`, Pulse Ox `#FF55AA`, respiration `#55FFFF`, sleep `#5555FF`, distance `#AAFF55`, active calories `#FFAAAA`, altitude `#AA5500`, pressure `#AAFFFF`, temperature `#FF5500`, VO2 max `#55FFAA`, recovery `#AA55FF`, solar `#FFFF00`.
- **Hands** are flat white: a lighter facet would only dim them on a reflective screen. The near-black register hairline is left out (it would round to black).
- **Low power** keeps the full face, without the seconds hand unless **Wrist down → Seconds hand** is on (see above).
- **Fonts.** Most have Roboto Condensed only, like the epix (fēnix 9 Pro Solar 51mm has every face). The Forerunner 255 family has no vector fonts at all, and its smallest system font (bold Roboto) made labels too wide on the 218 px 255S. These watches carry bundled Roboto Condensed bitmap fonts for the labels (`resources-labels-218/260`, 12/9 px and 14/11 px, generated by `tools/bmfont.swift`), selected in `monkey.jungle`; numbers and the date use their system fonts.
- **Touch.** The Forerunner 255 family has no touchscreen, so press-and-hold isn't available there; the settings help says "On touchscreen watches".

**Not supported:** rectangular screens (Venu Sq 2, Venu X1), monochrome screens (Instinct 2/3 Solar, Instinct E, Descent G1), Instinct Crossover AMOLED (its physical hands sit over the screen) and watches below Connect IQ 4.2.

## Settings

Edit in the Connect IQ app or Garmin Connect, or on the watch (or in the simulator: File → Edit Persistent Storage → Edit Application.Properties data). Phone settings only reach the watch when the face is installed from the Connect IQ Store; a sideloaded copy keeps the defaults. The "Gauges" group's description explains press-and-hold, the short labels and what `--` means, since Garmin Connect has no other place for help text.

| Group | Setting | Options | Default |
|---|---|---|---|
| Gauges | Left gauge (9 o'clock) | Any metric in the table above | Heart rate |
| Gauges | Right gauge (3 o'clock) | Any metric | Body Battery (steps on a watch without it) |
| Gauges | Bottom gauge (6 o'clock) | Any metric | Watch battery |
| Appearance | Accent color | Champagne, Ivory, Sky, Rose, Sage, Gold, Lavender, Silver | Champagne |
| Appearance | Gauge color | Each metric's color, Accent color, Ivory | Each metric's color |
| Appearance | Gauge labels | On / Off | On |
| Appearance | Hour markers | Bars; Roman XII and VI; Roman XII, III, VI and IX; Roman, every hour; 1 to 12, every hour | Bars |
| Appearance | Seconds hand | On / Off | On |
| Appearance | Status icons | On / Off | On |
| Wrist down (MIP only) | Seconds hand | On / Off | Off |
| Always-on (AMOLED only) | Always-on metrics | On / Off | On |

**On the watch:** press and hold the face (or hold UP on watches without a touchscreen) and choose **Customize**. Choices are kept in memory until **Save**, the first item, is chosen; leaving without it drops them. It isn't called Apply because the watch's own list, one level up, has an Apply that sets the watch face, and the two were easy to mix up. The menu (`MeridianSettings.mc`, opened by `MeridianApp.getSettingsView`) has every setting above and in the Date window group, with the current choice under each name, except the second time zone's name, which needs typing and stays in the phone app. The **Calorie goal** is a number field in the phone app (any whole number from 1,000 to 6,000 kcal) and a list on the watch in steps of 100. Above the list, **Type a number** shows the current goal and opens a digits-only keypad for any other (`MeridianKeypad.mc`; Garmin's own keyboard always has letters). Its OK key works only for a number in range (`Meridian.CALORIE_GOAL_*`, `Meridian.calorieGoalOf`). It writes the same properties as the phone app, so the two always agree, and the face reloads them. The watch may start the face again before it has stored the properties (seen on a Venu 4), so saved choices are also handed to the next start through storage (`MenuSaved`). `tools/check_resources.py` checks its lists against `settings.xml`, so a new setting or choice there fails CI until the menu has it too.

**Watches with Garmin's watch face editor** (fēnix 8, Venu 4 and other newer watches) show **Customize** only for faces that support that editor: pressing and holding Meridian 1.8.0 on a Venu 4 offered only Apply and Delete. There the watch runs the menu in an app of its own, with the face under it, and closing the menu leaves that face on screen, deaf to taps. The app can't close it (on a Venu 4 `System.exit` does nothing and a second `popView` isn't allowed), so it says to swipe right, which goes back to the watch's list. Leaving out `getSettingsView` doesn't help: the watch still shows Customize, and choosing it shows only that face. The simulator does none of this, so try changes to the menu on a watch. Meridian supports the editor too (`resources/configs/watchface.xml`, `MeridianEditor.mc`): it offers a style (seconds hand and status icons, both, one or neither), the eight accent colors and the metric of each gauge (tap a gauge to select it). On a Venu 4, the gauges are under Data, below Styles in the same list as Customize. The editor lists Garmin's complications, so distance and active calories, which have none, are only in Customize and the phone app, like the other settings. The face shows a choice as you browse, through `MeridianDelegate.onWatchFaceConfigEdited`, but keeps it in memory only; once the edit is applied (`:committed`), it is copied into the same properties as the phone app, so the Connect IQ app shows it too. The last editor choices are kept in storage, and each is copied only when it changes: a later change in Customize or the phone app stays until that setting is edited in the editor, and updating Meridian keeps the choices made before. After such a change, the editor still shows its own last choice for that setting; to pick that same one, go to another and back. Only the watches with Connect IQ 6.0.3 device files have the editor: `monkey.jungle` lists them, and the others' builds leave out the `:editor` code, since their device files lack `WatchFaceConfig`. CI doesn't try the editor; to try it by hand, run the face in the simulator and choose File > Edit Watch Face.

The same metric can sit in more than one register. Which metrics a watch offers depends on its sensors and firmware; one it doesn't offer shows `--`, and press-and-hold does nothing there.

Body Battery is the exception, since it is the right register's default: on a watch that doesn't offer the Body Battery complication, a register set to Body Battery shows steps instead, or, if steps are already on the face, the first of calories, intensity minutes and floors that isn't (`Meridian.withStandIns`). Press-and-hold then opens that metric's glance. The check runs on the watch, so it needs no device list; none of the watches supported today is known to lack Body Battery. The setting values are the `Meridian.M_*` constants in `MeridianView.mc`, so new metrics must be added at the end of the list. A new metric needs an entry in each per-metric table (`Meridian.COMPLICATIONS`, `METRIC_COLORS`, `MIP_METRIC_COLORS`, `ICONS`, the labels in `MeridianView.initialize`), a higher `METRIC_COUNT`, a reading in `MeridianData` and the same new entry in all three lists in `settings.xml`. The unit tests check the tables against `METRIC_COUNT`, and `tools/check_resources.py` the settings lists.

The "Appearance" group's description explains the status icons. The "Wrist down" group is only on MIP watches: `monkey.jungle` adds `resources-mip` to their resource path, and its `settings.xml` adds the group after the others. AMOLED watches show the separate always-on face when the wrist is down, so they don't get it. Its `LowPowerSeconds` property is in `resources/settings/properties.xml` for every watch, so reading it never fails. The "Always-on" group is its counterpart on AMOLED watches: `monkey.jungle` adds `resources-amoled` to their resource path, and its one setting, **Always-on metrics** (`AodMetrics`), turns off the always-on row of the three metrics, for just the hands, the date and the status icons. Its property is likewise in `properties.xml` for every watch. `tools/check_package_settings.py` checks both groups in the built package against each watch's screen type, so a watch missing from either list in `monkey.jungle` fails CI.

The accent color is used for the 12 o'clock bar (or XII), date number, seconds hand and center cap. With Ivory, the seconds hand and center cap stay champagne so they don't blend into the ivory hour and minute hands.

**Gauge color** sets the color of the three registers' gauge arcs and icons: each metric's own color (the table above; MIP watches use their palette's), the accent color, or ivory (white on MIP), the color of the values. The low-battery amber still overrides it. `Meridian.gaugeColor` picks the color, and the values are the `Meridian.G_*` constants, so new choices go at the end of the list. Only the phone app and the on-watch menu offer it: the watch face editor on the fēnix 8 and Venu 4 has the style and accent color only.

**Gauge labels** off leaves out the label under each register ("BPM", "ENERGY"), for a plainer face: the gauge's opening at the bottom stays, and nothing else moves. The icon still says which metric a register shows, but the units that only the label gives go too (KM or MI, M or FT, HPA or INHG). A watch battery at 20% or less still reads "LOW", so the warning is never shown in color alone (`Meridian.registerLabel`). Like Gauge color, it is in the phone app and the on-watch menu only.

**Hour markers** puts Roman numerals in place of the bars: at 12 and 6, at 12, 3, 6 and 9, or at every hour; the other hours keep their bars. As on a watch dial, each numeral turns with its hour, its top toward the bezel; IIII to VIII are turned around, top toward the center, so none reads upside down. 4 is IIII, the watchmakers' numeral. XII is in the accent color and replaces the double bar, the others are ivory (white on MIP). The numerals are built from strokes (`Meridian.romanQuads`: I a bar, V and X two strokes each) and drawn as polygons, since Connect IQ can't turn text: so they turn to any angle and look the same on every watch, including the Forerunner 255 family, which has no vector fonts. Each takes the place of its hour's bright mark on the minute track, like the numbers below, which leaves that mark out (`ROMAN_R` 207: r 193–221, 28 px tall, strokes as heavy as the bars). Hours left with bars keep their marks. V and X are 16 px wide, so VIII, the widest at 38.5 px, clears the minute ticks on either side by about 2 px. On the track the numerals are well clear of the label under the 6 o'clock register, even at 1.4× text. The status icons above the date clear XI, XII and I: their arc ends 26 px inside the numerals (r 167 against 193), checked with all four icons and "99+" shown.

**1 to 12, every hour** shows upright numbers instead, 12 in the accent color, in Roboto Condensed Bold at 36 px (a system font on watches without Roboto or vector fonts, such as the Venu 2 and the Forerunner 255 family). They are part of the dial, so they don't follow Font Scale. Each number takes the place of its hour's bright mark on the minute track, which leaves those marks out: its center moves in until its box, at its hour's angle, ends 2 px past the track (`Meridian.arabicRadius`, r 221), so the wide 10 and 11 sit a little further in. Numbers and numerals inside the track, where the bars are, put "11" against the status icons on the Forerunner 255S, and the hour marks beside the numbers read as a minus ("-9").

The always-on face keeps its hour dots. The values are the `Meridian.H_*` constants, so new choices go at the end of the list. Like Gauge color, it is in the phone app and the on-watch menu only.

### Date window

The window at 12 always shows the weekday, day and short month, without a frame: until 1.9.0 a thin rounded box was drawn around them. The window's height still places the line under it and the date's press area. The **Date window** settings group can add that line, also without a frame: the label part in the ash label color, the time or event in ivory (white on MIP). Always-on (AMOLED) shows the same line in the dim always-on color, and MIP low power keeps it too.

| Setting | Options | Default |
|---|---|---|
| Line under the date | Nothing, Digital time, Second time zone, Next calendar event, Sunrise and sunset | Nothing |
| Second time zone | Fixed UTC offset, or one of 38 cities that follow their daylight saving time | Fixed UTC offset |
| Second time zone (UTC offset) | UTC−12 to UTC+14, including the half- and quarter-hour zones; used with Fixed UTC offset | UTC |
| Second time zone name | Up to 5 letters; empty shows the city's code (such as NYC) or the offset | Empty |

| Choice | Line under `TUE 1 Dec` |
|---|---|
| Nothing | (none) |
| Digital time | The time, in the watch's 12/24-hour setting (no AM/PM), e.g. `14:05` |
| Second time zone | The zone's name (or the city's code, or the offset) and the time there, e.g. `NYC 9:05`, `UTC+5:30 18:35` |
| Next calendar event | "NEXT" and the value of Garmin's calendar events complication (`COMPLICATION_TYPE_CALENDAR_EVENTS`), as Garmin formats it, e.g. `NEXT 15:30`; a title too long for the line is cut with "…" |
| Sunrise and sunset | Whichever comes next, e.g. `SUNRISE 6:42`, then from sunrise `SUNSET 17:48` |

- The times come from `Gregorian.info`, or `Gregorian.utcInfo` plus the offset; 12/24 hours from `System.getDeviceSettings().is24Hour`.
- **Second time zone cities.** The cities, west to east: Honolulu, Anchorage, Los Angeles, Denver, Phoenix, Chicago, Mexico City, New York, Santiago, São Paulo, Buenos Aires, London, Paris, Berlin, Cairo, Athens, Johannesburg, Istanbul, Moscow, Dubai, Karachi, New Delhi, Kathmandu, Dhaka, Yangon, Bangkok, Jakarta, Singapore, Hong Kong, Beijing, Taipei, Perth, Seoul, Tokyo, Adelaide, Brisbane, Sydney and Auckland. Each has an IATA city or airport code (`Meridian.CITY_CODES`, shown when the zone has no name), its standard offset (`CITY_STD`) and a daylight saving rule (`CITY_DST`): none, US and Canada, the EU and UK, south-east Australia, New Zealand, Chile or Egypt. `Meridian.isDst` works out the rule's changes for the year, to the minute, and the face works the offset out again at each quarter hour. A city's setting value is its index + 1 (0 is Fixed UTC offset), so new cities go at the end of the lists, with their names in every `strings.xml`; `tools/check_resources.py` checks the tables and the setting have one entry per city and the label fonts have the codes' characters.
- The rules are in the code, not taken from the watch: `Gregorian.localMoment` looks a location's time zone up in the firmware's own database, but the simulator's (SDK 9.3) is out of date, with daylight saving still in Mexico City (ended 2022) and none in Cairo (back since 2023), and a watch's may be too. The unit tests check each rule at its 2026 changes, and the rules were checked against the IANA time zone database (2026f) every 15 minutes from 2024 to 2032 for all 38 cities. If a country changes its rules, the table needs an update and a new release. Fixed UTC offset never changes, as before.
- **Sunrise and sunset** come from Garmin's sunrise and sunset complications (`COMPLICATION_TYPE_SUNRISE`, `COMPLICATION_TYPE_SUNSET`: seconds after local midnight, worked out by the watch for where it last knew it was), subscribed only while the line shows them. `Meridian.sunEvent` shows the one due soonest, counting past midnight: after sunset that is the sunrise (today's time, within a minute or two of tomorrow's), and a sunset after midnight in a far-north summer still comes first. `--` until the watch has a time. On touchscreen watches, press and hold the date or the line to open the sunrise glance, on watches that have one. In the simulator the times are for its default position, or one set under Settings → Set Position, in the computer's time zone.
- The calendar complication is subscribed only while the line shows it. It shows `--` when there's no upcoming event, or on a watch or firmware without the complication. On touchscreen watches, press and hold the date or the line to open the calendar glance. The date's press area reaches down to the tops of the 9 and 3 o'clock registers; where they overlap, the register wins, even when it shows distance, which has no glance of its own.
- Window and line are in the static layer. With a time shown, the layer is redrawn once a minute to update it (instead of once a day).
- The window doesn't move, so the status icons above it stay clear. The line sits 6 px under the window (which grows with Font Scale above 1.0), between the tops of the 9 and 3 o'clock gauges. Its room is the gap between the two gauge rings at the height of its lowest ink, less 4 px each side (`Meridian.lineRoom`): about 154 px at the default text size on the 454 px design, 112 px at 1.4×, at most 180. On watches without vector fonts its height is measured from the system font.
- The label is in the register labels' condensed font. The time or event stays whole and the label gives way, in this order: its letter-spacing, then the smaller label font; then the value takes a smaller font (the weekday's, and for a time also the label font). If that still doesn't fit, the time stays whole and the label is cut ("UTC+…"); the label is never dropped, since a time alone would read as the local time. Only an event title too long for all of that is cut with "…".
- 1.6.0 measured the label in the weekday's wide, letter-spaced font against a fixed 120 px, which cut the time at the default text size ("NYC 22:…", "NEXT 1…"); 1.6.1 fixes it.

## Accessibility

Audited against WCAG 2.1 AA, adapted for a watch face.

- **Text size:** all text follows the watch's Font Scale setting (Settings → Display; 0.8–1.4× on Venu 4). Register labels scale up to 1.15× so they still fit between the registers and the hour indices. At the default size, values are about 2 mm tall and labels about 1.3 mm on the 45mm.
- **Contrast:** text is at least 6:1 on black. Graphics needed to read the face are at least 3:1: minute ticks are `#8A8478` (5.7:1; the 3:1 minimum was near-invisible on a real Venu 4), and each gauge's dim track ends in a 7.7:1 tick that marks the top of the scale. The register hairlines are decorative. On MIP the metric and accent colors are all at least 4:1 (indigo `#5555FF` is the lowest), labels and ticks `#AAAAAA` 9:1; the `#555555` tracks are decorative, like the AMOLED ones.
- **Status icons** are in the label color (`#8F897D` on AMOLED, `#AAAAAA` on MIP), the notification count in the value color and the weekday font. Each status has its own shape, so none relies on color.
- **Not color alone:** at 20% or less the battery label reads "LOW" as well as turning amber, even with Gauge labels off. In always-on mode the battery's icon and percentage turn dim amber; the percentage itself is the text cue there.
- **Hands over values:** the hour and minute hands sit on a 2 px black halo, so digits underneath stay distinct from the hand.
- **Language:** labels and settings are translated into German, French, Spanish, Italian, Portuguese, Dutch, Japanese, Korean and Simplified/Traditional Chinese (`resources-<lang>/strings`). The unit labels BPM, KCAL, SPO2 and BRPM stay in English. The Body Battery register is labelled "ENERGY" (Japanese "体力"), which fits under the register and says what the 0–100 score measures; the settings help text ties it to Body Battery. These translations have not been reviewed by native speakers yet. Chinese, Japanese and Korean text uses the watch's own CJK vector fonts at the same size as the Latin labels; Thai, Arabic and Hebrew use the system font for the watch's language, which keeps letter shaping and right-to-left order.
- **Motion:** no flashing; the seconds hand can be turned off.
- **Not possible on the platform:** Connect IQ watch faces have no accessibility tree and Garmin watches have no screen reader, so values can't be announced.

### Store description

The description on the Connect IQ Store listing, exactly as it is there: paste it as it is, since the line breaks and `•` bullets are part of it. It covers what the face itself can't explain. Change it here, in the pull request that changes what it describes, then on the Store at the next release ([RELEASE.md](RELEASE.md)).

```text
Meridian is a three-register analog face with the date at 12, and, if you like, the digital time, a second time zone, your next calendar event or the next sunrise or sunset under it. Choose what each register shows: heart rate, Body Battery, watch battery, stress, steps, floors, intensity minutes, calories, active calories, distance, Pulse Ox, respiration, sleep score, altitude, barometric pressure, temperature, VO2 max, recovery time or solar intensity. By default they show heart rate, Body Battery and watch battery.

On touchscreen watches, press and hold a register to open that metric's Garmin glance. "--" means there's no reading yet, or your watch doesn't offer that metric. "ENERGY" is your Garmin Body Battery, an energy score from 0–100. When the watch battery is at 20% or less, its register turns amber and reads "LOW".

Settings (in the Connect IQ app, or on the watch: press and hold the face, then Customize and Save; on the fēnix 8, Venu 4 and newer watches, the gauges, accent color, seconds hand and status icons are also in the watch's own face editor):
• Gauges: the metric for the left, right and bottom register, and the calorie goal that fills the calories gauge (3000 kcal unless you change it)
• Accent color: Champagne, Ivory, Sky, Rose, Sage, Gold, Lavender or Silver
• Gauge color: each metric's own color, the accent color or ivory
• Gauge labels: on or off (a low battery still reads "LOW")
• Hour markers: bars; Roman numerals at 12 and 6, at 12, 3, 6 and 9 or at every hour; or the numbers 1 to 12
• Seconds hand: on or off
• Status icons: on or off
• Date window: a line under the date with the digital time, a second time zone, your next calendar event or the next sunrise or sunset; for the second time zone, one of 38 cities that follow their daylight saving time or a fixed UTC offset, and a short name (the name only in the app)
• Wrist down (MIP watches only): keep the seconds hand moving when your wrist is down
• Always-on metrics (AMOLED watches only): show or hide the row of your three metrics in always-on mode

Text follows your watch's Font Scale setting. On AMOLED watches, always-on mode shows outlined hands, the date and, unless you turn it off, a dim row of your three metrics, and shifts slightly each minute to protect the display. MIP watches keep the full face when your wrist is down, and can keep the seconds hand moving too (Wrist down setting; uses more battery).

Works on round AMOLED Garmin watches: Venu 2/2 Plus/2S/3/3S/4, vívoactive 5/6, Forerunner 70/165/170/265/570/965/970, fēnix 8/9/E, epix (Gen 2)/Pro, MARQ (Gen 2/3), Descent G2/Mk3, Approach S50/S70/S72, D2 Air X10/X15/Mach and Instinct 3 AMOLED.

And on round MIP watches: fēnix 7/7S/7X and 7 Pro, fēnix 8 Solar, fēnix 9 Pro Solar, Enduro 2/3/4 and Forerunner 255/255S/955, with colors tuned for their 64-color screens.

Small icons above the date show when your phone is disconnected, how many notifications are unread, and when Do Not Disturb or an alarm is on. You can turn them off in settings.

Permissions: Meridian reads health data only to show it on the face. Nothing leaves your watch.
```

## Data sources

Only the metrics on the face are read or subscribed to (`MeridianData.mc`). Heart rate, battery and the `ActivityMonitor` counters are read every frame; altitude and the metrics after it in the table once a minute, or right away when their complication pushes a new value. Complication and history values outside a metric's range (0–100; Pulse Ox 50–100; respiration up to 60) count as no reading, so a "couldn't measure" code never shows as a number.

| Value | API |
|---|---|
| Heart rate | `Activity.getActivityInfo().currentHeartRate`, falling back to the latest `ActivityMonitor` heart-rate sample (read at most once a minute). A sample older than 10 minutes (the watch is off the wrist) shows `--` instead |
| Body Battery, stress, Pulse Ox | Their complications via `Complications.subscribeToUpdates`, falling back to `SensorHistory` (Body Battery, stress, oxygen saturation history; read at most once a minute). A history sample older than 2 hours (Pulse Ox: 24 hours, as it is mostly measured overnight) shows `--` instead |
| Respiration | `ActivityMonitor.getInfo().respirationRate`, falling back to the respiration complication |
| Sleep score | Sleep score complication only |
| Steps, floors, intensity minutes, calories | `ActivityMonitor.getInfo()` (with `stepGoal`, `floorsClimbedGoal`, `activeMinutesWeekGoal` for the gauges) |
| Watch battery | `System.getSystemStats().battery`, rounded once so the number shown and the amber threshold agree |
| Distance | `ActivityMonitor.getInfo().distance`, truncated to a tenth |
| Active calories | `ActivityMonitor.getInfo().calories` minus the resting calories so far today: the basal rate from `UserProfile` (weight, height, birth year, sex; Mifflin–St Jeor, re-read once a minute) times the share of the day gone. An estimate, as the API has no active-calorie value; it can differ from Garmin Connect's by a few percent of the basal rate. `--` without a complete profile |
| Altitude | `Activity.getActivityInfo().altitude`, falling back to the newest `SensorHistory` elevation sample (2 hours at most) |
| Barometric pressure | `Activity.getActivityInfo().meanSeaLevelPressure`; otherwise the ambient pressure (live, or the newest `SensorHistory` pressure sample) reduced to sea level with the altitude above, standard atmosphere. Outside 870–1,085 hPa it shows `--` |
| Temperature | `Weather.getCurrentConditions().temperature` (the phone's weather, 3 hours old at most). The wrist sensor's `SensorHistory` temperature is not used: worn on the wrist it reads body heat, several degrees above the air |
| VO2 max | VO2 max (run) complication, falling back to `UserProfile.vo2maxRunning` |
| Recovery time | The recovery-time complication (minutes remaining, shown as whole hours rounded up), falling back to `ActivityMonitor.getInfo().timeToRecovery` (hours). The complication comes first because the SDK documents it as the time remaining, the same figure as the Recovery glance, and `timeToRecovery` only as the time to recovery from the last activity |
| Solar intensity | `System.getSystemStats().solarIntensity`, falling back to the solar input complication. Watches without a solar lens show `--` |
| Sunrise, sunset | Their complications (`COMPLICATION_TYPE_SUNRISE`, `COMPLICATION_TYPE_SUNSET`), only while the line under the date shows them |
| Second time zone | `Time.now()` plus the city's offset under its daylight saving rule (`Meridian.cityOffset`), or the fixed offset |
| Status icons | `System.getDeviceSettings()`: `phoneConnected`, `notificationCount`, `doNotDisturb` (checked with `has`), `alarmCount`. Read every 5 seconds and when the wrist is raised; the icons sit in the static layer, so only a change redraws it |

Press-and-hold opens each metric's complication with `Complications.exitTo`.

Permissions: `ComplicationSubscriber` (complication values and press-to-open), `SensorHistory` (history fallbacks) and `UserProfile` (the basal rate for active calories). The status icons need none.

## Project layout

```
RELEASE.md                       how to build, upload, tag and release a Store version
manifest.xml                     app id, the 69 round AMOLED and MIP targets, permissions
monkey.jungle                    bundled label fonts for the Forerunner 255 family; resources-mip
                                 for the MIP watches, resources-amoled for the AMOLED ones
source/
  MeridianApp.mc                 app entry, settings reload, on-watch settings view
  MeridianSettings.mc            on-watch Customize menu: the same settings as settings.xml
  MeridianKeypad.mc              digits-only keypad for the calorie goal in Customize
  MeridianEditor.mc              Garmin's watch face editor (fēnix 8, Venu 4): style and accent color
  MeridianView.mc                drawing: dial, registers, hands, always-on
  MeridianData.mc                the registers' metrics: reading, units, gauge fractions
  MeridianDelegate.mc            press and hold a register -> open the Garmin glance
  MeridianTests.mc               unit tests: text and value helpers, press areas, Body Battery
                                 stand-ins, per-metric tables, gauge and calorie arithmetic
resources/
  settings/                      register metrics, accent color, seconds hand, status icons; help text
  strings/strings.xml            English strings (labels, settings)
  drawables/launcher_icon.png    70×70 base icon
resources-<lang>/strings/        translations (deu fre spa ita por dut jpn kor zhs zht)
resources-venu441mm/drawables/   54×54 icon for the 41mm
resources-venu445mm/drawables/   65×65 icon for the 45mm
resources-labels-218/fonts/      Roboto Condensed label fonts, Forerunner 255S/255S Music
resources-labels-260/fonts/      the same for the Forerunner 255/255 Music
resources-mip/settings/          MIP watches only: the "Wrist down" group (seconds hand in low power)
resources-amoled/settings/       AMOLED watches only: the "Always-on" group (the always-on metrics row)
tools/bmfont.swift               renders a TTF to a BMFont (.fnt + .png) for those
tools/check_resources.py         checks settings lists, the on-watch menu, translations, label glyphs and city tables (CI)
tools/check_package_settings.py  checks each watch's build in the Store package: settings, editor code (CI)
tools/ci_unit_tests.sh           runs the unit tests in the simulator on a virtual display (CI)
tools/run_tests.sh               builds and runs the unit tests in the simulator locally; exit 1 on a failure
tools/store_cover.html           frames a simulator capture as the Store's 500×500 cover (RELEASE.md)
tools/store_hero.html            lays out the Store's 1440×720 hero image around the same capture (RELEASE.md)
```

To regenerate the label fonts (Roboto Condensed comes with the SDK Manager's device fonts):

```bash
TTF="$HOME/Library/Application Support/Garmin/ConnectIQ/Fonts/RobotoCondensed-Regular.ttf"
CH=" ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÑÒÓÔÕÖØÙÚÛÜÝ+-:.…"
swift tools/bmfont.swift "$TTF" 12 "$CH" resources-labels-218/fonts label
swift tools/bmfont.swift "$TTF" 9 "$CH" resources-labels-218/fonts label_small
swift tools/bmfont.swift "$TTF" 14 "$CH" resources-labels-260/fonts label
swift tools/bmfont.swift "$TTF" 11 "$CH" resources-labels-260/fonts label_small
```

The sizes match what `Graphics.getVectorFont` gets on other watches: `LABEL_PX` (24) times the screen scale, and 0.82× that.

These fonts have only the characters in `CH`. They draw the register labels and, in the line under the date window, its label ("NEXT", "SUNRISE", a time zone name, city code or offset such as "UTC+5:30"), sometimes a time, and "…" where a label is cut; hence `+ - : . …` (also the period in "SUIV.", "PROSS.", "PRÓX."). A Latin-script label (`Label*` strings, in any language) must use only those characters, or add the missing ones to `CH` and regenerate: a character without a glyph draws as nothing on the Forerunner 255 family. CJK labels are not affected (they use the system font there).

All geometry in `MeridianView.mc` is written in a 454 px design space (the 45mm screen) and scaled at draw time, so the 41mm (390 px) gets the same layout. Text sizes are set for the watch's 326 ppi screen (about 13 px per mm), not copied from the design's px: the simulator shows pixels 1:1 on a monitor, so text that looks fine there can be under a millimetre tall on the wrist.

The dial, gauge tracks, labels and date window are drawn once into an offscreen buffer and only redrawn when the accent color, the date, the Font Scale setting, the low-battery state or a status icon changes; each second only the gauge values, numbers and hands are drawn on top.

## Build and run

Requires the Connect IQ SDK and the Venu 4 device files (install both via SDK Manager).

```bash
# one-time: generate a developer key (keep it private, it is git-ignored)
openssl genrsa -out key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in key.pem -out developer_key.der -nocrypt

# the SDK path contains "Application Support", so keep "$SDK/..." quoted
SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
"$SDK/bin/monkeyc" -d venu445mm -f monkey.jungle -o Meridian.prg -y developer_key.der -w -l 3
"$SDK/bin/connectiq"        # start the simulator, wait a few seconds
"$SDK/bin/monkeydo" Meridian.prg venu445mm
```

`-l 3` turns on strict type checking; the project builds clean with it.

Use `-d venu441mm` for the 41mm, or any id from `manifest.xml` (for example `fenix7`, `fr255s`) for other watches; each needs its device files from SDK Manager. In the simulator, set test values under Simulation → Activity Data, and switch to always-on with Settings → Display Mode → Always-On (Off blanks the screen, High Power returns to the full face).

To sideload to a watch, copy the `.prg` to `GARMIN/APPS/` over USB.

To build, upload, tag and release a Store version, follow [RELEASE.md](RELEASE.md).

### Unit tests

`source/MeridianTests.mc` tests the text and value helpers (time zone names, "12.3k", distance tenths, inHg, 12/24-hour time, the date in each language order, trimming, which font a script needs), the press areas (each register, the date, and their overlap, which the registers win), the date line's room between the gauges and which of its texts are times, the box MIP low power redraws around the seconds hand, the Body Battery stand-ins, `MeridianData`'s arithmetic (every metric's gauge fraction in metric and statute units, the resting and active calorie estimate, recovery hours) and checks that every per-metric table has one entry per metric. Formatting and hit-testing live in the `Meridian` module as plain functions so they can be tested without a screen or a press.

Run them with:

```bash
tools/run_tests.sh            # or: tools/run_tests.sh fenix7
```

It builds the test `.prg`, starts the simulator if it isn't running, runs the tests, prints the results table and exits 1 unless every test ran and passed (it reads the summary, like CI: `monkeydo`'s own exit code says nothing, see below). The full output is in `bin/test-results.txt`. By hand:

```bash
monkeyc -d venu445mm -f monkey.jungle -o bin/Meridian-test.prg -y developer_key.der -l 3 --unit-test
connectiq &
monkeydo bin/Meridian-test.prg venu445mm -t
```

Read the result from the summary at the end (`PASSED (passed=16, failed=0, errors=0)` or `FAILED (...)`), not from `monkeydo`'s exit code: in SDK 9.3 it exits 1 whether the tests pass or fail. CI runs them too (`tools/ci_unit_tests.sh`, see below).

### CI

`.github/workflows/build.yml` first runs `tools/check_resources.py`: the three register settings must offer the same list with one entry per metric, each translation must have exactly the string ids the English strings have (an untranslated string fails, rather than showing in English), and every label that Roboto would draw (the registers' and the date line's "NEXT", "SUNRISE" and "SUNSET"), in every language, must use only characters the bundled bitmap label fonts have, as must default time zone names, the cities' codes, times and the "…" of a cut label. The second time zone's city tables and the ZoneCity setting must have one entry per city. The on-watch Customize menu must offer the same lists, in the same order, and an item for every setting, and the watch face editor's accent colors must match the accent list and `MeridianEditor.COLORS`. This job needs no secrets, so it also runs on pull requests from forks. Run it locally with `python3 tools/check_resources.py`.

It then builds with `-l 3` on every push to `main`, every pull request and on demand, for four profiles that cover the screen and font paths: `venu445mm` (AMOLED), `venu2` (AMOLED without Roboto), `fenix7` (MIP) and `fr255s` (MIP with the bundled bitmap label fonts), and then the Store package for every watch in the manifest (`monkeyc -e -r`), as the upload does: a Complications type or other API that one model's SDK lacks fails only on that model, as sleep score once did on the Forerunner 265S. `tools/check_package_settings.py` then checks that package build by build, from its own `manifest.xml` and the SDK's device files: every build has its `.prg` and a settings file that is valid JSON and offers every setting in `settings.xml`; MIP screens, and only they, get the Wrist down group, and AMOLED screens, and only they, the Always-on group; the builds for Connect IQ 6.0.3 or newer, and only they, have the watch face editor code (a watch left out of the editor list in `monkey.jungle` would have no way to change settings on the watch, as with the Venu 4 in 1.8.0); and every watch in `manifest.xml` has all its part numbers in the package. `monkeyc` passes with any of these problems. The package is a 7-Zip file since SDK 9.3, so the script unpacks it with `bsdtar` (macOS has it) or `7z`. Run it locally with `python3 tools/check_package_settings.py bin/Meridian.iq`. It also compiles the unit tests and runs them on `venu445mm` in the simulator, on a virtual display (Xvfb), with `tools/ci_unit_tests.sh`. That runs in an Ubuntu 22.04 container pinned by digest (`TEST_IMAGE`), because the Linux simulator links `libwebkit2gtk-4.0`, which the runner's newer Ubuntu no longer ships. The step fails unless the summary says every test ran and passed, so a failing test, a crash, a hang or a run with no tests all fail the build. It installs a pinned [connect-iq-sdk-manager](https://github.com/lindell/connect-iq-sdk-manager-cli) release, checked against its SHA-256 (`CIQ_MANAGER_VERSION` and `CIQ_MANAGER_SHA256`; bump both together, the hash is in the release's `checksums.txt`), downloads the SDK and device files with it, deletes the login token from the runner (the simulator doesn't need it), and signs with a throwaway key. Pull requests from forks skip the build, since they get no secrets. The download needs a Garmin login token in the `GARMIN_TOKEN` repository secret:

```bash
curl -fsSL https://raw.githubusercontent.com/lindell/connect-iq-sdk-manager-cli/master/install.sh | sh -s -- -b ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
connect-iq-sdk-manager agreement view     # read the Connect IQ SDK license
connect-iq-sdk-manager agreement accept
connect-iq-sdk-manager login      # opens Garmin sign-in in the browser; two-step verification works
gh secret set GARMIN_TOKEN < ~/.Garmin/ConnectIQ/token.json
```

The token expires; the build warns two weeks before, and then the same steps renew it.
