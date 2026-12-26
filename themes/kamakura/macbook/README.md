# Tanaka: a Mac theme built from the level-crossing paintings

    ~/Code/miniapp/mac/mac_customise/themes/kamakura/macbook/theme on        everything on
    ~/Code/miniapp/mac/mac_customise/themes/kamakura/macbook/theme off       everything back to how it was
    ~/Code/miniapp/mac/mac_customise/themes/kamakura/macbook/theme build     redraw after changing anything below

Add one part to switch only that: `wallpaper`, `folders`, `widgets`, `apps`, `desktop`, `code`, `terminal`.
App Store, Microsoft and Google apps need `sudo` in front of `theme on apps` (and `theme off apps`).

**Vending machine:** click the "Apps & folders" sign, or the machine in the painting. Esc or a click anywhere else closes it.
**Bare wallpaper:** click to push the windows aside, click again to bring them back.
**Sun switch on the weather sign:** click for the next painting. The next scheduled change (6:00, 11:00, 17:15, 19:30) puts it back on automatic.
**Trash:** click the blue bin.

| To change | Edit |
|---|---|
| Cans in the machine, app icon colour or glyph | `../icons/mac.txt` |
| Lockers, groups, folder colour or emblem | `folders.txt` (it only points at folders; update a path here if you move one) |
| The paintings | `pic/` (keep the four file names) |
| Times of day | `stops` in `src/wallpaper.swift` and `phases` in `src/widgets.swift` |
| VS Code and Terminal colours | `vscode/themes/` |
| VS Code file icons | `src/fileicons.py`, then `python3 src/fileicons.py` before `build` |

After `build`, run `theme on`. App updates bring the original icon back; run `theme on apps` again.
Drag widgets anywhere. Right-click one to reset positions or quit.

Weather comes from open-meteo.com, which is sent a position rounded to about 11 km and nothing else about you.

Brand glyphs: [Simple Icons](https://simpleicons.org) (CC0); trademarks belong to their owners. Personal use only.
