#!/usr/bin/env python3
"""Digital rain, in the size of its pane.   rain.py [--until-key]
Stands still while no window shows it, so a session left in the background costs nothing."""
import os, random, select, shutil, subprocess, sys, termios, time, tty

KATAKANA = "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ0123456789:=*+<>"
PLAIN = "0123456789ABCDEFXZ:=*+<>|/\\\\[]{}#$%&"  # without a font that has the Japanese ones
SHADES = ["\x1b[1;38;2;220;255;230m", "\x1b[0;38;2;120;255;150m", "\x1b[0;38;2;0;235;65m", "\x1b[0;38;2;0;170;48m", "\x1b[0;38;2;0;105;32m", "\x1b[0;38;2;0;58;20m"]


def watched():
    if not os.environ.get("TMUX"):
        return True
    try:
        # Of its own pane: this window is in front in a session that some terminal shows
        ask = lambda *a: subprocess.run(["tmux", *a], capture_output=True, text=True, timeout=3).stdout.strip()
        session, active = (ask("display", "-p", "-t", os.environ.get("TMUX_PANE", ""), "#{session_id} #{window_active}").split() + ["", ""])[:2]
        if active == "0":
            return False
        clients = ask("list-clients", "-t", session, "-F", "#{client_termname} #{client_flags}").splitlines()
        # Yakuake keeps its session while it is rolled up, but then it has no focus
        return any(c.startswith("alacritty") or "focused" in c for c in clients)
    except (OSError, subprocess.TimeoutExpired):
        return True


def signs():
    try:
        return KATAKANA if subprocess.run(["fc-list", ":charset=ff71", "family"], capture_output=True, timeout=5).stdout.strip() else PLAIN
    except (OSError, subprocess.TimeoutExpired):
        return PLAIN


def main():
    rain = signs()
    until_key = "--until-key" in sys.argv
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    w = h = 0
    drops, looked, seen = [], 0.0, True
    write = sys.stdout.write
    try:
        tty.setcbreak(fd)
        write("\x1b[?25l")
        while True:
            if not until_key and time.monotonic() - looked > 3:
                looked, seen = time.monotonic(), watched()
            if not seen:
                time.sleep(1.5)
                continue
            size = shutil.get_terminal_size()
            if (size.columns, size.lines) != (w, h):
                w, h = size.columns, size.lines
                write("\x1b[0m\x1b[2J")
                # column, place of its head, speed in lines per picture, length
                drops = [[x, random.uniform(-h, h), random.uniform(.25, .9), random.randint(4, max(5, h))] for x in range(0, w)]
            for d in drops:
                x, before = d[0], int(d[1])
                d[1] += d[2]
                head = int(d[1])
                for y in range(before + 1, head + 1):
                    # The head, and behind it each shade further up; what is passed keeps its sign now and then
                    for i, shade in enumerate(SHADES):
                        at = y - (i if i < 2 else 1 + (i - 1) * d[3] // len(SHADES))
                        if 0 <= at < h:
                            write("\x1b[%d;%dH%s%s" % (at + 1, x + 1, shade, random.choice(rain)))
                    if 0 <= y - d[3] < h:
                        write("\x1b[%d;%dH " % (y - d[3] + 1, x + 1))
                if head - d[3] > h:
                    d[1:] = [random.uniform(-h, 0), random.uniform(.25, .9), random.randint(4, max(5, h))]
            sys.stdout.flush()
            if select.select([fd], [], [], .08)[0]:
                os.read(fd, 64)
                if until_key:
                    break
    except (KeyboardInterrupt, BrokenPipeError):
        pass
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        try:
            write("\x1b[0m\x1b[?25h\x1b[2J\x1b[H")
            sys.stdout.flush()
        except OSError:
            pass


if __name__ == "__main__":
    main()
