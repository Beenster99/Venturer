"""One sound for each stroke of a job done by hand: draining and opening a tube, heaving a torpedo in, bolts, guns.

    python3 strokes.py

Recorded water, doors, wheels and spanners from licensed/ over struck metal and rollers made here. The results hold
those recordings, so they go to licensed/ too.
"""
import os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../licensed/")
SR = 48000
r = np.random.default_rng(1943)


def read(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", OUT + name + ".ogg", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    return x / np.abs(x).max()


def write(name, x, peak=0.8):
    x = x - x.mean()
    end = int(0.03 * SR)
    x[-end:] *= np.linspace(1, 0, end)
    x = x / np.abs(x).max() * peak
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
        "-c:a", "libvorbis", "-q:a", "6", OUT + name + ".ogg"], input=x.astype("<f4").tobytes(), check=True)
    print(name, round(len(x) / SR, 2), "s")


def band(x, lo=None, hi=None):
    if lo: x = sosfilt(butter(2, lo, "high", fs=SR, output="sos"), x)
    return sosfilt(butter(2, hi, "low", fs=SR, output="sos"), x) if hi else x


def bare(seconds):
    return np.zeros(int(seconds * SR))


def lay(x, y, at, much=1.0):
    i = int(at * SR)
    y = y[: max(0, len(x) - i)]
    x[i : i + len(y)] += y * much


def slower(x, by):
    """Played slower and lower, as something larger."""
    return np.interp(np.arange(int(len(x) * by)) / by, np.arange(len(x)), x)


def curve(n, *points):
    return np.interp(np.arange(n) / SR, *zip(*points))


def piece(x, start, seconds, fade=0.05):
    y = x[int(start * SR) : int((start + seconds) * SR)].copy()
    f = int(fade * SR)
    y[:f] *= np.linspace(0, 1, f); y[-f:] *= np.linspace(1, 0, f)
    return y / np.abs(y).max()


def strike(tones, snap=0.5, seconds=0.6):
    """Metal struck once: tones are (Hz, loudness, seconds to die)."""
    t = np.arange(int(seconds * SR)) / SR
    x = sum(g * np.sin(2 * np.pi * f * r.uniform(0.975, 1.025) * t + r.uniform(0, 6)) * np.exp(-t / d) for f, g, d in tones)
    return (x + snap * r.standard_normal(len(t)) * np.exp(-t / 0.003)) * np.clip(t / 0.0006, 0, 1)


def judder(n, lo, hi):
    """Something that catches and lets go."""
    x = band(r.standard_normal(n + SR), lo, hi)[SR:]
    return np.clip(1 + 1.1 * x / np.sqrt((x**2).mean()), 0, 3.5)


def groan(seconds, hz, *shape):
    """Bronze turning on a dry pin, or a bolt giving."""
    n = int(seconds * SR); t = np.arange(n) / SR
    bend = np.cumsum(1 + 0.05 * np.sin(2 * np.pi * 1.7 * t + r.uniform(0, 6)) + 0.02 * band(r.standard_normal(n), 3, 20)) / SR
    x = sum(g * np.sin(2 * np.pi * hz * k * bend + r.uniform(0, 6)) for k, g in ((1, 0.5), (2.01, 0.4), (3.03, 0.28), (4.98, 0.16), (7.1, 0.1)))
    return (x * 0.6 + band(r.standard_normal(n), hz * 1.5, hz * 9) * 0.35) * judder(n, 18, 60) * curve(n, *shape) * 0.5


CLAMP = [(410, 0.7, 0.05), (905, 0.5, 0.04), (1720, 0.35, 0.028), (2980, 0.2, 0.018)]
BRONZE = [(74, 1.2, 0.16), (131, 0.9, 0.20), (287, 0.6, 0.17), (512, 0.35, 0.13), (1130, 0.18, 0.08)]
CHAIN = [(2050, 0.5, 0.014), (3300, 0.4, 0.010), (4900, 0.22, 0.007), (820, 0.25, 0.012)]
flood, spray, bilge, wheel, wheel_2 = read("tank_flood"), read("leak_spray"), read("bilge_water"), read("wheel_turn_1"), read("wheel_turn_2")
tube_door, slide, lever, ratchet = read("tube_door"), read("tube_load"), read("lever_heavy"), read("dial_ratchet")
spanners, plate, switch = [read("spanner_1"), read("spanner_2")], read("step_plate_3"), read("switch_1")

# --- the tube ---------------------------------------------------------------
x = bare(6.0); n = len(x)
for at, w in ((0.0, wheel_2), (0.42, wheel), (0.72, wheel), (0.98, wheel)):
    lay(x, w, at, 0.55)
rush = np.resize(piece(flood, 1.0, 6.2, 0.01), n)
thin = curve(n, (0.45, 0), (1.3, 1), (3.6, 0.85), (4.7, 0.25), (5.3, 0))
splash = np.resize(piece(spray, 1.0, 6.2, 0.01), n)  # on to the plates
x += band(rush, 160, 5200) * thin * 0.7 + band(splash, 500, 7500) * thin**1.5 * 0.42 + band(splash, 1500, 9000) * curve(n, (0.45, 0), (0.7, 0.5), (1.5, 0.15), (4.6, 0.12), (5.4, 0)) * 0.6
for at in (3.9, 4.35, 4.75, 5.1, 5.38):  # the last of it goes with a gulp of air
    t = np.arange(int(0.22 * SR)) / SR
    lay(x, np.sin(2 * np.pi * np.cumsum(120 + r.uniform(0, 40) + 420 * t) / SR) * np.sin(np.pi * t / 0.22) ** 2, at, r.uniform(0.18, 0.32))
lay(x, piece(bilge, 2.0, 1.9, 0.4), 4.0, 0.28)
write("tube_drain", x)

x = bare(2.5)
for i, at in enumerate((0.0, 0.27, 0.56)):
    lay(x, strike(CLAMP, 0.7), at, 0.55); lay(x, spanners[i % 2], at, 0.35)
lay(x, groan(1.35, 172, (0, 0), (0.15, 0.9), (0.8, 0.6), (1.25, 0.35), (1.35, 0)), 0.80, 0.42)
lay(x, slower(tube_door, 1.35), 0.72, 0.40)
lay(x, strike(BRONZE, 0.3), 2.02, 0.6)
write("tube_door_open", x)

x = bare(2.9)
lay(x, groan(0.62, 188, (0, 0), (0.12, 0.6), (0.5, 0.9), (0.62, 0)), 0.0, 0.40)
lay(x, strike(BRONZE, 0.6, 0.9), 0.60, 1.0); lay(x, tube_door, 0.52, 0.75)
turns = np.cumsum(np.interp(np.arange(17), [0, 5, 11, 16], [0.095, 0.052, 0.058, 0.12]))
for at in turns:  # the clamps are spun down
    lay(x, strike([(1240, 0.5, 0.010), (2350, 0.4, 0.008), (520, 0.3, 0.012)], 0.5, 0.08), 1.12 + at, r.uniform(0.2, 0.32))
lay(x, wheel_2, 1.15, 0.32); lay(x, wheel, 1.9, 0.3)
lay(x, strike(CLAMP, 0.6), 2.38, 0.6); lay(x, strike([(210, 0.8, 0.05), (118, 0.8, 0.07)], 0.2), 2.38, 0.5)
write("tube_door_shut", x)

# --- the torpedo ------------------------------------------------------------
for take in range(4):
    x = bare(1.05); links = int(r.integers(10, 14)); gap = r.uniform(0.045, 0.055)
    for k in range(links):
        lay(x, strike(CHAIN, 0.5, 0.1), 0.02 + k * gap + r.uniform(0, 0.008), 0.5 * np.sin(np.pi * (k + 1.0) / (links + 1.2)) * r.uniform(0.6, 1))
    last = 0.06 + links * gap
    lay(x, strike([(470, 0.8, 0.05), (1180, 0.4, 0.03), (240, 0.6, 0.06)], 0.8), last, 0.8)
    lay(x, piece(ratchet, 0.05, 0.6), 0.03, 0.22); lay(x, lever, last - 0.02, 0.28)
    lay(x, groan(0.4, r.uniform(240, 290), (0, 0), (0.2, 0.5), (0.4, 0)), last - 0.25, 0.22)  # the load comes on
    write(f"tackle_heave_{take + 1}", x)

for take, start in enumerate((0.15, 0.75, 1.35, 1.9)):
    n = int(1.6 * SR); t = np.arange(n) / SR
    way = curve(n, (0, 0), (0.10, 0.7), (0.45, 1), (1.0, 0.75), (1.42, 0.12), (1.6, 0))
    rolls = np.zeros(n)
    at = 0.03
    while at < 1.4:  # each roller takes the weight in turn
        lay(rolls, strike([(88, 1.0, 0.05), (163, 0.6, 0.04), (390, 0.3, 0.025)], 0.25, 0.25), at, r.uniform(0.5, 1))
        at += r.uniform(0.10, 0.15) / np.interp(at, [0, 0.45, 1.4], [0.7, 1.2, 0.6])
    real = slower(piece(slide, start, 1.5, 0.12), 1.12)[:n]
    real = np.pad(real, (0, n - len(real)))
    x = (real * 0.85 + rolls * 0.42 + band(r.standard_normal(n), 70, 340) * 0.45 * judder(n, 6, 22) + band(r.standard_normal(n), 1500, 4200) * 0.05) * way
    lay(x, groan(0.9, r.uniform(118, 150), (0, 0), (0.3, 0.7), (0.9, 0)), 0.25, 0.20)
    write(f"torpedo_slide_{take + 1}", x)

x = bare(1.7)
lay(x, band(r.standard_normal(int(0.32 * SR)), 80, 420) * curve(int(0.32 * SR), (0, 0), (0.25, 1), (0.32, 0.2)), 0.0, 0.5)
lay(x, strike([(47, 1.5, 0.17), (79, 1.2, 0.20), (148, 0.8, 0.18), (331, 0.45, 0.14), (640, 0.25, 0.10)], 0.7, 1.2), 0.30, 1.0)
lay(x, slower(plate, 1.6), 0.29, 0.6); lay(x, strike(CLAMP, 0.4), 0.46, 0.30); lay(x, tube_door, 0.27, 0.35)
write("torpedo_home", x, 0.88)

# --- bolts, and the small parts ----------------------------------------------
for take in range(4):
    x = bare(0.85); s = r.uniform(0.92, 1.12)
    lay(x, groan(0.42, 330 * s, (0, 0), (0.06, 0.5), (0.3, 1), (0.42, 0)), 0.06, 0.55)
    lay(x, strike([(1480 * s, 0.4, 0.03), (2750 * s, 0.3, 0.02), (640 * s, 0.4, 0.03)], 0.4, 0.3), 0.0, 0.32)  # on to the nut
    lay(x, slower(spanners[take % 2], s), 0.36, 0.55)
    lay(x, strike([(290 * s, 0.6, 0.03), (760 * s, 0.4, 0.03)], 0.5, 0.3), 0.45, 0.4)
    write(f"spanner_turn_{take + 1}", x)

for take in range(4):
    x = bare(0.55); at = 0.01
    for k in range(int(r.integers(2, 4))):
        f = r.uniform(1500, 2900)
        lay(x, strike([(f, 0.5, 0.010), (f * 1.83, 0.3, 0.007), (f * 0.42, 0.3, 0.012)], 0.5, 0.12), at, r.uniform(0.5, 1))
        at += r.uniform(0.09, 0.19)
    lay(x, piece(ratchet, 0.1 + take * 0.12, 0.3), 0.05, 0.25); lay(x, band(switch, 500), at - 0.05, 0.3)
    write(f"small_tool_{take + 1}", x, 0.7)

# --- the guns ---------------------------------------------------------------
BLOCK = [(196, 0.9, 0.05), (425, 0.7, 0.06), (985, 0.4, 0.05), (2240, 0.2, 0.03)]
x = bare(1.6)
lay(x, lever, 0.0, 0.7); lay(x, strike(BLOCK, 0.6), 0.20, 0.8)
for at, much in ((0.55, 0.42), (0.74, 0.26), (0.87, 0.17), (0.96, 0.11)):  # the empty case rings on the deck
    lay(x, strike([(1130, 0.6, 0.15), (1790, 0.5, 0.12), (2960, 0.35, 0.09), (4310, 0.2, 0.05)], 0.3, 0.6), at, much)
write("breech_open", x)

x = bare(0.95); n = int(0.42 * SR)
lay(x, band(r.standard_normal(n), 500, 3800) * judder(n, 20, 70) * curve(n, (0, 0), (0.1, 0.4), (0.36, 1), (0.42, 0)), 0.0, 0.24)
lay(x, piece(slide, 0.9, 0.42), 0.0, 0.30)
lay(x, strike([(142, 0.9, 0.06), (366, 0.7, 0.05), (870, 0.5, 0.05), (1950, 0.3, 0.03)], 0.6), 0.40, 0.95); lay(x, plate, 0.39, 0.35)
write("shell_ram", x)

x = bare(0.9)
lay(x, lever, 0.0, 0.35); lay(x, strike(BLOCK, 0.9), 0.13, 1.0); lay(x, strike(CLAMP, 0.5), 0.20, 0.45); lay(x, tube_door, 0.10, 0.4)
write("breech_shut", x)

RIM = [(560, 0.5, 0.04), (1190, 0.5, 0.045), (2130, 0.35, 0.035), (3420, 0.2, 0.02)]
x = bare(0.8)
lay(x, switch, 0.0, 0.7); lay(x, strike(RIM, 0.4), 0.17, 0.5)
for at in (0.27, 0.34, 0.39, 0.47):  # what is left in it shifts
    lay(x, strike([(2600, 0.4, 0.008), (4100, 0.3, 0.006)], 0.4, 0.08), at, r.uniform(0.12, 0.25))
lay(x, spanners[1], 0.15, 0.25)
write("drum_off", x)

x = bare(0.95)
lay(x, strike(RIM, 0.5), 0.0, 0.45); lay(x, strike(RIM, 0.4), 0.13, 0.25)
lay(x, strike([(232, 0.8, 0.045), (610, 0.6, 0.05), (1420, 0.4, 0.035)], 0.7), 0.36, 0.95); lay(x, switch, 0.56, 0.7); lay(x, lever, 0.34, 0.3)
write("drum_on", x)

# --- the extinguisher, for as long as it is held ----------------------------------
whole = read("extinguisher")
level = np.sqrt(np.convolve(whole**2, np.ones(9600) / 9600, "same"))
long, join = int(1.6 * SR), int(0.3 * SR)
start = min(range(int(0.3 * SR), len(whole) - long - join - int(0.4 * SR), 2400), key=lambda i: level[i : i + long + join].std() / level[i : i + long + join].mean())
x = whole[start : start + long + join] / level[start : start + long + join]
k = np.linspace(0, np.pi / 2, join)
x[:join] = x[:join] * np.sin(k) + x[long:] * np.cos(k)  # its end runs into its beginning
x = x[:long] / np.abs(x[:long]).max() * 0.8
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6", OUT + "extinguisher_loop.ogg"], input=x.astype("<f4").tobytes(), check=True)
n = int(0.55 * SR)
y = band(np.resize(x, n), 500) * np.exp(-np.arange(n) / SR / 0.09)
lay(y, switch, 0.03, 0.12)
write("extinguisher_end", y, 0.6)
