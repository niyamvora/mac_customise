# mac_customise

Themes for a Mac. One line puts a theme on, one line takes it off again.

## Put a theme on your Mac

Open Terminal, paste this and press Return:

    git clone https://github.com/niyamvora/mac_customise.git ~/mac_customise; ~/mac_customise/install kamkhoi

Write `kamakura` instead of `kamkhoi` for the other theme. To switch later, run `~/mac_customise/install kamakura`: the old theme goes off by itself. To get the newest version, run `git -C ~/mac_customise pull` and install again.

It asks for everything at the start and then runs on its own. Kamkhoi takes about 15 seconds on an M5 Pro, Kamakura about a minute.

- **Your Mac password**, for the icons of apps from the App Store and from installers. Nothing shows while you type it. Control-C skips it, and those apps stay as they are.
- **Permission to change apps.** If macOS hasn't allowed Terminal to do that yet, the right settings page opens and the text tells you what to switch on.

## Take it off again

    ~/mac_customise/uninstall

It lists what is on and asks what should go: app icons, folder icons, wallpaper, widgets, VS Code colours, or all of it. Everything it takes off goes back to how it was before, and the rest stays. Keep the `mac_customise` folder until then, because the command is in it.

| Theme | What you get | Needs |
|---|---|---|
| **Kamkhoi** | A malamute at home and in town: four paintings that change at 6:00, 11:00, 17:15 and 21:00, a pup in every folder, ears and paws on every app, a sign on the desktop that switches the paintings, and VS Code colours and file icons for night and day | macOS 14 or newer (only tried on macOS 26) |
| **Kamakura** | A level crossing by the sea: a wallpaper that follows the clock, desktop widgets, a tram that rolls in as an alarm, a vending machine that opens apps and folders, folder and app icons, VS Code colours and file icons, Terminal colours | macOS 26 and an Apple chip |

Good to know:

- Kamkhoi's sign hangs at the top left of the desktop. Click it for the next painting. The one you pick stays until the next change on the clock, and then the wallpaper follows the day again. Drag the sign wherever you like it.
- This repo is private, so the first line only works on a Mac that is signed in to a GitHub account with access to it.
- On a new Mac, macOS first offers to install its command line tools. Accept, wait until they are there, and paste the line again.
- macOS only changes the wallpaper of the desktop in front. If you use several, go to each one and run `~/mac_customise/themes/kamkhoi/macbook/theme on wallpaper`. Widgets show on one desktop only.
- When an app updates, it may get its old icon back. Run the install line again.
- Icons you chose yourself stay as they are. Apple's own apps, such as Safari, can't be changed. Folders inside other folders stay plain, apart from the ones listed in `shared/folders.txt`.
- VS Code changes with the theme and starts with the dark colours. For the light ones, press Cmd+K, then Cmd+T, and pick Kamkhoi Day or Tanaka Day (Kamakura's). Your fonts stay as they are.
- Folders on the Desktop are plain again after a restart? Google Drive seems to do that when it backs up your Desktop. Run `~/mac_customise/themes/kamkhoi/macbook/theme on folders`, or the same with `kamakura`.
- Finder and the Dock restart once at the end, so don't install or uninstall while Finder is copying files.

## What is where

| Folder | What is in it |
|---|---|
| `install`, `uninstall` | Put a theme on, take it off again |
| `shared` | What all themes use: the lists of apps and folders, the symbols, the drawing and wallpaper programs, the code behind desktop widgets, the VS Code file icons and their colour test in `vscode`, and `check.zsh`, which tries every install step in a pretend home |
| `themes/kamkhoi` | Paintings, icon design, VS Code colours, and 50 finished app icons in `icons/mac` |
| [`themes/kamakura/macbook`](themes/kamakura/macbook/README.md) | How to use and change Kamakura on the Mac |
| `themes/kamakura/android` | One app with the icon pack and four widgets: station clock, battery tram, calendar, weather |
| `themes/kamakura/icons`, `themes/kamakura/pic` | Its finished icons (50 for the Mac, 293 for Android), paintings and tram clips |

To make a new theme, follow the [playbook](PLAYBOOK.md).

## Kamakura on Android

Install [`kamakura-icons.apk`](themes/kamakura/android/kamakura-icons.apk), open Kamakura Icons and tap a widget to add it. On a Samsung phone, apply the icons in Theme Park (part of Good Lock). Other launchers that take icon packs find it in their own settings.

When the phone is in dark mode, the widgets turn night blue by themselves. The folder tiles do too, but Theme Park draws them at the moment you make the icon set. After switching between light and dark mode, make a new set there and apply it.

To add an app, add a row to `icons/android.txt` and run `android/build.sh install` with the phone connected. Needs the Android SDK and Android Studio's Java. The app is signed with the local debug key, so a copy built on another computer will not install over this one; uninstall the old one first.

The weather widget sends open-meteo.com a position rounded to about 11 km, and only after you allow it.

## Before making this public

- `shared/folders.txt`, `shared/apps.txt` and `themes/kamakura/icons/android.txt` list personal folders and installed apps. Taking them out isn't enough, because older versions stay in the git history: start a new repo instead.
- About 16 Mac app icons use Apple's SF Symbols, which may not be used in app icons.
- App logos belong to their owners.

Licences for the symbols and the font are in `shared/licenses`: Simple Icons (CC0), Phosphor (MIT), M PLUS Rounded 1c (OFL).

## The tram alarm (Mac)

A small timetable sign on the desktop calls the tram: at a set time, in 5, 10 or 25 minutes, or now. The bell rings, the lamps flash, the tram rolls in and waits until you click it. How to use it is in the [Mac README](themes/kamakura/macbook/README.md).

Only the evening scene is animated. At other times of day the desktop turns to evening for the tram, and back.

### What it is made from

All in `themes/kamakura/pic/`:

| File | Used for |
|---|---|
| `evening_empty.png` | The everyday evening wallpaper, with an empty track |
| `train_coming.mp4` | The tram arriving, with its sound |
| `evening.png` | Stands in for the video while the tram waits |
| `train_leaving.mp4` | The tram leaving, with its sound |

The clips are 720p and `theme build` enlarges them to 4K. If Google offers 1080p, take it: the result will be sharper. `evening_gates_closed.png` only helped to make the clips; the Mac doesn't use it.

### Make the other times of day

Do this once each for `morning.png`, `general.png` (afternoon) and `night.png`. The prompts stay the same.

**1. The empty track.** In a new Gemini chat, attach the painting and paste this. Save the result as `morning_empty.png`.

> Remove the green tram completely, including the pantograph on its roof, the glow of its headlights and the shadow under it. Where it stood, paint what was behind it: the railway track curving back round the bend towards the green hill, with its rails, wooden sleepers and gravel, the overhead wires, the trees, and the left side of the barber's shop down to the plants. Both round crossing lamps are switched off, dark red glass. Keep everything else exactly as it is: same camera, same framing, same ink outlines, same flat colours, same light. Do not add people, vehicles or text.

Open both pictures in Preview and flip between them. Nothing may jump or zoom. If it does, generate again.

**2. The tram arriving.** In a new chat, attach only the painting and the empty one. Leave out the picture with lowered gates: the evening clips were made with it, and the gates jump in them. Save as `morning_coming.mp4`.

> Make an 8 second video, 16:9, from the two pictures I attached. One shows the scene with the green tram, the other shows the same scene with an empty track.
>
> The first frame is the picture with the empty track. It stays empty for the first second. Then the green and cream three-car tram comes round the bend from the hill at the back left. It rolls slowly along the rails towards us, slows down and stops gently just before the road. It stops in exactly the same place, at the same size and with the same look as in the picture with the tram. It stands still for the last second.
>
> Camera: completely locked. No zoom, no pan, no shake, no cuts.
>
> Only the tram moves. The striped gates stay up. The houses, wires, plants, fence, vending machine and sky stay completely still. The tram never fades in; it drives in on the rails. It keeps its shape and its three cars.
>
> Style: exactly like the pictures. Flat illustration, clean ink outlines, flat colours, same light, no motion blur. No text and no new people or vehicles.
>
> Sound: a level crossing bell, tram wheels rolling on rails, and soft brakes at the end. No music, no voices.

**3. The tram leaving.** Another new chat, the same two pictures. Save as `morning_leaving.mp4`.

> Make an 8 second video, 16:9, from the two pictures I attached. One shows the scene with the green tram, the other shows the same scene with an empty track.
>
> The first frame is the picture with the tram. The tram stands still for the first second. Then it starts gently and rolls forward along the rails towards us. It crosses the road, passes close to us and leaves the picture at the bottom right. All three cars pass. For the last second the track is empty, exactly like the picture with the empty track.
>
> Camera: completely locked. No zoom, no pan, no shake, no cuts.
>
> Only the tram moves. The striped gates stay up. The houses, wires, plants, fence, vending machine and sky stay completely still. The tram never fades out; it drives out of the picture on the rails. It keeps its shape and its three cars.
>
> Style: exactly like the pictures. Flat illustration, clean ink outlines, flat colours, same light, no motion blur. No text and no new people or vehicles.
>
> Sound: a level crossing bell, and a tram starting and rolling away. No music, no voices.

**4. Check.** The tram keeps its shape, the camera never moves, and the tram stops exactly where the painting has it.

**5. Hand over.** Put the files in `themes/kamakura/pic/` and ask Claude to "add the morning tram". The code plays one scene today, so each new one needs its own numbers for where the tram stops and starts.
