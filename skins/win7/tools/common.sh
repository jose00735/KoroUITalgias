# Shared by install.sh, rollback.sh and skin.sh. The general functions (setk, put, restore_...) come from the Mac skin
here=${here:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}; mac=$here/../cupertino-surf
. "$mac/tools/common.sh"
ID=KoroSeven; LNF=org.koroui.seven.desktop; STATE=${XDG_STATE_HOME:-$HOME/.local/state}/koroui-seven
PARTS=("aurorae/themes/$ID" "plasma/desktoptheme/$ID" "plasma/look-and-feel/$LNF" "icons/$ID" "icons/${ID}Pointer" "color-schemes/$ID.colors" "kwin/tabbox/$ID" "sounds/$ID" "fonts/$ID" "themes/$ID"
  plasma/plasmoids/org.koroui.seven.{start,clock,showdesktop} plasma/plasmoids/org.koroui.gauges)
for w in "$here"/dist/wallpapers/*/; do [ ! -d "$w" ] || PARTS+=("wallpapers/$(basename "$w")"); done
built() { [ -f "$here/dist/plasma/look-and-feel/$LNF/metadata.json" ]; }
assets() { [ -f "$here/assets/theme/theme.json" ]; }
# Pointer, effects and window switcher
apply_feel() {
  mkdir -p "$HOME/.icons"; ln -sfn "$DATA/icons/${ID}Pointer" "$HOME/.icons/${ID}Pointer"
  plasma-apply-cursortheme "${ID}Pointer" >/dev/null 2>&1 || kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "${ID}Pointer"
  p() { kwriteconfig6 --file kwinrc --group Plugins --type bool --key "$1Enabled" "$2"; }
  p magiclamp false; p squash true; p blur true; p slide true; p cupertinosurf_cube false
  kwriteconfig6 --file kwinrc --group TabBox --key LayoutName "$ID"
  reload_kwin; sync_effects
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
  put "$here/dist/apps/controlpanel/main.qml" koroui-seven/controlpanel/main.qml
  put "$here/dist/apps/controlpanel/org.koroui.seven.controlpanel.desktop" applications/org.koroui.seven.controlpanel.desktop
  sed -i "s#@DIR@#$d#" "$DATA/applications/org.koroui.seven.controlpanel.desktop"
  busctl --user call org.freedesktop.DBus / org.freedesktop.DBus ReloadConfig >/dev/null 2>&1 || true
  setk kdeglobals Sounds Theme "$ID"
  setk kdeglobals "Toolbar style" ToolButtonStyle TextBesideIcon; setk kdeglobals "Toolbar style" ToolButtonStyleOtherToolbars TextBesideIcon
  setk kdeglobals MainToolbarIcons Size 16; setk kdeglobals ToolbarIcons Size 16
  setk dolphinrc General ShowStatusBar FullWidth; setk dolphinrc General ShowZoomSlider true bool
}
