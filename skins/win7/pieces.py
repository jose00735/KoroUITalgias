"""Parts of build.py that use the original files of the Windows 7 disk (icons, pointers, sounds, fonts, wallpapers), and the vector tray symbols."""
import glob, os, re, shutil, struct, subprocess
from concurrent.futures import ThreadPoolExecutor
import build as b
import buttons
A, OUT = b.A, b.OUT

# ---- Icons. "file:number" as in Windows; imageres unless a file is named
APPS = {
    "system-file-manager org.kde.dolphin dolphin": "explorer:ICO_MYCOMPUTER", "systemsettings org.kde.systemsettings preferences-system preferences-other": "27",
    "utilities-terminal org.kde.konsole konsole Alacritty org.kde.yakuake yakuake": "cmd:IDI_APPICON", "accessories-text-editor kate org.kde.kate kwrite org.kde.kwrite text-editor": "notepad:2",
    "accessories-calculator kcalc org.kde.kcalc org.kde.kalk": "calc:234", "gwenview org.kde.gwenview": "photoviewer:0", "ark org.kde.ark": "zipfldr:101", "kolourpaint org.kde.kolourpaint": "mspaint:2",
    "plasmadiscover org.kde.discover system-software-install muondiscover": "appwiz:1500", "system-software-update update-none update-low update-medium update-high": "wucltux:1",
    "utilities-system-monitor org.kde.plasma-systemmonitor ksysguard org.kde.ksysguard": "taskmgr:107", "spectacle org.kde.spectacle applets-screenshooter": "snippingtool:165", "knotes org.kde.knotes": "stikynot:101",
    "elisa org.kde.elisa juk amarok dragonplayer org.kde.dragonplayer haruna org.kde.haruna multimedia-player": "wmplayer:IDR_MAINFRAME", "krdc org.kde.krdc krfb preferences-system-network-remote": "mstsc:101",
    "kmag magnifier": "magnify:0", "kcharselect accessories-character-map": "charmap:111", "help-browser khelpcenter org.kde.khelpcenter system-help help-contents": "helppane:107", "krecorder org.kde.krecorder": "soundrecorder:201",
    "kfontview org.kde.kfontview preferences-desktop-font preferences-desktop-font-installer": "77", "web-browser internet-web-browser konqueror org.kde.konqueror org.kde.falkon falkon": "inetcpl:1313",
    "partitionmanager org.kde.partitionmanager filelight org.kde.filelight": "dfrgui:130", "sweeper org.kde.sweeper": "cleanmgr:104", "okular org.kde.okular": "19", "kmail org.kde.kmail2 internet-mail": "20",
    # Pages of the settings
    "preferences-desktop-display video-display preferences-desktop-display-randr": "display:1", "preferences-desktop-theme preferences-desktop-theme-global preferences-desktop-wallpaper preferences-desktop-color preferences-desktop-plasma preferences-desktop": "themecpl:1",
    "input-mouse preferences-desktop-mouse": "main:100", "input-keyboard preferences-desktop-keyboard": "main:200", "preferences-desktop-cursors": "main:104", "preferences-desktop-sound audio-card": "mmsys:100", "preferences-desktop-icons": "110",
    "preferences-system-power-management": "powercpl:1", "preferences-system-network network-workgroup": "netcenter:1", "network-wired": "netcenter:7", "preferences-security-firewall": "firewallcontrolpanel:1", "preferences-desktop-accessibility": "accessibilitycpl:1",
    "system-users user-identity preferences-desktop-user": "usercpl:1", "preferences-desktop-locale": "intl:200", "preferences-system-time clock": "timedate:50", "preferences-desktop-default-applications": "sud:1", "printer": "51", "preferences-devices-printer": "51",
    "preferences-system-devices": "devicecenter:1", "preferences-security security-high": "78", "preferences-desktop-notification preferences-desktop-notification-bell": "actioncenter:1", "preferences-desktop-search": "18", "preferences-system-windows": "15",
    "computer": "109", "help-about hwinfo": "81", "applications-games": "gameux:203", "applications-multimedia": "wmplayer:IDR_MAINFRAME", "applications-internet": "inetcpl:1313", "applications-system": "27", "applications-accessories applications-utilities": "3",
    "applications-graphics": "mspaint:2", "applications-office": "90", "applications-development": "66", "applications-education": "85", "applications-other applications-all": "3", "applications-science": "150",
    # Buttons with a picture that Explorer knows
    "edit-delete": "89", "configure": "114", "dialog-ok-apply": "sud:2"}
PLACES = {
    "folder inode-directory": "3", "folder-open": "5", "user-home folder-home": "123", "user-desktop folder-desktop": "183", "folder-documents folder-text": "112", "folder-download folder-downloads": "184", "folder-music folder-sound": "108",
    "folder-pictures folder-image folder-images": "113", "folder-videos folder-video": "189", "folder-games": "186", "folder-favorites folder-bookmark": "115", "folder-saved-search folder-recent document-open-recent": "18", "folder-publicshare folder-public": "178",
    "folder-remote folder-network network-server": "28x25", "user-trash trash-empty": "55", "user-trash-full trash-full": "54", "folder-tar folder-zip": "174", "start-here start-here-kde": "shellbrd:1077", "folder-library": "1023"}
MIMES = {
    "unknown application-octet-stream application-x-zerosize": "2", "text-plain text-x-generic text-x-log text-x-readme": "102", "text-html application-xhtml+xml": "inetcpl:1313", "audio-x-generic audio-mpeg audio-mp3 audio-x-wav audio-flac audio-ogg audio-mp4": "131",
    "image-x-generic image-png image-jpeg image-gif image-bmp image-svg+xml image-webp image-tiff": "132", "video-x-generic video-mp4 video-mpeg video-x-msvideo video-quicktime video-x-matroska video-webm": "133", "application-zip application-x-archive package-x-generic application-x-tar application-x-compressed-tar application-x-7z-compressed application-x-rar application-vnd.rar application-gzip application-x-bzip application-x-xz application-x-xz-compressed-tar application-zstd application-x-zstd-compressed-tar": "174",
    "application-x-executable application-x-ms-dos-executable application-vnd.microsoft.portable-executable application-x-desktop": "15", "application-x-sharedlib application-x-msdownload": "67", "text-x-script application-x-shellscript": "69", "font-x-generic font-ttf font-otf application-x-font-ttf": "fontext:410",
    "application-x-cd-image application-x-iso9660-image": "61", "application-x-msi application-x-rpm application-x-deb": "appwiz:1500", "text-rtf application-rtf": "90", "x-office-document application-vnd.oasis.opendocument.text application-msword application-vnd.openxmlformats-officedocument.wordprocessingml.document": "90"}
DEVICES = {
    "drive-harddisk drive-harddisk-system": "32", "drive-harddisk-root": "36", "application-vnd.efi.img application-x-raw-disk-image drive-removable-media drive-removable-media-usb drive-removable-media-usb-pendrive media-removable": "35", "drive-optical": "30", "media-optical media-optical-data": "61", "media-optical-dvd media-optical-video": "56",
    "media-optical-audio": "85", "media-flash media-flash-sd-mmc": "60", "camera-photo": "57", "camera-video camera-web": "46", "audio-headphones audio-headset": "ddores:2013", "audio-speakers": "ddores:2011", "phone smartphone": "ddores:2035", "multimedia-player-ipod": "42", "video-television": "1021", "network-wireless-devices": "netcenter:6", "scanner": "95", "cpu": "34"}
STATUS = {"dialog-information": "81", "dialog-warning": "84", "dialog-error": "98", "dialog-question": "99", "dialog-password": "82", "security-medium": "107", "security-low": "105", "user-online": "106", "locked object-locked": "59", "emblem-favorite rating bookmarks starred": "1024"}
EMBLEMS = {"emblem-symbolic-link": "163", "emblem-checked emblem-default": "157"}
SIZES = {16: (12, 20), 24: (21, 28), 32: (29, 40), 48: (41, 56), 64: (57, 96), 128: (97, 180), 256: (181, 512)}


def source(spec):
    f, _, n = spec.rpartition(":")
    return A + "icons/%s/%s" % (f or "imageres", n)


def icons():
    base = b.mk("icons/" + b.ID)
    shutil.rmtree(base)
    jobs, lost = [], []
    layers = {}  # two pictures on top of each other
    def pictures(spec):
        d = source(spec.split("x")[0] if re.fullmatch(r"\d+x\d+", spec) else spec)
        return {int(os.path.basename(f)[:-4]): f for f in glob.glob(d + "/*.png")}
    for ctx, tab in (("apps", APPS), ("places", PLACES), ("mimetypes", MIMES), ("devices", DEVICES), ("status", STATUS), ("emblems", EMBLEMS)):
        for z in SIZES:
            os.makedirs("%s/%s/%d" % (base, ctx, z), exist_ok=True)
        for names, spec in tab.items():
            have = pictures(spec if spec != "28x25" else "25")
            if not have:
                lost.append(spec)
                continue
            names = names.split()
            for z in SIZES:
                if z > 64 and max(have) < 64:      # small pictures only: enlarging them further helps nobody
                    continue
                best = z if z in have else min((k for k in have if k > z), default=max(have))
                o = "%s/%s/%d/" % (base, ctx, z)
                if best == z:
                    shutil.copyfile(have[z], o + names[0] + ".png")
                else:
                    jobs.append((have[best], z, o + names[0] + ".png"))
                for n in names[1:]:
                    if not os.path.lexists(o + n + ".png"):
                        os.symlink(names[0] + ".png", o + n + ".png")
    if lost:
        print("  not on this disk:", " ".join(sorted(set(lost))))
    def scale(j):
        subprocess.run(["magick", j[0], "-filter", "Lanczos", "-resize", "%dx%d" % (j[1], j[1]), "-strip", "PNG32:" + j[2]], check=True)
    with ThreadPoolExecutor(10) as ex:
        list(ex.map(scale, jobs))
    # The colors of folders; the yellow one is the folder itself
    import sys
    sys.path.insert(0, b.ROOT + "/../cupertino-surf/tools")
    from foldercolors import tint
    tint(base + "/places", 48, ("yellow",), .55)
    # Breeze's own pictures for the file types and settings that are not listed here: KDE tries the general name before other themes
    extra = set()
    for f in glob.glob("/usr/share/icons/breeze/mimetypes/*/*.svg") + glob.glob("/usr/share/icons/breeze/preferences/*/*.svg"):
        c, z, n = f.split("/")[-3:]
        if "@" in z or any(os.path.lexists("%s/%s/32/%s.png" % (base, k, n[:-4])) for k in ("apps", "mimetypes")):
            continue
        os.makedirs("%s/%s/breeze-%s" % (base, c, z), exist_ok=True)
        shutil.copyfile(f, "%s/%s/breeze-%s/%s" % (base, c, z, n))
        extra.add("%s/breeze-%s" % (c, z))
    tray(base + "/status/scalable")
    CTX = dict(apps="Applications", places="Places", mimetypes="MimeTypes", devices="Devices", status="Status", emblems="Emblems", preferences="Categories")
    dirs = ["%s/%d" % (c, z) for c in ("apps", "places", "mimetypes", "devices", "status", "emblems") for z in SIZES]
    t = "[Icon Theme]\nName=%s\nComment=The icons of your own Windows 7, with Breeze for anything missing\nInherits=breeze,hicolor\nDirectories=%s\nFollowsColorScheme=true\nDesktopDefault=48\nToolbarDefault=16\nMainToolbarDefault=16\nSmallDefault=16\nPanelDefault=32\nDialogDefault=32\n" % (b.NAME, ",".join(["status/scalable"] + dirs + ["%s@2" % d for d in dirs] + sorted(extra)))
    t += "\n[status/scalable]\nSize=22\nMinSize=8\nMaxSize=512\nContext=Status\nType=Scalable\n"
    for d in dirs:
        c, z = d.split("/")
        lo, hi = SIZES[int(z)]
        t += "\n[%s]\nSize=%s\nMinSize=%d\nMaxSize=%d\nContext=%s\nType=Scalable\n" % (d, z, lo, hi, CTX[c])
        # The same picture serves half its size on screens at more than 100 %
        t += "\n[%s@2]\nSize=%d\nScale=2\nMinSize=%d\nMaxSize=%d\nContext=%s\nType=Scalable\n" % (d, int(z) // 2, lo // 2, hi // 2, CTX[c])
        os.symlink(z, "%s/%s@2" % (base, d))
    for d in sorted(extra):
        c, z = d.split("/breeze-")
        t += "\n[%s]\nSize=%s\nMinSize=8\nMaxSize=512\nContext=%s\nType=Scalable\n" % (d, z, CTX[c])
    with open(base + "/index.theme", "w") as f:
        f.write(t)


# ---- Symbols next to the clock: white with a dark rim, drawn as vectors on a 22x22 field
def tray(d):
    os.makedirs(d)
    def out(names, body, rim=True):
        halo = '<g fill="#1b2b40" stroke="#1b2b40" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round" opacity="0.62">%s</g>' % re.sub(r' (fill|stroke|opacity|fill-opacity)="[^"]*"', "", re.sub(r'<g class="over">.*?</g>', "", body)) if rim else ""
        names = names.split()
        with open("%s/%s.svg" % (d, names[0]), "w") as f:
            f.write('<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 22 22">%s<g fill="#ffffff">%s</g></svg>' % (halo, body))
        for n in names[1:] + [n + "-symbolic" for n in names]:
            if not os.path.lexists("%s/%s.svg" % (d, n)):
                os.symlink(names[0] + ".svg", "%s/%s.svg" % (d, n))
    line = lambda p, w=1.5, o=1.: '<path d="%s" stroke="#ffffff" stroke-width="%g" stroke-linecap="round" opacity="%g" style="fill:none"/>' % (p, w, o)
    speaker = '<path d="M3 8.500H6.200L10.200 4.800V17.200L6.200 13.500H3Z"/>'
    no = '<g class="over"><circle cx="15.6" cy="15" r="4.6" fill="#ffffff"/><circle cx="15.6" cy="15" r="3.9" fill="#d3281c"/><path d="M14 13.4L17.2 16.6M17.2 13.4L14 16.6" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round"/></g>'
    warn = '<g class="over"><path d="M15.8 9.800L20.600 18.400H11Z" fill="#ffcf2e" stroke="#7d5c00" stroke-width="0.8" stroke-linejoin="round"/><path d="M15.800 12.600V15.400M15.800 16.800V17" stroke="#2a2000" stroke-width="1.3" stroke-linecap="round"/></g>'
    waves = [line("M12.4 8.800C13.500 10 13.500 12 12.400 13.200"), line("M14.6 7C16.700 9.300 16.700 12.700 14.600 15"), line("M16.900 5.200C20 8.600 20 13.400 16.900 16.800")]
    out("audio-volume-muted audio-off", speaker + no)
    out("audio-volume-low", speaker + waves[0])
    out("audio-volume-medium", speaker + waves[0] + waves[1])
    out("audio-volume-high audio-on audio-ready", speaker + "".join(waves))
    out("audio-volume-overdrive audio-volume-high-warning audio-volume-high-danger", speaker + "".join(waves))
    mic = '<path d="M11 2.800A2.600 2.600 0 0 1 13.600 5.400V10A2.600 2.600 0 0 1 8.400 10V5.400A2.600 2.600 0 0 1 11 2.800Z"/>' + line("M6.200 10.200C6.200 16.300 15.800 16.300 15.800 10.200") + line("M11 14.800V18.200") + line("M8.200 18.400H13.800")
    out("microphone-sensitivity-high microphone-sensitivity-medium microphone-sensitivity-low audio-input-microphone-high mic-on", mic)
    out("microphone-sensitivity-muted mic-off", mic + no)
    # Wireless: five bars. Cable: a screen with its plug
    for n, names in enumerate(("network-wireless-signal-none network-wireless-connected-00", "network-wireless-signal-weak network-wireless-connected-20 network-wireless-connected-25", "network-wireless-signal-ok network-wireless-connected-40 network-wireless-connected-50", "network-wireless-signal-good network-wireless-connected-60 network-wireless-connected-75", "network-wireless-connected-80", "network-wireless-signal-excellent network-wireless-connected-100 network-wireless network-wireless-on")):
        bars = "".join('<rect x="%g" y="%g" width="2.4" height="%g" rx="0.4" fill-opacity="%g"/>' % (2.8 + 3.5 * i, 16.6 - 2.6 * i, 2.4 + 2.6 * i, 1 if i < n else .28) for i in range(5))
        out(names, bars)
        k = names.split()
        out(" ".join(x + "-locked" for x in k), bars)
        out(" ".join(x + "-limited" for x in k), bars + warn)
    dim = "".join('<rect x="%g" y="%g" width="2.4" height="%g" rx="0.4" fill-opacity="0.28"/>' % (2.8 + 3.5 * i, 16.6 - 2.6 * i, 2.4 + 2.6 * i) for i in range(5))
    out("network-wireless-disconnected network-wireless-available network-wireless-off network-wireless-offline network-wireless-hotspot network-wireless-acquiring", dim + '<g class="over"><circle cx="6.500" cy="7" r="3.600" fill="#f7a823" stroke="#7a4b00" stroke-width="0.8"/></g>')
    screen = '<path d="M3.500 4.500H15.500V13H3.500ZM5 6V11.500H14V6Z" fill-rule="evenodd"/><path d="M5 6H14V11.500H5Z" fill-opacity="0.30"/><path d="M7.500 14H11.500V15.500H13.500V17H5.500V15.500H7.500Z"/>'
    plug = '<path d="M15.800 9.500H19.800V13.500L18.600 14.800V18.500H17V14.800L15.800 13.500Z"/>'
    out("network-wired-activated network-wired network-wired-available network-connect network-wired-acquiring network-vpn network-mobile-100", screen + plug)
    out("network-wired-disconnected network-wired-unavailable network-disconnect network-unavailable network-offline network-disconnected", screen + no)
    out("network-wired-activated-limited network-limited network-wired-error network-error", screen + warn)
    out("network-flightmode-on airplane-mode", '<path d="M10 2.800C11.300 2.800 11.800 4 11.800 5.400V8.600L19 13V14.800L11.800 12.600V16.400L14 18V19.200L11 18.400L8 19.200V18L10.200 16.400V12.600L3 14.800V13L10.200 8.600V5.400C10.200 4 9.600 2.800 10 2.800Z"/>')
    def battery(level, charging):
        cell = '<path d="M8.800 2.500H13.200V4.200H15.500V19.500H6.500V4.200H8.800ZM8 5.700V18H14V5.700Z" fill-rule="evenodd"/>'
        h = 11.1 * level / 100
        cell += '<rect x="8.700" y="%.2f" width="4.600" height="%.2f" fill="%s"/>' % (17.3 - h, max(h, .01), "#ffffff" if level > 25 else "#ff6a4d")
        return cell + ('<g class="over"><path d="M16.500 8L12.500 14H15L13.800 19L18.600 12.200H15.800L17.600 8Z" fill="#8fe04a" stroke="#1d4d06" stroke-width="0.8" stroke-linejoin="round"/></g>' if charging else "")
    for v in range(0, 101, 10):
        old = {0: "battery-empty", 20: "battery-caution", 40: "battery-low", 60: "battery-good", 100: "battery-full"}.get(v, "")
        out(("battery-%03d %s" % (v, old)).strip(), battery(v, False))
        out("battery-%03d-charging" % v + (" %s-charging" % old if old else ""), battery(v, True))
    out("battery-missing battery-profile-performance", battery(0, False) + no)
    for way, d_ in dict(up="M5 13.500L11 7.500L17 13.500", down="M5 8.500L11 14.500L17 8.500", left="M13.500 5L7.500 11L13.500 17", right="M8.500 5L14.500 11L8.500 17").items():
        out("arrow-%s-symbolic" % way, line(d_, 2.2))
    out("korospeakertray", '<path d="M6.500 2.500H15.500A1.500 1.500 0 0 1 17 4V18A1.500 1.500 0 0 1 15.500 19.500H6.500A1.500 1.500 0 0 1 5 18V4A1.500 1.500 0 0 1 6.500 2.500ZM6.500 4V18H15.500V4ZM11 5A1.600 1.600 0 1 1 11 8.200A1.600 1.600 0 1 1 11 5ZM11 9.500A3.500 3.500 0 1 1 11 16.500A3.500 3.500 0 1 1 11 9.500ZM11 11A2 2 0 1 0 11 15A2 2 0 1 0 11 11Z" fill-rule="evenodd"/>')
    flag = '<path d="M5 3H6.700V19.500H5Z"/><path d="M7.600 4C10 2.600 12 5.800 18 4.200V12C12.500 13.600 10.500 10.400 7.600 11.800Z"/>'
    out("notifications notification-inactive notification-empty preferences-desktop-notification-bell notification-active notification-progress-inactive notification-progress-active", flag)
    out("notifications-disabled notification-disabled", flag + no)
    blue = '<path d="M10 2.500L15.500 7L11.900 10.500L15.500 14L10 18.700V12.400L6.700 15.300L5.700 14.100L9.300 10.500L5.700 6.900L6.700 5.700L10 8.600ZM11.500 5.700V8.700L13.200 7.100ZM11.500 12.300V15.400L13.200 13.900Z" fill-rule="evenodd"/>'
    out("network-bluetooth network-bluetooth-activated bluetooth-active preferences-system-bluetooth-activated network-bluetooth-activated-locked", blue)
    out("network-bluetooth-inactive bluetooth-disabled preferences-system-bluetooth-inactive network-bluetooth-inactive-locked", blue + no)
    out("klipper edit-paste-tray", '<path d="M8 3H14V4.500H17V19H5V4.500H8ZM6.500 6V17.500H15.500V6H14V7.500H8V6ZM8 9.500H14V10.700H8ZM8 12H14V13.200H8Z" fill-rule="evenodd"/>')
    sun = '<circle cx="11" cy="11" r="3.800"/>' + "".join(line("M%.2f %.2fL%.2f %.2f" % (11 + 5.8 * x, 11 + 5.8 * y, 11 + 7.8 * x, 11 + 7.8 * y)) for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1), (.7, .7), (-.7, .7), (.7, -.7), (-.7, -.7)))
    out("brightness-high brightness-low video-display-brightness redshift-status-on redshift-status-off redshift-status-day brightness-auto", sun)
    out("drive-removable-media-tray device-notifier", '<path d="M8 2.500H14V7H15.500V15L13.500 19.500H8.500L6.500 15V7H8ZM9.500 4V7H12.500V4Z" fill-rule="evenodd"/>')
    out("input-keyboard-virtual-on input-keyboard-virtual-off input-keyboard-virtual input-keyboard-tray", '<path d="M2.500 6H19.500V16H2.500ZM4 7.500V9.200H5.700V7.500ZM7 7.500V9.200H8.700V7.500ZM10 7.500V9.200H11.700V7.500ZM13 7.500V9.200H14.700V7.500ZM16 7.500V9.200H17.700V7.500ZM4 10.500V12.200H5.700V10.500ZM7 10.500V12.200H14.700V10.500ZM16 10.500V12.200H17.700V10.500ZM6 13.200V14.700H16V13.200Z" fill-rule="evenodd"/>')

    # Back and Forward of Explorer, the control bar of the Photo Viewer: every button in its four states
    buttons.write(d)

    # Right end of Explorer's command bar: size of the pictures, preview pane, help
    small = lambda name, body: open("%s/koroseven-%s.svg" % (d, name), "w").write('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18">%s</svg>' % body)
    tile = lambda x, y, c: '<rect x="%g" y="%g" width="5.500" height="5.500" rx="0.800" fill="%s" stroke="#3f5f86" stroke-width="0.800"/><path d="M%g %gH%g" stroke="#7f93ab" stroke-width="1.100"/>' % (x, y, c, x + 7.5, y + 2.75, x + 13.5)
    small("favorites", '<path d="M9 1.200L11.400 6.400L17 7.100L12.900 11L14 16.600L9 13.800L4 16.600L5.100 11L1 7.100L6.600 6.400Z" fill="#ffc83a" stroke="#c27a08" stroke-width="0.900" stroke-linejoin="round"/><path d="M9 3L10.700 7.200L15 7.800L9 10Z" fill="#ffffff" fill-opacity="0.450"/>')
    small("views", tile(2, 2.5, "#7db4ea") + tile(2, 10, "#f3c564"))
    small("pane", '<rect x="1.500" y="2.500" width="15" height="13" rx="1" fill="#ffffff" stroke="#3f5f86"/><path d="M2 3H16V5.500H2Z" fill="#8fb4de"/><path d="M10.500 5.500H16V15H10.500Z" fill="#a9cdf2"/><path d="M10.500 5.500V15" stroke="#3f5f86" stroke-width="0.800"/>')
    small("help", '<circle cx="9" cy="9" r="7.600" fill="#2a72cf" stroke="#174a92" stroke-width="0.800"/><path d="M2.400 8.500A6.700 6.700 0 0 1 15.600 8.500C11.500 9.800 6.500 9.800 2.400 8.500Z" fill="#ffffff" fill-opacity="0.420"/><path d="M6.700 7C6.700 4 11.400 4 11.400 7C11.400 8.800 9.100 8.800 9.100 10.700" stroke="#ffffff" stroke-width="1.700" stroke-linecap="round" fill="none"/><circle cx="9.100" cy="13.100" r="1.100" fill="#ffffff"/>')


# ---- Pointers
F = "ed2"
POINTERS = {  # Xcursor name: (file, other names)
    "default": ("aero_arrow", "left_ptr arrow top_left_arrow wayland-cursor 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f openhand grab hand_open closedhand grabbing dnd-none dnd-move hand_closed copy dnd-copy alias dnd-link link context-menu right_ptr zoom-in zoom-out"),
    "pointer": ("aero_link", "hand hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106"),
    "text": ("beam_r", "xterm ibeam vertical-text"), "wait": ("aero_busy", "watch"), "crosshair": ("cross_r", "cross tcross cross_reverse diamond_cross cell plus color-picker dotbox"),
    "progress": ("aero_working", "left_ptr_watch half-busy 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599"),
    "help": ("aero_helpsel", "whats_this question_arrow left_ptr_help d9ce0ab605698f320427677b458ad60b 5c6cd98b3f3ebcb1f9c7f1c204630408"), "not-allowed": ("aero_unavail", "forbidden no-drop dnd-no-drop circle crossed_circle 03b6e0fcb3499374a867c041f52298f0"),
    "move": ("aero_move", "fleur size_all all-scroll size-all"), "ns-resize": ("aero_ns", "size_ver sb_v_double_arrow v_double_arrow double_arrow n-resize s-resize top_side bottom_side size-ver row-resize split_v 00008160000006810000408080010102 2870a09082c103050810ffdffffe0204"),
    "ew-resize": ("aero_ew", "size_hor sb_h_double_arrow h_double_arrow e-resize w-resize left_side right_side size-hor col-resize split_h 028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230"),
    "nwse-resize": ("aero_nwse", "size_fdiag bd_double_arrow nw-resize se-resize top_left_corner bottom_right_corner size-fdiag c7088f0f3e6c8088236ef8e1e3e70000"), "nesw-resize": ("aero_nesw", "size_bdiag fd_double_arrow ne-resize sw-resize top_right_corner bottom_left_corner size-bdiag fcf1c3c7cd4491d801f1e1c78f100000"),
    "up-arrow": ("aero_up", "sb_up_arrow center_ptr"), "pencil": ("aero_pen", "draft")}


def picture(d):
    """One image of a .cur file -> (width, height, premultiplied BGRA)"""
    if d[:4] == b"\x89PNG":
        r = subprocess.run(["magick", "png:-", "-depth", "8", "bgra:-"], input=d, capture_output=True, check=True).stdout
        w, h = struct.unpack(">II", d[16:24])
        px = bytearray(r)
    else:
        size, w, h, _, bits, _, _, _, _, used, _ = struct.unpack_from("<IiiHHIIiiII", d)
        h //= 2
        table = used or (1 << bits if bits < 16 else 0)
        body = size + 4 * (table if bits <= 8 else 0)
        row = (w * bits + 31) // 32 * 4
        mask, mrow = body + row * h, (w + 31) // 32 * 4
        px = bytearray(4 * w * h)
        for y in range(h):
            for x in range(w):
                o, q = body + (h - 1 - y) * row, 4 * (y * w + x)
                if bits == 32:
                    px[q:q + 4] = d[o + 4 * x:o + 4 * x + 4]
                    continue
                if bits == 24:
                    c = d[o + 3 * x:o + 3 * x + 3]
                else:
                    v = d[o + x * bits // 8] >> (8 - bits - x * bits % 8) & (1 << bits) - 1
                    c = d[size + 4 * v:size + 4 * v + 3]
                off = d[mask + (h - 1 - y) * mrow + x // 8] >> (7 - x % 8) & 1
                # "Invert what is below" does not exist here: such pixels turn black
                px[q:q + 4] = bytes((*c, 255)) if not off else bytes((0, 0, 0, 255 if any(c) else 0))
        if bits == 32 and not any(px[3::4]):
            for y in range(h):
                for x in range(w):
                    px[4 * (y * w + x) + 3] = 0 if d[mask + (h - 1 - y) * mrow + x // 8] >> (7 - x % 8) & 1 else 255
    for i in range(0, len(px), 4):
        a = px[i + 3]
        if a < 255:
            px[i:i + 3] = bytes(v * a // 255 for v in px[i:i + 3])
    return w, h, bytes(px)


def cur(d):
    return [(*picture(d[o:o + n]), hx, hy) for hx, hy, n, o in (struct.unpack_from("<HHII", d, 10 + 16 * i) for i in range(struct.unpack_from("<H", d, 4)[0]))]


def frames(path):
    """-> [(images, milliseconds)] of a .cur or .ani file"""
    d = open(path, "rb").read()
    if d[:4] != b"RIFF":
        return [(cur(d), 0)]
    out, rate, seq, p, delay = [], None, None, 12, 60
    while p + 8 <= len(d):
        k, n = d[p:p + 4], struct.unpack_from("<I", d, p + 4)[0]
        if k == b"anih":
            delay = struct.unpack_from("<I", d, p + 8 + 28)[0]
        elif k in (b"rate", b"seq "):
            v = struct.unpack_from("<%dI" % (n // 4), d, p + 8)
            rate, seq = (v, seq) if k == b"rate" else (rate, v)
        elif k == b"LIST" and d[p + 8:p + 12] == b"fram":
            q = p + 12
            while q < p + 8 + n:
                m = struct.unpack_from("<I", d, q + 4)[0]
                out.append(cur(d[q + 8:q + 8 + m]))
                q += 8 + m + (m & 1)
        p += 8 + n + (n & 1)
    order = seq or range(len(out))
    return [(out[i], (rate[j] if rate else delay) * 1000 // 60) for j, i in enumerate(order)]


def cursors():
    base = "icons/%sPointer" % b.ID
    d = b.mk(base + "/cursors")
    for f in glob.glob(d + "/*"):
        os.unlink(f)
    for name, (file, other) in POINTERS.items():
        seen = {}  # size -> [(w, h, pixels, hot x, hot y, delay)]
        for variant in ("_xl", "_l", ""):
            for path in glob.glob("%scursors/%s%s.*" % (A, file, variant)):
                for images, ms in frames(path):
                    for w, h, px, hx, hy in images:
                        seen.setdefault((w, variant), []).append((w, h, px, hx, hy, ms))
        if not seen:
            print("  no pointer", file)
            continue
        best = {}
        for (w, variant), v in seen.items():
            best[w] = v          # the plain file comes last and wins
        images = []
        for w in sorted(best):
            # A 32 pixel picture is Windows' normal size, which is called 24 here
            images += [(round(w * 24 / 32), *v) for v in best[w]]
        pos, toc, body = 16 + 12 * len(images), b"", b""
        for z, w, h, px, hx, hy, ms in images:
            toc += struct.pack("<III", 0xfffd0002, z, pos + len(body))
            body += struct.pack("<9I", 36, 0xfffd0002, z, 1, w, h, hx, hy, ms) + px
        with open(d + "/" + name, "wb") as f:
            f.write(b"Xcur" + struct.pack("<III", 16, 0x10000, len(images)) + toc + body)
        for n in other.split():
            if not os.path.lexists(d + "/" + n):
                os.symlink(name, d + "/" + n)
    b.wr(base + "/index.theme", "[Icon Theme]\nName=%s\nComment=The Aero pointers of your own Windows 7\nInherits=breeze_cursors\n" % b.NAME)
    b.wr(base + "/cursor.theme", "[Icon Theme]\nInherits=%sPointer\n" % b.ID)


# ---- Sounds, fonts, wallpapers
SOUNDS = {
    "desktop-login service-login": "Windows Logon Sound", "desktop-logout service-logout": "Windows Logoff Sound", "bell bell-window-system message": "Windows Ding", "dialog-information": "Windows Balloon", "dialog-warning dialog-question": "Windows Exclamation",
    "dialog-error dialog-error-serious dialog-error-critical": "Windows Critical Stop", "message-new-instant message-attention message-highlight message-contact-in": "Windows Notify", "message-new-email": "Windows Notify", "device-added power-plug": "Windows Hardware Insert",
    "device-removed power-unplug": "Windows Hardware Remove", "battery-low": "Windows Battery Low", "battery-caution": "Windows Battery Critical", "battery-full completion-success complete-download complete-media-burn": "Windows Print complete", "completion-fail": "Windows Hardware Fail",
    "completion-partial": "Windows Information Bar", "trash-empty": "Windows Recycle", "audio-volume-change": "Windows Default", "phone-incoming-call alarm-clock-elapsed": "Windows Ringin", "phone-outgoing-calling": "Windows Ringout", "dialog-warning-auth": "Windows User Account Control", "message-contact-out message-sent-instant": "Windows Notify", "media-insert-request": "Windows Balloon", "complete-media-error": "Windows Error", "theme-demo": "tada", "outcome-success": "Windows Balloon", "outcome-failure": "Windows Error"}


def media():
    d = b.mk("sounds/%s/stereo" % b.ID)
    shutil.rmtree(d)
    os.makedirs(d)
    for names, file in SOUNDS.items():
        src, names = A + "sounds/%s.wav" % file, names.split()
        if not os.path.exists(src):
            print("  no sound", file)
            continue
        shutil.copyfile(src, "%s/%s.wav" % (d, names[0]))
        for n in names[1:]:
            os.symlink(names[0] + ".wav", "%s/%s.wav" % (d, n))
    b.wr("sounds/%s/index.theme" % b.ID, "[Sound Theme]\nName=%s\nComment=The sounds of your own Windows 7\nInherits=ocean,freedesktop\nDirectories=stereo\n\n[stereo]\nOutputProfile=stereo\n" % b.NAME)
    fonts = b.mk("fonts/" + b.ID)
    for f in glob.glob(A + "fonts/*.ttf"):
        if not f.endswith("marlett.ttf"):
            shutil.copyfile(f, fonts + "/" + os.path.basename(f))
    walls = b.mk("wallpapers")
    for f in sorted(glob.glob(A + "wallpapers/*/*.jpg")):
        kind = os.path.basename(os.path.dirname(f))
        name = "Windows 7" if kind == "Windows" else "Windows 7 %s %s" % (kind, re.sub(r"\D", "", os.path.basename(f)))
        i = "%s-%s" % (b.ID, os.path.basename(f)[:-4])
        w, h = subprocess.run(["magick", "identify", "-format", "%w %h", f], capture_output=True, text=True, check=True).stdout.split()
        os.makedirs("%s/%s/contents/images" % (walls, i), exist_ok=True)
        shutil.copyfile(f, "%s/%s/contents/images/%sx%s.jpg" % (walls, i, w, h))
        b.wr("wallpapers/%s/metadata.json" % i, '{"KPackageStructure": "Wallpaper/Images", "KPlugin": {"Id": "%s", "Name": "%s", "License": "Personal use"}}\n' % (i, name))


# ---- Widgets, window switcher, start picture, screens, Control Panel
def package():
    from vector import Svg, across, fill, ring
    src = b.ROOT + "/src"
    def tree(a, z):
        shutil.rmtree(OUT + "/" + z, ignore_errors=True)
        shutil.copytree(a, OUT + "/" + z)
        return OUT + "/" + z + "/"
    def meta(d, i, desc, kind, **k):
        b.wr(d + "/metadata.json", b.meta(i, desc, KPackageStructure=kind, **k))
    orb = sorted(glob.glob(A + "pictures/explorer/bitmap-680[1-4].png"))
    user = next((f for f in (A + "users/user.bmp", *glob.glob(A + "users/*/*.bmp")) if os.path.exists(f)), None)
    face = b.OUT + "/user.png"
    subprocess.run(["magick", user, "-strip", "PNG32:" + face], check=True) if user else None
    for n in ("start", "clock", "showdesktop", "search"):
        t = tree(src + "/plasmoids/" + n, "plasma/plasmoids/org.koroui.seven." + n)
    d = OUT + "/plasma/plasmoids/org.koroui.seven.start/contents/images"
    os.makedirs(d)
    shutil.copyfile(orb[-1], d + "/orb.png")
    shutil.copyfile(face, d + "/user.png")
    t = tree(b.ROOT + "/../../widgets/gauges", "plasma/plasmoids/org.koroui.gauges")
    shutil.copy(src + "/gauges/Face.qml", t + "contents/ui/Face.qml")
    p = "plasma/look-and-feel/" + b.LNF
    t = tree(src + "/look-and-feel", p)
    meta(p, b.LNF, "Aero glass desktop with taskbar and Start menu", "Plasma/LookAndFeel", **{"X-Plasma-APIVersion": "2"})
    os.makedirs(t + "contents/previews")
    shot = b.ROOT + "/previews/desktop.webp"
    if os.path.exists(shot):
        subprocess.run(["magick", shot, "-resize", "600x", t + "contents/previews/preview.png"], check=True)
        subprocess.run(["magick", shot, t + "contents/previews/fullscreenpreview.png"], check=True)
    tree(src + "/tabbox", "kwin/tabbox/" + b.ID)
    meta("kwin/tabbox/" + b.ID, b.ID, "Previews on glass", "KWin/WindowSwitcher")
    # Glass for the Start menu and the window switcher: the flyout's frame without the white inside
    tint, W = b.glass(), "#ffffff"
    s = Svg()
    s.nine("", 64, 64, 12, [fill([(0, b.mix(tint, "#26282c", .88) + "/0.74"), (40, b.mix(tint, "#2c3238", .80) + "/0.62"), (64, b.mix(tint, "#46525e", .66) + "/0.50")], 0, 6), fill([(0, "#ffffff/0.22"), (3, "#ffffff/0.06"), (4, "#ffffff/0")], 0, 6), ring("#ffffff/0.55", 1, 5), ring("#0a182c/0.80", 0, 6)], mid="center")
    s.nine("mask", 48, 48, 12, [fill("#000000", 0, 6)], mid="-center")
    s.margins("", 8, 8, 8, 8)
    from vector import glow
    s.nine("shadow", 72, 72, 26, [glow(.5, 9.6, (1, 4, 1, 0), 12, 6)], mid="-center")
    s.margins("shadow-", *(12,) * 4)
    s.margins("shadow-", *(12,) * 4, kind="inset")
    s.save(b.mk("plasma/desktoptheme/%s/solid/dialogs" % b.ID) + "/background.svg")
    # White arrow with a dark rim, for the hidden icons in the taskbar
    s = Svg()
    from vector import shape
    for n, (rim, d_) in {"up-arrow": ("M8 3.5L15 10.500L13 12.500L8 7.800L3 12.500L1 10.500Z", "M8 5L13.500 10.500L13 11L8 6.300L3 11L2.500 10.500Z"), "down-arrow": ("M8 12.500L15 5.500L13 3.500L8 8.200L3 3.500L1 5.500Z", "M8 11L13.500 5.500L13 5L8 9.700L3 5L2.500 5.500Z"),
                         "left-arrow": ("M3.500 8L10.500 15L12.500 13L7.800 8L12.500 3L10.500 1Z", "M5 8L10.500 13.500L11 13L6.300 8L11 3L10.500 2.500Z"), "right-arrow": ("M12.500 8L5.500 15L3.500 13L8.200 8L3.500 3L5.500 1Z", "M11 8L5.500 13.500L5 13L9.700 8L5 3L5.500 2.500Z")}.items():
        s.one(n, 16, 16, [shape(rim, "#14283f/0.75"), shape(d_, "#ffffff")])
    s.save(OUT + "/plasma/desktoptheme/%s/widgets/arrows.svg" % b.ID)
    for f in glob.glob(OUT + "/icons/%s/**/korospeakertray.svg" % b.ID, recursive=True)[:1]:
        shutil.copyfile(f, OUT + "/plasma/desktoptheme/%s/widgets/korospeaker.svg" % b.ID)
    # Lock, log off and login screens. Both skins use the same place, which the compiled programs know
    wall = A + "wallpapers-4k/logon7-4k.png"
    if not os.path.exists(wall):
        wall = max(glob.glob(A + "pictures/imageres/image-50*.jpg"), key=os.path.getsize)
    subprocess.run(["magick", wall, "-depth", "8", "-quality", "94", "JPEG:" + OUT + "/logon"], check=True)
    brand = A + "pictures/basebrd/bitmap-2120.png"
    shell = tree(src + "/shell", "extras/plasma/shells/org.cupertinosurf.shell")
    meta("extras/plasma/shells/org.cupertinosurf.shell", "org.cupertinosurf.shell", "Only used for the shut down question and the lock screen", "Plasma/Shell", **{"X-Plasma-APIVersion": "2"})
    login = tree(src + "/login", "login")
    for t in (shell + "contents/lockscreen/", login):
        for f in glob.glob(src + "/screens/*.qml"):
            shutil.copy(f, t)
        shutil.copyfile(face, t + "user.png")
        shutil.copyfile(brand, t + "brand.png")
        shutil.copyfile(OUT + "/logon", t + "background")
    # The sound of a starting Windows is not among the sound files but inside imageres.dll. Script and unit: those of the Mac skin
    mac, sound = b.ROOT + "/../cupertino-surf", A + "pictures/imageres/wave-5080.wav"
    os.makedirs(OUT + "/startup", exist_ok=True)
    for d in ("login", "startup"):
        shutil.copy(mac + "/tools/startup.py", OUT + "/" + d)
        shutil.copyfile(sound if os.path.exists(sound) else A + "sounds/Windows Logon Sound.wav", OUT + "/%s/startup.wav" % d)
    shutil.copy(mac + "/src/shell/startupsound.conf", OUT + "/startup/")
    shutil.copy(mac + "/src/shell/koroui-startup.service", OUT + "/login/")
    os.unlink(OUT + "/logon")
    os.unlink(face)
    os.makedirs(OUT + "/extras/dbus-1/services", exist_ok=True)
    shutil.copy(b.ROOT + "/../cupertino-surf/src/shell/org.kde.LogoutPrompt.service", OUT + "/extras/dbus-1/services/")
    # Keeps the glass of window frames steady, see its main.js
    tree(src + "/glass", "kwin/effects/koroseven_glass")
    # The cube and the dodging windows are the same in both skins
    for n, i in (("cube", "cupertinosurf_cube"), ("dodge", "koroui_dodge")):
        tree(b.ROOT + "/../../widgets/" + n, "kwin/effects/" + i)
    # The volume pop-up, and the file that points Plasma to it
    tree(src + "/osd", "extras/koroui-seven/qml")
    os.makedirs(OUT + "/extras/systemd/user/plasma-plasmashell.service.d", exist_ok=True)
    shutil.copy(src + "/plasmashell.conf", OUT + "/extras/systemd/user/plasma-plasmashell.service.d/koroui-seven.conf")
    # The Control Panel: its window is compiled; without a compiler or on another computer the package brings it
    t = tree(src + "/controlpanel", "apps/controlpanel")
    for f in glob.glob(b.ROOT + "/../../widgets/compiz/page/*.*"):  # its page of window effects
        shutil.copy(f, t)
    tree(src + "/kxmlgui5", "apps/kxmlgui5")
    for d in ("yakuake", "konsole"):
        tree(src + "/" + d, "apps/" + d)
    b.wr("apps/controlpanel/glass", b.pane() + "\n")
    row = b.Svg()       # the streaks of the title go on in the row below it
    row._piece("row", [b.fill(b.streaks(-b.SIDE, -b.TITLE))], 0, 0, b.light()["width"], 120, (0, 0, b.light()["width"], 120), (0,) * 4, True)
    b.wr("apps/controlpanel/streaks.svg", '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="120"><defs>%s</defs>%s</svg>\n' % (b.light()["width"], "".join(row.defs), "".join(row.body)))
    for f in ("main.cpp", "build.sh"):
        os.unlink(t + f)
    done = "/usr/lib/korouitalgias/koroui-control-panel"
    if not os.path.exists(done) or os.access(b.ROOT, os.W_OK) and not b.ROOT.startswith(os.path.expanduser("~/.local")):
        if shutil.which("g++") and subprocess.run([src + "/controlpanel/build.sh", t + "koroui-control-panel"]).returncode:
            print("The Control Panel could not be compiled; KDE's System Settings opens instead.")
    # The wallpaper: the 4K version if it is there
    # The window buttons of the video player: round, dark glass
    os.makedirs(OUT + "/aurorae/themes/%s/player" % b.ID, exist_ok=True)
    marks = dict(close="M5.300 5.300L10.700 10.700M10.700 5.300L5.300 10.700", minimize="M5 8H11", maximize="M5.500 5.500H10.500V10.500H5.500Z")
    for part, mark in marks.items():
        t = '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="16">'
        for i, (state, top, low, ink) in enumerate((("active", "#8b97a6", "#3e4a5a", .75), ("inactive", "#6d7580", "#4a515a", .45), ("hover",) + (("#f29d8a", "#c0311a") if part == "close" else ("#a5dcf8", "#2b86c8")) + (1,), ("pressed",) + (("#a8301c", "#7d1808") if part == "close" else ("#2f79ad", "#1a4f7c")) + (1,))):
            t += '<linearGradient id="%s" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.48" stop-color="%s"/><stop offset="0.52" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % (state, top, b.mix(top, low, .45), low, b.mix(top, low, .75))
            t += '<g id="%s-center" transform="translate(%d 0)"><rect width="16" height="16" fill-opacity="0"/><circle cx="8" cy="8" r="6.700" fill="url(#%s)" stroke="#10161e" stroke-width="0.900"/><circle cx="8" cy="8" r="5.900" fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="0.700"/><path d="%s" fill="none" stroke="#fff" stroke-opacity="%g" stroke-width="1.300" stroke-linecap="round"/></g>' % (state, 16 * i, state, mark, ink)
        b.wr("aurorae/themes/%s/player/%s.svg" % (b.ID, part), t + "</svg>\n")
    big = A + "wallpapers-4k/win7-4k.png"
    if os.path.exists(big):
        i = b.ID + "-4k"
        d = b.mk("wallpapers/%s/contents/images" % i)
        subprocess.run(["magick", big, "-depth", "8", "-quality", "95", d + "/3840x2400.jpg"], check=True)
        b.wr("wallpapers/%s/metadata.json" % i, '{"KPackageStructure": "Wallpaper/Images", "KPlugin": {"Id": "%s", "Name": "Windows 7 (4K)", "License": "CC-BY-4.0", "Authors": [{"Name": "maxik34, Project_7"}]}}\n' % i)


from gtk import gtk

PARTS = dict(icons=icons, cursors=cursors, media=media, gtk=gtk, package=package)
