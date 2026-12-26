<p align="center"><img src="icons/korouitalgias.svg" width="128" alt="The face of a green macaw"></p>

# KoroUITalgias

Changes the whole look of KDE Plasma 6 with one click, into desktops from other times. A player shows every part that is about to change, and plain Plasma is always one click away.

| Skin | |
|---|---|
| **Cupertino Surf** | Mac OS X Mavericks, light and dark: panels, dock, Launchpad, Spotlight, icons, pointer, windows, GTK, login and lock screen, Dolphin, Konsole, Yakuake, Gwenview, VLC and System Settings |
| **Windows 7** | Aero glass, taskbar, Start menu, Control Panel, icons, pointer, sounds, GTK, gadgets, login and lock screen. Made from your own Windows 7, see below |
| **Plain Plasma** | The desktop as KDE makes it. Your earlier settings are kept in `~/.local/state` |

It also has **Speaker Control**, a Plasma widget with two volumes: this computer's, and the speaker's own on a Samsung Sound Tower (MX-T50 and relatives), with its bass boost, lights, DJ effects and playback keys.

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
- **Speaker Control:** scroll on the icon to turn the speaker, middle-click to mute it. Pair the speaker in the Bluetooth settings first. It is only used while it is connected to this computer, so it is never taken away from a phone or TV. It cannot be turned on over Bluetooth, only off.

## What is where

| Folder | Contents |
|---|---|
| `app/` | The window |
| `tools/koroui` | The command behind it: which skin is in use, applying, going back |
| `skins/` | One folder per skin |
| `speaker/` | The widget, and the service that talks to the speaker, a port of [KorIoT](https://github.com/jose00735/KorIoT)'s driver |
| `tools/dev/`, `tests/` | Preview pictures from an isolated session; `tests/speaker.sh` tests against a pretend speaker |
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
