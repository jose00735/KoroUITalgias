"""Alert sounds in the manner of the old Mac ones. Made here from sine waves and noise, so nothing of Apple's is in them."""
import array, math, os, random, shutil, wave

RATE = 44100


def tone(out, start, freq, length, vol, partials=((1, 1),), decay=5.0, attack=.004, bend=0.0):
    """Adds one struck note. partials: (multiple of freq, loudness); the higher ones die away sooner"""
    n0, n = int(start * RATE), int(length * RATE)
    for mult, loud in partials:
        phase, step = 0.0, 2 * math.pi * freq * mult / RATE
        if freq * mult > 16000:
            continue
        fall = math.exp(-decay * (.6 + .4 * mult) / length / RATE)
        level = vol * loud
        for i in range(n):
            phase += step * (1 + bend * i / n)
            level *= fall
            t = i / RATE
            edge = min(1.0, t / attack, (n - i) / 400)
            out[n0 + i] += math.sin(phase) * level * edge


def noise(out, start, length, vol, smooth, decay=6.0, seed=1):
    """A puff of noise. smooth: 0 bright to 1 dull"""
    r, last, n0, n = random.Random(seed), 0.0, int(start * RATE), int(length * RATE)
    for i in range(n):
        last = last * smooth + r.uniform(-1, 1) * (1 - smooth)
        out[n0 + i] += last * vol * math.exp(-decay * i / n) * min(1, i / 60, (n - i) / 400)


GLASS = ((1, 1), (2.76, .5), (5.4, .22), (8.9, .08))
MARIMBA = ((1, 1), (3.93, .22), (9.2, .05))
WARM = ((1, 1), (2, .45), (3, .28), (4, .14), (5, .08), (6, .05))
HOLLOW = ((1, 1), (3, .25), (5, .1))


def glass(o): tone(o, 0, 1046, 1.3, .5, GLASS, 6)
def ping(o): tone(o, 0, 1568, .7, .45, GLASS, 7)
def pop(o): tone(o, 0, 420, .09, .8, ((1, 1), (2, .2)), 4, .002, .9)
def tink(o): tone(o, 0, 2350, .16, .4, ((1, 1), (2.3, .4)), 6, .001)
def basso(o): tone(o, 0, 98, .6, .6, WARM, 5, .006); tone(o, 0, 103.8, .6, .4, WARM, 5, .006)
def funk(o): tone(o, 0, 233, .2, .6, HOLLOW, 5); tone(o, .13, 175, .4, .6, HOLLOW, 5)
def pluck(o): tone(o, 0, 587, .5, .5, WARM, 8, .002); tone(o, .09, 880, .7, .45, WARM, 8, .002)
def submarine(o): tone(o, 0, 520, 1.2, .5, ((1, 1), (2, .1)), 4, .02); tone(o, .28, 520, .9, .16, ((1, 1),), 4, .02)
def hero(o):
    for i, f in enumerate((523, 659, 784)):
        tone(o, .1 * i, f, 1.0, .33, MARIMBA + ((2, .25),), 5)
def tri(o):
    for i, f in enumerate((1175, 1480, 1760)):
        tone(o, .11 * i, f, .5, .33, MARIMBA, 6)
def up(o): tone(o, 0, 440, .16, .45, MARIMBA, 4); tone(o, .11, 660, .45, .45, MARIMBA, 6)
def down(o): tone(o, 0, 660, .16, .45, MARIMBA, 4); tone(o, .11, 440, .45, .45, MARIMBA, 6)
def chime(o):
    for f, v in ((65.4, .30), (130.8, .26), (196, .2), (261.6, .2), (329.6, .15), (392, .13), (523.3, .1)):
        tone(o, 0, f, 3.4, v, WARM, 4, .012)
def farewell(o):
    for i, f in enumerate((392, 329.6, 261.6)):
        tone(o, .16 * i, f, 1.3, .28, WARM, 5, .01)
def shutter(o): noise(o, 0, .035, .9, .2, 5, 3); noise(o, .075, .06, .8, .45, 5, 4)
def crumple(o):
    r = random.Random(7)
    t = 0.0
    while t < .62:
        noise(o, t, .03 + r.random() * .06, .25 + .5 * r.random() * (1 - t), .25 + .45 * r.random(), 5, int(t * 1e4) + 9)
        t += .018 + r.random() * .035
def ring(o):
    for i in range(2):
        for j, f in enumerate((784, 988, 1175, 988)):
            tone(o, .85 * i + .13 * j, f, .4, .33, MARIMBA, 5)


SOUNDS = {
    glass: "message bell-window-system dialog-information completion-success complete-download message-attention outcome-success",
    ping: "message-contact-in message-highlight battery-full", pop: "audio-volume-change button-pressed", tink: "bell completion-partial",
    basso: "dialog-error dialog-error-serious dialog-error-critical outcome-failure completion-fail", funk: "dialog-warning dialog-warning-auth battery-caution", pluck: "dialog-question message-new-email",
    submarine: "message-contact-out battery-low", hero: "complete-media-burn theme-demo", tri: "message-new-instant message-sent-instant",
    up: "device-added power-plug service-login", down: "device-removed power-unplug service-logout", chime: "desktop-login", farewell: "desktop-logout",
    shutter: "screen-capture camera-shutter", crumple: "trash-empty", ring: "phone-incoming-call alarm-clock-elapsed phone-outgoing-calling",
}


def build(out, name):
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out + "/stereo")
    for make, names in SOUNDS.items():
        o = [0.0] * int(RATE * 4)
        make(o)
        end = max((i for i in range(0, len(o), 50) if abs(o[i]) > .0008), default=0) + 200
        o = o[:end]
        top = max(map(abs, o))
        gain = min(1.0, .7 / top) * 32767
        names = names.split()
        with wave.open("%s/stereo/%s.wav" % (out, names[0]), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(array.array("h", (int(x * gain) for x in o)).tobytes())
        for n in names[1:]:
            os.symlink(names[0] + ".wav", "%s/stereo/%s.wav" % (out, n))
    with open(out + "/index.theme", "w") as f:
        f.write("[Sound Theme]\nName=%s\nComment=Short, friendly sounds\nInherits=ocean,freedesktop\nDirectories=stereo\n\n[stereo]\nOutputProfile=stereo\n" % name)
