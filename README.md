<p align="center"><img src="icons/korouitalgias.svg" width="128" alt="The face of a green macaw"></p>

# KoroUITalgias

Changes the whole look of KDE Plasma 6 with one click, into desktops from other times. A player shows every part that is about to change, and plain Plasma is always one click away.

| Skin | |
|---|---|
| **Cupertino Surf** | Mac OS X Mavericks, light and dark: panels, dock, Launchpad, Spotlight, icons, pointer, windows, GTK, login and lock screen, Dolphin, Konsole, Yakuake, Gwenview, VLC and System Settings |
| **Windows 7** | Aero glass, taskbar, Start menu, Control Panel, icons, pointer, sounds, GTK, gadgets, login and lock screen. Made from your own Windows 7, see below |
| **Plain Plasma** | The desktop as KDE makes it. Your earlier settings are kept in `~/.local/state` |

It also has a **Sound** widget that takes the place of Plasma's volume symbol: this computer's volume, where it plays and the programs that play, and beside them a Samsung Sound Tower's own volume, bass boost, lights, DJ effects and playback keys (MX-T50 and relatives).

## Install (Arch Linux, Plasma 6)

```sh
git clone https://github.com/jose00735/KoroUITalgias && cd KoroUITalgias
./make-arch-package.sh --install    # downloads 100 MB of artwork the first time
```

Then open **KoroUITalgias** from the menu, or from System Settings under Appearance. Without the package: `skins/cupertino-surf/tools/fetch.sh && skins/cupertino-surf/build.py && tools/koroui install` (undo with `koroui uninstall`).

[Koroarch](https://github.com/jose00735/Koroarch) offers it as an optional module and builds it from this repository.

## The Windows 7 skin

Nothing of Microsoft is in this repository. Frames, buttons and controls are drawn as vectors, sharp on any screen; icons, pointers, sounds and fonts are taken from a Windows 7 that you own:

```sh
paleontologist mount disk.vmdk              # or mount the disk any other way; it is only read
koroui import win7 /path/to/the/mounted/disk
koroui apply win7
```

The 4K wallpapers are [Project_7](https://github.com/maxik34/Project_7) by maxik34 (CC-BY-4.0), downloaded while importing.

## Use

- **The window:** play or step through the parts (Space, Left, Right), choose Light or Dark, press **Apply**. Panels disappear for a few seconds.
- Parts marked "needs your password" (login screen, lock screen, apps that are compiled with small patches) are a second step, in a terminal that shows what it does.
- **The command:** `koroui list`, `koroui apply cupertino-surf dark`, `koroui apply original`, `koroui system`, `koroui speaker add`. `koroui help` lists them all.
- **Pinning programs:** in the Windows 7 skin, right-click a program in the Start menu, or its button on the taskbar. In Cupertino Surf, right-click it in Launchpad or in the Dock, or drop it on the Dock. Each skin remembers its own pins when you switch.
- **Files:** Dolphin looks like Explorer or Finder once it is compiled with the small patch (`koroui system`). In Finder, Ctrl+L shows the path.
- **Control Panel** (Windows 7): KDE's settings pages open inside one window, with Back and Forward.
- **Aero glass** (Windows 7): title bars, taskbar, Explorer and the Control Panel share one glass with diagonal streaks. Other programs can continue it below their title bar: its colour and streaks are in `~/.local/share/aurorae/themes/KoroSeven/glass.json`, as [Kororythm](https://github.com/jose00735/Kororythm) does.
- **Sound:** `koroui speaker add` puts the widget into the panel and hides Plasma's volume symbol; `koroui speaker remove` undoes that. Scroll on it for this computer's volume, middle-click to mute. This computer changes its volume in the sound it sends, so it works even when the speaker's remote control link breaks off. The speaker cannot be turned on over Bluetooth, only off.
- **Search:** Meta+Space opens Spotlight on the Mac skin and a search field of glass in Windows 7. Type `wobbly` there for the switch of the wobbly windows. They are
  KWin's own, with the spring, friction and mass that Compiz used, and with glass that stays blurred and bends with the window. That part is compiled for your exact version of
  KWin, on Arch again by itself after each update (with `base-devel` installed). Where it is missing, KWin's own wobbly windows are used, which lose the blur while they move.
- **Window effects:** System Preferences > Effects, or Control Panel > Window Effects. Every effect has a switch, a small desktop that plays it with the options you choose, and most a
  Try It button that plays it on the real one. `koroui fx list` does the same from a terminal. Your choices stay when you change skins.
  From Compiz Fusion: the cube (also a cylinder or a sphere; Ctrl+Alt and drag turns it), Expo, 18 ways for windows to open, close and be minimized, Cover, Flip and Ring for Alt+Tab, window groups,
  water, rain, snow, fire, reflections, motion blur, and windows you turn and scale. KWin's own effects are in the same list. Rotated windows take clicks where they were before.
  **Screen saver:** rain, snow, water, fire, a slowly turning cube, or a different one every time, over your desktop after a minute without anybody there; the screen locks after five.
  It is set in System Preferences > Desktop & Screen Saver > Screen Saver, or in Control Panel > Appearance and Personalization > Screen Saver. Plasma's own Screen Locking page has it too
  (once `kscreenlocker` is compiled with its patch: `koroui system`), and all of them show the same choice.
  "Not while a video plays or a game runs" is ticked: it asks the media players and browsers whether a film plays, looks for games (Steam, Proton, GameMode, programs that call themselves games)
  and for windows that never stop moving, and then neither the screen saver nor the lock comes. Music alone does not hold it back. A page with an endless animation does, a paused game in the
  background does not. **Shortcuts:** the keys, and the keys you hold for the mouse, are at the end of each effect's page
  (`koroui fx key rain KorouiRain Meta+Alt+R`). Keys that something else uses are refused, and effects that cannot be on together switch each other off.
  What did not change on the screen is not painted again, so that the effects keep up with the screen also at 4K with much glass.
  They are compiled for your exact version of KWin, as the wobbly windows are; without them the simple cube is used. KWin only finds new effects when it starts, so log out once after the
  first installation. Where the code comes from: `widgets/compiz/CREDITS.md`.
- **Switching windows:** hold Alt or Meta, press Tab, and go on with Tab or the arrow keys: Left and Right go to the window on that side. Letting go brings all windows back to their real places.
- **Minimizing** (Mac): a window goes to its own tile next to the Trash, and comes back from there.
- **Dodge:** a covered window that you bring to the front makes the others step aside. Glass stays blurred on the way.
- **Resizing:** the window frames are drawn by their own engine (`widgets/frame`, made from KDE's Aurorae), which keeps the pieces of a frame instead of drawing it anew for each size: at 4K with
  165 % a terminal went from 40 to 60 pictures a second. The window follows the pointer exactly; "Wobble while resizing" in the wobbly windows brings the spring back. Programs that need
  longer to draw themselves, such as Dolphin with many files, still follow at their own speed.
- **Blur:** `blur.sh 0-15` in the folder of the skin, or the Control Panel. Every skin remembers its own strength.
- **Your wallpaper:** tick "Keep my wallpaper" in the window, or `koroui wallpaper keep`, and changing skins leaves it alone. `koroui wallpaper skin` goes back.
- **Folder colors:** right-click a folder to give it a color, and "Filter by Color" to see only the folders with one. Typing `color:red` in the filter bar does the same.
- **VLC:** a video opens in at most 60 % of the screen. After that the window takes any size you give it.
- **Matrix terminal:** `koroui matrix add` turns Alacritty into one: tmux from the start, Arch art, htop, connections and digital rain, on blurred glass (Alacritty is compiled with a
  small patch for that). Your terminal has 70 % of the window and the panels 30 %; tabs (Ctrl+Shift+T) and splits (Ctrl+Shift+E, O) never touch them. Ctrl+Shift+H or the command `monitors` hides and shows the panels. If you have Yakuake it starts the same way, whatever skin is on; there the panels are Ctrl+B, H and the rain is Ctrl+B, R. Your own settings go on working from `mine.toml`; `koroui matrix remove` brings back what you had.
- **File search:** Baloo's index is kept compressed, once Baloo is compiled with its patch (`koroui system`, or `cupertino-surf apps baloo`). On an index of 1.3 million files the contents went from 5.0 GB to 2.3 GB, and searches found the same.
  The file also gives empty space back to the disk when you log in. After a system update replaces Baloo, indexing waits until you run `cupertino-surf apps baloo` again, so that no second, large index appears.
- **Recycle Bin** (Windows 7): in the first place of the desktop, full or empty. Drop files on it, or right-click to empty it. It goes when you change to another skin.
- **Startup sound:** once each time the computer starts, on the login screen: the original of Windows 7 from your own disk, or a chime for the Mac (your own if you put it at `skins/cupertino-surf/assets/drop-in/startup.wav`). The login screen connects your paired and trusted Bluetooth speaker for it; if none answers within 12 seconds, this computer's own output plays it. It comes with `koroui system`. Windows 7 also has its sounds for logging in and out.
- **All artwork in one file:** `koroui assets export` writes everything the skins are made from into one checked file, `korouitalgias-assets-DATE.tar.zst`, for your own storage. On another computer, `koroui assets import FILE` puts it back and builds the skins, with nothing to download and no Windows disk; `./make-arch-package.sh --assets FILE` does the same for the Arch package. It holds artwork of Apple and Microsoft, so keep it private.

## What is where

| Folder | Contents |
|---|---|
| `app/` | The window |
| `tools/koroui` | The command behind it: which skin is in use, applying, going back |
| `skins/` | One folder per skin |
| `speaker/` | The widget, and the service that talks to the speaker, a port of [KorIoT](https://github.com/jose00735/KorIoT)'s driver |
| `tools/dev/`, `tests/` | Preview pictures from an isolated session; `tests/speaker.sh` and `tests/startup.sh` test against a pretend speaker |
| `packaging/arch/` | The Arch package |

## Make a skin

A folder in `skins/` with two files:

- `skin.json`: `id`, `name`, `subtitle`, `status` (`ready` or `upcoming`), two `colors`, `variants`, and `parts` with a name and one sentence each. `"system": true` marks what needs the password.
- `skin.sh` with `status`, `apply [VARIANT]`, `remove`, `system` and `system-remove`. The comment at the top of `skins/cupertino-surf/skin.sh` says what each must do. `apply` must save what it changes and `remove` must bring it all back.

Pictures go in `previews/<variant>/<part>.webp` (1440x900). They are optional.

## For other programs

After every change `~/.local/state/korouitalgias/look.json` says how the desktop looks: `{"skin": "cupertino-surf", "variant": "dark", "name": "Cupertino Surf"}`. The skin is `win7`, `cupertino-surf` or `original`; the variant is empty for skins without any. The file is replaced in one step, so it is never half written. [Kororythm](https://github.com/jose00735/Kororythm-) uses it to change into Media Player 12 or the iPod.

## Licence

GPL-3.0-or-later, except where a file says otherwise (the Meslo font is Apache 2.0, Apple's LZFSE code BSD). The artwork of the Cupertino Surf skin is Apple's. It is not in this repository: `fetch.sh` downloads it to your computer, for your own use. Do not publish packages or pictures that contain it.
