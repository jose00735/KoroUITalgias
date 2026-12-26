#!/usr/bin/env bash
# The service against a pretend speaker, on a private bus. Touches no real Bluetooth.
set -u; here=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); export KOROUI_SPEAKER_TEST=$t/s
python3 - "$here/speaker/koroui-speaker" <<'P'
import sys, types
m = types.ModuleType("speaker"); m.__file__ = sys.argv[1]; exec(compile(open(sys.argv[1]).read(), sys.argv[1], "exec"), m.__dict__)
def seq(*parts): b = b"".join(parts); return bytes([0x35, len(b)]) + b
def service(channel, name): return seq(b"\x09\0\x01", seq(b"\x19\x11\x01"), b"\x09\0\x04", seq(seq(b"\x19\x01\0"), seq(b"\x19\0\x03\x08" + bytes([channel]))), *([b"\x09\x01\0\x25" + bytes([len(name)]) + name] if name else []))
for what, data, want in (("channel 1", seq(service(1, b"GAIA")), 1), ("channel 2", seq(service(2, b"GAIA")), 2), ("GAIA among others", seq(service(5, b"SPP"), service(3, b"GAIA")), 3), ("without a name", seq(service(4, b"")), 4), ("no serial service", seq(), None)):
    got = m.serial_channel(data); print("ok  " if got == want else "FAIL", what if got == want else "%s: %s, wanted %s" % (what, got, want))
P
python3 "$here/tests/fake-speaker.py" "$t/s" "$t/log" & fake=$!; sleep .5
dbus-run-session -- bash -c '
s='"$here"'/speaker/koroui-speaker; ok() { [ "$2" = "$3" ] && echo "ok   $1" || echo "FAIL $1: $2, wanted $3"; }; get() { $s show | sed -n "s/^$1  *//p"; }
$s 2>'"$t"'/err & sleep 1.5
ok connected "$(get Connected)" True; ok volume "$(get Volume)" 14; ok bass "$(get Bass)" False; ok light "$(get Light)" 1
a=$(date +%s%3N); $s set volume 30; $s set volume 22; sleep 1.2; ok "volume, the last wish wins" "$(get Volume)" 22
$s set step -2; sleep .4; ok step "$(get Volume)" 20; $s set volume 99; sleep 2.5; ok "never above the maximum" "$(get Volume)" 50; $s set volume 14; sleep 2.8
$s set mute on; $s set mute on; $s set bass on; $s set light 3; $s set colour ff8800; $s set effect wah; $s set key next; sleep .8
ok mute "$(get Muted)" True; ok bass "$(get Bass)" True; ok "colour picks the single colour light" "$(get Light)" 7; ok effect "$(get Effect)" wah
$s set light 9; $s set colour xyz; $s set effect boom; sleep .3; ok "nonsense is ignored" "$(get Light) $(get Colour) $(get Effect)" "7 ff8800 wah"
gdbus call --session -d org.koroui.Speaker -o /org/koroui/Speaker -m org.koroui.Speaker.PowerOff >/dev/null; sleep .8; ok "turned off" "$(get Connected)" False
kill %1' 2>/dev/null
grep -c '^70 0f' "$t/log" | sed 's/^/volume up presses: /'; grep -E '^(60|40 05|70 1[24])' "$t/log"; cat "$t/err"; kill $fake 2>/dev/null; rm -r "$t"
