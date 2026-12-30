# Shared by install.sh and rollback.sh
ID=CupertinoSurf; LNF=org.cupertinosurf.desktop
CFG=${XDG_CONFIG_HOME:-$HOME/.config}; DATA=${XDG_DATA_HOME:-$HOME/.local/share}; STATE=${XDG_STATE_HOME:-$HOME/.local/state}/cupertino-surf
CONFIGS=(kdeglobals kwinrc plasmarc kcminputrc ksplashrc auroraerc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc kdedefaults Kvantum/kvantum.kvconfig gtk-3.0 gtk-4.0 xsettingsd)
PARTS=("aurorae/themes/$ID" "aurorae/themes/${ID}Dark" "plasma/desktoptheme/${ID}Dark" "plasma/look-and-feel/org.cupertinosurf.dark" "color-schemes/${ID}Dark.colors" "themes/${ID}Dark" "plasma/desktoptheme/$ID" "plasma/look-and-feel/$LNF" "icons/$ID" "icons/${ID}Pointer" "color-schemes/$ID.colors" "themes/$ID" "kwin/tabbox/$ID" "kwin/effects/cupertinosurf_cube" "kwin/effects/koroui_dodge" "plasma/plasmoids/org.cupertinosurf.applemenu" "plasma/plasmoids/org.cupertinosurf.dock" "plasma/plasmoids/org.cupertinosurf.spotlight" "plasma/plasmoids/org.cupertinosurf.volumes" plasma/plasmoids/org.koroui.gauges "sounds/$ID")
die() { echo "$*" >&2; exit 1; }
BLUR=10 # normal blur strength, 0 to 15
# What you decided yourself stays here when skins come and go
CHOICES=$CFG/korouitalgias
mac_tools=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
QD=$(command -v qdbus6 || echo /usr/lib/qt6/bin/qdbus)
gtk_theme() { timeout 5 "$QD" org.kde.GtkConfig /GtkConfig org.kde.GtkConfig.gtkTheme 2>/dev/null; }
set_gtk() { timeout 5 "$QD" org.kde.GtkConfig /GtkConfig org.kde.GtkConfig.setGtkTheme "$1" >/dev/null 2>&1 || true; }
reload_kwin() { timeout 5 "$QD" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true; }
# What draws the window frames: ours (widgets/frame) where it is compiled, so resizing stays smooth, otherwise KDE's. Never its first
# version, which KWin would replace at the next login: it is the slowest of all
frame_engine() {
  local e; for e in org.korouitalgias.frame org.kde.kwin.aurorae.v2; do [ ! -f "/usr/lib/qt6/plugins/org.kde.kdecoration3/$e.so" ] || { echo $e; return; }; done
  echo org.kde.kwin.aurorae
}
# After ours was compiled or removed: the skin in use changes over at once
refresh_frame() {
  case $(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme) in __aurorae__svg__KoroSeven|__aurorae__svg__CupertinoSurf*) ;; *) return 0;; esac
  [ "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library)" = "$(frame_engine)" ] || { kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "$(frame_engine)"; reload_kwin; }
}
# KWin only starts or stops effects when told to, so match the running ones to kwinrc
sync_effects() {
  local e want
  for e in magiclamp:false squash:true slideback:false morphingpopups:true blur:true slide:true cupertinosurf_cube:false koroseven_glass:false koroui_dodge:false wobblywindows:false koroui_wobbly:false \
    scale:true glide:false fade:false fallapart:false sheet:false fadedesktop:false diminactive:false translucency:false mouseclick:false trackmouse:false shakecursor:true \
    koroui_{cube,animations,elements,switcher,expo,reflection,motionblur,freewins,group}:false; do
    want=$(kreadconfig6 --file kwinrc --group Plugins --key "${e%:*}Enabled" --default "${e#*:}")
    if [ "$want" = true ]; then want=loadEffect; else want=unloadEffect; fi
    timeout 5 "$QD" org.kde.KWin /Effects "org.kde.kwin.Effects.$want" "${e%:*}" >/dev/null 2>&1 || true
  done
  one_wobble
  # KWin lists the effects there are only once, when it starts. Until the next login the usual slide stands in for a cube it does not know
  want=
  for e in koroui_cube cupertinosurf_cube koroseven_glass koroui_dodge; do
    [ "$(kreadconfig6 --file kwinrc --group Plugins --key "${e}Enabled" --default false)" = true ] || continue
    [ "$(timeout 5 "$QD" org.kde.KWin /Effects org.kde.kwin.Effects.isEffectSupported "$e" 2>/dev/null)" = false ] || continue
    want=1; case $e in koroui_cube) fx loadEffect cupertinosurf_cube;; cupertinosurf_cube) fx loadEffect slide;; esac
  done
  [ -z "$want" ] || echo "Some window effects are new to this session: the desktop cube, the dodge and the glass start with your next login."
}
# Your own choice of effects (widgets/compiz/page/fx.py), over what the skin has set. Without it the skin's stay
chosen_effects() { local f=$mac_tools/../../../widgets/compiz/page/fx.py; [ ! -f "$f" ] || python3 "$f" "$1" || echo "Your choice of window effects could not be set; the skin's own are on."; }
fx() { timeout 5 "$QD" org.kde.KWin /Effects "org.kde.kwin.Effects.$1" "$2" >/dev/null 2>&1 || true; }
# The blur strength you chose for this skin. Until 1.5 it was kept in the skin's saved state, which was put away at every change of skin
blur_choice() {
  local f v
  for f in "$CHOICES/blur-$ID" "$STATE/blur" $(ls -d "$STATE".restored-*/blur 2>/dev/null | sort -r); do
    v=$(cat "$f" 2>/dev/null || true); case $v in [0-9]|1[0-5]) echo "$v"; return;; esac
  done
  echo "$BLUR"
}
apply_blur() {
  local v; v=$(blur_choice)
  if [ "$v" = 0 ]; then kwriteconfig6 --file kwinrc --group Plugins --type bool --key blurEnabled false
  else kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength "$v"; kwriteconfig6 --file kwinrc --group Plugins --type bool --key blurEnabled true; fi
}
# Ours keeps the glass while a window wobbles (widgets/wobbly). KWin's own stands in where that cannot be loaded, so both are switched
# on in the settings, and one is stopped
one_wobble() { [ "$(timeout 5 "$QD" org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded koroui_wobbly 2>/dev/null)" != true ] || fx unloadEffect wobblywindows; }
# KWin's wobbly windows are the grid of 4 x 4 springs of Compiz with other numbers. Compiz: spring 8, friction 3, mass 15, a step
# every 15 ms. The same in KWin's units, a step every 10 ms: friction 3/15 per 15 ms leaves 88 % of the speed per step, and the
# pull 4 * 8/2/15 per 15 ms squared is stiffness * move factor = 0.0047
apply_wobbly() {
  local on=false k; [ "$(cat "$CHOICES/wobbly" 2>/dev/null)" != on ] || on=true
  kwriteconfig6 --file kwinrc --group Plugins --type bool --key wobblywindowsEnabled $on
  kwriteconfig6 --file kwinrc --group Plugins --type bool --key koroui_wobblyEnabled $on
  if [ $on = true ]; then # the edge you pull stays at the pointer: jelly is for moving
    for k in Settings:Custom Stiffness:5 Drag:88 MoveFactor:10 MoveWobble:true ResizeWobble:false; do kwriteconfig6 --file kwinrc --group Effect-wobblywindows --key "${k%:*}" "${k#*:}"; done
  fi
}
save_cursor() { [ -f "$STATE/cursor" ] || kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme --default breeze_cursors > "$STATE/cursor"; }
# Pointer, minimize effect and app switcher
apply_feel() {
  # The pointer settings page does not look in ~/.local/share/icons
  mkdir -p "$HOME/.icons"; ln -sfn "$DATA/icons/${ID}Pointer" "$HOME/.icons/${ID}Pointer"
  plasma-apply-cursortheme "${ID}Pointer" >/dev/null 2>&1 || kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "${ID}Pointer"
  p() { kwriteconfig6 --file kwinrc --group Plugins --type bool --key "$1Enabled" "$2"; }
  p magiclamp true; p squash false; p slideback false; p morphingpopups false; p slide false; p cupertinosurf_cube true; p koroui_dodge true; apply_blur; apply_wobbly
  kwriteconfig6 --file kwinrc --group Effect-magiclamp --key AnimationDuration 350
  kwriteconfig6 --file kwinrc --group TabBox --key LayoutName "$ID"
  # KWin keeps the title bar pictures of the icons it knew, unless it is told
  dbus-send --session --type=signal /KIconLoader org.kde.KIconLoader.iconChanged int32:0 2>/dev/null || true
  chosen_effects write; reload_kwin; sync_effects; chosen_effects apply; fx reconfigureEffect blur; apply_desktops
}
# Three desktops, with Ctrl+Alt+Left and Right as extra keys to switch. Done once, so later changes of yours stay
VDM="org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager"
desktop_ids() { busctl --user --timeout=5 --json=short get-property $VDM desktops 2>/dev/null | grep -oE '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}' || true; }
KEYS="org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel"
desktop_key() { local n="Switch One Desktop to the $2"; busctl --user --timeout=5 call $KEYS "$1" "$3" 4 kwin "$n" KWin "$n" "${@:4}" 2>/dev/null; }
apply_desktops() {
  local before n side code old
  [ ! -f "$STATE/desktops" ] || return 0
  before=$(desktop_ids); n=$(grep -c . <<< "$before" || true)
  [ "$n" -gt 0 ] || { echo "KWin does not answer, so the number of desktops was not changed."; return 0; }
  mkdir -p "$STATE"
  echo "wrap $(busctl --user --timeout=5 get-property $VDM navigationWrappingAround | cut -d' ' -f2)" > "$STATE/desktops"
  busctl --user --timeout=5 set-property $VDM navigationWrappingAround b true || true
  while [ "$n" -lt 3 ]; do busctl --user --timeout=5 call $VDM createDesktop us "$n" "" >/dev/null || break; n=$((n+1)); done
  desktop_ids | grep -vxF "$before" | sed 's/^/desktop /' >> "$STATE/desktops" || true
  for side in Left:218103826 Right:218103828; do
    code=${side#*:}; side=${side%:*}
    old=$(desktop_key shortcut "$side" as) || continue   # "ai COUNT KEY..."
    old=${old#ai }; echo "key $side $old" >> "$STATE/desktops"
    case " $old " in *" $code "*) continue;; esac
    set -- $old; shift
    desktop_key setForeignShortcut "$side" asai $(($# + 1)) $code "$@" >/dev/null || true
  done
}
# free_search PLUGIN: Meta+Space belongs to the search of the next skin
free_search() {
  local n
  for n in $(awk -v p="plugin=$1" 'match($0, /^\[Containments\]\[[0-9]+\]\[Applets\]\[[0-9]+\]$/) {n=$0; sub(/.*\[/, "", n); sub(/\]$/, "", n)} $0 == p {print n}' "$CFG/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null || true); do
    timeout 5 "$QD" org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel.unregister plasmashell "activate widget $n" >/dev/null 2>&1 || true
  done
}
restore_desktops() {
  [ -f "$STATE/desktops" ] || return 0
  local what a b
  while read -r what a b; do
    case $what in
      wrap) busctl --user --timeout=5 set-property $VDM navigationWrappingAround b "$a";;
      desktop) busctl --user --timeout=5 call $VDM removeDesktop s "$a";;
      key) desktop_key setForeignShortcut "$a" asai $b;;
    esac >/dev/null 2>&1 </dev/null || true
  done < "$STATE/desktops"
}
# The mode in use, from the colour scheme
theme_mode() { case "$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)" in "${ID}Dark") echo dark;; *) echo light;; esac; }
notify() { dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange "int32:$1" int32:0 2>/dev/null || true; }
# announce light|dark: tells other programs, such as Kororythm; "koroui apply" writes the same file
announce() {
  local d=${XDG_STATE_HOME:-$HOME/.local/state}/korouitalgias; mkdir -p "$d"
  printf '{"skin": "cupertino-surf", "variant": "%s", "name": "Cupertino Surf"}\n' "$1" > "$d/look.json.new"; mv "$d/look.json.new" "$d/look.json"
}
# Everything that differs between light and dark
apply_mode() {
  local n=$ID style=kvantum lnf=$LNF prefer=default profile=CupertinoBasic v
  if [ "$1" = dark ]; then n=${ID}Dark style=kvantum-dark lnf=org.cupertinosurf.dark prefer=prefer-dark profile=CupertinoPro; fi
  mkdir -p "$STATE"; [ -f "$STATE/gtk-prefer" ] || gsettings get org.gnome.desktop.interface color-scheme > "$STATE/gtk-prefer" 2>/dev/null || true
  kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "$lnf"
  kwriteconfig6 --file ksplashrc --group KSplash --key Theme "$lnf"
  plasma-apply-colorscheme "$n" >/dev/null || true
  # The style's name differs between the two, so open apps load the other one when told
  kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "$style"; notify 2; notify 0
  plasma-apply-desktoptheme "$n" >/dev/null || true
  kwriteconfig6 --file auroraerc --group "$n" --key BorderSize 0
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__$n"; reload_kwin
  setk konsolerc "Desktop Entry" DefaultProfile "$profile.profile"
  if [ -f "$CFG/gtk-4.0/gtk.css" ]; then sed -i "s#/themes/$ID\(Dark\)\?/gtk-4.0/#/themes/$n/gtk-4.0/#" "$CFG/gtk-4.0/gtk.css"; fi
  set_gtk "$n"
  for v in 3 4; do kwriteconfig6 --file "$CFG/gtk-$v.0/settings.ini" --group Settings --key gtk-theme-name "$n"; done
  gsettings set org.gnome.desktop.interface gtk-theme "$n" 2>/dev/null || true
  gsettings set org.gnome.desktop.interface color-scheme "$prefer" 2>/dev/null || true
}
# setk FILE GROUP KEY VALUE [TYPE]: change one app setting and remember what it was, so rollback restores just that
setk() {
  local id="$1	$2	$3" old; touch "$STATE/keys"
  if ! grep -qF "$id	" "$STATE/keys"; then old=$(kreadconfig6 --file "$1" --group "$2" --key "$3" --default __unset__); printf '%s\t%s\n' "$id" "$old" >> "$STATE/keys"; fi
  kwriteconfig6 --file "$1" --group "$2" --key "$3" ${5:+--type "$5"} "$4"
}
restore_keys() {
  [ -f "$STATE/keys" ] || return 0
  local f g k old
  while IFS=$'\t' read -r f g k old; do
    if [ "$old" = __unset__ ]; then kwriteconfig6 --file "$f" --group "$g" --key "$k" --delete ""; else kwriteconfig6 --file "$f" --group "$g" --key "$k" "$old"; fi
  done < "$STATE/keys"
}
# put SOURCE TARGET: copy one file into the data folder, keeping any file of yours that was there
put() {
  mkdir -p "$STATE/data/$(dirname "$2")" "$DATA/$(dirname "$2")"; touch "$STATE/files"
  if ! grep -qxF "$2" "$STATE/files"; then [ ! -e "$DATA/$2" ] || cp -a "$DATA/$2" "$STATE/data/$2"; echo "$2" >> "$STATE/files"; fi
  cp "$1" "$DATA/$2"
}
restore_files() {
  [ -f "$STATE/files" ] || return 0
  local f
  while IFS= read -r f; do
    rm -f "${DATA:?}/$f"; if [ -e "$STATE/data/$f" ]; then cp -a "$STATE/data/$f" "$DATA/$f"; else rmdir -p --ignore-fail-on-non-empty "$DATA/$(dirname "$f")" 2>/dev/null || true; fi
  done < "$STATE/files"
}
# Toolbars, Terminal profiles and System Preferences
apply_apps() {
  local f a
  while IFS= read -r f; do put "$here/dist/apps/$f" "$f"; done < <(cd "$here/dist/apps" && find konsole kxmlgui5 yakuake fonts -type f)
  # Shut down dialog and volume pop-up. The unit file's path must match where the data folder really is
  while IFS= read -r f; do put "$here/dist/extras/$f" "$f"; done < <(cd "$here/dist/extras" && find . -type f -printf '%P\n')
  # The lock screen uses the background of the login screen
  f=$(ls "$here"/assets/drop-in/login.* 2>/dev/null | head -1 || true); put "${f:-$here/dist/login.png}" plasma/shells/org.cupertinosurf.shell/contents/lockscreen/background
  sed -i "s#%h/@REL@/#$DATA/#" "$DATA/systemd/user/plasma-plasmashell.service.d/cupertino-surf.conf"
  systemctl --user daemon-reload 2>/dev/null || true; busctl --user call org.freedesktop.DBus / org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
  put "$here/tools/mode.sh" cupertino-surf/mode.sh; put "$here/tools/common.sh" cupertino-surf/common.sh; chmod +x "$DATA/cupertino-surf/mode.sh"
  # System Preferences. Its files say where they are; the entry for systemsettings makes the Dock, Launchpad and Spotlight open it
  a=$DATA/cupertino-surf/preferences
  for f in "$here"/dist/apps/preferences/*; do case $f in *.desktop) ;; *) put "$f" "cupertino-surf/preferences/$(basename "$f")";; esac; done
  sed -i "s#@DIR@#$a#" "$a"/*.qml; chmod +x "$a/run.sh"; [ ! -f "$a/koroui-preferences" ] || chmod +x "$a/koroui-preferences"
  for f in blur wobbly; do put "$here/tools/$f.sh" cupertino-surf/$f.sh; chmod +x "$DATA/cupertino-surf/$f.sh"; done
  # KDE's System Settings lists this one under Appearance
  put "$here/dist/apps/preferences/cupertinosurf-blur.desktop" plasma/systemsettings/externalmodules/cupertinosurf-blur.desktop; sed -i "s#@DIR@#$DATA/cupertino-surf/preferences#" "$DATA/plasma/systemsettings/externalmodules/cupertinosurf-blur.desktop"
  for f in org.cupertinosurf.preferences systemsettings; do
    sed "s#@DIR@#$a#" "$here/dist/apps/preferences/$f.desktop" > "$STATE/prefs.desktop"
    put "$STATE/prefs.desktop" "applications/$f.desktop"; rm -f "$STATE/prefs.desktop"
  done
  setk konsolerc "Desktop Entry" DefaultProfile CupertinoBasic.profile; setk konsolerc KonsoleWindow RememberWindowSize false bool
  setk dolphinrc General ShowStatusBar FullWidth; setk dolphinrc General ShowZoomSlider true bool
  setk dolphinrc DetailsMode IconSize 16; setk dolphinrc DetailsMode PreviewSize 16; setk dolphinrc General TabStyle FullWidth
  # Yakuake: green on black glass. Konsole keeps its own default. Menlo is used if you have it, Meslo otherwise
  [ -z "$(fc-list Menlo)" ] || sed -i 's/^Font=Meslo LG S,/Font=Menlo,/' "$DATA/konsole/CupertinoMatrix.profile"
  fc-cache "$DATA/fonts" 2>/dev/null || true
  setk yakuakerc Appearance Skin cupertinosurf; setk yakuakerc Appearance SkinInstalledWithKns false bool
  setk yakuakerc Appearance Translucency true bool; setk yakuakerc Appearance BackgroundColorOpacity 0
  setk yakuakerc "Desktop Entry" DefaultProfile CupertinoMatrix.profile; setk yakuakerc Window ShowTitleBar false bool
  setk gwenviewrc General BackgroundColorMode "DocumentView::Neutral"
  setk kdeglobals "Toolbar style" ToolButtonStyle NoText; setk kdeglobals "Toolbar style" ToolButtonStyleOtherToolbars NoText
  setk kdeglobals Sounds Theme "$ID"; apply_sounds --only
  setk kdeglobals MainToolbarIcons Size 16; setk kdeglobals ToolbarIcons Size 16
  # The menu bar is on top of the screen, so windows do not need their own
  for a in dolphin konsole gwenview kate okular ark; do setk ${a}rc MainWindow MenuBar Disabled; done
}
# apply_sounds [--only]: the startup sound, the sounds of logging in and out (Plasma leaves both off), and the speaker before them.
# --only: the look has no login sound besides the startup one
apply_sounds() {
  local d=korouitalgias/startup c
  put "$here/dist/startup/startup.py" $d/startup.py; put "$here/dist/startup/startup.wav" $d/startup.wav
  c=systemd/user/plasma-startupsound.service.d/korouitalgias.conf; put "$here/dist/startup/startupsound.conf" $c
  sed -i "s#@DATA@#$DATA#; s#@ONLY@#${1:+ $1}#" "$DATA/$c"; systemctl --user daemon-reload 2>/dev/null || true
  setk plasma_workspace.notifyrc Event/startkde Action Sound; setk plasma_workspace.notifyrc Event/exitkde Action Sound
}
# Disks and gauges on the desktop. Only once, so what you take away stays away
apply_desktop() {
  [ ! -f "$STATE/desktop-widgets" ] || return 0
  local i out
  for i in 1 2 3 4 5 6 7 8; do # Plasma may just be starting again
    out=$(timeout 10 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$here/tools/desktop.js")" 2>&1 || true)
    case $out in *done*) touch "$STATE/desktop-widgets"; return 0;; esac
    sleep 1.5
  done
  echo "The disks could not be put on the desktop: ${out:0:150}" >&2
}
# Apple menu and Launchpad in panels that already exist
apply_panels() {
  local out id order unit=plasma-plasmashell.service managed=0
  out=$(timeout 10 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$here/tools/panels.js")" 2>/dev/null | grep -E '^[0-9]+ [0-9;]+$' || true)
  sleep 1
  # Plasma saves its own idea of the order when it exits, so set ours while it is stopped
  if systemctl --user is-active -q $unit 2>/dev/null; then managed=1; systemctl --user stop $unit; else kquitapp6 plasmashell >/dev/null 2>&1 || true; sleep 2; fi
  while read -r id order; do
    [ -z "$id" ] || kwriteconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$id" --group General --key AppletOrder "$order"
  done <<< "$out"
  if [ $managed = 1 ]; then systemctl --user start $unit; else (setsid plasmashell --no-respawn >/dev/null 2>&1 &); fi
}
# One-line "Tue 6:50 PM" clock in existing panels
apply_clock() {
  timeout 5 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'panels().forEach(function(p){p.widgets("org.kde.plasma.digitalclock").forEach(function(c){c.currentConfigGroup=["Appearance"];c.writeConfig("dateFormat","custom");c.writeConfig("customDateFormat","ddd");c.writeConfig("dateDisplayFormat",1);c.writeConfig("autoFontAndSize",false);c.writeConfig("fontFamily","Inter");c.writeConfig("fontWeight",400);c.writeConfig("fontSize",10);c.reloadConfig();});});' >/dev/null 2>&1 || true
}
# GTK 3, GTK 4 and libadwaita apps
apply_gtk() {
  [ -f "$STATE/gtk-font" ] || gsettings get org.gnome.desktop.interface font-name > "$STATE/gtk-font" 2>/dev/null || true
  # libadwaita apps ignore GTK themes and only read this file
  mkdir -p "$CFG/gtk-3.0" "$CFG/gtk-4.0"; rm -f "$CFG/gtk-4.0/gtk.css"
  { [ ! -e "$CFG/gtk-4.0/colors.css" ] || echo "@import 'colors.css';"; echo "@import url(\"file://$DATA/themes/$ID/gtk-4.0/widgets.css\");"; } > "$CFG/gtk-4.0/gtk.css"
  set_gtk "$ID"; sleep 1
  local font=Inter; [ -z "$(fc-list 'Lucida Grande')" ] || font="Lucida Grande"
  for v in 3 4; do
    kwriteconfig6 --file "$CFG/gtk-$v.0/settings.ini" --group Settings --key gtk-theme-name "$ID"
    kwriteconfig6 --file "$CFG/gtk-$v.0/settings.ini" --group Settings --key gtk-font-name "$font 10"
  done
  gsettings set org.gnome.desktop.interface gtk-theme "$ID" 2>/dev/null || true
  gsettings set org.gnome.desktop.interface font-name "$font 10" 2>/dev/null || true
}

# After a skin is gone: the look of a fresh Plasma (default panel, Breeze, default wallpaper, fonts and effects).
# Works on the restored settings files while plasmashell is stopped, so everything that is not about looks stays yours
vanilla_files() {
  local f=$CFG/kdeglobals k g
  d() { kwriteconfig6 --file "$1" --group "$2" --key "$3" --delete "" 2>/dev/null || true; }
  rm -f "$CFG/plasma-org.kde.plasma.desktop-appletsrc" "$CFG/plasmarc"; rm -rf "${CFG:?}/kdedefaults"
  if [ -f "$CFG/plasmashellrc" ]; then awk '/^\[/{skip = /^\[PlasmaViews\]/} !skip' "$CFG/plasmashellrc" > "$CFG/plasmashellrc.new"; mv "$CFG/plasmashellrc.new" "$CFG/plasmashellrc"; fi
  # Colors are written into kdeglobals by every theme
  if [ -f "$f" ]; then awk '/^\[/{skip = /^\[(Colors:|ColorEffects:|WM\])/} !skip' "$f" > "$f.new"; mv "$f.new" "$f"; fi
  for k in font menuFont toolBarFont smallestReadableFont fixed ColorScheme ColorSchemeHash AccentColor LastUsedCustomAccentColor; do d kdeglobals General $k; done
  for k in widgetStyle LookAndFeelPackage AutomaticLookAndFeel contrast; do d kdeglobals KDE $k; done
  d kdeglobals Icons Theme; d kdeglobals Sounds Theme; for k in ToolButtonStyle ToolButtonStyleOtherToolbars; do d kdeglobals "Toolbar style" $k; done; d kdeglobals MainToolbarIcons Size; d kdeglobals ToolbarIcons Size
  for k in library theme ButtonsOnLeft ButtonsOnRight BorderSize BorderSizeAuto; do d kwinrc org.kde.kdecoration2 $k; done
  chosen_effects forget
  for k in magiclamp squash slideback morphingpopups blur slide cupertinosurf_cube koroseven_glass koroui_dodge translucency wobblywindows koroui_wobbly; do d kwinrc Plugins ${k}Enabled; done
  d kwinrc TabBox LayoutName; for k in BlurStrength NoiseStrength; do d kwinrc Effect-blur $k; done; for k in Settings Stiffness Drag MoveFactor MoveWobble ResizeWobble; do d kwinrc Effect-wobblywindows $k; done; d kwinrc Effect-magiclamp AnimationDuration
  d kcminputrc Mouse cursorTheme; d ksplashrc KSplash Theme; d ksplashrc KSplash Engine
  rm -f "$CFG/gtk-4.0/gtk.css" "$CFG/gtk-3.0/gtk.css" 2>/dev/null || true
}
# Tells the running programs, after plasmashell is back
vanilla_live() {
  local n
  plasma-apply-lookandfeel -a org.kde.breeze.desktop >/dev/null 2>&1 || true
  plasma-apply-colorscheme BreezeLight >/dev/null 2>&1 || true
  plasma-apply-cursortheme breeze_cursors >/dev/null 2>&1 || true
  set_gtk Breeze
  for n in gtk-theme font-name color-scheme; do gsettings reset org.gnome.desktop.interface $n 2>/dev/null || true; done
  notify 2; notify 0; notify 1; notify 5; reload_kwin; sync_effects
}
shell_script() { timeout 10 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$1")" 2>/dev/null; }
# The programs pinned to the taskbar or the Dock are remembered for each skin
PINS=${XDG_CONFIG_HOME:-$HOME/.config}/korouitalgias/pins-$ID
save_pins() {
  local now; now=$(shell_script "$mac_tools/pins.js" | sed -n 's/^pins //p') || true
  [ -z "$now" ] || { mkdir -p "$(dirname "$PINS")"; echo "$now" > "$PINS"; }
}
load_pins() {
  [ -s "$PINS" ] || return 0
  sed -i "s#applications:org.cupertinosurf.preferences.desktop#applications:systemsettings.desktop#" "$PINS"   # one name for System Preferences
  timeout 10 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "var wanted = $(python3 -c 'import json,sys; print(json.dumps([p for p in open(sys.argv[1]).read().strip().split(",") if p]))' "$PINS"); $(cat "$mac_tools/pins.js")" >/dev/null 2>&1 || true
}
stop_shell() { managed=0; if systemctl --user is-active -q plasma-plasmashell.service 2>/dev/null; then managed=1; systemctl --user stop plasma-plasmashell.service; elif [ -n "${KORO_SHELL:-}" ]; then kquitapp6 plasmashell >/dev/null 2>&1 || true; sleep 2; fi; }
start_shell() {
  if [ "${managed:-0}" = 1 ]; then systemctl --user start plasma-plasmashell.service; elif [ -n "${KORO_SHELL:-}" ]; then (setsid plasmashell --no-respawn >/dev/null 2>&1 &); else return 0; fi
  local i; for i in $(seq 20); do timeout 3 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(panels().length)' 2>/dev/null | grep -q '[1-9]' && break; sleep 1; done
}

# Packages the theme needs; the Arch package lists the same ones
NEEDED=(plasma-desktop plasma-workspace plasma5support kdeplasma-addons kwin aurorae kvantum kconfig kde-gtk-config glib2 gtk3
  qt6-declarative kirigami layer-shell-qt qt6-quick3d milou plasma-systemmonitor breeze-icons inter-font ttf-hack ffmpegthumbs)
need_packages() {
  command -v pacman >/dev/null || return 0
  local want=("${NEEDED[@]}") missing
  [ -f "$here/dist/plasma/look-and-feel/$LNF/metadata.json" ] || want+=(python imagemagick librsvg gcc)
  missing=$(pacman -T "${want[@]}" || true)
  [ -z "$missing" ] || { echo "Installing what is missing:" $missing; ask_once; sudo pacman -S --needed --noconfirm $missing; }
}

# Asks for the password once and keeps it valid until this command (and what it starts) is done
ask_once() {
  [ -z "${CUPERTINO_SUDO:-}" ] || return 0
  echo "Your password is needed once, for the system parts."; sudo -v || die "Without the password the system parts cannot be changed."
  export CUPERTINO_SUDO=1; local main=$$
  ( while sleep 45; do kill -0 "$main" 2>/dev/null && sudo -n -v 2>/dev/null || exit 0; done ) </dev/null >/dev/null 2>&1 &
}
PATCHED=(kvantum dolphin ffmpegthumbs systemsettings konsole yakuake gwenview vlc-gui-qt plasma-login-manager kscreenlocker alacritty baloo)
