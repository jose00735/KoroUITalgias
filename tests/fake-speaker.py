#!/usr/bin/env python3
"""A pretend MX-T50 on a unix socket, for tests: fake-speaker.py SOCKET [LOG]. Uses the speaker's own odd checksum."""
import os, socket, sys, time
path = sys.argv[1]; log = open(sys.argv[2], "w", buffering=1) if len(sys.argv) > 2 else sys.stdout
state = {"vol": 14, "bass": 1, "mute": 2, "light": 1}
if os.path.exists(path): os.unlink(path)
s = socket.socket(socket.AF_UNIX); s.bind(path); s.listen(1)
def frame(kind, seq, p):
    n = len(p); return bytes([0, 0xBB, kind, seq, n >> 8, n & 255]) + p + bytes([(kind + seq + n + sum(p[:-1])) & 255])
while True:
    c, _ = s.accept(); buf = b""; n = 0; out = 0
    def say(*p):
        global out
        out = (out + 1) % 256; c.sendall(b"\x07" * (out % 5 == 0) + frame(1, out, bytes(p)))  # now and then some rubbish in between
    while data := c.recv(256):
        buf += data
        while len(buf) >= 7:
            n = buf[4] << 8 | buf[5]
            if len(buf) < 7 + n: break
            f, buf = buf[:7 + n], buf[7 + n:]; p = f[6:-1]
            assert f[:2] == b"\0\xbb" and f[-1] == sum(f[2:-1]) & 255, f.hex()
            time.sleep(.012); c.sendall(bytes([0, 0xBB, 0, f[3], 0, 0, f[3]])); log.write(p.hex(" ") + "\n")
            if p[0] == 1: say(2, 0x10, 1, 0x35, 0x30, 5, 1, 2, 3, 4, 5, 1)
            elif p[0] == 0x42: 
                if p[1] == 1: say(0x41, 1, state["vol"]); say(0x41, 2, state["vol"])
                elif p[1] == 4: say(0x41, 4, state["bass"])
                elif p[1] == 7: say(0x41, 7, state["mute"])
            elif p[0] == 0x52 and p[1] == 3: say(0x51, 3, state["light"])
            elif p[0] == 0x50: state["light"] = p[2]
            elif p[0] == 0x40 and p[1] == 4: state["bass"] = p[3]; say(0x41, 4, p[3])
            elif p[0] == 0x70:
                if p[1] in (0x0F, 0x10): state["vol"] = max(0, min(50, state["vol"] + (1 if p[1] == 0x0F else -1))); say(0x41, 1, state["vol"]); say(0x41, 2, state["vol"])
                elif p[1] == 0x14: state["mute"] = 3 - state["mute"]; say(0x41, 7, state["mute"])
                elif p[1] == 1: c.close(); os.unlink(path); sys.exit()
