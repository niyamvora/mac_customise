# mac_customise

Themes for a Mac and an Android phone. One folder per theme.

## Kamakura

A quiet level crossing by the sea, a green tram and a barber's shop, painted for four times of day.

| Folder | What is in it |
|---|---|
| [`themes/kamakura/macbook`](themes/kamakura/macbook/README.md) | Wallpaper that follows the clock, desktop widgets, a vending machine that opens apps and folders, folder and app icons, VS Code and Terminal colours |
| `themes/kamakura/android` | One app with the icon pack and four widgets: station clock, battery tram, calendar, weather |
| `themes/kamakura/icons` | What both share: the drawing code, the glyphs, and the finished icons (50 for the Mac, 293 for Android) |

### Mac

    themes/kamakura/macbook/theme build
    themes/kamakura/macbook/theme on

`theme off` puts everything back. Needs Xcode's command line tools. `folders.txt` lists one Mac's own folders, so edit it first.

### Android

Install [`kamakura-icons.apk`](themes/kamakura/android/kamakura-icons.apk), open Kamakura Icons and tap a widget to add it. On a Samsung phone, apply the icons in Theme Park (part of Good Lock). Other launchers that take icon packs find it in their own settings.

To add an app, add a row to `icons/android.txt` and run `android/build.sh install` with the phone connected. Needs the Android SDK and Android Studio's Java. The app is signed with the local debug key, so a copy built on another computer will not install over this one; uninstall the old one first.

The weather widget sends open-meteo.com a position rounded to about 11 km, and only after you allow it.

### Before making this public

- `macbook/folders.txt` and `icons/android.txt` list personal folders and installed apps.
- About 16 Mac app icons use Apple's SF Symbols, which may not be used in app icons.
- App logos belong to their owners.

Licences for the glyphs and the font are in `icons/licenses`: Simple Icons (CC0), Phosphor (MIT), M PLUS Rounded 1c (OFL).
