# mac_customise

Themes for a Mac, and an app to look at them and mix them.

## Start

1. Download **Themes.dmg** from the [newest release](https://github.com/niyamvora/mac_customise/releases/latest).
2. Open it and drag **Themes** into the Applications folder.
3. Open Themes. The first time, macOS asks whether you want to open an app from the internet. Press **Open**. Apple has checked it for malicious software.

It needs macOS 14 or newer, and nothing else. Or build it yourself from the newest code: open Terminal, paste this and press Return.

    git clone https://github.com/niyamvora/mac_customise.git ~/mac_customise; ~/mac_customise/install

What you can do in it:

- **See what a theme has.** Each theme has a page with its paintings, all its app and folder icons, its widgets, and its VS Code colours and file icons.
- **Mix them.** Under "This Mac", pick each part on its own: the wallpaper of one theme, the app icons of another, VS Code dark or light, only the widgets you like. A small Mac shows how it will look. Nothing changes before you press **Put on this Mac**.
- **Keep your own wallpaper.** It stays until you pick another one, and it comes back when you pick "Your own wallpaper". If you choose a new one in System Settings, that one is yours too, and no theme writes over it.
- **Add your own pictures.** Drop them into the app, under Wallpaper. As "Your pictures" they are spread over the day. With a theme's wallpaper, the switch on the desktop goes through them too, after the theme's paintings. The app copies them to `Pictures/Themes`, and you can also put them there yourself.
- **Choose the fonts in VS Code,** or add new ones. No theme ever changes them.

Three parts need your OK, each of them only once:

- **App icons:** macOS wants you to switch on Themes in its settings, under App Management. The app opens the right page. Apps from the App Store and from installers also need your Mac password, see below.
- **Folder icons:** macOS asks whether Themes may open your Desktop, Documents and Downloads folders.
- **Terminal colours:** macOS asks whether Themes may control Terminal.

**Your password** is asked once and then never again: at the start of `install` in Terminal, or in the app the first time that app icons go on. You can go on without it, and those apps keep their own icons. What it allows is one small program that can change the icon of an app and nothing else (`shared/helper.swift`). When you remove Themes, that permission goes too.

**Updates:** each time it opens, the app looks on GitHub for something newer. If there is, it says so at the bottom left, with what is new. Nothing changes before you press **Update**. If you built the app yourself, it then gets the new code and builds itself again. A downloaded app opens the page with the new download.

**Battery and speed:** Themes only runs while its window is open. It is there in a third of a second, takes about 160 MB of memory, and rests while you only look at it. After you close it, only the widgets stay, if you picked some. All of Kamakura's together take less than a thousandth of one processor core and about 30 MB. The wallpaper changes with the clock without any help, because macOS does that itself. (Measured on an M5 Pro in December 2026.)

## Without the app

This works if you built it yourself with the line above.

    ~/mac_customise/install kamkhoi                           everything of one theme
    ~/mac_customise/install apps=kamakura wallpaper=kamkhoi   only these parts, and the rest stays as it is

The parts are `wallpaper`, `apps`, `folders`, `widgets` and `code`, and with Kamakura also `terminal` and `desktop`. A part of another theme goes off by itself.

A whole theme asks for everything at the start and then runs on its own. Kamkhoi takes about 15 seconds on an M5 Pro, Kamakura about a minute. In Terminal, nothing shows while you type your password, and Control-C skips it.

## Take it off again

In the app, press **Remove theme** at the bottom right. Your wallpaper, icons, folders and colours go back to how they were before, and the widgets go. Your own pictures and fonts stay. If you have picked something and not put it on yet, press "Undo" first, and the button is there. To be rid of the app too, open the menu "Take all of it from" under "This Mac" and pick "Remove Themes from this Mac…": it puts everything back first. Don't just drag the app to the Trash, because the wallpaper, icons and widgets would stay. Or in Terminal:

    ~/mac_customise/uninstall

It lists what is on and asks what should go: app icons, folder icons, wallpaper, widgets, VS Code colours, fonts, the app itself, or all of it. Everything it takes off goes back to how it was before, and the rest stays. Keep the `mac_customise` folder until then, because the app and the command need it.

## The themes

| Theme | What you get | Needs |
|---|---|---|
| **Kamkhoi** | A malamute at home and in town: four paintings that change at 6:00, 11:00, 17:15 and 21:00, a pup in every folder, ears and paws on every app, a sign on the desktop that switches the paintings, and VS Code colours and file icons for night and day | macOS 14 or newer (only tried on macOS 26) |
| **Kamakura** | A level crossing by the sea: a wallpaper that follows the clock, desktop widgets, a tram that rolls in as an alarm, a vending machine that opens apps and folders, folder and app icons, VS Code colours and file icons, Terminal colours | macOS 26 and an Apple chip |

Good to know:

- Kamkhoi's sign hangs at the top left of the desktop. Click it for the next painting, and after the last one for your own pictures. The one you pick stays until the next change on the clock, and then the wallpaper follows the day again.
- The Practice widget is for people who learn a language with mcp.datahashira.com. Press "Sign in" once, pick a deck, and match each word with its meaning. The four buttons at the top say how long you play: "No limit" goes on until every word of the deck is matched, and 1, 3 and 5 min play against the clock. If you leave a game alone for two minutes, its clock rests until your next tap, and that time does not count as practice. "Hint" shows you a pair, and the speaker turns the voice and the sounds off. Then it shows what moved, and "Next" deals the next set. It saves into the same account as the Play page of dashboard.datahashira.com. Without a network it keeps a finished game and sends it later. To sign out, right-click it. If you don't need it, right-click it and hide it.
- Drag a widget wherever you like it. To make it bigger or smaller, move the pointer to one of its sides or corners until it lights up, and pull. Right-click a widget to hide it, or to give all of them their places and sizes back.
- This repo is private, so for now the download and the line for Terminal only work for GitHub accounts with access to it.
- If you build it yourself on a new Mac, macOS first offers to install its command line tools. Accept, wait until they are there, and paste the line again.
- macOS only changes the wallpaper of the desktop in front. If you use several (Spaces), go to each one, open Wallpaper in the Themes app and press "Put it on again". Widgets show on one desktop only.
- Widgets closed, or icons gone? Press **Refresh** at the bottom right of the Themes app: everything that is on goes on once more. Widgets that you have hidden stay hidden, unless you have hidden all of them.
- When an app updates, it may get its old icon back. Refresh helps here too, or for the app icons alone, go to App icons and press "Put them on again".
- Icons you chose yourself stay as they are. Apple's own apps, such as Safari, can't be changed. Folders inside other folders stay plain, apart from the ones listed in `shared/folders.txt`.
- VS Code changes with the theme and starts with the dark colours. The light ones are Kamkhoi Day and Tanaka Day (Kamakura's): pick them in the Themes app, or in VS Code with Cmd+K, then Cmd+T. Your fonts stay as they are.
- VS Code finds a font that you have just added after you quit and reopen it.
- Folders on the Desktop are plain again after a restart? Google Drive seems to do that when it backs up your Desktop. In the Themes app, go to Folder icons and press "Put them on again".
- Finder and the Dock restart once at the end, so don't install or uninstall while Finder is copying files.

## What is where

| Folder | What is in it |
|---|---|
| `install`, `uninstall` | Open the Themes app or put a theme on, take it off again |
| `app` | The Themes app. It finds the themes in `themes` by itself and only runs the commands that are described here, so everything it does can be undone. `app/make check` tests it and draws its pages into `app/build/look`. `app/dmg` makes the download, with the lists in `app/public` |
| `shared` | What all themes use: the lists of apps and folders, the symbols, the drawing and wallpaper programs, the code behind desktop widgets, the VS Code file icons and their colour test in `vscode`, the password (`password.zsh`, `helper.swift`), the look for updates (`update.zsh`), and `check.zsh`, which tries every install step in a pretend home |
| `themes/yours` | Makes a wallpaper out of your own pictures |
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

The download has none of the first two: `app/dmg` makes it with lists of its own. So it can be public while this repo stays private.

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
