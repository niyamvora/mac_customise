# Playbook: one theme on Mac, Android and iPhone

How we made Kamakura and Kamkhoi, written down so the next theme goes faster. There are two kinds:

- **Simple, like Kamkhoi:** four paintings that change with the time of day, a sign on the desktop that switches them, icons for apps and folders, and VS Code colours. Mac only. Follow "The short way" below.
- **Full, like Kamakura:** also widgets, an app launcher, Terminal colours, and the phones. Follow stages 1 to 3.

Both start as a copy. What all themes use is in `shared/` and isn't copied: the lists of apps and folders, the symbols, the drawing and wallpaper programs, the code behind desktop widgets, the list of VS Code file icons, and the installer. The Themes app in `app/` needs no change for a new theme: it lists every folder in `themes/` that has a `macbook/theme`.

Checked on 26 December 2026 with macOS 26.6, a Galaxy S25 Ultra on One UI 9, and an iPhone simulator on iOS 26.5.

| | Mac | Android (Samsung) | iPhone |
|---|---|---|---|
| App icons | Done, 47 apps | Done, 293 apps | Tested in the simulator only |
| Widgets | Done | Clock, battery, calendar, weather | Clock and battery, tested in the simulator only |
| Wallpaper follows the time of day | Done | Not built, set by hand | By hand, with Shortcuts |
| Lock screen | No change | Clock restyled with LockStar | By hand |
| Folder icons | Done | Frame from the icon pack: cream, or night blue in dark mode | Not possible |
| App launcher, VS Code, Terminal | Done | – | – |

## Start here

Paste this into a new Claude chat in this folder:

```text
Read PLAYBOOK.md and make a new theme called [name].
Kind: [simple like Kamkhoi, or full like Kamakura].
Scene: [one or two sentences].
Pictures so far: [folder, or none yet].
Icons: [what the app and folder icons should look like].
Only for a full theme: clock = […], battery = […], calendar = […], app launcher = […], bin = […]. Devices: Mac, Samsung, iPhone.
Draw first, and show me the colours and icons before you touch any device.
```

For a full theme:

1. **Stage 1, for every device:** paintings, colours, icons. This has to be finished first.
2. **Stage 2, all three devices at once:** open one chat per device and tell it "Read PLAYBOOK.md, theme [name], do only the Mac part" (or Android, or iPhone). They don't get in each other's way because each one only changes its own folder: `macbook/`, `android/` or `ios/`. Nobody changes `shared/`, `icons/` or the colours during this stage.
3. **Stage 3:** check everything, then save it to GitHub.

## The short way: a simple theme

Change `harbor` to your theme's name, one lowercase word.

1. Copy Kamkhoi's files:

   ```zsh
   cd ~/Code/miniapp/mac/mac_customise/themes
   mkdir -p harbor/{pics,icons,macbook/{src,vscode/themes}}
   for f in icons/{look.swift,files.py} macbook/{theme,src/widgets.swift,vscode/{package.json,themes/night.json,themes/day.json}}; do sed 's/Kamkhoi/Harbor/g; s/kamkhoi/harbor/g' kamkhoi/$f > harbor/$f; done
   chmod +x harbor/macbook/theme
   ```

2. Put four wide pictures (16:9, 2688 × 1512) in `harbor/pics/`. Four different scenes are fine.
3. At the top of `harbor/macbook/theme`, write in `about` what the theme is, in a few words for the Themes app. Then give each picture its time and the part of it that shows: left edge, top edge, width. Leave Gemini's sparkle in the bottom right corner out. Put the same names and times in `phases` in `harbor/macbook/src/widgets.swift`; the build stops if they differ.
4. Redraw `harbor/icons/look.swift`: `palette` has the colours, `appIcon` draws an app, `folderIcon` and `pattern` draw the folders, and `extras` has the pictures for the sign on the desktop. Take the colours from the pictures. The sign itself is `WindowSign` in `widgets.swift`, and `forest` there has the colour of the Practice widget. For a theme without either, take `widgets` out of `parts` and keep only `mkdir`, `pictures` and the first `wait` loop in `build`.
5. Change the colours in `harbor/macbook/vscode/themes/night.json` and `day.json`, and nothing else in there, so that fonts stay as they are. Redraw the file icons in `harbor/icons/files.py`. Then run `python3 ../shared/vscode/fileicons.py harbor` and `python3 ../shared/vscode/eyes.py harbor`; the second one needs 90 or more on every line. For a theme without VS Code colours, take `code` out of `parts` and `vsix` out of `build`.
6. Run `harbor/macbook/theme build` and look at the icons in `harbor/macbook/build/icons` and the sign in `harbor/macbook/build/preview`. Look at the icons small too, about 60 pixels, as they are in the Dock.
7. Run `../install` and look at the theme's page in the Themes app: paintings, every icon, the sign, VS Code. Put it on from there, or with `../install harbor`. It takes over from the theme that is on.

## Stage 1: paintings, colours, icons

### 1. Pick the scene and its objects

Kamakura works because every widget is something from the painting. Choose one object for each job before you paint, and make sure the painting contains it.

| Job | In Kamakura |
|---|---|
| Clock | Station name board, with a marker that moves towards the next time of day |
| Battery | Tram with ten windows, one lit for every 10% |
| Calendar | Today is the red crossing lamp |
| Weather | Sign with a sun switch that changes the painting |
| Music | Barber pole that turns while a song plays |
| App launcher | Vending machine: apps are cans, folders are lockers |
| Bin | The blue bin next to it |
| Folder icons | Tram, crossing and barber stripes |

### 2. Make the paintings

You need eight: four times of day, each one wide for the Mac and tall for the phones. One tall set fits both phones, because their screens have almost the same shape.

| Files | Size | Folder |
|---|---|---|
| `morning.png`, `general.png` (afternoon), `evening.png`, `night.png` | 2688 × 1512 | `pic/` |
| The same four names | At least 1440 × 3120 after cropping | `phone/` |

**One place in four lights,** like Kamakura:

1. Paint the afternoon first.
2. Make the other three by **editing that picture**, never by starting again. The wallpaper fades from one to the next, so every line has to stay in the same place.
3. Make the tall picture from the wide one, then repeat the three edits on it.

**Four different scenes,** such as one dog in four places, work too. Paint each one separately, keep the style the same, and make the extra changes in step 5.

These prompts are new and not tried yet. The full style description is in [`prompt.txt`](themes/kamakura/pic/prompt.txt).

**Afternoon**

> [Your scene, with every object from the table in it.] Wide 16:9 picture at eye level, midday light. Modern ligne claire illustration: even dark ink outlines, flat muted colours, no photo texture, no 3D. Calm and lived-in, with small details such as a cyclist or a cat. The top quarter is plain sky. Nothing important in the left 6% or the right 8% of the picture.

**Morning, evening and night**

> Keep this picture exactly as it is: same camera, same framing, same outlines, same objects. Change only the light. [Early morning: pale pink and cream sky, lamps off.] [Evening: orange to violet sky, windows and lamps lit.] [Night: deep navy sky with a few stars, warm yellow windows.]

**Tall, for the phones**

> Redraw this scene as a tall 9:16 phone wallpaper. Same place, same style, same colours. The top third is plain sky for the clock. The bottom quarter is calm ground for the icons. Keep everything important in the middle 80% of the width.

**Check before going on**

- Flip between the four in Preview. If they show one place and anything jumps or zooms, make that one again.
- The Mac cuts 150 pixels off the left and 210 off the right. That also removes Gemini's sparkle mark in the bottom right corner.
- Tall pictures can still show the sparkle, so crop it out.

### 3. Copy the theme

Change `harbor` to your theme's name, one lowercase word.

```zsh
cd ~/Code/miniapp/mac/mac_customise/themes
name=harbor
rsync -a --exclude build --exclude '*.apk' --exclude .DS_Store kamakura/ $name/
cd $name
grep -rIlE 'Tanaka|tanaka|TANAKA|Kamakura|kamakura' . | tr '\n' '\0' | xargs -0 perl -pi -e "s/Tanaka|Kamakura/${(C)name}/g; s/tanaka|kamakura/$name/g; s/TANAKA/${(U)name}/g"
mv macbook/vscode/icons/tanaka-icons.json macbook/vscode/icons/$name-icons.json
```

The new theme now has its own Mac app, Android app and settings folder, so it can't overwrite Kamakura. Put the new paintings in `pic/`.

### 4. Change the colours

Colour names are slots. In a sea theme, `green` can be blue. Keep the names and change only the values, and every icon row keeps working. Symbols turn dark or light by themselves to stay readable.

Kamakura's values: green `2F7D5B`, forest `23604A`, cream `F4E6BC`, paper `F8F1E3`, yellow `F0A530`, red `CF4A3C`, blue `3F62A6`, sky `A9C8D8`, sage `93AE84`, blush `EFC4B2`, brick `A9523F`, grey `B4B0A8`, night `28375C`, ink `3A3F48`, outlines `2A2E35`.

Write old and new values side by side, then swap them everywhere at once. These five were enough to give the whole theme a different look:

```zsh
cat > colours.txt <<'E'
2F7D5B 1F6F8B
23604A 174F66
F0A530 E8715A
CF4A3C B8324A
28375C 1B2B4B
E
while read -r from to; do
  grep -rIli $from icons/look.swift icons/files.py macbook/src macbook/vscode/themes android/src | tr '\n' '\0' | xargs -0 perl -pi -e "s/$from/$to/gi"
done < colours.txt
python3 ../../shared/vscode/fileicons.py harbor
```

VS Code has softer versions of these colours, because you look at them all day (dark theme / light theme): bars `214635` / `BCCFBF`, buttons `28654A` / `29694D`, lamp `E7B460` / `AA7323`, badges `903D36` / `9B443D`. Give those a pair in `colours.txt` too. The colours of the file icons are at the top of `icons/files.py`. The dark backgrounds are separate shades in `macbook/vscode/themes/night.json`: keep them very dark.

Then run `python3 ../../shared/vscode/eyes.py harbor`. It scores the VS Code colours for how easy they are on the eyes and names the worst one on each line. Every line needs 90 or more.

### 5. Change what belongs to the old painting

| What | Where |
|---|---|
| What the theme is, in a few words for the Themes app | `about` at the top of `macbook/theme` |
| Times of day (6:00, 11:00, 17:15, 19:30) | `paintings` at the top of `macbook/theme`, `phases` in `macbook/src/widgets.swift`, `STARTS` in `android/src/Widget.java`, and the iPhone shortcuts |
| Part of the painting the Mac shows | `part` at the top of `macbook/theme` |
| Clickable objects in the painting | The two `hotspot(…)` lines in `macbook/src/widgets.swift`. Across: (painting pixel − 150) × 0.65. Down: painting pixel × 0.65 |
| Widget drawings | `StationSign`, `BatteryTram`, `MonthCard`, `WeatherSign`, `BarberPole`, `Machine` in `macbook/src/widgets.swift`; `Clock`, `Tram`, `Month`, `Weather` in `android/src/Widget.java` |
| Where widgets sit on the Mac | `homes` in `macbook/src/widgets.swift` |
| What icons look like | `appIcon`, `folderIcon` and `canIcon` in `icons/look.swift`; `shared/folders.txt` picks a design for each folder |
| Japanese words on the signs | `phases` and 自動販売機 in `widgets.swift`, `KANJI` in `Widget.java` |

**Only for four different scenes:**

1. At the top of `macbook/theme`, set `blend=0`. Otherwise the old and the new scene lie on top of each other for 45 minutes before every change.
2. In `macbook/src/widgets.swift`, delete the lines that start with `hotspot("Apps"` and `hotspot("Trash"`, because those objects are no longer in one fixed place. The launcher still opens from its sign.
3. Check that no sign covers a face in any of the four.

### 6. Icons

One drawing program, `shared/icons.swift`, makes the icons for every device, and each theme's `icons/look.swift` says what they look like. Each app is one row with its name, a colour and a symbol: in `shared/apps.txt` for the Mac (all themes use this list), in `icons/android.txt`, and in `icons/ios.txt` for the iPhone. A Mac app that isn't in the list keeps its own picture, placed on one of the theme's signs.

These commands list apps that have no icon yet. Run them in the theme's folder; the second one needs the phone connected.

```zsh
comm -23 <(ls /Applications | sed -n 's/\.app$//p' | sort) <(cut -d'|' -f1 ../../shared/apps.txt | sed 's/ *$//' | sort)

comm -23 <(~/Library/Android/sdk/platform-tools/adb shell cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER | tr -d ' \r' | awk -F/ 'NF==2{if($2~/^\./)$2=$1 $2;print $1"/"$2}' | sort -u) <(cut -d'|' -f1 icons/android.txt | tr -d ' ' | sort -u)
```

Look for a symbol in this order, and save new ones in `shared/glyphs/`:

1. Brand logo from [Simple Icons](https://simpleicons.org). OpenAI, Microsoft and VS Code are only in the older version 11.
2. General symbol from [Phosphor](https://phosphoricons.com), filled style, saved as `ph-….svg`.
3. Letters, written as `text:AB`.

Apple's own symbols (SF Symbols) are for your Mac only. Never put them in a pack you publish.

**Before stage 2:** run `macbook/theme build` and `android/build.sh`. Neither one changes a device. Then look at the pictures in `icons/mac`, `icons/android` and `macbook/build/preview`.

## Stage 2: Mac

```zsh
cd ~/Code/miniapp/mac/mac_customise
./install harbor
```

The very first time, it asks for your password, because 18 apps such as WhatsApp and Word need it. Then it builds everything and takes over from the theme that is on. To change one part only, use the Themes app (`./install` without a name), or run `./install wallpaper=harbor`. The parts are `wallpaper`, `folders`, `widgets`, `apps`, `desktop`, `code` and `terminal`.

Then:

1. Click the weather sign and allow location.
2. Run "Developer: Reload Window" in each open VS Code window. This restarts any Claude chat in that window.
3. Quit and reopen Chrome if its icon looks old.

## Stage 2: Android (Samsung)

Turn on USB debugging, connect the phone and keep it unlocked.

1. **Install:** run `android/build.sh install`.
2. **Icons:** open Theme Park (part of Good Lock) > Icon > create new > Iconpack > your theme, and apply. It draws the folder tiles at that moment, for the light or dark mode the phone is in, so make a new set after changing the mode. Menu names can differ a little.
3. **Widgets:** remove the old clock and weather, open the theme's app and tap a widget to add it. It lands on a later page, so drag it to page 1. Kamakura has the clock at the top of page 1, with the weather and battery below it.
4. **Weather:** tap the widget and allow approximate location. Only you can do this.
5. **Search bar:** Home screen settings > Show search on Home screen, and turn Search off.
6. **Lock screen:** hold the lock screen, or open LockStar. Kamakura uses clock style 1, font 11, cream, blur off, weather on. Press **Done** to save, because Back throws the changes away.
7. **Wallpaper:** set the tall pictures yourself.

To make the wallpaper follow the day, the theme's own app could set it, since it already wakes every ten minutes while the phone is in use. It needs Android's [`SET_WALLPAPER` permission and one `setBitmap` call](https://developer.android.com/reference/android/app/WallpaperManager) for the home and lock screens. This isn't built.

**When Claude works on the phone:** take a screenshot before every tap, never tap blind, and stop if you pick the phone up. You enter every PIN, fingerprint and permission yourself.

## Stage 2: iPhone

No theme has its iPhone part yet, but the code for it is at the end of this page. In the simulator, one file put six themed icons on the Home Screen, our Maps icon opened the real Maps app, and the Mac's clock and battery ran as widgets without being redrawn.

Not tried yet: a real iPhone, iOS 27 and links to apps that aren't Apple's. Test three or four icons on your own iPhone before you do them all.

### Icons

iOS can't re-skin an app. We add our own icon that opens the app, and hide the original.

1. Add code pieces 1 and 2 from the end of this page, and list your apps in `icons/ios.txt`:

   ```
   # link that opens the app | app name | colour | symbol
   maps:// | Maps | sage | ph-map-pin
   ```

2. Run `cd ios && swiftc -O ../../../shared/icons.swift ../icons/look.swift -o /tmp/draw && /tmp/draw ios && python3 profile.py`.
3. Send the `.mobileconfig` file to the iPhone and allow the download.
4. Open Settings > General > VPN & Device Management, tap the profile and press Install until it says "Profile Installed". It shows "Not Signed" in red, which is expected.
5. Move the original apps off the Home Screen. They stay in the App Library.

- **Limits:** a blank page flashes before the app opens, and these icons never show notification badges. Keep the original for apps where you need the badge.
- **Finding links:** each app has its own link, such as `maps://`. Look it up and test it, because a wrong one opens nothing.
- **Apps without a link:** make a shortcut that opens the app, then [Add to Home Screen with your own picture](https://support.apple.com/guide/shortcuts/add-a-shortcut-to-the-home-screen-apd735880972/ios), one app at a time.

### Widgets

Code pieces 3 to 6 at the end of this page make a small app with three widgets: clock, battery and calendar. Piece 6 takes the drawings straight from the Mac's `widgets.swift`, so run it again whenever you change them there.

- iOS refreshes a widget about [40 to 70 times a day](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date), so the battery can be up to an hour old and the clock's minutes may lag.
- Keep the Home Screen on the Default look. [Clear and Tinted turn widgets white](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass).
- Sign it with your paid Apple developer account. With a free one it [stops working after 7 days](https://developer.apple.com/support/compare-memberships/).

### Wallpaper that follows the day

Apps can't change the wallpaper on an iPhone, but Shortcuts can.

1. In Photos, make four albums with one tall painting in each.
2. In Settings > Wallpaper, add a **Photos** wallpaper for the shortcuts to use.
3. Make one shortcut per painting: **Find Photos** (that album, limit 1), then **Set Wallpaper Photo**. Choose the wallpaper from step 2, and turn off Show Preview and Crop to Subject.
4. Give each one its time:
   - **iOS 27:** add Automation > Time of Day inside the shortcut. Move the time wheel even if it already shows the right time, or it stays off.
   - **iOS 26:** use the Automation tab > Time of Day, and choose Run Immediately.
5. Run each one by hand once and allow everything it asks.

These steps come from [Calpaper's guide](https://calpaper.app/guides/shortcuts-wallpaper-automation/), checked on iOS 26.5 and 27.0, and [Apple's automation page](https://support.apple.com/guide/shortcuts/add-automations-apdfbdbd7123/ios).

### Lock Screen

Hold the Lock Screen > Customize, and pick a clock font and colour by hand. Its widgets are small and one colour, so our drawn signs don't suit it.

## Stage 3: check and save

- [ ] On the Mac, click the sun switch through all four paintings: slow fade, no jump, signs readable on each.
- [ ] The launcher opens from its sign and from the painting, and closes on a click anywhere.
- [ ] In the Themes app, the theme's page shows everything it has, and nothing on it is empty.
- [ ] `./uninstall` with "All of it" puts everything back, and `./install harbor` brings it all on again.
- [ ] After a change in `shared/` or `app/`: `shared/check.zsh` says "all ok". It installs, mixes and removes themes and uses the Themes app in a pretend home, in about a minute. `app/make check` is quicker, only tests the app, and draws its pages into `app/build/look`, without opening a window.
- [ ] `python3 shared/vscode/eyes.py harbor` gives every line 90 or more.
- [ ] Lock each phone and look at the real lock screen, not only the editor.
- [ ] No old icons are left on the first home screen page, in the folders or in the Dock.
- [ ] Commit and push to the private repo. The Android app file changes on every build, so skip it if nothing else changed.

### A new download

After a push, every Themes app that was built from this repo offers the update by itself. The download has to be made:

1. Raise `version` at the top of `app/make`, and commit and push. A downloaded app only notices a higher number than its own.
2. If the new theme draws something for a popular app or folder, give it a row in `app/public/apps.txt` or `folders.txt`. These lists take the place of yours, so your folders and Apple's symbols stay out of the download.
3. Make `app/build/Themes.dmg` and have Apple check it. That takes a few minutes, and the key for it is the one of OpenNotch:

   ```bash
   (source ~/Code/miniprojects/nook/OpenNotch/release.env; NOTARY="--key $ASC_KEY_PATH --key-id $ASC_KEY_ID --issuer $ASC_ISSUER_ID" app/dmg)
   ```

   `app/dmg` alone makes one that Apple has not checked, and other Macs then warn before they open it.
4. `gh release create v1.2 app/build/Themes.dmg --title "Themes 1.2" --notes "What is new"`

**Before making the code public:** start a new repo, because the old versions stay in this one's history. Leave out `shared/folders.txt`, `android.txt` and `ios.txt` (your folders and installed apps), replace the 16 Apple symbols in `shared/apps.txt`, and remember that app logos belong to their owners. The download has none of the first two.

### On the VS Code Marketplace

Every theme's VS Code colours and file icons are also in the public repo [niyam-vscode](https://github.com/niyamvora/niyam-vscode), under the theme's own name (so "Kamakura", not "Tanaka"). After a change here:

1. Copy everything over: `python3 shared/vscode/publish.py ../niyam-vscode`. It stops if a logo is missing or unused, and never deletes anything over there.
2. In `../niyam-vscode`, raise `version` in the theme's `package.json`, write a line in its `CHANGELOG.md`, and commit and push.
3. On GitHub, open Actions, then Publish, then "Run workflow". It needs no key, only the Trusted Publishing policy on the [publisher page](https://marketplace.visualstudio.com/manage).

A new theme needs its own `README.md`, `CHANGELOG.md`, `.vscodeignore`, `icon.png` and pictures over there, and its name in `.github/workflows/publish.yml`. Its first version goes up by hand: `npx @vscode/vsce package` in its folder, then upload the `.vsix` on the publisher page.

A new logo in `shared/vscode/logos` that has a licence of its own (Simple Icons names it) needs a row in `shared/licenses/logos.md`. If the licence forbids changes or selling (ND or NC), don't use it, and draw a letter in `fileicons.py`.

## Your rules

Follow them for every theme unless you say otherwise.

- Never move Desktop folders. The launcher only points at them.
- Your own wallpaper is yours: nothing writes over it unless you pick another one. Pictures you add join the ones that the switch on the desktop goes through.
- No theme changes VS Code fonts or sizes. Only you do, in the Themes app. VS Code's background stays very dark, and its colours stay soft on the eyes: `eyes.py` must pass. It keeps its colours when you switch to a theme without its own.
- The icon of the Themes app takes nothing from the themes, because there will be more of them. It is drawn in `app/icon.swift`.
- Icons go on the main folders and on the folders on your Desktop. Folders inside them stay plain for now, unless `shared/folders.txt` lists them.
- The Dock stays visible. The launcher opens from a sign on the desktop, not a keyboard shortcut.
- Nothing may use battery or slow the Mac down. A widget doesn't look every few seconds whether something has changed: macOS tells it. What moves for long is a Core Animation layer, never a drawing that is made again for each step. A widget that is always there is made of shapes, not of a `Canvas`: that one is drawn again every minute, and macOS then tidies up after it once a second for half a minute. With all widgets on, `top -l 2 -s 180 -pid $(pgrep -x Tanaka) -stats cpu,idlew,power,mem,time` shows less than 0.1 seconds more TIME in its second line, and hardly any more wake-ups (IDLEW).
- Every widget can be pulled bigger, up to three times, and stays sharp. So one of Apple's symbols in it is `symbol("bell.fill")` and not an `Image`, which would get blurred.
- Your password is asked once, for `shared/helper.swift`, and never again. So nothing else may need `sudo`.
- One place in four lights changes with a slow fade: no ring, no slide. Four different scenes change at once.
- You change the phone wallpapers yourself.
- No battery on the lock screen, and no Google search bar on the home screen.
- The repo stays private.

## When something goes wrong

| What you see | Why, and what to do |
|---|---|
| **Mac:** the widgets are gone | They were hidden, or their app has stopped. Press "Refresh" at the bottom of the Themes app, or run `theme on widgets` |
| **Mac:** an app has its old icon again | The app updated. Run `theme on apps` again |
| **Mac:** the Dock shows old icons | It keeps its own copies. `theme on apps` clears them |
| **Mac:** the Dock covers a full-screen window | It was restarted. Switch to another Space and back |
| **Mac:** the wallpaper didn't change | macOS only changes the desktop in front. Go there and press "Put it on again" under Wallpaper in the Themes app |
| **Mac:** "Run this without sudo" | Leave `sudo` out. It asks for your password by itself, once |
| **Mac:** some apps keep their old icon, and nothing asks for the password | Run `shared/password.zsh` in Terminal. It says nothing if all is well |
| **Mac:** folders still show the old icons | Finder goes on showing the icons it knows. Run `killall Finder` |
| **Mac:** Desktop folders are plain again after a restart | Google Drive seems to take the icons off when it starts, if it backs up your Desktop. Run `theme on folders` |
| **Mac:** the Themes app says "The themes are gone" | The project folder was moved. Run `install` in it once more |
| **Mac:** the Themes app says "Something did not work" | Press "What happened?" for the text that Terminal would have shown |
| **Mac:** a locker won't open | The folder was moved. Update its path in `shared/folders.txt`, then `theme build` and `theme on widgets` |
| **Mac:** 1Password stops talking to the browser | The new app icons may be the cause (not tested). Run `theme off apps` |
| **Android:** the app won't install over the old one | It was signed on another computer. Uninstall the old one first, and keep a copy of `~/.android/debug.keystore` |
| **Android:** the lock screen clock stretches tall | Font 1 does that when there are no notifications. Use font 11 |
| **Android:** thin digits in the clock widget | Launchers ignore our font there. Use `sans-serif-black` |
| **Android:** a dragged widget won't change page | Keep the finger moving slightly at the screen edge |
| **iPhone:** the wallpaper shortcut works by hand but not on time | Show Preview is still on, a permission is unanswered, or the time never got set |
| **iPhone:** "Photos cannot be set on the selected wallpaper" | It points at a colour or emoji wallpaper. Choose a Photos one |

## Still open

- **Mac:** icons for every folder at every level. Put off, because the roughly 11,000 folders here would take over 1 GB the simple way.
- **Phone:** allow location for the weather widget, look at the real lock screen once, and add the Kamakura painting when you want it.
- **iPhone:** make the icons and widgets for a real theme and a real phone.
- **Android:** wallpaper that follows the day, if you want it.

## iPhone starter code

Tested on 26 December 2026 in the iPhone 17 Pro simulator. Everything runs from the theme's `ios/` folder. Change `harbor` and `Harbor` to your theme's name.

**1. In `shared/icons.swift`, just above `case "build":`**

```swift
case "ios":   // square and opaque: iOS rounds the corners itself, so they are filled with ink. Apple's limit is 400 px
    let list = rows("../icons/ios.txt"); _ = lettering
    try! FileManager.default.createDirectory(atPath: "../icons/ios", withIntermediateDirectories: true)
    for r in list {
        let c = CGContext(data: nil, width: 400, height: 400, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.interpolationQuality = .high; c.setFillColor(ink); c.fill(CGRect(x: 0, y: 0, width: 400, height: 400))
        c.draw(appIcon(r[2], r[3]).cropping(to: CGRect(x: 104, y: 104, width: 816, height: 816))!, in: CGRect(x: 0, y: 0, width: 400, height: 400))
        try! png(c.makeImage()!).write(to: URL(fileURLWithPath: "../icons/ios/\(r[1]).png"))
    }
    print("ios: \(list.count) icons")
```

**2. `ios/profile.py`**

```python
"""Packs icons/ios into one install file for the iPhone.  usage: python3 profile.py   (run from ios/)"""
import pathlib, plistlib, uuid
name = "harbor"
rows = [[c.strip() for c in l.split("|")] for l in open("../icons/ios.txt") if l.strip() and l[0] != "#"]
def part(key, **more):   # same key, same ID every time, so that a newer file can replace the old one
    return dict(PayloadIdentifier=f"local.{name}.{key}", PayloadUUID=str(uuid.uuid5(uuid.NAMESPACE_DNS, f"local.{name}.{key}")).upper(), PayloadVersion=1, **more)
clips = [part(f"icon{i}", PayloadType="com.apple.webClip.managed", PayloadDisplayName=label, Label=label, URL=url, FullScreen=True, Precomposed=True, IsRemovable=True,
              Icon=pathlib.Path(f"../icons/ios/{label}.png").read_bytes()) for i, (url, label, _, _) in enumerate(rows)]
pathlib.Path(f"{name}.mobileconfig").write_bytes(plistlib.dumps(part("icons", PayloadType="Configuration", PayloadDisplayName=f"{name.title()} icons", PayloadContent=clips)))
print(len(clips), "icons ->", f"{name}.mobileconfig")
```

The file is an Apple configuration profile full of [web clips](https://developer.apple.com/documentation/devicemanagement/webclip).

**3. The widget app: `ios/project.yml`**

```yaml
name: Harbor
options: {bundleIdPrefix: app.harbor}
settings: {CODE_SIGNING_ALLOWED: NO, IPHONEOS_DEPLOYMENT_TARGET: "18.0", SWIFT_VERSION: "5", GENERATE_INFOPLIST_FILE: YES, MARKETING_VERSION: "1", CURRENT_PROJECT_VERSION: "1"}
targets:
  Harbor: {type: application, platform: iOS, sources: [App, Shared], settings: {PRODUCT_BUNDLE_IDENTIFIER: app.harbor.ios, INFOPLIST_KEY_UILaunchScreen_Generation: YES}, dependencies: [{target: HarborWidget}]}
  HarborWidget: {type: app-extension, platform: iOS, sources: [Widget, Shared], settings: {PRODUCT_BUNDLE_IDENTIFIER: app.harbor.ios.widget}, info: {path: Widget/Info.plist, properties: {CFBundleDisplayName: Harbor, NSExtension: {NSExtensionPointIdentifier: com.apple.widgetkit-extension}}}}
```

**4. `ios/App/App.swift`**

```swift
import SwiftUI
@main struct HarborApp: App { var body: some Scene { WindowGroup { VStack { StationSign(m: Moment(.now)); BatteryTram(m: Moment(.now), b: Battery(percent: 64)); MonthCard(m: Moment(.now)) }.scaleEffect(0.9) } } }
```

**5. `ios/Widget/Widget.swift`**

```swift
import SwiftUI
import UIKit
import WidgetKit
struct Entry: TimelineEntry { let date: Date, battery: Battery }
struct Clockwork: TimelineProvider {
    func now(_ d: Date) -> Entry { UIDevice.current.isBatteryMonitoringEnabled = true; let l = UIDevice.current.batteryLevel
        return Entry(date: d, battery: Battery(percent: l < 0 ? 100 : Int((l * 100).rounded()), plugged: UIDevice.current.batteryState != .unplugged)) }
    func placeholder(in c: Context) -> Entry { now(.now) }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) { completion(now(.now)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) {   // one picture a minute for an hour, then ask again
        let start = Calendar.current.dateInterval(of: .minute, for: .now)!.start
        completion(Timeline(entries: (0..<60).map { now(start + Double($0) * 60) }, policy: .atEnd)) }
}
struct Fit<V: View>: View { let w: CGFloat, h: CGFloat, m: Moment, v: V   // the Mac's fixed sizes, scaled to the widget
    var body: some View { GeometryReader { g in let k = min(g.size.width / w, g.size.height / h); v.scaleEffect(k).frame(width: g.size.width, height: g.size.height) }.containerBackground(m.board, for: .widget) } }
struct Station: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "clock", provider: Clockwork()) { e in Fit(w: 372, h: 168, m: Moment(e.date), v: StationSign(m: Moment(e.date))) }.configurationDisplayName("Station clock").supportedFamilies([.systemMedium]).contentMarginsDisabled() } }
struct Tram: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "tram", provider: Clockwork()) { e in Fit(w: 372, h: 112, m: Moment(e.date), v: BatteryTram(m: Moment(e.date), b: e.battery)) }.configurationDisplayName("Battery tram").supportedFamilies([.systemMedium]).contentMarginsDisabled() } }
struct Month: Widget { var body: some WidgetConfiguration { StaticConfiguration(kind: "month", provider: Clockwork()) { e in Fit(w: 212, h: 190, m: Moment(e.date), v: MonthCard(m: Moment(e.date))) }.configurationDisplayName("Calendar").supportedFamilies([.systemSmall]).contentMarginsDisabled() } }
@main struct Bundle: WidgetBundle { var body: some Widget { Station(); Tram(); Month() } }
```

**6. Take the Mac's drawings and build**

```zsh
mkdir -p Shared
{ echo "import SwiftUI"
  awk '/^extension Color/{f=1} /^func nextChange/{f=0} f' ../../../shared/desk.swift
  awk '/^let ink/{f=1} /^struct Battery \{/{f=0} f' ../macbook/src/widgets.swift
  echo "struct Battery { var percent = 100, plugged = true }"
  awk '/^struct BatteryTram/{f=1} /^\/\/ MARK: 4\./{f=0} f' ../macbook/src/widgets.swift
} > Shared/Views.swift
xcodegen generate
xcodebuild -project Harbor.xcodeproj -scheme Harbor -sdk iphonesimulator -derivedDataPath build build
```

This builds for the simulator. For a real iPhone (not tried yet), take out `CODE_SIGNING_ALLOWED: NO`, run `xcodegen generate` again, open the project in Xcode, choose your team and your iPhone, and press Run.
