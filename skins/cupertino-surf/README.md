# Cupertino Surf, a skin of KoroUITalgias

A 2013-Cupertino look for KDE Plasma 6, built from the original textures.

    ./tools/fetch.sh        # download and unpack the artwork (100 MB, only the first time)
    ./build.py              # assets/ -> dist/ (a few seconds)
    ./install.sh            # back up your settings, install, apply. Replaces your panels.
    ./install.sh --login    # the same, plus the login screen (sudo)
    ./install.sh --all      # everything: packages, theme, GTK, login screen, compiled apps
    ./install.sh --mode dark   # or light, or toggle
    ./install.sh --gtk      # only GTK apps, panels untouched
    ./rollback.sh --all     # undo everything, compiled apps included
    ./rollback.sh           # put everything back

| Part | Source |
|---|---|
| Window frames, traffic lights | `build.py` `aurorae()` |
| Menu bar, dock, popups | `build.py` `plasma()` |
| Buttons, tabs, menus, scroll bars in apps | `build.py` `kvantum()` + `src/kvantum.kvconfig` |
| GTK 3, GTK 4 and libadwaita apps | `gtk.py` |
| Icons | `icons.py` (name mapping at the top) |
| Panel layout, splash | `src/look-and-feel/` |
| Login screen | `tools/login.sh` (Plasma Login Manager drop-in, no packaged files edited) |

| Lock screen | `src/logout/contents/lockscreen/` + `src/apps/patches/kscreenlocker.patch` |

Your own wallpaper and icons go in `assets/drop-in/`.

`tools/fetch.sh` gets the textures and icons from https://github.com/MoonPadUSer/macOSMavericksTheme (a fixed version, checked
against `tools/artwork.sha256`) and unpacks them with `car_extract.py`, `icns_extract.py` and Apple's own LZFSE code (`tools/lzfse`, BSD licence).

The textures and icons are Apple's artwork: fine for your own desktop, not for publishing. That is why git ignores `assets/`, `dist/` and the finished packages.

## Updating
`./install.sh --update` applies a newer build (after `./build.py`) without resetting your panels, and refreshes the login screen and compiled apps if you had those. It also sets the pointer, the genie minimize effect, the icon-row app switcher and the one-line clock. `./rollback.sh` undoes all of it.

`cursors.py` draws the pointer set and `src/icons/*.svg` holds our own Trash, Terminal and drive icons. A PNG with the same name in `assets/drop-in/icons/` replaces any of them.

`src/cube` turns a cube when the desktop changes, in front of your own wallpaper. The theme sets up three desktops; Ctrl+Alt+Left and Right switch between them (Meta+Ctrl+arrows still work) and go round from the last to the first. It is a KWin effect, so nothing is compiled; its speed follows the animation speed in System Settings.

Windows have the Mac's large soft shadow, smaller when they are in the background: `aurorae()` in `build.py`, and `gtk.py` for GTK apps that draw their own.

`src/tabbox` is the dark `Alt+Tab` switcher. In Kvantum, menu borders belong in the `menu-shadow` pieces: on Wayland the shadow goes to KWin and Kvantum does not draw the border itself.

## Apps
`src/apps` holds the Terminal profiles (white "Cupertino Basic" is the default, black "Cupertino Pro" is the other one) and the toolbar layouts for Dolphin, Konsole and Gwenview. These need no compiling.
`./install.sh --apps` compiles those three, System Settings, the video previews, Yakuake, Kvantum (menus and buttons), VLC's window, the login screen and the lock screen from Arch's own recipes plus `src/apps/patches`, asking for your password once: Finder sidebar with plain gray pictures, search field in the toolbar, path bar at the bottom, titles without the app name, "80×24" in Terminal. The changes only show while this icon theme is active. A system update replaces them with the normal versions; run it again then. `./install.sh --apps --restore` puts the normal packages back.
`src/applemenu` is the Apple menu, `src/preferences` the System Preferences window (icons: `preficons.py`), `src/dock` the dock with magnification, Launchpad and Trash. `tools/panels.js` puts them into existing panels.
`src/login` is the login screen. The patch only makes the login program load it from `/usr/share/cupertino-surf-login`, and use the normal screen if it is missing or broken.
The lock screen has the same design. The patch to `kscreenlocker` only makes it use that file while the theme is installed; if it is broken, Plasma's normal lock screen appears. The password check itself is not changed.
VLC: the picture fills the whole window. The title bar and the glass panel with the controls lie on top of it, appear when the mouse moves over the picture and go away 2 seconds after the last movement. Only VLC's window (`vlc-gui-qt`) is compiled, from `src/apps/vlc` and Arch's checksummed VLC source; the menus are in the menu bar and on right click.
Yakuake has only its tabs on top, with the menu behind the gear (Ctrl+Shift+M shows the title bar with traffic lights: red quits, yellow pulls it up, green is full screen) and the "Cupertino Matrix" profile: green Meslo (the free version of Mac's Menlo) on blurred black glass. Drag the bottom edge to change its height. Without compiling it keeps the colours, font, blur and a plainer skin with the bars at the bottom. The font is in `src/fonts` (Apache 2.0).
The Kvantum patch blurs every menu from the moment it opens; the normal version leaves the first one of each app sharp until the pointer moves over it.
The sidebars of Dolphin and System Settings are see-through, with KWin's blur behind them; with blur off they turn solid. Both patches carry the same small file, `cupertinoglass.h`.
The ffmpegthumbs patch (video previews in Dolphin) opens each video once and reads a single key frame (`fastframe.cpp`): on a hard disk with small and large videos that took 20 ms instead of 52 on average, and 41 instead of 423 in the slowest case.
The Gwenview patch also fixes a crash: every open Gwenview window closed when KWin restarted, because it asked for the touchpad while the connection was gone.
The Baloo patch (file search) stores the index compressed: differences between file ids instead of whole ids, and zstd for word lists and positions. It uses its own file, `~/.local/share/baloo/index-z`, because the normal version cannot read it; the first start removes the old `index` and indexes everything again. If at least a quarter (and 256 MB) of the file is empty when the indexer starts, and no program has it open, it is written anew without the empty part. It also corrects `balooctl6 indexSize`, which showed wrong sizes above 4 GB. `src/baloo/korouitalgias.conf` keeps the normal version from making a second index after a system update; `apps.sh --restore baloo` goes back for good.
`src/spotlight` is Spotlight: the magnifier in the menu bar or Command (Meta) + Space. Arrows choose, Return opens, Ctrl+Return shows the file in the file manager.
Launchpad: the first icon in the dock or the Command (Meta) key on its own; the same key closes it. Drop an app on another to make a folder, drag it out to take it back, click the folder's name to rename it.
Dock: minimized windows sit next to the Trash, drag to reorder, right-click for the menu, right-click the divider to turn magnification off.

## Light and dark
Switch in System Preferences (Light | Dark at the top), in the Apple menu, or with `cupertino-surf dark` / `light` / `toggle`. Open KDE apps change right away, GTK apps when reopened. Updates keep the one in use. It is also listed in System Settings as the global theme "Cupertino Surf Dark". `build.py` draws the dark version from the same textures (`go_dark()`, `tone()` and `ink()` in `tools/art.py`).

## Blur
One slider for the menus, panels, dock, Spotlight, pop-ups and see-through terminals, from off to strong. It is in System Settings under Appearance > Blur, in System Preferences > Blur, and as `cupertino-surf blur 0-15` (`tools/blur.sh`). It sets the strength of KWin's blur effect, changes while you drag, and updates keep it. `src/preferences/cupertinosurf-blur.desktop` adds the page to System Settings, for your user only.

## Pop-ups
`src/osd` is the volume and brightness square with sixteen blocks. Plasma finds it through an import path set for your user only (`src/shell/plasmashell.conf`), so no packaged file is changed.
`src/logout` is the shut down, restart and log out dialog: Return confirms, Escape cancels, and it acts by itself after 60 seconds. If a Plasma update breaks it, Plasma's own screen appears instead.

## Part of KoroUITalgias
`skin.json` and `skin.sh` are what the KoroUITalgias window uses. Everything below `tools/` and the `cupertino-surf` command also work without it. `tools/apps-root.sh` compiles the apps for a system installer that runs as root, such as Koroarch.
