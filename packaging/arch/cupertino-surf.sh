#!/usr/bin/env bash
# Command installed by the Arch package
D=/usr/share/korouitalgias/skins/cupertino-surf; c=${1:-help}; [ $# -eq 0 ] || shift
case $c in
  setup) exec "$D/install.sh" --all;;
  hook) # run by pacman after an app upgrade
    [ "$EUID" -ne 0 ] || "$D/tools/glass.sh" update
    for p in kvantum dolphin ffmpegthumbs systemsettings konsole yakuake gwenview vlc-gui-qt plasma-login-manager kscreenlocker alacritty baloo; do v=$(pacman -Q $p 2>/dev/null) && [ -e /var/lib/cupertino-surf-apps/$p ] && [[ $v != *.77 ]] && l="${l:-} $p"; done
    [ -z "${l:-}" ] || echo "==> The normal version of$l replaced the Cupertino Surf one. Run 'cupertino-surf apps$l' to compile it again.";;
  install) exec "$D/install.sh" "$@";;
  light|dark|toggle) exec "$D/tools/mode.sh" "$c";;
  blur) exec "$D/tools/blur.sh" "$@";;
  update|gtk) exec "$D/install.sh" "--$c";;
  login) sudo "$D/tools/login.sh" install && exec "$D/tools/apps.sh" plasma-login-manager;;
  apps) exec "$D/tools/apps.sh" "$@";;
  rollback) exec "$D/rollback.sh" "$@";;
  *) cat <<H
cupertino-surf setup               everything: theme, GTK, login screen and compiled apps
cupertino-surf install [--login]   apply the theme for your user (sets up new panels)
cupertino-surf update              apply a newer version, keeping your panels (also login screen and apps, if you had them)
cupertino-surf light|dark|toggle   switch between the light and the dark version
cupertino-surf blur [0-15]         how blurry everything see-through is; 0 is off, 'default' the normal amount
cupertino-surf gtk                 only GTK apps
cupertino-surf login               only the login screen
cupertino-surf apps [names]        compile the patched kvantum, dolphin, ffmpegthumbs (video previews), systemsettings, konsole, yakuake, gwenview, vlc, login and lock screen, baloo (compressed search index)
cupertino-surf apps --restore      put the normal versions of those apps back
cupertino-surf rollback [--all]    undo the theme (--all: the compiled apps too); do this before removing the package
H
  ;;
esac
