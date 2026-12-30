#!/usr/bin/env python3
"""The sound a computer makes when it starts, on your Bluetooth speaker.

    startup.py greeter          on the login screen: connects the speaker and plays startup.wav, once each time the computer starts
    startup.py session          when the desktop starts: connects the speaker, and plays startup.wav if the login screen had no
                                time for it. Ends with 0 if the login sound of the desktop should follow, with 1 if not
    startup.py session --only   the same, for a look without a login sound of its own

Only devices that are paired, trusted and play sound are connected, a Sound Tower first. Without one in reach the
computer's own output is used. startup.wav lies next to this file."""
import json, os, pwd, re, subprocess, sys, tempfile, time, wave

from gi.repository import Gio, GLib

SINK = "0000110b-0000-1000-8000-00805f9b34fb"   # the Bluetooth service of a speaker
SOUND = os.path.join(os.path.dirname(os.path.realpath(__file__)), "startup.wav")
WAIT = float(os.environ.get("KOROUI_STARTUP_WAIT", 12))    # how long the sound may wait for the speaker
NOTES = os.environ.get("KOROUI_STARTUP_NOTES", "/tmp")


def say(*text):
    print("koroui startup:", *text, file=sys.stderr, flush=True)


# ---- Bluetooth
class Radio:
    def __init__(self):
        try:
            self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
        except GLib.Error as e:
            say("no Bluetooth:", e.message)
            self.bus = None

    def speakers(self):
        """(path, connected) of every speaker of yours, the best one first"""
        if not self.bus:
            return []
        try:
            things = self.bus.call_sync("org.bluez", "/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects", None, None, 0, 3000).unpack()[0]
        except GLib.Error:
            return []
        found = []
        for path, sides in things.items():
            d = sides.get("org.bluez.Device1", {})
            if d.get("Paired") and d.get("Trusted") and not d.get("Blocked") and SINK in [u.lower() for u in d.get("UUIDs", [])]:
                found.append((not d.get("Connected", False), not re.search(r"MX-T\d", d.get("Name", "")), path))
        return [(path, not off) for off, _, path in sorted(found)]

    def connect(self, path, seconds):
        """The sound service alone is not enough: the Speaker Control widget needs the serial one too"""
        try:
            self.bus.call_sync("org.bluez", path, "org.bluez.Device1", "Connect", None, None, 0, int(max(1, seconds) * 1000))
            return True
        except GLib.Error as e:
            say("not connected:", e.message)
            return False


def outlet():
    """The name PipeWire gives the speaker, once sound can be sent to it"""
    try:
        things = json.loads(subprocess.run(["pw-dump"], capture_output=True, timeout=4).stdout)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None
    for t in things:
        p = (t.get("info") or {}).get("props") or {}
        if p.get("media.class") == "Audio/Sink" and str(p.get("node.name", "")).startswith("bluez_output"):
            return p["node.name"]
    return None


def reach(radio, seconds):
    """Connects a speaker and waits until it can play. Gives its name, or None when the time is over"""
    end = time.monotonic() + seconds
    while True:
        name = outlet()
        if name:
            return name
        mine = radio.speakers()
        if not mine:
            return None
        for path, connected in mine:
            left = end - time.monotonic()
            # Connected without an outlet: its sound still belongs to the login screen, or was not asked for yet
            if left <= 0 or radio.connect(path, left) and settle(end):
                break
        if time.monotonic() >= end:
            return outlet()
        time.sleep(.5)


def settle(end):
    until = min(end, time.monotonic() + 3)
    while time.monotonic() < until:
        if outlet():
            return True
        time.sleep(.3)
    return False


# ---- Once each time the computer starts
def note():
    with open("/proc/sys/kernel/random/boot_id") as f:
        return "%s/koroui-startup-%s-" % (NOTES, f.read().strip()[:13])


def played():
    """Notes of the login screen's user and of our own count, not those of anybody else"""
    trusted = {os.getuid()}
    try:
        trusted.add(pwd.getpwnam("plasmalogin").pw_uid)
    except KeyError:
        pass
    for uid in trusted:
        try:
            if os.lstat(note() + str(uid)).st_uid == uid:
                return True
        except OSError:
            pass
    return False


def remember():
    try:
        os.close(os.open(note() + str(os.getuid()), os.O_CREAT | os.O_EXCL | os.O_WRONLY | os.O_NOFOLLOW, 0o644))
    except OSError:
        pass


# ---- Sound
def play(target):
    """True if it was heard to the end. A speaker swallows the first moment after it wakes up, so it gets some silence first"""
    with tempfile.NamedTemporaryFile(suffix=".wav") as t:
        file = SOUND
        if target:
            try:
                with wave.open(SOUND, "rb") as a, wave.open(t.name, "wb") as z:
                    z.setparams(a.getparams())
                    z.writeframes(bytes(int(a.getframerate() * .8) * a.getnchannels() * a.getsampwidth()) + a.readframes(a.getnframes()))
                file = t.name
            except (wave.Error, EOFError):
                pass
        try:
            done = subprocess.run(["pw-play", *(["--target", target] if target else []), file], timeout=30).returncode == 0
        except (OSError, subprocess.TimeoutExpired):
            return False
    return done and (not target or outlet() == target)


def start(radio):
    target = reach(radio, WAIT)
    if not os.path.exists(SOUND) or played():
        return target
    say("playing on", target or "this computer")
    if play(target):
        remember()
    return target


def main(a):
    if a[:1] == ["greeter"]:
        radio = Radio()
        target = start(radio)
        # A speaker that is turned on a little later is connected too, without the sound
        for _ in range(6):
            if target or not radio.speakers():
                break
            time.sleep(15)
            target = reach(radio, 6)
        return 0
    if a[:1] == ["session"]:
        fresh = not played()
        start(Radio())
        return 1 if fresh or "--only" in a else 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
