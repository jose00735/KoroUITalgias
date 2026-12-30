#!/usr/bin/env bash
# Tests skins/cupertino-surf/tools/startup.py with a made-up Bluetooth service on a bus of its own and made-up sound programs.
# No radio and no loudspeaker is used.
set -uo pipefail
root=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export T=$t; mkdir "$t/bin" "$t/startup"; cp "$root/skins/cupertino-surf/tools/startup.py" "$t/startup/"
python3 -c 'import wave,sys; w=wave.open(sys.argv[1],"wb"); w.setparams((2,2,44100,0,"NONE","")); w.writeframes(bytes(44100*4)); w.close()' "$t/startup/startup.wav"
printf '#!/bin/bash\n[ -e $T/sink ] && echo '"'"'[{"info":{"props":{"media.class":"Audio/Sink","node.name":"bluez_output.fake"}}}]'"'"' || echo "[]"\n' > "$t/bin/pw-dump"
printf '#!/bin/bash\necho "$*" | sed "s#/.*/##" >> $T/played\n' > "$t/bin/pw-play"; chmod +x "$t"/bin/*
cat > "$t/bluez.py" <<'P'
import os, sys
from gi.repository import Gio, GLib
T, mode, S = os.environ["T"], sys.argv[1], "0000110b-0000-1000-8000-00805f9b34fb"
on, asked = {"on": False}, open(T + "/asked", "a")
def dev(name, trusted=True, uuid=S, conn=False):
    return {"org.bluez.Device1": {"Name": GLib.Variant("s", name), "Paired": GLib.Variant("b", True), "Trusted": GLib.Variant("b", trusted), "Connected": GLib.Variant("b", conn), "UUIDs": GLib.Variant("as", [uuid])}}
def call(c, who, path, iface, method, args, inv):
    if method == "GetManagedObjects":
        inv.return_value(GLib.Variant("(a{oa{sa{sv}}})", ({"/a/phones": dev("Phones"), "/a/mouse": dev("Mouse", uuid="x"), "/a/guest": dev("[AV] MX-T9", False), "/a/tower": dev("[AV] MX-T50", conn=on["on"])},)))
    else:
        print(path, file=asked, flush=True)
        if mode == "off" or path != "/a/tower":
            inv.return_dbus_error("org.bluez.Error.Failed", "Host is down")
        else:
            on["on"] = True; open(T + "/sink", "w"); inv.return_value(None)
bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
om = Gio.DBusNodeInfo.new_for_xml('<node><interface name="org.freedesktop.DBus.ObjectManager"><method name="GetManagedObjects"><arg type="a{oa{sa{sv}}}" direction="out"/></method></interface></node>').interfaces[0]
dv = Gio.DBusNodeInfo.new_for_xml('<node><interface name="org.bluez.Device1"><method name="Connect"/></interface></node>').interfaces[0]
bus.register_object("/", om, call, None, None)
for p in ("phones", "mouse", "guest", "tower"): bus.register_object("/a/" + p, dv, call, None, None)
Gio.bus_own_name_on_connection(bus, "org.bluez", 0, None, None); open(T + "/ready", "w"); GLib.MainLoop().run()
P
bad=0
check() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "WRONG $1: '$2' instead of '$3'"; bad=1; fi; }
run() { # run MODE ARGS... : what startup.py ends with
  rm -f "$t"/{ready,sink,asked,played}; mode=$1; shift
  dbus-run-session -- bash -c 'export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS PATH=$T/bin:$PATH KOROUI_STARTUP_NOTES=$T KOROUI_STARTUP_WAIT=3
    [ '"$mode"' = none ] || { python3 $T/bluez.py '"$mode"' & for i in $(seq 50); do [ -e $T/ready ] && break; sleep .1; done; }
    timeout 20 python3 $T/startup/startup.py "$@"; echo $? > $T/code; kill %1 2>/dev/null' _ "$@" 2>/dev/null
}
notes() { ls "$t" | grep -c koroui-startup-; }
run on session; check "first desktop start plays the startup sound instead of the login one" "$(cat "$t/code")" 1
check "only the trusted tower is asked" "$(cat "$t/asked")" /a/tower
check "sound goes to the speaker" "$(grep -c -- '--target bluez_output.fake' "$t/played")" 1
run on session; check "second time the login sound follows" "$(cat "$t/code") $(ls "$t" | grep -c '^played$')" "0 0"
run on session --only; check "a look without a login sound stays quiet" "$(cat "$t/code") $(ls "$t" | grep -c '^played$')" "1 0"
rm -f "$t"/koroui-startup-*; run on greeter; check "login screen: played and noted" "$(cat "$t/code") $(cat "$t/played" | wc -l) $(notes)" "0 1 1"
run on session; check "after the login screen only the login sound" "$(cat "$t/code") $(ls "$t" | grep -c '^played$')" "0 0"
rm -f "$t"/koroui-startup-*; s=$(date +%s); run off session; check "speaker off: on this computer" "$(cat "$t/code") $(cat "$t/played")" "1 startup.wav"
check "and without a long wait" "$([ $(($(date +%s) - s)) -lt 9 ] && echo yes)" yes
rm -f "$t"/koroui-startup-*; run none session; check "no Bluetooth: on this computer" "$(cat "$t/code") $(cat "$t/played")" "1 startup.wav"
exit $bad
