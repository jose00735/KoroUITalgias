# Shared by install.sh, rollback.sh and skin.sh. The general functions (setk, put, restore_...) come from the Mac skin
here=${here:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}; mac=$here/../cupertino-surf
. "$mac/tools/common.sh"
ID=KoroSeven; BLUR=8; LNF=org.koroui.seven.desktop; STATE=${XDG_STATE_HOME:-$HOME/.local/state}/koroui-seven
PARTS=("aurorae/themes/$ID" "plasma/desktoptheme/$ID" "plasma/look-and-feel/$LNF" "icons/$ID" "icons/${ID}Pointer" "color-schemes/$ID.colors" "kwin/tabbox/$ID" "sounds/$ID" "fonts/$ID" "themes/$ID"
  plasma/plasmoids/org.koroui.seven.{start,clock,showdesktop,search} plasma/plasmoids/org.koroui.gauges kwin/effects/{koroseven_glass,cupertinosurf_cube,koroui_dodge})
for w in "$here"/dist/wallpapers/*/; do [ ! -d "$w" ] || PARTS+=("wallpapers/$(basename "$w")"); done
built() { [ -f "$here/dist/plasma/look-and-feel/$LNF/metadata.json" ]; }
assets() { [ -f "$here/assets/theme/theme.json" ]; }
# Pointer, effects and window switcher
apply_feel() {
  mkdir -p "$HOME/.icons"; ln -sfn "$DATA/icons/${ID}Pointer" "$HOME/.icons/${ID}Pointer"
  plasma-apply-cursortheme "${ID}Pointer" >/dev/null 2>&1 || kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "${ID}Pointer"
  p() { kwriteconfig6 --file kwinrc --group Plugins --type bool --key "$1Enabled" "$2"; }
  p magiclamp false; p squash true; p slide false; p cupertinosurf_cube true; p koroseven_glass true; p koroui_dodge true; apply_blur; apply_wobbly
  kwriteconfig6 --file kwinrc --group TabBox --key LayoutName "$ID"
  chosen_effects write; reload_kwin; sync_effects; chosen_effects apply; fx reconfigureEffect blur; apply_desktops
}
apply_gtk() {
  local v; mkdir -p "$CFG/gtk-3.0" "$CFG/gtk-4.0"; rm -f "$CFG/gtk-4.0/gtk.css"
  # libadwaita programs ignore GTK themes and only read this file
  { [ ! -e "$CFG/gtk-4.0/colors.css" ] || echo "@import 'colors.css';"; echo "@import url(\"file://$DATA/themes/$ID/gtk-4.0/widgets.css\");"; } > "$CFG/gtk-4.0/gtk.css"
  set_gtk "$ID"; sleep 1
  for v in 3 4; do kwriteconfig6 --file "$CFG/gtk-$v.0/settings.ini" --group Settings --key gtk-theme-name "$ID"; kwriteconfig6 --file "$CFG/gtk-$v.0/settings.ini" --group Settings --key gtk-font-name "Segoe UI 9"; done
  gsettings set org.gnome.desktop.interface gtk-theme "$ID" 2>/dev/null || true
  gsettings set org.gnome.desktop.interface color-scheme default 2>/dev/null || true
}
apply_apps() {
  local f d=$DATA/koroui-seven/controlpanel
  while IFS= read -r f; do put "$here/dist/extras/$f" "$f"; done < <(cd "$here/dist/extras" && find . -type f -printf '%P\n')
  for f in "$here"/dist/apps/controlpanel/*; do case $f in *.desktop) ;; *) put "$f" "koroui-seven/controlpanel/$(basename "$f")";; esac; done
  for f in blur wobbly; do put "$mac/tools/$f.sh" koroui-seven/$f.sh; chmod +x "$DATA/koroui-seven/$f.sh"; done; put "$mac/tools/common.sh" koroui-seven/common.sh
  sed -i "s#%h/@REL@/#$DATA/#" "$DATA/systemd/user/plasma-plasmashell.service.d/koroui-seven.conf"
  chmod +x "$d/run.sh"; [ ! -f "$d/koroui-control-panel" ] || chmod +x "$d/koroui-control-panel"
  put "$here/dist/apps/controlpanel/org.koroui.seven.controlpanel.desktop" applications/org.koroui.seven.controlpanel.desktop
  sed -i "s#@DIR@#$d#" "$DATA/applications/org.koroui.seven.controlpanel.desktop"
  busctl --user call org.freedesktop.DBus / org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
  for f in "$here"/dist/apps/kxmlgui5/*/*; do put "$f" "kxmlgui5/$(basename "$(dirname "$f")")/$(basename "$f")"; done
  # Yakuake: tabs on glass over a Command Prompt. The skin's name comes last, a running Yakuake then finds everything in place
  while IFS= read -r f; do put "$here/dist/apps/$f" "$f"; done < <(cd "$here/dist/apps" && find konsole yakuake -type f)
  setk yakuakerc Window ShowTitleBar false bool; setk yakuakerc "Desktop Entry" DefaultProfile KoroSevenPrompt.profile
  setk yakuakerc Appearance SkinInstalledWithKns false bool; setk yakuakerc Appearance Skin koroseven
  setk kdeglobals Sounds Theme "$ID"; apply_sounds
  setk kdeglobals "Toolbar style" ToolButtonStyle TextBesideIcon; setk kdeglobals "Toolbar style" ToolButtonStyleOtherToolbars TextBesideIcon
  setk kdeglobals MainToolbarIcons Size 16; setk kdeglobals ToolbarIcons Size 16
  setk dolphinrc General ShowStatusBar FullWidth; setk dolphinrc General ShowZoomSlider true bool
  setk gwenviewrc MainWindow MenuBar Disabled
  setk dolphinrc DetailsMode IconSize 16; setk dolphinrc DetailsMode PreviewSize 16; setk dolphinrc PlacesPanel IconSize 16
}
# The seldom used symbols of the notification area go behind its arrow. Once per taskbar, so what you change later stays.
# Plasma has no command for this, so it is written while plasmashell is stopped
quiet_tray() {
  local f=$CFG/plasma-org.kde.plasma.desktop-appletsrc group args
  [ -f "$f" ] || return 0
  grep -q '^plugin=org.koroui.seven.start$' "$f" || return 0
  while IFS= read -r group; do
    args=(); while IFS= read -r g; do args+=(--group "$g"); done < <(sed 's/^\[//; s/\]$//; s/\]\[/\n/g' <<< "$group"); args+=(--group General)
    [ "$(kreadconfig6 --file "$f" "${args[@]}" --key korosevenTray)" != 1 ] || continue
    kwriteconfig6 --file "$f" "${args[@]}" --key hiddenItems "$(printf '%s\n' $(kreadconfig6 --file "$f" "${args[@]}" --key hiddenItems | tr ',' ' ') org.kde.plasma.{clipboard,brightness,bluetooth,mediacontroller} | sort -u | paste -sd,)"
    kwriteconfig6 --file "$f" "${args[@]}" --key korosevenTray 1
  done < <(awk '/^\[/{g=$0} /^plugin=org\.kde\.plasma\.(private\.)?systemtray$/{print g}' "$f")
}
# The Recycle Bin on the desktop. KDE knows such a link: it opens the trash, takes what you drop on it and offers to empty it.
# desktop_size asks where it goes while Plasma still runs; recycle_bin puts it there while plasmashell is stopped
desktop_size() { timeout 10 "$QD" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'desktops().forEach(function(d){if(d.screen==0){var g=screenGeometry(0);print("desktop "+d.id+" "+Math.round(g.width)+"x"+Math.round(g.height)+"\n")}})' 2>/dev/null | sed -n 's/^desktop //p' || true; }
recycle_bin() {
  local d f id size
  d=$(xdg-user-dir DESKTOP 2>/dev/null || true); [ -n "$d" ] && [ -d "$d" ] && [ "$(readlink -f "$d")" != "$(readlink -f "$HOME")" ] || return 0
  # One you already have is used as it is
  f=$(grep -lxE 'URL(\[\$e\])?=trash:/*' "$d"/*.desktop 2>/dev/null | head -1 || true)
  if [ -z "$f" ]; then f=$d/recyclebin.desktop; [ ! -e "$f" ] || return 0; cp "$here/src/recyclebin.desktop" "$f"; fi
  while read -r id size; do
    [ -z "$id" ] || "$here/tools/firstslot.py" "$CFG/plasma-org.kde.plasma.desktop-appletsrc" "$(basename "$f")" "$id" "$size" || true
  done <<< "$1"
}
no_recycle_bin() { # the other skins have their own trash
  local d; d=$(xdg-user-dir DESKTOP 2>/dev/null || true)
  if [ -n "$d" ] && grep -qx 'X-KoroUITalgias=win7' "$d/recyclebin.desktop" 2>/dev/null; then rm -f "$d/recyclebin.desktop"; fi
}
