# Tanaka: a Mac theme built from the level-crossing paintings

    ~/Code/miniapp/mac/mac_customise/install                                 opens the Themes app, where you can also put on only parts of it
    ~/Code/miniapp/mac/mac_customise/install kamakura                        everything on
    ~/Code/miniapp/mac/mac_customise/uninstall                               asks what should go, and puts that back to how it was
    ~/Code/miniapp/mac/mac_customise/themes/kamakura/macbook/theme build     redraw after changing anything below

To switch only one part without the app, use `theme on` or `theme off` with its name: `wallpaper`, `folders`, `widgets`, `apps`, `desktop`, `code`, `terminal`.
The first time app icons change, it asks for your password, because App Store, Microsoft and Google apps need it. After that it never asks again.

**Vending machine:** click the "Apps & folders" sign, or the machine in the painting. Esc or a click anywhere else closes it.
**Bare wallpaper:** click to push the windows aside, click again to bring them back.
**Sun switch on the weather sign:** click for the next painting, and after the last one for your own pictures, if you have added some in the Themes app. The next scheduled change (6:00, 11:00, 17:15, 19:30) puts it back on automatic.
**Trash:** click the blue bin.

**Tram alarm:** the timetable sign under "Apps & folders".
- Set a time with the arrows; that also switches the alarm on. The bell next to it switches it off and on. Or press Now, 5, 10 or 25 minutes.
- The bell rings and the tram rolls in and waits. Click it, or press "Let it go" on the sign. After two minutes it leaves by itself.
- While it rings, the sign also comes up over your other windows. "Quiet" stops the sound and lets the tram pass through.
- It only works while the Mac is awake, so don't rely on it to wake you. If the Mac was asleep, it still rings when it wakes up to ten minutes late.

| To change | Edit |
|---|---|
| Cans in the machine, app icon colour or glyph | `../../../shared/apps.txt` (for all themes) |
| Lockers, groups, folder colour or emblem | `../../../shared/folders.txt` (for all themes; it only points at folders, so update a path here if you move one) |
| What the icons look like | `../icons/look.swift` |
| The paintings | `../pic/` (keep the file names). To have the tram in the everyday evening again, see the top of `theme` |
| The tram clips | `../pic/train_coming.mp4` and `train_leaving.mp4`. For new clips, also set where the tram stops and starts at the top of `src/clips.swift`, and which part of the sound plays in `play()` in `src/widgets.swift` |
| Times of day | `paintings` at the top of `theme`, and `phases` in `src/widgets.swift` |
| VS Code and Terminal colours | `vscode/themes/`, then `python3 ../../../shared/vscode/eyes.py kamakura`. It scores how easy the colours are on the eyes and names the worst one; every line needs 90 or more |
| VS Code file icons | What they look like: `../icons/files.py`. Which file gets which one: `../../../shared/vscode/fileicons.py`. Run that with `kamakura` before `build` |

After `build`, run `theme on` with your desktop in front: macOS only changes the wallpaper of the screen you are on. App updates bring the original icon back; run `theme on apps` again.
Drag widgets anywhere, and pull one by a side or a corner to make it bigger or smaller. Right-click one to hide it, to bring hidden ones back, or to reset their places and sizes. The Themes app can hide them too. They live on your first desktop only: on every screen, they would jump each time you come back from a full-screen app.

Weather comes from open-meteo.com, which is sent a position rounded to about 11 km and nothing else about you.
Practice talks to mcp.datahashira.com, and only after you sign in: it gets your decks and sends the games you finish. Your sign-in stays in `~/Library/Application Support/mac_customise/practice.json`, which only you can read. "Uninstall all" removes it.

Brand glyphs: [Simple Icons](https://simpleicons.org) (CC0); trademarks belong to their owners. Personal use only.
