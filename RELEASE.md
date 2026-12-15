# Releasing a Store version

A release is three things that must match: a version on the [Connect IQ Store](https://apps.garmin.com/apps/485b5a8d-e38a-40b5-83d1-bbfab4cd84c4), an annotated git tag `vX.Y.Z` on the commit the uploaded package was built from, and a GitHub release for that tag.

1.4.0 and 1.5.0 went to the Store without a tag. Rebuilding nearby commits doesn't reproduce their packages byte for byte, so which commit each came from can't be proved. The steps below keep that from happening again: build only from a clean, pushed `main`, write down the commit, and tag that commit.

## Before you start

- **Signing key:** every Store version is signed with `developer_key.der`, and an update has to be signed with the same key as the versions before it. The key is git-ignored, so GitHub has no copy: keep a backup outside this folder. Never commit it.
- **Version number:** typed on the Store's upload page; `manifest.xml` has none. Use `X.Y.0` for new features and `X.Y.Z` for fix-only releases. The upload page shows the latest version, to count up from.
- **SDK:** the Connect IQ SDK and the device files for every watch in `manifest.xml`, from SDK Manager.

## 1. Prepare `main`

Everything in the release is merged into `main` through pull requests, and CI passes on `main`'s latest commit. If the release changes what the Store listing should say, update the README's [Store description](README.md#store-description) in the same pull requests; it is the source for the listing.

```bash
git switch main && git pull --ff-only
git status --short --untracked-files=no   # must print nothing
```

## 2. Check and build

```bash
SDK="$(cat ~/Library/Application\ Support/Garmin/ConnectIQ/current-sdk.cfg)"
python3 tools/check_resources.py
tools/run_tests.sh
"$SDK/bin/monkeyc" -f monkey.jungle -e -r -w -l 3 -o bin/Meridian.iq -y developer_key.der
python3 tools/check_package_settings.py bin/Meridian.iq
git rev-parse --short HEAD                 # the commit to tag in step 5
```

`-e` exports the Store package for every watch in the manifest and `-r` makes a release build (no debug information). This is the same build CI runs, so it should pass if CI did. Ignore the warning about the launcher icon being resized. `check_package_settings.py` then checks every build in the package, as CI does: its settings file, the Wrist down group on MIP screens only, and the watch face editor code on Connect IQ 6.0.3 watches. It must end with "Package OK".

## 3. Try it

- **Simulator:** run what changed on a few watches that cover the screen and font paths: `venu445mm` (AMOLED), `venu2` (AMOLED without Roboto), `fenix7` (MIP) and `fr255s` (MIP with the bundled label fonts). Try the largest text size and always-on too, if the change touches text or layout. To set the settings, use File → Edit Persistent Storage.
- **Real watch:** sideload a `.prg` for your own watch (see [Build and run](README.md#build-and-run)). A sideloaded copy only runs with the default settings, so changes behind a setting can only be tried on the watch once the Store version is out.

## 4. Upload to the Store

On the Store, signed in as the developer, open Meridian → **Manage Your App → Upload New Version**.

1. **Step 1, Attach File:** choose `bin/Meridian.iq` and type the version in **App Version**. **Upload and publish** only checks the file; nothing is published yet. Keep the page open until it's done.
2. **Step 2, Edit Details:**
   - **Description:** paste the README's Store description, if it changed.
   - **What's New:** plain text, one `- ` item per change, with a blank line between items. Say what a user will notice, not how it was done.
   - **Screen images:** up to 5, each JPG, PNG or GIF under 150 KB. Choosing a file for a slot replaces that slot's image. See [Store images](#store-images).
   - **Cover image:** one 500×500 JPG, PNG or GIF under 300 KB. It stands for Meridian in the Store's lists, so update it when the face's look changes. See [Cover image](#cover-image).
   - **Hero image:** one 1440×720 JPG, PNG or GIF under 2048 KB, which the Store uses to advertise the app on phones. Update it with the cover. See [Hero image](#hero-image).
3. **Submit** publishes the version. The new text shows on the Store at once. The version number on the public page changes only after Garmin has processed the package, which can take a while. To confirm the upload, check **Latest app version** on the Upload New Version page.

To change only the text or the images, without a new version, use **Manage Your App → Edit Details**. It's the same form as step 2, and **Submit** saves it.

## 5. Tag and release on GitHub

Tag the commit from step 2, even if `main` has moved on since:

```bash
V=1.6.1 PREV=1.6.0 C=e59a16a             # this release, the one before, the built commit
git tag -a "v$V" "$C" -m "Meridian $V" -m "Submitted to the Connect IQ Store on $(date +%F) (follows $PREV)."
git push origin "v$V"
gh release create "v$V" --verify-tag --latest --title "Meridian $V" --notes-file notes.md
```

Lay out `notes.md` like the [earlier releases](https://github.com/pyaephyoaung-pa/meridian/releases):

- A first line: "Submitted to the Connect IQ Store on *date*, following *previous version*." Add "A fix release." if it is one.
- **What's new** or **Fixed**: what changed for the user, with the reason for a fix.
- **Also** or **Under the hood**: tests, CI, Store images, other changes a user won't see.
- **Testing:** where it was checked (simulator watches, text sizes, CI). Say plainly if it hasn't been tried on a real watch.
- **Changes:** links to the pull requests, and the compare link `vPREV...vV`.

## 6. Reply in the forum thread

Meridian has one announcement thread in the Garmin Forums [Connect IQ App Showcase](https://forums.garmin.com/developer/connect-iq/f/showcase/449638/watch-face-free-meridian---a-classic-analog-face-with-3-sub-dials-you-set-up-yourself). Once the public Store page shows the new version, so readers can get it, add a reply there:

- Start with the version and one line on what it's about, then what changed, in plain words and in your own voice, as in the opening post. Leave out tests and other changes a user won't notice.
- Link the [Store page](https://apps.garmin.com/apps/485b5a8d-e38a-40b5-83d1-bbfab4cd84c4) again, and answer any open questions in the thread while you're there.
- Don't start a new thread or repost to bump the old one: the [forum rules](https://forums.garmin.com/developer/connect-iq/w/wiki/2/forum-rules) discourage it. Images can be at most 800×600.

New posts can go to the moderators' queue first, so a reply may take a while to show.

## Store images

The Store images are 500×500 JPG of the face alone on black, at 10:08:37 on "SUN 22 Nov", committed under `store/` (for example `store/screen-v16-1-champagne.jpg`).

1. Make a throwaway copy of the project, outside the repository, with fixed values:
   - the registers (`Meridian.settingMetric`), the date line (`dateSlot`), text size 1.0 and the accent color;
   - the seconds hand on, the status icons (`refreshStatus`) and the date strings (`refreshDate`);
   - the clock in `onUpdate`, and the metric values and goals in `MeridianData.update`, in metric units. Set `MeridianData`'s unit flags to metric too: the simulator's own setting can be statute, which turns the distance label into "MI".

   Build it with `-l 0`, since the patches don't need to type-check.
2. Run it in the simulator and use **File → Save Screen Capture**. It saves the exact screen pixels (454 px on the Venu 4, 260 px on the fēnix 7) to a file you choose, which is much cleaner than a window screenshot. Look at each capture: a stuck simulator still saves one, showing only a blue triangle. If it does, quit and reopen the simulator and capture again.
3. Scale and convert the capture. This gives about 55 KB, well under the Store's 150 KB:

   ```bash
   sips -z 500 500 -s format jpeg -s formatOptions 92 capture.png --out store/screen-vXY-1-name.jpg
   ```

### Cover image

The cover is a 500×500 PNG, committed as `store/cover-vXY-500x500.png`. It's a Venu 4 capture as above, in the champagne accent with the default registers and no status icons, framed by `tools/store_cover.html` the same way as the 1.0 cover: the dial 420 px wide, inside a thin ring with a gold edge, on a dark warm background. Save the page with headless Chrome, passing the capture's absolute path after `?`. This gives about 110 KB, under the Store's 300 KB:

```bash
P="$(mktemp -d)"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars \
  --user-data-dir="$P" --force-device-scale-factor=1 --window-size=500,500 \
  --screenshot="$PWD/store/cover-vXY-500x500.png" "file://$PWD/tools/store_cover.html?/path/to/capture.png"
rm -rf "$P"
```

`--disable-gpu` draws in software, so the same capture always gives the same file (with the GPU on, some pixels came out slightly different). The separate `--user-data-dir` keeps the headless Chrome away from your own Chrome profile.

### Hero image

The hero is a 1440×720 PNG, committed as `store/hero-vXY-1440x720.png`: "MERIDIAN", a short line and the watches on the left, and on the right the same capture as the cover, framed the same way. `tools/store_hero.html` lays it out in the 1.0 hero's places, in Roboto Condensed from the SDK Manager's fonts. Change its text there if what it says goes out of date. It takes two absolute paths, URL-encoded: the capture, and the folder with `RobotoCondensed-Bold.ttf` and `RobotoCondensed-Regular.ttf`. This gives about 460 KB:

```bash
enc() { python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))' "$1"; }
FONTS="$HOME/Library/Application Support/Garmin/ConnectIQ/Fonts"
P="$(mktemp -d)"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars \
  --user-data-dir="$P" --force-device-scale-factor=1 --window-size=1440,720 --virtual-time-budget=3000 \
  --screenshot="$PWD/store/hero-vXY-1440x720.png" \
  "file://$PWD/tools/store_hero.html?dial=$(enc /path/to/capture.png)&fonts=$(enc "$FONTS")"
rm -rf "$P"
```

`--virtual-time-budget` gives the fonts time to load before the screenshot. If the text comes out in a plain sans-serif, the font folder is wrong.
