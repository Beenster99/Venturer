"""Wading steps, a canoe paddle and the extinguisher, cut and shaped from effects already in licensed/, and the coughs, from the crew's voices.

    python3 damage.py <folder of cough0.mp3 to cough3.mp3>

The coughs came from voices.py's cast with eleven_v4 and "[coughs violently] [coughs]" before a word that is cut away.
"""
import os, subprocess, sys
import numpy as np
from scipy.signal import butter, sosfilt
SR = 48000
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../licensed/")


def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def band(x, lo=None, hi=None):
    if lo: x = sosfilt(butter(2, lo, "high", fs=SR, output="sos"), x)
    return sosfilt(butter(2, hi, "low", fs=SR, output="sos"), x) if hi else x


def write(name, x, peak=0.79, folder=HERE):
    x = x * peak / np.abs(x).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", folder + name + ".ogg"], input=x.astype("<f4").tobytes(), check=True)
    print(name, round(len(x) / SR, 2), "s")


def curve(points, n):
    return np.interp(np.arange(n) / SR, *zip(*points))


water, plate = read(HERE + "bilge_water.ogg"), read(HERE + "step_plate_3.ogg")
loud = np.sqrt(np.convolve(water**2, np.ones(4800) / 4800, "same")); n = int(0.95 * SR)
for take in range(3):  # The three liveliest slops, each under a different step.
    at = int(np.argmax(loud[n // 3 : -n])) + n // 3
    loud[max(0, at - SR) : at + SR] = 0
    slop = band(water[at - int(0.12 * SR) : at - int(0.12 * SR) + n], 140, 7000)
    # In goes the boot, a gulp, then the leg drags on through.
    slop = slop / np.sqrt((slop**2).mean()) * curve([(0, 0), (0.03, 1), (0.16, 0.55), (0.34, 0.8), (0.6, 0.35), (0.94, 0)], n)
    t = np.arange(n) / SR
    gulp = np.sin(2 * np.pi * np.cumsum(170 + 40 * take + 260 * np.clip(t - 0.03, 0, 0.2)) / SR) * np.exp(-((t - 0.09) / 0.035) ** 2)
    thud = np.zeros(n); m = min(n, len(plate)); thud[:m] = band(plate[:m], 50, 260); thud /= np.abs(thud).max()
    write(f"step_water_{take + 1}", slop * 0.3 + gulp * 0.35 + np.roll(thud, int(0.05 * SR)) * 0.4)

jet = band(read(HERE + "leak_spray.ogg")[SR : int(4.2 * SR)], 450, 9000); air = band(read(HERE + "air_blow.ogg")[SR : int(4.2 * SR)], 900, 8000)
n = len(jet); t = np.arange(n) / SR
x = (jet / jet.std() * 0.6 + air / air.std() * 0.5) * curve([(0, 0), (0.18, 0), (0.26, 1.15), (0.6, 0.95), (2.0, 0.75), (2.7, 0.35), (3.15, 0)], n)
x *= 1 + 0.12 * np.sin(2 * np.pi * 5.3 * t + 2 * np.sin(2 * np.pi * 0.7 * t))  # It splutters.
knob = read(HERE + "lever_heavy.ogg")[: int(0.5 * SR)]; x[: len(knob)] += band(knob, 200) / np.abs(knob).max() * 2.2
write("extinguisher", np.tanh(x / 4))

for i, (f, a, b) in enumerate([(3, 0.0, 1.42), (0, 0.0, 1.35), (1, 0.0, 1.0), (0, 1.5, 3.12)]):
    x = band(read(f"{sys.argv[1]}/cough{f}.mp3")[int(a * SR) : int(b * SR)], 110)
    k = int(0.08 * SR); x[:96] *= np.linspace(0, 1, 96); x[-k:] *= np.linspace(1, 0, k)
    write(f"cough_{i + 1}", x)

rest = np.sqrt(np.convolve(water**2, np.ones(4800) / 4800, "same")); n = int(1.15 * SR)
r = np.random.default_rng(4)
for take in range(3):  # The blade goes in, pulls, and drips on its way forward.
    at = int((0.8 + 2.3 * take) * SR)
    pull = band(water[at : at + n], 260, 5200); pull = pull / np.sqrt((pull**2).mean()) * curve([(0, 0), (0.05, 0.9), (0.14, 0.4), (0.38, 0.75), (0.62, 0.12), (1.14, 0)], n)
    t = np.arange(n) / SR
    for when in 0.66 + np.sort(r.random(5)) * 0.4:
        pitch = r.uniform(900, 1900)
        k = np.clip(t - when, 0, None); pull += (t > when) * np.sin(2 * np.pi * (pitch * k + 2600 * k**2)) * np.exp(-k / 0.012) * r.uniform(0.15, 0.45)
    write(f"paddle_{take + 1}", pull)


def rifle(n, at, far, r):
    """A rifle across the water: a flat crack with the top taken off by distance, then the land giving it back."""
    x = np.zeros(n); t = np.arange(n) / SR
    for late, much, dull in [(0, 1, 1)] + [(r.uniform(0.09, 0.9), r.uniform(0.05, 0.22), r.uniform(0.3, 0.6)) for _ in range(9)]:
        k = np.clip(t - at - late, 0, None)
        blow = r.standard_normal(n) * np.exp(-k / (0.018 if late == 0 else 0.07)) * (t > at + late)
        x += band(blow, 160, far * dull) * much
    tail = band(r.standard_normal(n), 120, far * 0.3) * np.exp(-np.clip(t - at, 0, None) / 0.45) * (t > at) * 0.10
    return x + tail


LIBRARY = os.path.join(HERE, "../library/")
for take, shots in enumerate([[0.02], [0.02, 0.63, 0.81, 1.72], [0.02, 0.27, 1.05]]):
    n = int((shots[-1] + 1.9) * SR)
    x = sum(rifle(n, at, r.uniform(2200, 2900), r) * r.uniform(0.7, 1) for at in shots)
    x[-SR // 4 :] *= np.linspace(1, 0, SR // 4)
    write(f"rifle_far_{take + 1}", x, 0.79, LIBRARY)
