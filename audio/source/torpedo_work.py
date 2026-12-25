"""A torpedo drawn out of its tube, looked over, and run home again.

    python3 torpedo_work.py

haul: chain tackle worked hand over hand, and a ton and a half of steel grinding along its rails, catching and
letting go. check: small tools, and the gyro spun up, listened to and left to run down. seats: a part going home.
"""
import os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

LIBRARY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../library/")
SR = 44100


def write(name, x, peak):
    x = x / np.abs(x).max() * peak
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "6",
        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", LIBRARY + name + ".ogg"], input=x.astype("<f4").tobytes(), check=True)
    print(name, round(len(x) / SR, 2), "s")


def band(x, lo, hi):
    return sosfilt(butter(2, (lo, hi), "band", fs=SR, output="sos"), x)


def strike(seconds, tones, snap, r):
    """Metal struck once: tones are (Hz, loudness, seconds to die)."""
    t = np.arange(int(seconds * SR)) / SR
    x = sum(g * np.sin(2 * np.pi * f * r.uniform(0.98, 1.02) * t + r.uniform(0, 6)) * np.exp(-t / d) for f, g, d in tones)
    return (x + snap * r.standard_normal(len(t)) * np.exp(-t / 0.003)) * np.clip(t / 0.0006, 0, 1)


def lay(x, y, at, much=1.0):
    np.add.at(x, (int(at * SR) + np.arange(len(y))) % len(x), y * much)  # round the end, so that the loop has no seam


def ring_noise(n, r, lo, hi):
    """Noise that joins on to its own beginning."""
    f = np.fft.rfftfreq(n, 1 / SR); f[0] = 1
    x = np.fft.irfft(np.exp(2j * np.pi * r.random(len(f))) / np.sqrt((1 + (lo / f) ** 4) * (1 + (f / hi) ** 4)), n)
    return x / np.sqrt((x**2).mean())


def haul(r):
    pulls, each = 7, 1.45
    n = int(pulls * each * SR); t = np.arange(n) / SR
    x = np.zeros(n); moves = np.zeros(n)
    for p in range(pulls):
        start = p * each + r.uniform(-0.05, 0.05)
        for link in range(13):  # the chain runs through the block
            lay(x, strike(0.10, [(2050, 0.5, 0.014), (3300, 0.4, 0.010), (4900, 0.22, 0.007), (820, 0.25, 0.012)], 0.5, r),
                start + link * 0.053 + r.uniform(-0.006, 0.006), 0.45 * np.sin(np.pi * (link + 0.8) / 14) * r.uniform(0.6, 1))
        lay(x, strike(0.35, [(470, 0.8, 0.05), (1180, 0.4, 0.03), (240, 0.5, 0.06)], 0.8, r), start + 0.74, 0.75)  # the pawl
        k = ((t - start - 0.12) % (n / SR)) / 0.72
        moves += np.where(k < 1, np.sin(np.pi * np.clip(k, 0, 1)) ** 0.6, 0)
        lay(x, strike(0.9, [(96, 1.2, 0.13), (163, 0.9, 0.16), (347, 0.5, 0.12), (610, 0.3, 0.08)], 0.5, r), start + 0.84 + r.uniform(0, 0.04), r.uniform(0.7, 1.2))  # she fetches up
    judder = np.clip(1 + 0.9 * ring_noise(n, r, 7, 26), 0, None)  # catching and letting go
    grind = ring_noise(n, r, 90, 420) * 0.30 + ring_noise(n, r, 700, 2100) * 0.10
    groan = sum(g * np.sin(2 * np.pi * round(f * n / SR) * np.arange(n) / n + 2.2 * np.sin(2 * np.pi * 3 * np.arange(n) / n)) for f, g in ((131, 0.16), (262, 0.12), (395, 0.10), (788, 0.05)))
    return x + (grind + groan) * judder * moves * 1.3


def check(r):
    seconds = 17.0
    n = int(seconds * SR); t = np.arange(n) / SR; x = np.zeros(n)
    speed = np.interp(t, [0, 3.2, 4.4, 6.6, 8.0, 10.5, 13.0, 15.6, 17], [0, 0, 0.75, 1, 1, 0.55, 0.24, 0, 0])
    turn = np.cumsum(speed) / SR
    spin = sum(g * np.sin(2 * np.pi * f * turn) for f, g in ((610, 0.6), (1220, 0.35), (1834, 0.16), (305, 0.3)))
    x += spin * speed**1.3 * 0.16 * (1 + 0.12 * np.sin(2 * np.pi * 9 * turn))
    x += band(r.standard_normal(n), 1800, 5200) * speed**2 * 0.05  # bearings and air
    x += band(r.standard_normal(n), 1200, 6000) * np.interp(t, [3.0, 3.1, 4.3, 4.5], [0, 1, 1, 0]) * 0.10  # the puff that starts it
    for start in (0.3, 1.5, 11.2, 14.9):  # a small ratchet
        for tooth in range(r.integers(5, 9)):
            lay(x, strike(0.04, [(3100, 0.5, 0.005), (1650, 0.4, 0.006)], 0.6, r), start + tooth * 0.062 + r.uniform(-0.006, 0.006), 0.22)
    for at in (0.05, 2.4, 9.2, 9.5, 12.7, 16.2):  # a tool put down, a cover turned
        lay(x, strike(0.3, [(1420, 0.5, 0.03), (2660, 0.35, 0.022), (560, 0.4, 0.02)], 0.5, r), at, r.uniform(0.25, 0.45))
    return x


def seats(r):
    x = np.zeros(int(0.5 * SR))
    lay(x, strike(0.12, [(2400, 0.4, 0.008), (1300, 0.4, 0.010)], 0.5, r), 0.01, 0.35)
    lay(x, strike(0.4, [(880, 0.8, 0.035), (1760, 0.45, 0.028), (330, 0.7, 0.03), (2930, 0.2, 0.05)], 0.7, r), 0.085)
    return x


r = np.random.default_rng(21)
write("torpedo_haul", haul(r), 0.85)
write("torpedo_check", check(r), 0.7)
write("part_seats", seats(r), 0.7)
