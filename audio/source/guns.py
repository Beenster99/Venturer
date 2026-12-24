"""The boat's own guns, built from numbers: the deck gun, the 20 mm Oerlikon and the Vickers, near and through the hull.

    python3 guns.py

A shot is a blast wave, the roar of the gas behind it, and what the sea gives back. The automatic guns are loops of
whole rounds at the rate their data files give, so that sound, tracer and recoil keep time; each has a tail for the last round.
"""
import json, os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

HERE = os.path.dirname(os.path.abspath(__file__))
LIBRARY = os.path.join(HERE, "../library/")
WEAPONS = os.path.join(HERE, "../../data/weapons/")
SR = 44100


def write(name, x, peak=0.89):
    x = x / np.abs(x).max() * peak
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "7",
        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", LIBRARY + name + ".ogg"], input=x.astype("<f4").tobytes(), check=True)
    print(f"{name} {len(x) / SR:.2f} s")


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, SR * 0.47)], "band", fs=SR, output="sos"), x)


def level(x):
    return x / np.sqrt((x[: SR // 10] ** 2).mean())


def wave(t, long):
    """The pressure of a blast going by: up at once, down through nothing, and a longer pull back."""
    k = np.clip(t, 0, None) / long
    return (t >= 0) * (1 - k) * np.exp(-1.1 * k)


def shot(seconds, r, long, roar, echo, drive):
    """long: the blast wave in seconds. roar: [low Hz, high Hz, dies in seconds, how much]. echo: the same, from the water."""
    n = int(seconds * SR); t = np.arange(n) / SR - 0.002
    k = np.clip(t, 0, None); on = t >= 0
    x = 2.6 * wave(t, long) + 1.0 * wave(t - long * 2.6, long * 1.5)
    for lo, hi, dies, much in roar:
        x += much * level(band(r.standard_normal(n), lo, hi)) * np.exp(-k / dies) * (1 - np.exp(-k / 0.0006)) * on * 0.5
    x = np.tanh(x * drive) / np.tanh(drive)
    for lo, hi, dies, much in echo:
        came = 1 - np.exp(-np.clip(t - 0.03, 0, None) / 0.09)
        lap = 1 + 0.45 * np.interp(t, np.linspace(0, seconds, int(seconds * 7) + 2), r.uniform(-1, 1, int(seconds * 7) + 2))  # wave after wave
        x += much * level(band(r.standard_normal(n), lo, hi)) * np.exp(-k / dies) * came * lap * on
    out = min(n, SR // 4)
    x[-out:] *= np.linspace(1, 0, out) ** 2
    return sosfilt(butter(2, 28, "high", fs=SR, output="sos"), x)


def metal(n, at, tones, r, much):
    """The breech block and the case it throws out."""
    t = np.arange(n) / SR - at; k = np.clip(t, 0, None); x = np.zeros(n)
    for hz, dies in tones:
        x += np.sin(2 * np.pi * hz * r.uniform(0.985, 1.015) * k + r.uniform(0, 6)) * np.exp(-k / dies) * (t >= 0) * r.uniform(0.6, 1.0)
    x += 1.3 * band(r.standard_normal(n), 1800, 9000) * np.exp(-k / 0.004) * (t >= 0)
    return x * much


def add(x, y, at, ring):
    """Lays y into x at this sample. A ring runs on from its end to its beginning, so that it repeats without a seam."""
    i = at + np.arange(len(y))
    if ring:
        np.add.at(x, i % len(x), y)
    else:
        keep = i < len(x)
        x[i[keep]] += y[keep]


def automatic(name, weapon, rounds, seconds, r, long, roar, echo, drive, tones, clank):
    gap = 60.0 / json.load(open(WEAPONS + weapon + ".json"))["rate_per_min"]
    loop = np.zeros(int(round(rounds * gap * SR)))
    for i in range(rounds):
        one = shot(seconds, r, long * r.uniform(0.93, 1.08), roar, echo, drive) * r.uniform(0.86, 1.0)
        one += metal(len(one), gap * 0.45, tones, r, clank)
        add(loop, one, int(round(i * gap * SR)), True)
    last = shot(seconds * 2.2, r, long, roar, [(lo, hi, dies * 1.5, much * 1.4) for lo, hi, dies, much in echo], drive)
    last += metal(len(last), gap * 0.45, tones, r, clank)
    top = np.abs(loop).max()
    write(name + "_loop", loop)
    write(name + "_last", last, 0.89 * min(1.0, np.abs(last).max() / top))


def below(name, count, deep, dies, top, r):
    """Through the pressure hull: no crack, a blow on the casing and everything loose answering."""
    for take in range(count):
        n = int((dies * 6 + 0.5) * SR); t = np.arange(n) / SR - 0.004; k = np.clip(t, 0, None); on = t >= 0
        x = np.sin(2 * np.pi * (deep * k + deep * 0.03 * (1 - np.exp(-k / 0.02)))) * np.exp(-k / dies) * (1 - np.exp(-k / 0.002)) * 1.6
        x += level(band(r.standard_normal(n), 60, top)) * np.exp(-k / (dies * 0.45)) * on * 0.6
        for hz, long in [(173, 0.30), (268, 0.22), (431, 0.16), (702, 0.10)]:  # the plates ring
            x += 0.16 * np.sin(2 * np.pi * hz * r.uniform(0.97, 1.03) * k) * np.exp(-k / (long * dies * 4)) * on
        x[-SR // 5 :] *= np.linspace(1, 0, SR // 5)
        write(f"{name}_{take + 1}" if count > 1 else name, np.tanh(x * 1.2))


r = np.random.default_rng(4)
for take in range(3):
    x = shot(4.2, r, 0.0052, [(35, 180, 0.24, 1.6), (180, 900, 0.11, 1.4), (900, 9000, 0.030, 1.2)],
        [(60, 420, 0.95, 0.19), (400, 1700, 0.55, 0.065)], 1.7)
    write(f"deck_gun_{take + 1}", x)
below("deck_gun_below", 2, 47, 0.22, 420, r)

automatic("oerlikon", "oerlikon_20mm", 12, 0.6, r, 0.0016, [(70, 320, 0.040, 1.3), (320, 1800, 0.022, 1.2), (1800, 12000, 0.010, 1.1)],
    [(150, 900, 0.20, 0.050)], 1.6, [(840, 0.018), (1370, 0.014), (2650, 0.010)], 0.16)
automatic("vickers", "vickers_k", 24, 0.4, r, 0.0007, [(140, 600, 0.018, 1.0), (600, 3000, 0.012, 1.2), (3000, 15000, 0.006, 1.2)],
    [(300, 1500, 0.13, 0.045)], 1.6, [(1450, 0.010), (2480, 0.008), (4100, 0.006)], 0.14)


def through(name, weapon, rounds, deep, dies, top):
    """An automatic gun through the hull: knocks, at its own rate."""
    gap = 60.0 / json.load(open(WEAPONS + weapon + ".json"))["rate_per_min"]
    loop = np.zeros(int(round(rounds * gap * SR)))
    for i in range(rounds):
        n = int(0.35 * SR); k = np.arange(n) / SR
        y = np.sin(2 * np.pi * deep * k) * np.exp(-k / dies) + 0.5 * level(band(r.standard_normal(n), 90, top)) * np.exp(-k / (dies * 0.6))
        y += 0.2 * np.sin(2 * np.pi * 312 * k) * np.exp(-k / 0.05)
        add(loop, y * (1 - np.exp(-k / 0.001)) * r.uniform(0.75, 1.0), int(round(i * gap * SR)), True)
    write(name, loop)


through("oerlikon_below", "oerlikon_20mm", 12, 78, 0.045, 700)
through("vickers_below", "vickers_k", 24, 120, 0.022, 900)

# The breech of the deck gun: the shell slides home and the block closes behind it.
n = int(0.9 * SR); t = np.arange(n) / SR
slide = band(r.standard_normal(n), 700, 4200) * np.interp(t, [0, 0.04, 0.30, 0.36, 0.40], [0, 0.10, 0.22, 0.10, 0])
x = slide + metal(n, 0.36, [(410, 0.05), (930, 0.045), (1710, 0.03)], r, 0.5) + metal(n, 0.52, [(260, 0.07), (655, 0.08), (1240, 0.06), (2950, 0.03)], r, 1.0)
x *= np.interp(t, [0.75, 0.9], [1, 0])
write("breech", x, 0.7)
