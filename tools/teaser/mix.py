"""The teaser's sound, from the game's own music, effects and voices. 30 seconds; a beat of the music is 20 pictures.

    python3 mix.py <folder of spoken lines as wav> <out.wav>
"""
import os, subprocess, sys
import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR, LENGTH, BEAT = 48000, 30.0, 20 / 24
HERE = os.path.dirname(os.path.abspath(__file__))
AUDIO = os.path.join(HERE, "../../audio")
CUT = {n: b * BEAT for n, b in dict(passing=0, diving=5, control=8, listening=11, periscope=13, firing=16, torpedo=17.5, hit=19,
                                    hunter=22, charges=24.5, shaken=26.5, burning=28, flooding=29, title=30).items()}
mix = np.zeros((int(LENGTH * SR), 2), np.float32)
rng = np.random.default_rng(4)


def load(name):
    path = next(p for p in (f"{AUDIO}/library/{name}.ogg", f"{AUDIO}/licensed/{name}.ogg", f"{sys.argv[1]}/{name}.wav") if os.path.exists(p))
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()


def filtered(x, kind, hertz):
    return sosfilt(butter(2, hertz, kind, fs=SR, output="sos"), x, axis=0).astype(np.float32)


def room(seconds, dark):
    n = int(seconds * SR)
    x = rng.normal(size=(n, 2)) * np.exp(-6.9 * np.arange(n) / n)[:, None]
    x = filtered(x, "low", dark)
    return x / np.sqrt((x**2).sum(0).mean())


STEEL, DEEP = room(0.7, 3500), room(3.2, 1400)


def put(name, at, db=0.0, until=None, start=0.0, into=0.004, out=0.05, low=None, high=None, echo=None, wet=0.3, level=None, pan=0.0):
    """Lays a sound down. level: its loudness in dB before the fades, so that every source starts from a known place."""
    x = load(name)
    need = (until - at) if until else None
    if need and len(x) < (start + need) * SR:
        x = np.tile(x, (int((start + need) * SR / len(x)) + 1, 1))
    x = x[int(start * SR):]
    if need:
        x = x[: int(need * SR)]
    if low:
        x = filtered(x, "low", low)
    if high:
        x = filtered(x, "high", high)
    if level is not None:
        x *= 10 ** (level / 20) / (np.sqrt((x**2).mean()) + 1e-9)
    x = x * 10 ** (db / 20)
    a, b = min(int(into * SR), len(x)), min(int(out * SR), len(x))
    x[:a] *= np.linspace(0, 1, a)[:, None] ** 2
    x[len(x) - b:] *= np.linspace(1, 0, b)[:, None] ** 2
    x *= np.array([min(1, 1 - pan), min(1, 1 + pan)], np.float32)
    if echo is not None:
        tail = np.stack([fftconvolve(x[:, c], echo[:, c]) for c in (0, 1)], 1)
        tail[: len(x)] += x / max(wet, 1e-6)
        x = tail * wet
    i = int(at * SR)
    x = x[: len(mix) - i]
    mix[i: i + len(x)] += x


def boom(at, db, seconds=2.4, top=62.0):
    """The weight under a blow, which a small speaker leaves out and a good one does not."""
    t = np.arange(int(seconds * SR)) / SR
    y = np.sin(2 * np.pi * (28 * t + (top - 28) / 5 * (1 - np.exp(-5 * t)))) * np.exp(-2.4 * t) * np.minimum(t / 0.004, 1)
    i = int(at * SR)
    y = y[: len(mix) - i] * 10 ** (db / 20)
    mix[i: i + len(y)] += y[:, None].astype(np.float32)


BANG = CUT["hit"] + 0.75

# Music. The three tension layers are one piece in step, so they come and go like instruments.
put("tension_1", 0, level=-30, until=BANG, into=1.0, out=0.03)
put("tension_2", CUT["diving"], start=CUT["diving"], level=-27, until=BANG, into=0.05, out=0.03)
put("tension_3", CUT["periscope"] - 1.0, start=CUT["periscope"] - 1.0, level=-22, until=BANG, into=5.0, out=0.03)
put("tension_1", CUT["hunter"], start=26.6, level=-34, until=CUT["charges"] + 1.5, into=0.6, out=1.0)
put("tension_3", CUT["charges"] + 0.2, start=33.3, level=-24, until=CUT["title"], into=0.5, out=0.2)
put("film_setting_out", CUT["title"] - 3.0, start=21.0, db=2.0, into=2.2, out=0.9, until=LENGTH)

# On the surface
put("wind_sea", 0, level=-34, until=CUT["control"], into=0.8, out=0.25)
put("waves_hull", 0, level=-30, until=CUT["control"], into=0.6, out=0.25)
put("diesel", 0, level=-33, until=CUT["diving"] + 0.2, into=1.2, out=0.3, low=1600)
put("klaxon", CUT["diving"] - 0.05, level=-28, until=CUT["diving"] + 1.7, out=0.2, low=4500, echo=STEEL, wet=0.25)
put("dive", CUT["diving"] + 0.35, level=-23, echo=STEEL, wet=0.2)
put("tank_flood", CUT["diving"] + 0.2, level=-28, until=CUT["control"] + 0.5, into=0.2, out=0.6)

# Aboard, quiet
put("amb_control_room", CUT["control"] - 0.1, level=-38, until=CUT["torpedo"], into=0.1, out=0.05)
put("motors", CUT["control"] - 0.1, level=-38, until=CUT["torpedo"], into=0.1, out=0.05)
put("creak_small_1", CUT["control"] + 0.5, level=-25, until=CUT["control"] + 2.6, out=0.4, echo=DEEP, wet=0.15, pan=-0.3)
put("hydro_steam_recip_75", CUT["listening"] - 0.1, level=-27, until=CUT["periscope"] + 0.1, into=0.25, out=0.2)
put("props", CUT["listening"] - 0.2, level=-24, echo=STEEL, wet=0.12)
put("periscope_hoist", CUT["periscope"] - 0.35, level=-25, until=CUT["periscope"] + 0.9, into=0.1, out=0.3, low=5000)
put("wind_sea", CUT["periscope"], level=-33, until=CUT["firing"], into=0.2, out=0.1)
put("ready", CUT["periscope"] + 1.45, level=-23, echo=STEEL, wet=0.18)
put("torpedo_fire_1", CUT["firing"] + 0.45, level=-15, echo=STEEL, wet=0.2)
boom(CUT["firing"] + 0.45, -14, 1.2, 50)
put("underwater", CUT["torpedo"], level=-29, until=CUT["hit"], into=0.03, out=0.05)
put("hydro_torpedo", CUT["torpedo"], level=-23, until=CUT["hit"], into=0.15, out=0.05)
put("wind_sea", CUT["hit"], level=-31, until=CUT["hunter"], into=0.05, out=0.1)

# The hit, and what it brings
put("torpedo_hit_1", BANG, level=-9, until=CUT["hunter"] + 1.4, out=1.6, echo=DEEP, wet=0.12)
boom(BANG, -3, 3.0)
put("hit", BANG + 0.85, level=-20, echo=STEEL, wet=0.15)
put("underwater", CUT["hunter"], level=-33, until=CUT["shaken"], into=0.2, out=0.05)
put("hydro_steam_escort_180", CUT["hunter"], level=-29, until=CUT["charges"] + 0.4, into=0.8, out=0.3)
for at, db in ((0.25, -24), (1.45, -21)):
    put("asdic_hull_1", CUT["hunter"] + at, level=db, echo=DEEP, wet=0.3, until=CUT["hunter"] + at + 1.2, out=0.5)
put("know", CUT["hunter"] + 0.55, level=-24, echo=STEEL, wet=0.12)
for at, name, loud in ((CUT["charges"] + 0.25, "charge_near_1", -14), (CUT["charges"] + 1.05, "charge_near_2", -12), (CUT["shaken"] + 0.1, "charge_near_3", -9),
                       (CUT["burning"] + 0.15, "charge_near_1", -14), (CUT["flooding"] + 0.2, "charge_near_2", -13)):
    put(name, at, level=loud, echo=DEEP, wet=0.1, until=at + 2.2, out=1.2)
    boom(at, loud + 7, 1.6)
put("rattle_1", CUT["shaken"] + 0.12, level=-21, pan=0.3)
put("glass_1", CUT["shaken"] + 0.3, level=-24, pan=-0.4)
put("creak_big_1", CUT["shaken"] + 0.4, level=-21, until=CUT["title"], out=0.5, echo=DEEP, wet=0.2)
put("alarm_bell", CUT["burning"], level=-27, until=CUT["title"] - 0.05, out=0.1, echo=STEEL, wet=0.2)
put("fire", CUT["burning"], level=-23, until=CUT["flooding"], out=0.1)
put("leak_spray", CUT["flooding"], level=-18, until=CUT["title"], out=0.1)
put("water", CUT["flooding"] - 0.25, level=-19, echo=STEEL, wet=0.15)

# Moonlight
put("waves_hull", CUT["title"], level=-32, until=LENGTH, into=0.8, out=0.9)
put("wind_sea", CUT["title"], level=-37, until=LENGTH, into=0.8, out=0.9)

out = filtered(mix, "high", 24)
# A gentle limiter: gain follows the loudest moment within 6 ms and lets go over 180 ms.
drive = 10 ** (2.0 / 20)
out *= drive
peak = np.abs(out).max(1)
w = int(0.006 * SR)
peak = np.lib.stride_tricks.sliding_window_view(np.pad(peak, (w, w)), 2 * w + 1).max(1)
want = np.minimum(1.0, 0.86 / np.maximum(peak, 1e-6))
gain, g, back = np.empty_like(want), 1.0, np.exp(-1 / (0.18 * SR))
for i, x in enumerate(want):
    g = x if x < g else x + (g - x) * back
    gain[i] = g
smooth = np.hanning(w)
gain = np.minimum(np.convolve(np.pad(gain, w, mode="edge"), smooth / smooth.sum(), "same")[w:-w], 1.0)
out = np.clip(out * gain[:, None], -0.92, 0.92).astype(np.float32)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "pcm_s24le", sys.argv[2]], input=out.tobytes(), check=True)
