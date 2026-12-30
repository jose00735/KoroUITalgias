#!/usr/bin/env python3
"""The effects of the desktop, for the settings of both skins.

    koroui fx list                      what there is, and what is on
    koroui fx on|off EFFECT             remembered for all skins
    koroui fx set EFFECT KEY VALUE      an option, see effects.json
    koroui fx key EFFECT [NAME KEYS]    its keys; "Meta+Alt+R" as KEYS, or none
    koroui fx reset EFFECT              its options and keys as they came
    koroui fx try EFFECT                plays it once, also when it is off
    koroui fx saver [JSON]              the screen saver, for Plasma's own Screen Locking page
    koroui fx apply                     your choices once more, after another skin was put on
"""
# SPDX-License-Identifier: GPL-2.0-or-later
import fcntl, json, os, re, shutil, subprocess, sys, time

HERE = os.path.dirname(os.path.realpath(__file__))
CONFIG = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
CHOICES = CONFIG + "/korouitalgias/effects.json"
PLUGINS = "/usr/lib/qt6/plugins/kwin/effects/plugins/"
CATALOGUE = json.load(open(HERE + "/effects.json"))["groups"]
EFFECTS = {e["id"]: e for g in CATALOGUE for e in g["effects"]}


def kwin(method, *args, answer="s"):
    r = subprocess.run(["busctl", "--user", "--timeout=5", "--json=short", "call", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", method, "s" * len(args), *args], capture_output=True, text=True)
    try:
        return json.loads(r.stdout)["data"][0]
    except (ValueError, LookupError):
        return None


def listed(what):
    r = subprocess.run(["busctl", "--user", "--timeout=5", "--json=short", "get-property", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", what], capture_output=True, text=True)
    try:
        return set(json.loads(r.stdout)["data"])
    except (ValueError, LookupError):
        return set()


def rc():
    found, group = {}, ""
    try:
        for line in open(CONFIG + "/kwinrc", encoding="utf-8", errors="replace"):
            line = line.strip()
            if line.startswith("["):
                group = line
            elif "=" in line:
                k, v = line.split("=", 1)
                found[group, re.sub(r"\[.*\]$", "", k)] = v
    except OSError:
        pass
    return found


LOCK = CONFIG + "/korouitalgias/lock.before"  # how the screen locked before; for plain Plasma


def lock_value(key):
    r = subprocess.run(["kreadconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", key], capture_output=True, text=True)
    return r.stdout.strip()


def screen_lock(minutes):
    """Plasma's own lock; None brings back how it was"""
    if minutes is None:
        try:
            was = json.load(open(LOCK))
        except (OSError, ValueError):
            return
        os.remove(LOCK)
    else:
        if not os.path.exists(LOCK):
            os.makedirs(os.path.dirname(LOCK), exist_ok=True)
            json.dump({k: lock_value(k) for k in ("Autolock", "Timeout")}, open(LOCK, "w"))
        was = {"Autolock": "true" if minutes else "false", **({"Timeout": str(int(minutes))} if minutes else {})}
    for k, v in was.items():
        subprocess.run(["kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", k, *([v] if v else ["--delete", ""])], check=True)
    subprocess.run(["busctl", "--user", "--timeout=5", "call", "org.kde.screensaver", "/ScreenSaver", "org.kde.screensaver", "configure"], capture_output=True)


def put(e, o, v):
    if "file" in o:
        if e["id"] == "saver" and is_on(e, rc()):
            screen_lock(v)
    else:
        write(group(e), o["key"], v)


def write(group, key, value):
    kind = ["--type", "bool"] if isinstance(value, bool) else []
    subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", group, *kind, "--key", key, str(value).lower() if kind else str(value)], check=True)


def erase(group, key):
    subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", group, "--key", key, "--delete", ""], stderr=subprocess.DEVNULL)


def true(v):
    return str(v).lower() in ("true", "1", "yes", "on")


def plugins(e):
    return [e["plugin"], e["instead"]] if "instead" in e else [e["plugin"]]


def group(e):
    return "Effect-" + e.get("config", e["plugin"])


def ready(e):  # ours have to be compiled for this KWin; KWin's own are always there
    return not e["plugin"].startswith("koroui_") or e["id"] == "dodge" or os.path.exists(PLUGINS + e["plugin"] + ".so")


def is_on(e, have):
    on = any(true(have.get(("[Plugins]", n + "Enabled"), e.get("standard", False))) for n in plugins(e))
    return on and ("flag" not in e or true(have.get(("[%s]" % group(e), e["flag"]), e["flag"] in ("Water", "Fire"))))


def value(o, text):
    if o["type"] == "bool":
        return true(text)
    if o["type"] == "number":
        n = min(o["max"], max(o["min"], float(text)))
        return int(n) if n == int(n) else n
    for c in o["choices"]:
        if str(c["value"]) == str(text):
            return c["value"]
    raise ValueError("%s: one of %s" % (o["key"], ", ".join(str(c["value"]) for c in o["choices"])))


def options(e, have):
    found = {}
    for o in e.get("options", []):
        if "file" in o:  # as chosen; Plasma's own settings may have changed it since
            on = os.path.exists(LOCK) and is_on(e, have)
            if on and lock_value("Autolock") == "false":
                found[o["key"]] = 0
            else:
                t = lock_value("Timeout") if on else ""
                found[o["key"]] = int(t) if t.isdigit() else load()["options"].get(e["id"], {}).get(o["key"], o["default"])
            continue
        try:
            found[o["key"]] = value(o, have.get(("[%s]" % group(e), o["key"]), o["default"]))
        except ValueError:
            found[o["key"]] = o["default"]
    return found


def classes(e, have):
    """Of the effects of a class only one can be on: two ways to open a window would play at once"""
    return set(e.get("one", [])) | {c for k, c in e.get("oneif", {}).items() if options(e, have).get(k) != "none"}


def load():
    try:
        c = json.load(open(CHOICES))
        return {k: c.get(k, {}) for k in ("on", "options", "pushed")}
    except (OSError, ValueError, AttributeError):
        return {"on": {}, "options": {}, "pushed": {}}


def save(c):
    os.makedirs(os.path.dirname(CHOICES), exist_ok=True)
    with open(CHOICES + ".new", "w") as f:
        json.dump(c, f, indent=1)
    os.replace(CHOICES + ".new", CHOICES)


def switch(e, on):
    """Writes it into KWin's settings"""
    if "flag" in e:
        have = rc()
        flags = {x["flag"]: is_on(x, have) for x in EFFECTS.values() if x.get("flag")}
        flags[e["flag"]] = on
        for k, v in flags.items():
            write(group(e), k, v)
        if e["id"] == "saver":
            screen_lock(load()["options"].get("saver", {}).get("Lock", next(o["default"] for o in e["options"] if o["key"] == "Lock")) if on else None)
        on = any(flags.values())
    if "instead" in e:  # the simpler one stands in where ours is not compiled
        write("Plugins", e["instead"] + "Enabled", on and (e.get("both", False) or not ready(e)))
        on = on and (e.get("both", False) or ready(e))
    write("Plugins", e["plugin"] + "Enabled", on)
    if e["id"] == "wobbly":  # Spotlight and the start menu switch this one too: tools/wobbly.sh
        os.makedirs(os.path.dirname(CHOICES), exist_ok=True)
        open(os.path.dirname(CHOICES) + "/wobbly", "w").write("on\n" if on else "off\n")
        if on:
            for k, v in dict(Settings="Custom", MoveFactor=10, MoveWobble=True).items():
                write(group(e), k, v)
            have = rc()
            for o in e["options"]:
                if ("[%s]" % group(e), o["key"]) not in have:
                    write(group(e), o["key"], o["default"])


def make_room(e, c):
    """Switches off what cannot be on next to it, and keeps note"""
    have = rc()
    mine = classes(e, have)
    for o in EFFECTS.values():
        if o is not e and is_on(o, have) and mine & classes(o, have):
            switch(o, False)
            c["on"].pop(o["id"], None)
            c["pushed"].setdefault(e["id"], [])
            if o["id"] not in c["pushed"][e["id"]]:
                c["pushed"][e["id"]].append(o["id"])


def holds(e, have):
    """What it wants from the mouse: the keys that are held, and the buttons"""
    if "holds" in e:
        return [(None, frozenset(e["holds"][0].split("+")), set(e["holds"][1]))]
    now = options(e, have) if any("buttons" in o for o in e.get("options", [])) else {}
    return [(o, frozenset(now[o["key"]].split("+")), set(o["buttons"])) for o in e.get("options", []) if "buttons" in o and now[o["key"]] != "none"]


def clash(e, keys, buttons, have):
    """Which other effect that is on listens to the same?"""
    for o in EFFECTS.values():
        if o is not e and is_on(o, have):
            for option, k, b in holds(o, have):
                # Moving the mouse with the keys held is part of dragging with them
                if k == keys and (b & buttons or "move" in b | buttons):
                    return o, option
    return None, None


def settle(e, c):
    """Two effects on the same keys and the same button: one of them gets others"""
    have = rc()
    for option, keys, buttons in holds(e, have):
        other, theirs = clash(e, keys, buttons, have)
        if not other:
            continue
        who, o = (e, option) if option else (other, theirs)
        if not o:
            continue
        for one in o["choices"]:
            k = frozenset(str(one["value"]).split("+"))
            if one["value"] != "none" and k != keys and not clash(who, k, set(o["buttons"]), have)[0]:
                c["options"].setdefault(who["id"], {})[o["key"]] = one["value"]
                write(group(who), o["key"], one["value"])
                live(who["plugin"])
                print("%s now uses %s: %s has the same keys." % (who["name"], one["value"], (other if who is e else e)["name"]))
                break


# ---- Keys. KDE keeps them, and the running KWin hears of a change at once
MODS = {"SHIFT": 0x02000000, "CTRL": 0x04000000, "ALT": 0x08000000, "META": 0x10000000}
NAMES = {"Space": 0x20, "Esc": 0x01000000, "Tab": 0x01000001, "Backtab": 0x01000002, "Backspace": 0x01000003, "Return": 0x01000004, "Enter": 0x01000005, "Ins": 0x01000006, "Del": 0x01000007, "Pause": 0x01000008, "Print": 0x01000009, "Home": 0x01000010, "End": 0x01000011, "Left": 0x01000012, "Up": 0x01000013, "Right": 0x01000014, "Down": 0x01000015, "PgUp": 0x01000016, "PgDown": 0x01000017, "ScrollLock": 0x01000026, "Menu": 0x01000055, **{"F%d" % n: 0x0100002F + n for n in range(1, 36)}}


def code(text):
    if not text or text.lower() == "none":
        return 0
    if text.isdigit() and len(text) > 1:
        return int(text)
    parts = text[:-1].rstrip("+").split("+") + ["+"] if text.endswith("+") else text.split("+")
    n = 0
    for p in parts[:-1]:
        if p.strip().upper() not in MODS:
            sys.exit("%s? Write keys like Meta+Alt+R." % p)
        n |= MODS[p.strip().upper()]
    last = parts[-1].strip()
    names = {k.lower(): v for k, v in NAMES.items()}
    if last.lower() in names:
        return n | names[last.lower()]
    if len(last) == 1:
        return n | ord(last.upper())
    sys.exit("%s? Write keys like Meta+Alt+R." % last)


def spelled(n):
    if not n:
        return ""
    base = n & ~0x7E000000
    name = next((k for k, v in NAMES.items() if v == base), chr(base) if 0x20 < base < 0x110000 else "0x%x" % base)
    return "+".join([m.capitalize() for m in ("META", "CTRL", "ALT", "SHIFT") if n & MODS[m]] + [name])


def accel(method, signature, *args):
    r = subprocess.run(["busctl", "--user", "--timeout=5", "--json=short", "call", "org.kde.kglobalaccel", "/kglobalaccel", "org.kde.KGlobalAccel", method, signature, *map(str, args)], capture_output=True, text=True)
    try:
        return json.loads(r.stdout)["data"][0]
    except (ValueError, LookupError):
        return None


def action(k):
    return ["4", "kwin", k["id"], "KWin", "KoroUITalgias: " + k["name"]]


def key_now(k):
    """The first keys of the action. The file knows them also while the effect is off, but it is written a little later"""
    live = accel("shortcutKeys", "as", *action(k))
    if live:
        return spelled(live[0][0][0])
    try:
        for line in open(CONFIG + "/kglobalshortcutsrc", encoding="utf-8"):
            if line.startswith(k["id"] + "="):
                first = line.split("=", 1)[1].split(",")[0].split("\\t")[0].strip()
                return "" if first == "none" else first
    except OSError:
        pass
    return k["default"]


def set_key(e, k, n):
    if n:
        for o in EFFECTS.values():  # also those that are off now and may come back
            for other in o.get("keys", []):
                if other["id"] != k["id"] and code(key_now(other)) == n:
                    sys.exit("%s is taken by “%s” of %s. Choose others." % (spelled(n), other["name"], o["name"]))
        used = accel("globalShortcutsByKey", "(ai)(i)", 4, n, 0, 0, 0, 0) or []
        # Every answer: action, its name, component, its name, context ...
        for u in used:
            if k["id"] not in u[:2]:
                sys.exit("%s is taken by “%s” (%s). Choose others." % (spelled(n), u[1] or u[0], u[3] or u[2]))
        if n & 0x7E000000 in (0, MODS["SHIFT"]) and not 0x01000030 <= n & ~0x7E000000 <= 0x01000052:
            sys.exit("%s alone is needed for writing. Add Meta, Ctrl or Alt." % spelled(n))
    if accel("doRegister", "as", *action(k)) is None and not subprocess.run(["busctl", "--user", "--timeout=5", "status", "org.kde.kglobalaccel"], capture_output=True).returncode == 0:
        sys.exit("The shortcut service of Plasma does not answer.")
    accel("setForeignShortcutKeys", "asa(ai)", *action(k), *([1, 4, n, 0, 0, 0] if n else [0]))


def give_back(e, c):
    """The ones that had to go for it, if nothing else has taken their place"""
    left = []
    for name in c["pushed"].pop(e["id"], []):
        have, o = rc(), EFFECTS.get(name)
        if not o:
            continue
        taken = set().union(*(classes(x, have) for x in EFFECTS.values() if x is not o and is_on(x, have)), set())
        if classes(o, have) & taken:
            left.append(name)
        else:
            switch(o, True)
    if left and is_on(e, rc()):
        c["pushed"][e["id"]] = left


def live(*again):
    """The running KWin follows its settings"""
    have, loaded = rc(), listed("loadedEffects")
    want = {}
    for e in EFFECTS.values():
        for n in plugins(e):
            want[n] = true(have.get(("[Plugins]", n + "Enabled"), e.get("standard", False)))
    # KWin looks for effects only when it starts. Until the next login the simpler ones stand in for those it does not know
    known, cube = listed("listOfEffects"), EFFECTS["cube"]
    if known and want[cube["plugin"]] and cube["plugin"] not in known:
        want[cube["instead"] if cube["instead"] in known else "slide"] = True
    for n, on in want.items():
        if on and n not in loaded:
            kwin("loadEffect", n)
        elif not on and n in loaded:
            kwin("unloadEffect", n)
        elif on and n in again:
            kwin("reconfigureEffect", n)
    loaded = listed("loadedEffects")
    for e in EFFECTS.values():
        if e.get("both") and e["plugin"] in loaded and e["instead"] in loaded:
            kwin("unloadEffect", e["instead"])


def state():
    have, known, loaded = rc(), listed("listOfEffects"), listed("loadedEffects")
    strength = have.get(("[Effect-blur]", "BlurStrength"), "15")
    blur = int(strength) if strength.isdigit() and true(have.get(("[Plugins]", "blurEnabled"), True)) else 0
    out = {}
    for e in EFFECTS.values():
        # KWin looks for effects only when it starts
        there = "missing" if not ready(e) else "login" if known and e["plugin"] not in known else "yes"
        out[e["id"]] = {"on": is_on(e, have), "there": there, "options": options(e, have), "keys": {k["id"]: key_now(k) for k in e.get("keys", [])}, "running": e["plugin"] in loaded or e.get("instead") in loaded}
    return {"blur": blur, "effects": out, "groups": CATALOGUE}


def saver(new=None):
    """Plasma's Screen Locking page has its own field for the lock, so here the lock follows that page"""
    e, c = EFFECTS["saver"], load()
    if new is not None:
        on = bool(new.pop("on", is_on(e, rc())))
        chosen = {o["key"]: value(o, new[o["key"]]) for o in e["options"] if "file" not in o and o["key"] in new}
        if on and not os.path.exists(LOCK):
            os.makedirs(os.path.dirname(LOCK), exist_ok=True)
            json.dump({k: lock_value(k) for k in ("Autolock", "Timeout")}, open(LOCK, "w"))
        elif not on and os.path.exists(LOCK):
            os.remove(LOCK)
        t = lock_value("Timeout")
        c["options"].setdefault("saver", {}).update(chosen, Lock=0 if lock_value("Autolock") == "false" else int(t) if t.isdigit() else 5)
        c["on"]["saver"] = on
        save(c)
        for k, v in chosen.items():
            write(group(e), k, v)
        switch(e, on)
        live(e["plugin"])
    have, known = rc(), listed("listOfEffects")
    there = "missing" if not ready(e) else "login" if known and e["plugin"] not in known else "yes"
    return {"on": is_on(e, have), "standard": e.get("default", False), "there": there, "name": e["name"], "about": e["about"], "use": e.get("use", ""), "chosen": {k: v for k, v in options(e, have).items() if k != "Lock"}, "options": [o for o in e["options"] if "file" not in o]}


def sample(kind, seconds):
    return subprocess.Popen(["qml6", "--apptype", "widget", HERE + "/Sample.qml", "--", kind, str(seconds)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def attempt(e, part):
    if not ready(e):
        sys.exit("%s is not compiled for this KWin yet. Run: koroui system" % e["name"])
    known = listed("listOfEffects")
    if known and e["plugin"] not in known:
        sys.exit("%s is new: it can be used after your next login." % e["name"])
    before = listed("loadedEffects")
    apart = [o["plugin"] for o in EFFECTS.values() if o is not e and o["plugin"] in before and set(e.get("one", [])) & set(o.get("one", []))]
    apart += [o["instead"] for o in EFFECTS.values() if o.get("instead") in before and set(e.get("one", [])) & set(o.get("one", []))]
    if e["id"] == "animations":
        apart += [n for n in ("magiclamp", "squash") if n in before]
    windows = []
    try:
        for n in apart:
            kwin("unloadEffect", n)
        if e["plugin"] not in before:
            kwin("loadEffect", e["plugin"])
        test = e.get("test")
        if e["id"] == "animations":
            for kind in ([part.lower()] if part in ("Open", "Close", "Minimize") else ["open", "minimize"]):
                windows.append(sample("minimize" if kind == "minimize" else "open", 2))
                windows[-1].wait(timeout=12)
                time.sleep(1.6)
        elif test in ("open", "minimize", "dialog"):
            windows.append(sample(test, 2))
            windows[-1].wait(timeout=12)
            time.sleep(1.2)
        elif test == "desktop":
            call = ["busctl", "--user", "--timeout=5", "call", "org.kde.KWin", "/KWin", "org.kde.KWin"]
            for way in ("nextDesktop", "previousDesktop"):
                subprocess.run([*call, way], capture_output=True)
                time.sleep(1.2)
        else:
            if test:
                windows += [sample("stay", 9) for _ in range(2 if test == "windows" else 1)]
                time.sleep(1.8)
            kwin("debug", e["plugin"], ("try " + (e["id"] if "flag" in e else "") + (" " + part if e["id"] == "saver" and part.isdigit() else "")).strip())
            time.sleep({"cube": 7, "expo": 4, "group": 6, "switcher": 5}.get(e["id"], 6.5 if "flag" in e else 5) + (4 if e["id"] == "saver" else 0))
    finally:
        for w in windows:
            if w.poll() is None:
                w.terminate()
        time.sleep(0.8)
        if e["plugin"] not in before:
            kwin("unloadEffect", e["plugin"])
        for n in apart:
            kwin("loadEffect", n)


def main(a):
    if a in ([], ["list"]):
        s = state()["effects"]
        for e in EFFECTS.values():
            print("%s %-13s %s%s" % ("*" if s[e["id"]]["on"] else " ", e["id"], e["name"], {"yes": "", "login": " (after your next login)", "missing": " (not compiled yet: koroui system)"}[s[e["id"]]["there"]]))
        return 0
    if a == ["state"]:
        print(json.dumps(state()))
        return 0
    if a == ["apply"] or a == ["write"]:
        c = load()
        if a == ["write"]:  # a skin has just set its own way to minimize
            c["pushed"] = {k: [n for n in v if n in EFFECTS and "minimize" not in EFFECTS[n].get("one", [])] for k, v in c["pushed"].items()}
        for name, chosen in c["options"].items():
            for k, v in chosen.items():
                o = next((o for o in EFFECTS.get(name, {}).get("options", []) if o["key"] == k), None)
                if o and "file" not in o:
                    write(group(EFFECTS[name]), k, v)
        for name, on in list(c["on"].items()):
            if name in EFFECTS and not on:
                switch(EFFECTS[name], False)
        for name, on in list(c["on"].items()):
            if name in EFFECTS and on:
                switch(EFFECTS[name], True)
                make_room(EFFECTS[name], c)
        for e in EFFECTS.values():  # on until somebody says no
            if e.get("default") and "flag" in e and e["id"] not in c["on"]:
                switch(e, True)
        # The cube both skins come with
        have = rc()
        if is_on(EFFECTS["cube"], have) and "cube" not in c["on"]:
            switch(EFFECTS["cube"], True)
        save(c)
        if a == ["apply"]:
            live(*{EFFECTS[n]["plugin"] for n in c["options"] if n in EFFECTS})
        return 0
    if a[0] == "saver" and len(a) <= 2:
        try:
            print(json.dumps(saver(json.loads(a[1]) if len(a) == 2 else None)))
        except (ValueError, AttributeError) as wrong:
            sys.exit("This is not a choice for the screen saver: %s" % wrong)
        return 0
    if a == ["forget"]:  # for plain Plasma. The choices themselves stay
        c = load()
        screen_lock(None)
        for e in EFFECTS.values():
            ours = e["plugin"].startswith("koroui_")
            if ours or e["id"] in c["on"] or any(e["id"] in p for p in c["pushed"].values()):
                for n in plugins(e):
                    erase("Plugins", n + "Enabled")
                if ours or e["id"] in c["options"]:
                    for k in [o["key"] for o in e.get("options", []) if "file" not in o] + ([e["flag"]] if "flag" in e else []):
                        erase(group(e), k)
        return 0
    if len(a) < 2 or a[1] not in EFFECTS:
        print(__doc__.strip() if len(a) < 2 else "There is no effect called %s. See: koroui fx list" % a[1])
        return 1
    e = EFFECTS[a[1]]
    if a[0] == "try":
        os.makedirs(os.path.dirname(CHOICES), exist_ok=True)
        with open(os.path.dirname(CHOICES) + "/.try", "w") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except OSError:
                return 0  # one at a time
            attempt(e, a[2] if len(a) > 2 else "")
        return 0
    c = load()
    if a[0] in ("on", "off") and len(a) == 2:
        if e["id"] != "wobbly":  # has its own file, see switch()
            c["on"][e["id"]] = a[0] == "on"
        switch(e, a[0] == "on")
        if a[0] == "on":
            make_room(e, c)
            settle(e, c)
        else:
            give_back(e, c)
    elif a[0] == "set" and len(a) == 4:
        o = next((o for o in e.get("options", []) if o["key"] == a[2]), None) or sys.exit("%s has: %s" % (e["name"], ", ".join(o["key"] for o in e.get("options", []))))
        try:
            v = value(o, a[3])
        except ValueError as wrong:
            sys.exit(str(wrong))
        if "buttons" in o and v != "none" and is_on(e, rc()):
            other, _ = clash(e, frozenset(v.split("+")), set(o["buttons"]), rc())
            if other:
                sys.exit("%s already uses %s. Choose others, or change them there first." % (other["name"], v))
        c["options"].setdefault(e["id"], {})[o["key"]] = v
        put(e, o, v)
    elif a[0] == "reset" and len(a) == 2:
        c["options"].pop(e["id"], None)
        for o in e.get("options", []):
            if "file" in o:
                put(e, o, o["default"])
            elif e["id"] in ("wobbly", "magiclamp"):
                write(group(e), o["key"], o["default"])
            else:
                erase(group(e), o["key"])
        for k in e.get("keys", []):
            if code(key_now(k)) != code(k["default"]):
                set_key(e, k, code(k["default"]))
        if is_on(e, rc()):
            settle(e, c)
    elif a[0] == "key" and len(a) == 2:
        for k in e.get("keys", []):
            print("%-20s %-22s %s" % (k["id"], k["name"], key_now(k) or "none"))
        return 0
    elif a[0] == "key" and len(a) == 4:
        k = next((k for k in e.get("keys", []) if a[2].lower() in (k["id"].lower(), k["name"].lower())), None) or sys.exit("%s has: %s" % (e["name"], ", ".join(k["id"] for k in e.get("keys", [])) or "no keys"))
        set_key(e, k, code(a[3]))
        return 0
    else:
        print(__doc__.strip())
        return 1
    if a[0] in ("set", "reset") and "oneif" in e and is_on(e, rc()):
        give_back(e, c)
        make_room(e, c)
    save(c)
    live(e["plugin"], e.get("instead", ""))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
