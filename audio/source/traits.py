"""What tells one ship from her sister on the headphones: a chipped blade, or a gear that sings. Laid over her own voice.

    python3 traits.py

Each loop holds a whole number of shaft turns, like the voices in synth.py. The flutter of a bent shaft needs no
recording: hydrophone.gd makes it by swelling and fading the voice.
"""
import os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

LIBRARY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../library/")
SR = 32000


def write(name, x, peak):
    x = x / np.abs(x).max() * peak
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "6",
        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", LIBRARY + name + ".ogg"], input=x.astype("<f4").tobytes(), check=True)


def chipped(rpm, turns, r):
    """One blade throws a sharp tick at the same place in every turn, with a short ring of bronze behind it."""
    gap = 60 / rpm
    x = np.zeros(round(turns * gap * SR))
    for i in range(turns):
        t = np.arange(int(0.11 * SR)) / SR
        snap = sosfilt(butter(2, (1500, 4300), "band", fs=SR, output="sos"), r.standard_normal(len(t))) * np.exp(-t / 0.006) * 2.2
        ring = sum(g * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, g, d in ((1930, 0.55, 0.022), (2870, 0.4, 0.015), (760, 0.4, 0.012)))
        at = round(i * gap * SR) + np.arange(len(t))
        np.add.at(x, at % len(x), (snap + ring) * np.clip(t / 0.0008, 0, 1) * r.uniform(0.85, 1.0))
    return x


def singing(rpm, turns):
    """A gear with a worn tooth form: one thin note, 240 to the turn, with the least of its octave."""
    n = round(turns * 60 / rpm * SR)
    a = np.arange(n) / n * turns * 2 * np.pi
    return np.sin(240 * a + 0.25 * np.sin(a)) + 0.12 * np.sin(480 * a)


r = np.random.default_rng(8)
for rpm in (75, 150, 300):
    write(f"hydro_chipped_{rpm}", chipped(rpm, 12, r), 0.8)
write("hydro_singing_200", singing(200, 20), 0.35)
