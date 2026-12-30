#!/usr/bin/env python3
"""The UPLINK panel: network traffic, processor cores and the connections of this computer. All of it is real, read from
/proc and "ss"; nothing is sent anywhere, also no look-up of names."""
import os, re, shutil, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))
from rain import watched

HI, MID, LOW, OFF = "\x1b[1;92m", "\x1b[0;32m", "\x1b[0;38;2;0;120;40m", "\x1b[0m"
BARS = " ▁▂▃▄▅▆▇█"


def traffic():
    down = up = 0
    for line in open("/proc/net/dev").readlines()[2:]:
        name, rest = line.split(":", 1)
        # Real devices only, or a container's traffic would count twice
        if os.path.exists("/sys/class/net/%s/device" % name.strip()):
            n = rest.split()
            down, up = down + int(n[0]), up + int(n[8])
    return down, up


def cores():
    found = []
    for line in open("/proc/stat"):
        if re.match(r"cpu\d", line):
            n = [int(x) for x in line.split()[1:9]]
            found.append((sum(n), n[3] + n[4]))
    return found


def connections():
    try:
        out = subprocess.run(["ss", "-Htunp", "state", "established"], capture_output=True, text=True, timeout=3).stdout
    except (OSError, subprocess.TimeoutExpired):
        return []
    seen = []
    for line in out.splitlines():
        n = line.split(None, 5)
        if len(n) < 5 or n[4].startswith(("127.", "[::1]", "[::ffff:127.")):
            continue
        who = re.search(r'"([^"]+)"', n[5]) if len(n) > 5 else None
        entry = (n[0].upper(), n[4].replace("[::ffff:", "").replace("]", ""), who.group(1) if who else "system")
        if entry not in seen:
            seen.append(entry)
    return seen


def human(n):
    for unit in ("B", "K", "M", "G"):
        if n < 1000 or unit == "G":
            return ("%d%s" if unit == "B" else "%.1f%s") % (n, unit) + "/s"
        n /= 1024


def graph(values, width):
    values = values[-width:]
    top = max(max(values, default=0), 1)
    return "".join(BARS[min(8, -(-int(v * 8) // int(top)))] for v in values).rjust(width, "·")


def main():
    old, then, busy = traffic(), time.monotonic(), cores()
    downs, ups, count = [], [], 0
    print("\x1b[?25l\x1b[2J", end="")
    while True:
        time.sleep(1)
        if count % 3 == 0 and not watched():
            time.sleep(1.5)
            continue
        count += 1
        size = shutil.get_terminal_size()
        w, h = size.columns, size.lines
        now, t, cpu = traffic(), time.monotonic(), cores()
        span = t - then
        downs, ups = (downs + [max(0, now[0] - old[0]) / span])[-300:], (ups + [max(0, now[1] - old[1]) / span])[-300:]
        load = [1 - (b[1] - a[1]) / max(1, b[0] - a[0]) for a, b in zip(busy, cpu)]
        old, then, busy = now, t, cpu
        g = max(5, w - 18)
        lines = [
            "%sDOWN%s %9s %s%s" % (HI, MID, human(downs[-1]), HI, graph(downs, g)),
            "%sUP  %s %9s %s%s" % (HI, MID, human(ups[-1]), MID, graph(ups, g)),
            "%sCORE%s %8d%% %s%s" % (HI, MID, 100 * sum(load) / max(1, len(load)), HI, "".join(BARS[min(8, max(0, round(x * 8)))].replace(" ", "·") for x in load)[:g]),
        ]
        if h > 5:
            links = connections()
            lines.append("%s── %d ACTIVE LINKS %s" % (LOW, len(links), "─" * max(0, w - 21)))
            room, far = h - len(lines), max(10, w - 21)
            # More than fit: they pass by
            first = count // 2 % len(links) if len(links) > room else 0
            for proto, far_end, who in (links[first:] + links[:first])[:room]:
                far_end = far_end if len(far_end) <= far else far_end[:far - 1] + "…"
                lines.append("%s%-4s%s%-*s %s%s" % (LOW, proto, MID, far, far_end, HI, who[:14]))
        sys.stdout.write("\x1b[H" + "\r\n".join(line + OFF + "\x1b[K" for line in lines[:h]) + "\x1b[J")
        sys.stdout.flush()


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        print("\x1b[?25h")
