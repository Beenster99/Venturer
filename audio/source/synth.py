"""Synthesises the sounds that are built from numbers: every hydrophone contact, asdic, klaxon, sea.

    python3 synth.py <output folder>

Hydrophone loops hold a whole number of propeller turns, so they repeat without a seam. Each is
made at a few shaft speeds; the game picks the nearest and shifts its pitch the rest of the way.
"""
import os, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
SR = 32000
MANIFEST = {"turbine": (110, 170, 260, 400), "diesel": (110, 180, 290, 400), "motor_ship": (45, 70, 105, 150), "steam_recip": (50, 75, 110), "steam_escort": (110, 180, 290), "uboat": (120, 200, 320, 460), "cruiser": (90, 150, 230, 320), "electric": (60, 110, 190)}


def rng(name):
    return np.random.default_rng(sum(ord(c) * (i + 3) for i, c in enumerate(name)))


def noise(n, r, shape):
    """Noise that repeats perfectly every n samples. shape(f) is the amplitude at each frequency."""
    f = np.fft.rfftfreq(n, 1 / SR)
    x = np.fft.irfft(np.maximum(shape(np.maximum(f, 1.0)), 0) * np.exp(2j * np.pi * r.random(len(f))), n)
    return x / np.sqrt((x**2).mean())


def band(lo, hi, slope=2.0):
    return lambda f: 1 / np.sqrt((1 + (lo / f) ** (2 * slope)) * (1 + (f / hi) ** (2 * slope)))


def turns(n, count):
    return np.arange(n) / n * count  # shaft angle in whole turns


def beats(angle, blades, sharp, uneven, r):
    """Loudness pulse as each blade passes the hull, one blade always a little stronger."""
    strength = 1 - uneven * r.random(blades)
    strength[0] = 1
    phase = (angle * blades) % 1.0
    which = np.floor((angle % 1.0) * blades).astype(int) % blades
    pulse = np.exp(-sharp * phase) * (1 - np.exp(-60 * phase))
    return pulse * strength[which]


def tone(n, hertz, r, wobble=0.0015):
    """A steady tone rounded to fit the loop, with a slight waver."""
    cycles = max(1, round(hertz * n / SR))
    t = np.arange(n) / n
    return np.sin(2 * np.pi * (cycles * t + r.random()) + wobble * cycles / 3 * np.sin(2 * np.pi * (3 * t + r.random())))


def contact(kind, rpm):
    r = rng(kind + str(rpm))
    seconds = {"steam_recip": 12}.get(kind, 10)
    count = max(4, round(seconds * rpm / 60))
    n = int(count * 60 / rpm * SR)
    a, b = turns(n, count), turns(n, count + 1)  # two shafts never quite agree
    hz = rpm / 60
    if kind == "turbine":
        # A warship: fast, sharp, hissing screws in a rolling beat, with a singing gear whine.
        hiss = noise(n, r, band(900, 5200)) * (0.22 + 1.5 * beats(a, 3, 4.5, 0.35, r))
        hiss += noise(n, r, band(700, 4200)) * (0.22 + 1.3 * beats(b, 3, 4.5, 0.35, r))
        whine = sum(g * tone(n, hz * k, r) for k, g in ((170, 0.30), (171.5, 0.2), (340, 0.12), (92, 0.14)))
        x = hiss * 0.55 + whine * 0.75 + noise(n, r, band(90, 380)) * 0.22
    elif kind == "diesel":
        # A corvette or motor vessel: hard even hammering from the cylinders over quick screws.
        fire = np.zeros(n)
        cylinders = 7
        for angle, level in ((a, 1.0), (b, 0.4)):
            phase = (angle * cylinders) % 1.0
            which = np.floor((angle % 1.0) * cylinders).astype(int) % cylinders
            weight = 0.7 + 0.3 * r.random(cylinders)
            fire += level * np.exp(-9 * phase) * (1 - np.exp(-45 * phase)) * 1.6 * weight[which]
        knock = noise(n, r, band(120, 620, 3)) * fire * 1.5 + noise(n, r, band(1200, 2600, 3)) * fire**2 * 0.35
        hum = sum(g * tone(n, hz * cylinders * k, r) for k, g in ((1, 0.5), (2, 0.42), (3, 0.25), (4, 0.16)))
        swish = noise(n, r, band(700, 3000)) * (0.15 + 0.8 * beats(a, 3, 4, 0.3, r))
        x = knock * 0.8 + hum * 0.55 + swish * 0.35
    elif kind == "motor_ship":
        # A cargo motor ship: one big slow screw, four heavy blades, over a deep unhurried engine knock.
        thump = beats(a, 4, 3.6, 0.4, r)
        phase = (a * 6 + 0.5) % 1.0
        fire = np.exp(-13 * phase) * (1 - np.exp(-50 * phase))
        rumble = noise(n, r, band(60, 260, 2.5)) * (0.18 + 1.7 * thump)
        wash = noise(n, r, band(300, 1300)) * (0.12 + 0.6 * thump)
        knock = noise(n, r, band(330, 880, 3)) * fire * 1.5
        x = rumble + wash * 0.5 + knock + sum(g * tone(n, hz * 6 * k, r) for k, g in ((4, 0.16), (6, 0.2), (8, 0.1)))
    elif kind == "steam_recip":
        # A merchant: slow, heavy, lopsided thump-thump-thump-thump, with the engine's sigh between.
        thump = beats(a, 4, 5.0, 0.6, r)
        body = noise(n, r, band(70, 420, 2.5)) * (0.12 + 2.4 * thump)
        wash = noise(n, r, band(400, 1900)) * (0.10 + 0.75 * thump)
        stroke = (a * 2 + 0.3) % 1.0
        sigh = noise(n, r, band(900, 2400, 3)) * np.exp(-((stroke - 0.4) ** 2) / 0.02) * 0.34
        clank_at = (a + 0.55) % 1.0
        clank = np.exp(-clank_at * 60 / hz / 6) * (np.sin(2 * np.pi * 410 * clank_at / hz) + 0.6 * np.sin(2 * np.pi * 655 * clank_at / hz)) * 0.5
        x = body + wash * 0.6 + sigh + clank
    elif kind == "steam_escort":
        # A minesweeper: two quick piston engines, a dry even chuff-chuff over light screws.
        stroke = (a * 3) % 1.0
        other = (b * 3 + 0.5) % 1.0
        chuff = np.exp(-7 * stroke) * (1 - np.exp(-40 * stroke)) + 0.5 * np.exp(-7 * other) * (1 - np.exp(-40 * other))
        swish = noise(n, r, band(600, 2600)) * (0.12 + 0.7 * beats(a, 3, 4, 0.3, r))
        rod = noise(n, r, band(150, 420, 3)) * (0.15 + chuff)
        x = noise(n, r, band(650, 1700, 3)) * chuff * 1.1 + rod * 0.7 + swish * 0.4
    elif kind == "uboat":
        # A surfaced U-boat: a hard, dry, fast clatter with a high tick in it, and little screw noise.
        phase = (a * 3) % 1.0
        other = (b * 3 + 0.35) % 1.0
        fire = np.exp(-16 * phase) * (1 - np.exp(-70 * phase)) + 0.6 * np.exp(-16 * other) * (1 - np.exp(-70 * other))
        clatter = noise(n, r, band(900, 2300, 3)) * fire * 1.5 + noise(n, r, band(190, 480, 3)) * fire * 1.2
        ring = (tone(n, 1370, r) * 0.5 + tone(n, 820, r) * 0.5) * fire
        x = clatter + ring * 0.5 + noise(n, r, band(500, 2000)) * 0.09
    elif kind == "cruiser":
        # A big warship: three heavy shafts, a broad low roar that pulses slowly, and a deep double hum.
        c = turns(n, count - 1)
        pulse = beats(a, 3, 2.6, 0.25, r) + 0.8 * beats(b, 3, 2.6, 0.25, r) + 0.7 * beats(c, 3, 2.6, 0.25, r)
        roar = noise(n, r, band(160, 1500, 1.4)) * (0.35 + 0.75 * pulse)
        hum = sum(g * tone(n, hz * k, r) for k, g in ((60, 0.32), (60.7, 0.26), (120, 0.18)))
        x = roar + noise(n, r, band(55, 200)) * 0.5 + hum * 0.8 + noise(n, r, band(1500, 4500)) * 0.13 * (0.5 + pulse)
    elif kind == "electric":
        # A corvette creeping on her motors: almost nothing. A faint hum and a soft slow brush.
        brush = noise(n, r, band(500, 1700)) * (0.18 + 0.55 * beats(a, 3, 2.6, 0.25, r))
        hum = tone(n, 100, r, 0) * 0.3 + tone(n, 200, r, 0) * 0.42 + tone(n, 300, r, 0) * 0.12 + tone(n, hz * 60, r) * 0.16
        x = brush * 0.55 + hum * 0.5
    return x


def torpedo():
    r = rng("torpedo")
    n = SR * 6
    a = turns(n, 6 * 20)
    scream = sum(g * tone(n, f, r, 0.003) for f, g in ((640, 0.4), (644, 0.3), (1280, 0.36), (1926, 0.24), (2560, 0.12)))
    rush = noise(n, r, band(1200, 6500)) * (0.55 + 0.6 * beats(a, 4, 3, 0.1, r))
    return scream * 0.7 + rush * 0.7


def pump():
    r = rng("pump")
    n = SR * 8
    gurgle = noise(n, r, band(250, 900, 3)) * (0.6 + 0.4 * noise(n, r, band(1, 5, 3)).clip(-1, 1.5))
    whirr = sum(g * tone(n, f, r, 0.002) for f, g in ((290, 0.5), (580, 0.3), (870, 0.24), (1160, 0.1)))
    return gurgle * 0.5 + whirr * 0.6


def asdic(name, hertz, length, inside):
    """One searching pulse. In the headphones it is a clean ping; through the hull, a cold tick and ring."""
    r = rng(name)
    n = int(SR * (3.4 if not inside else 2.6))
    t = np.arange(n) / SR
    pulse = np.sin(2 * np.pi * hertz * t) * np.clip(t / 0.004, 0, 1) * np.where(t < length, 1, np.exp(-(t - length) * 26))
    x = pulse * (0.9 if not inside else 0.6)
    echo_env = np.exp(-t * 2.1) * np.clip((t - 0.05) / 0.12, 0, 1)
    around = np.random.default_rng(3).normal(size=n)
    around = sosfilt(butter(2, (hertz * 0.985, hertz * 1.015), "band", fs=SR, output="sos"), around)
    x += around / np.abs(around).max() * echo_env * 0.34
    if inside:
        for f, g, life in ((hertz * 1.51, 0.18, 9), (hertz * 0.62, 0.22, 6), (2870, 0.08, 14), (411, 0.16, 7)):
            x += g * np.sin(2 * np.pi * f * t + r.random()) * np.exp(-t * life) * np.clip(t / 0.002, 0, 1)
        x += sosfilt(butter(2, 1800, "high", fs=SR, output="sos"), r.normal(size=n)) * np.exp(-t * 160) * 0.35
    return x * np.clip((n / SR - t) / 0.4, 0, 1)


def room(seconds, seed):
    r = np.random.default_rng(seed)
    n = int(seconds * SR)
    t = np.arange(n) / SR
    x = r.normal(size=n) * np.exp(-6.9 * t / seconds)
    x = sosfilt(butter(1, (250, 5000), "band", fs=SR, output="sos"), x)
    return x / np.sqrt((x**2).sum())


def klaxon():
    """The diving alarm: two rasping blasts of a motor-driven klaxon in a steel room."""
    n = int(SR * 3.2)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for start, length in ((0.02, 0.95), (1.25, 1.25)):
        u = np.clip(t - start, 0, None)
        gate = (t >= start) * np.clip(u / 0.03, 0, 1) * np.clip((start + length - t) / 0.09, 0, 1)
        speed = 190 + 235 * (1 - np.exp(-u * 7)) - 130 * np.clip((u - length + 0.25) / 0.25, 0, 1) ** 1.5
        phase = np.cumsum(speed) / SR
        raw = np.tanh(3.2 * (2 * (phase % 1) - 1)) + 0.35 * np.sign(np.sin(2 * np.pi * phase * 2 + 0.6))
        out += raw * gate
    horn = sum(g * sosfilt(butter(2, (f * 0.86, f * 1.16), "band", fs=SR, output="sos"), out) for f, g in ((520, 0.8), (1050, 1.3), (1900, 0.9), (3100, 0.45)))
    horn = np.tanh(horn * 1.4)
    return horn * 0.8 + fftconvolve(horn, room(0.9, 2))[:n] * 0.35


def alarm_bell():
    """The alarm rattler: a small steel gong struck fast by an electric hammer."""
    n = int(SR * 3.0)
    t = np.arange(n) / SR
    r = rng("alarm")
    x = np.zeros(n)
    at = 0.01
    while at < 2.2:
        u = np.clip(t - at, 0, None)
        hit = sum(g * np.sin(2 * np.pi * f * u + r.random()) * np.exp(-u * life) for f, g, life in ((1240, 1, 7), (1985, 0.7, 10), (3420, 0.6, 15), (5210, 0.35, 24)))
        x += hit * (t >= at) * np.clip(u / 0.0006, 0, 1) * r.uniform(0.8, 1)
        at += 0.068 + r.normal(0, 0.002)
    return np.tanh(x * 0.5) + fftconvolve(np.tanh(x * 0.5), room(0.8, 7))[:n] * 0.4


def sea_bed():
    """What a quiet sea sounds like on the headphones: soft surge and crackling shrimp."""
    r = rng("sea")
    n = SR * 16
    surge = noise(n, r, band(120, 900, 1.2)) * (1 + 0.22 * noise(n, r, band(0.2, 0.7, 3)))
    x = surge * 0.8
    for _ in range(520):
        at, f, life = r.integers(n), r.uniform(2200, 7000), r.uniform(0.0008, 0.003)
        m = int(life * 8 * SR)
        click = np.sin(2 * np.pi * f * np.arange(m) / SR) * np.exp(-np.arange(m) / (life * SR)) * r.uniform(0.1, 1) ** 3 * 2.2
        x[(at + np.arange(m)) % n] += click
    return x


def receiver():
    r = rng("valve")
    n = SR * 8
    return noise(n, r, band(500, 3500, 1)) * 0.5 + tone(n, 50, r, 0) * 0.5 + tone(n, 100, r, 0) * 0.5 + tone(n, 150, r, 0) * 0.2


def own_noise():
    """The boat's own rush and rumble, which drowns contacts as she goes faster."""
    r = rng("own")
    n = SR * 10
    a = turns(n, 25)
    return noise(n, r, band(150, 2600, 1)) * (0.75 + 0.5 * beats(a, 3, 2.5, 0.25, r)) + noise(n, r, band(60, 250)) * 0.5


def hull_flow():
    r = rng("flow")
    n = SR * 14
    return noise(n, r, band(70, 520, 1.3)) * (1 + 0.25 * noise(n, r, band(0.15, 0.9, 3)))


def wind():
    r = rng("wind")
    n = SR * 18
    gust = 0.62 + 0.24 * noise(n, r, band(0.08, 0.35, 3))
    low = noise(n, r, band(110, 420, 1.4)) * gust
    whistle = noise(n, r, band(560, 760, 6)) * np.clip(gust, 0, 2) ** 3 * 0.3
    return low + whistle


def rain():
    """Steady rain on the sea and the casing: a soft wash with thousands of separate drops."""
    r = rng("rain")
    n = SR * 12
    x = noise(n, r, band(900, 9000, 0.8)) * 0.45
    for _ in range(5200):
        at, f, life = r.integers(n), r.uniform(900, 6500), r.uniform(0.001, 0.006)
        m = int(life * 6 * SR)
        x[(at + np.arange(m)) % n] += np.sin(2 * np.pi * f * np.arange(m) / SR) * np.exp(-np.arange(m) / (life * SR)) * r.uniform(0.1, 1) ** 2.5 * 2.4
    return x


def thunder(name):
    """Distant thunder: several late, dark rolls that run into each other."""
    r = rng(name)
    n = SR * 8
    t = np.arange(n) / SR
    x = np.zeros(n)
    for _ in range(9):
        at, size, life = r.uniform(0, 3.2), r.uniform(0.3, 1), r.uniform(0.7, 2.2)
        u = np.clip(t - at, 0, None)
        roll = sosfilt(butter(2, (32, r.uniform(120, 420)), "band", fs=SR, output="sos"), r.normal(size=n))
        x += roll / np.abs(roll).max() * size * np.exp(-u / life * 1.6) * np.clip(u / 0.12, 0, 1)
    return x * np.clip((8 - t) / 2.5, 0, 1)


def underwater():
    """Outside and below the surface: a huge dim rumble with slow movement in it."""
    r = rng("deep")
    n = SR * 20
    return noise(n, r, band(38, 260, 1.4)) * (1 + 0.3 * noise(n, r, band(0.07, 0.3, 3))) + noise(n, r, band(500, 1500, 2)) * 0.05


def fire():
    """A fire in a closed steel space: a fluttering roar with cracks and spits."""
    r = rng("fire")
    n = SR * 12
    flutter = 0.7 + 0.3 * noise(n, r, band(2, 9, 2))
    x = noise(n, r, band(70, 520, 1.3)) * flutter + noise(n, r, band(1200, 5000)) * 0.1 * flutter
    for _ in range(420):
        at, life, f = r.integers(n), r.uniform(0.0008, 0.006), r.uniform(700, 5200)
        m = int(life * 8 * SR)
        x[(at + np.arange(m)) % n] += r.normal(size=m) * np.exp(-np.arange(m) / (life * SR)) * r.uniform(0.2, 1) ** 3 * 5
    return x


def switchboard():
    """Main motor switchboard: a heavy electrical hum with a dry buzz riding on it."""
    r = rng("board")
    n = SR * 10
    hum = sum(g * tone(n, f, r, 0) for f, g in ((100, 0.7), (200, 0.35), (300, 0.3), (500, 0.16), (700, 0.1)))
    buzz = np.maximum(tone(n, 100, r, 0), 0) ** 8 * noise(n, r, band(1800, 5200)) * 0.35
    return hum + buzz + noise(n, r, band(200, 900)) * 0.08


def shafts():
    """Right aft beside the propeller shafts: a turning rumble, glands weeping, water thrashing past."""
    r = rng("shafts")
    n = SR * 12
    a, b = turns(n, 36), turns(n, 37)
    turn = 0.6 + 0.4 * np.sin(2 * np.pi * a) * 0.6 + 0.25 * np.sin(2 * np.pi * b * 2 + 1)
    thrash = noise(n, r, band(180, 1100, 1.4)) * (0.4 + 1.2 * beats(a, 3, 3, 0.3, r) + 0.9 * beats(b, 3, 3, 0.3, r))
    return noise(n, r, band(38, 150, 2)) * turn + thrash * 0.45 + tone(n, 83, r) * 0.25


def intake():
    """Air pouring down to the diesels through the open hatch and induction."""
    r = rng("intake")
    n = SR * 10
    return noise(n, r, band(220, 1500, 1.5)) * (1 + 0.18 * noise(n, r, band(3, 9, 3))) + noise(n, r, band(60, 180)) * 0.6


def chain_hoist():
    """Torpedo reloading: a chain purchase worked hand over hand, pawl clicking, the load creaking along."""
    r = rng("chain")
    n = SR * 8
    x = noise(n, r, band(120, 500)) * 0.03
    pulls = 8
    for pull in range(pulls):
        start = pull * SR + r.integers(-900, 900)
        for link in range(11):
            at = int(start + link * SR * 0.052 + r.integers(-250, 250))
            size = np.sin(np.pi * (link + 0.7) / 11.5) * r.uniform(0.6, 1)
            m = int(SR * 0.09)
            u = np.arange(m) / SR
            ping = sum(g * np.sin(2 * np.pi * f * r.uniform(0.96, 1.04) * u) * np.exp(-u * life) for f, g, life in ((2150, 0.6, 70), (3480, 0.45, 90), (5100, 0.25, 130)))
            x[(at + np.arange(m)) % n] += (ping + r.normal(size=m) * np.exp(-u * 320) * 0.7) * size
        m = int(SR * 0.16)
        u = np.arange(m) / SR
        pawl = np.sin(2 * np.pi * 480 * u) * np.exp(-u * 45) + r.normal(size=m) * np.exp(-u * 260)
        x[(int(start + SR * 0.66) + np.arange(m)) % n] += pawl * 1.1
    wet = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(room(1.1, 11), n), n)
    return x + wet * 0.35


def steering():
    """The telemotor and steering ram working: an oily hydraulic whirr."""
    r = rng("steer")
    n = SR * 6
    return sum(g * tone(n, f, r, 0.003) for f, g in ((218, 0.5), (436, 0.34), (654, 0.2), (1090, 0.08))) * (1 + 0.15 * tone(n, 7, r)) + noise(n, r, band(500, 2200)) * 0.3


def quarters():
    """Mess decks: dead air under blankets and lockers, and a ship's clock."""
    r = rng("mess")
    n = SR * 16
    x = noise(n, r, band(90, 420, 1.2)) * 0.5
    for beat in range(32):
        m = int(SR * 0.05)
        u = np.arange(m) / SR
        f = 2350 if beat % 2 else 2780
        tick = np.sin(2 * np.pi * f * u) * np.exp(-u * 260) + r.normal(size=m) * np.exp(-u * 900) * 0.6
        x[(int(beat * SR / 2) + np.arange(m)) % n] += tick * 0.55
    return x


def hollow():
    """An empty steel tube of a room: the conning tower, and the torpedo space at rest."""
    r = rng("hollow")
    n = SR * 18
    x = noise(n, r, band(60, 300, 1.2))
    for f, width, g in ((92, 3, 0.6), (147, 4, 0.5), (238, 6, 0.3)):
        x += noise(n, r, band(f - width, f + width, 5)) * g * (0.7 + 0.3 * noise(n, r, band(0.08, 0.4, 3)))
    return x


def door(name, shut):
    """A watertight door: clips thrown, the hinge, and when it closes a heavy, dead slam on rubber."""
    r = rng(name)
    n = int(SR * 1.9)
    t = np.arange(n) / SR
    x = np.zeros(n)

    def strike(at, partials, level, hiss):
        u = np.clip(t - at, 0, None)
        on = (t >= at) * np.clip(u / 0.0008, 0, 1)
        body = sum(g * np.sin(2 * np.pi * f * u + r.random()) * np.exp(-u * life) for f, g, life in partials)
        return (body + sosfilt(butter(1, (300, 5000), "band", fs=SR, output="sos"), r.normal(size=n)) * np.exp(-u * hiss)) * on * level

    clip = ((640, 0.7, 28), (1130, 0.5, 34), (2240, 0.3, 50))
    slab = ((58, 1.6, 9), (97, 1.2, 11), (171, 0.8, 14), (393, 0.35, 20))
    swing = sosfilt(butter(2, (420, 1000), "band", fs=SR, output="sos"), r.normal(size=n))
    if shut:
        x += swing * np.exp(-(((t - 0.2) / 0.12) ** 2)) * 0.25 + strike(0.42, slab, 0.9, 60) + strike(0.80, clip, 0.45, 120) + strike(1.02, clip, 0.38, 120)
    else:
        x += strike(0.03, clip, 0.45, 120) + strike(0.24, clip, 0.4, 120) + swing * np.exp(-(((t - 0.62) / 0.16) ** 2)) * 0.4 + strike(0.95, slab, 0.28, 70)
    return x + fftconvolve(x, room(0.9, 5))[:n] * 0.4


def gulls():
    """A few herring gulls well off across the harbour, with long gaps between them."""
    r = rng("gulls")
    n = SR * 24
    x = np.zeros(n)
    for start, calls, base, level in ((1.4, 4, 1050, 1.0), (7.9, 6, 930, 0.7), (13.2, 3, 1190, 0.45), (18.6, 5, 1010, 0.8)):
        at = start
        for call in range(calls):
            length = r.uniform(0.24, 0.42) * (1.5 if call == 0 else 1.0)
            m = int(length * SR)
            u = np.linspace(0, 1, m)
            pitch = base * r.uniform(0.96, 1.05) * (0.78 + 0.34 * np.sin(np.pi * u**0.6) - 0.16 * u)
            phase = 2 * np.pi * np.cumsum(pitch) / SR
            rasp = 1 + 0.35 * np.sin(2 * np.pi * r.uniform(52, 68) * u * length)
            voice = sum(g * np.sin(k * phase) for k, g in ((1, 0.5), (2, 1.0), (3, 0.62), (4, 0.3), (5, 0.16))) * rasp
            cry = voice * np.sin(np.pi * u) ** 0.7 * level * r.uniform(0.7, 1)
            i = int(at * SR)
            x[i : i + m] += cry
            at += length + r.uniform(0.05, 0.16)
    far = sosfilt(butter(1, (700, 3600), "band", fs=SR, output="sos"), x)
    return far * 0.55 + np.fft.irfft(np.fft.rfft(far) * np.fft.rfft(room(1.6, 21), n), n) * 0.6


def bosuns_pipe():
    """Piping the side: the low note, the rise to the high one, a held trill, and the fall away."""
    n = int(SR * 6.2)
    t = np.arange(n) / SR
    low, high = 2050.0, 2720.0
    pitch = np.interp(t, (0, 0.12, 1.1, 1.5, 3.9, 4.5, 5.4), (low * 0.95, low, low, high, high, low, low * 0.97))
    level = np.interp(t, (0, 0.1, 1.1, 1.6, 3.9, 4.6, 5.3, 5.5), (0, 0.55, 0.6, 1, 0.95, 0.6, 0.35, 0))
    waver = 1 + 0.006 * np.sin(2 * np.pi * 5.3 * t) * np.clip((t - 1.6) / 0.8, 0, 1)
    phase = 2 * np.pi * np.cumsum(pitch * waver) / SR
    r = rng("pipe")
    breath = sosfilt(butter(2, (1700, 3300), "band", fs=SR, output="sos"), r.normal(size=n)) * 0.09
    x = (np.sin(phase) + 0.12 * np.sin(2 * phase) + 0.05 * np.sin(3 * phase) + breath) * level
    return x * 0.7 + fftconvolve(x, room(1.5, 31))[:n] * 0.45


def harbour_water():
    """Sheltered water: a low wash, and small waves slapping stone."""
    r = rng("harbour")
    n = SR * 16
    x = noise(n, r, band(180, 1100, 1.2)) * 0.32 * (1 + 0.3 * noise(n, r, band(0.15, 0.6, 3)))
    for _ in range(46):
        at, m = r.integers(n), int(SR * r.uniform(0.25, 0.7))
        u = np.arange(m) / m
        slap = np.fft.irfft(np.fft.rfft(r.normal(size=m)) * band(260, r.uniform(700, 1900), 1.3)(np.maximum(np.fft.rfftfreq(m, 1 / SR), 1)), m)
        x[(at + np.arange(m)) % n] += slap / np.abs(slap).max() * np.sin(np.pi * u**0.5) ** 2 * r.uniform(0.2, 1) ** 2 * 1.7
    return x


def room_tone():
    """The control room at rest: ventilation, a mains hum that never quite settles, a gyro singing."""
    r = rng("room")
    n = SR * 20
    air = noise(n, r, band(140, 900, 1.1)) * 0.55 * (1 + 0.08 * noise(n, r, band(0.1, 0.6, 3)))
    hum = tone(n, 50, r, 0) * 0.32 + tone(n, 100, r, 0) * 0.40 + tone(n, 150, r, 0) * 0.12 + tone(n, 300, r, 0) * 0.05
    gyro = tone(n, 1185, r, 0.0004) * 0.018 + tone(n, 1187.5, r, 0.0004) * 0.014 + tone(n, 395, r, 0.0004) * 0.03
    return air + hum + gyro


def drip(name, f0):
    n = int(SR * 0.5)
    t = np.arange(n) / SR
    f = f0 * (1 + 0.9 * np.clip(t / 0.05, 0, 1))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 55) * np.clip(t / 0.002, 0, 1)
    return x + fftconvolve(x, room(0.45, int(f0)))[:n] * 0.5


def interface(kind):
    """Interface sounds in the same family: felted wood, brass and paper, never a synthetic beep."""
    r = rng("ui" + kind)
    n = int(SR * {"ui_warning": 1.4, "ui_confirm": 0.9, "ui_hint": 0.9}.get(kind, 0.25))
    t = np.arange(n) / SR
    tap = sosfilt(butter(2, (500, 3800), "band", fs=SR, output="sos"), r.normal(size=n)) * np.exp(-t * 420)
    knock = lambda f, life, g: g * np.sin(2 * np.pi * f * t) * np.exp(-t * life) * np.clip(t / 0.0012, 0, 1)
    brass = lambda f, at, g, life: np.where(t >= at, 1, 0) * sum(k * np.sin(2 * np.pi * f * m * (t - at)) * np.exp(-np.clip(t - at, 0, None) * life * d) for m, k, d in ((1, 1, 1), (2.76, 0.42, 1.8), (5.4, 0.2, 3))) * g
    if kind == "ui_hover":
        return tap * 0.35 + knock(620, 170, 0.2)
    if kind == "ui_click":
        return tap + knock(330, 90, 0.7) + knock(870, 160, 0.3)
    if kind == "ui_back":
        return tap * 0.8 + knock(210, 70, 0.8) + knock(540, 140, 0.25)
    if kind == "ui_confirm":
        return tap + knock(250, 60, 0.7) + brass(1174, 0.03, 0.28, 7)
    if kind == "ui_hint":
        return brass(880, 0.0, 0.3, 7) + tap * 0.2
    if kind == "ui_refused":
        return tap * 0.6 + knock(130, 32, 1.0) + knock(196, 40, 0.4)
    return brass(740, 0.0, 0.5, 5) + brass(740, 0.32, 0.5, 5)


def save(name, x, rms=None, peak=0.8, stereo=None):
    x = x - x.mean()
    x = x * (10 ** (rms / 20) / np.sqrt((x**2).mean())) if rms is not None else x * peak / np.abs(x).max()
    if np.abs(x).max() > 0.92:
        x = np.tanh(x * 1.1) / 1.1
    sf.write(os.path.join(OUT, name + ".wav"), np.clip(x, -0.97, 0.97).astype(np.float32), SR)


for kind, speeds in MANIFEST.items():
    for rpm in speeds:
        save(f"hydro_{kind}_{rpm}", contact(kind, rpm), rms=-20)
for name, make in (("hydro_torpedo", torpedo), ("hydro_pump", pump), ("hydro_sea", sea_bed), ("hydro_receiver", receiver), ("hydro_own", own_noise)):
    save(name, make(), rms=-20)
for name, make in (("hull_flow", hull_flow), ("wind_sea", wind), ("rain", rain), ("underwater", underwater), ("fire", fire), ("switchboard", switchboard), ("shafts", shafts), ("intake", intake), ("chain_hoist", chain_hoist), ("steering", steering), ("quarters", quarters), ("hollow", hollow), ("harbour_water", harbour_water), ("amb_control_room", room_tone)):
    save(name, make(), rms=-22)
save("hydro_asdic", asdic("phones", 2350, 0.11, False))
save("asdic_hull_1", asdic("hull1", 1480, 0.09, True))
save("asdic_hull_2", asdic("hull2", 1510, 0.09, True))
save("klaxon", klaxon())
save("alarm_bell", alarm_bell())
save("gulls", gulls())
save("bosuns_pipe", bosuns_pipe())
for i in (1, 2):
    save(f"door_open_{i}", door(f"open{i}", False))
    save(f"door_shut_{i}", door(f"shut{i}", True))
for i in (1, 2):
    save(f"thunder_{i}", thunder(f"thunder{i}"))
for i, f0 in enumerate((620, 840, 1100)):
    save(f"drip_{i + 1}", drip("drip", f0), peak=0.5)
for kind in ("ui_hover", "ui_click", "ui_back", "ui_confirm", "ui_hint", "ui_refused", "ui_warning"):
    save(kind, interface(kind), peak=0.6)
