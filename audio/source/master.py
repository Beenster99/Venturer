"""Trims, cleans and levels every sound and encodes the game's .ogg files.

    python3 master.py <generated mp3 folder> <synth folder> <music folder> <audio folder>

One-shots start within 5 ms and peak at -2 dB. Loops have their ends crossfaded and one average level.
How loud each sound is in the game is set in audio/sound_table.gd, not here.
"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

RAW, SYNTH, MUSIC, AUDIO = sys.argv[1:5]
LIB, LICENSED = os.path.join(AUDIO, "library"), os.path.join(AUDIO, "licensed")  # see sound_table.gd
SR = 48000
# name: (start s, end s or None, high-pass Hz, low-pass Hz or None)
ONE_SHOTS = {
    "creak_small_1": (0, None, 60, None), "creak_small_2": (0, 1.2, 90, None), "creak_small_3": (0, None, 60, None),
    "creak_big_1": (0, None, 35, None), "creak_big_2": (0, None, 35, None), "creak_big_3": (0, None, 35, None),
    "wheel_turn_1": (0.3, None, 90, None), "wheel_turn_2": (0.3, None, 90, None), "lever_heavy": (0, None, 50, None),
    "switch_1": (0, None, 80, None), "switch_2": (0, None, 80, None), "dial_ratchet": (0, None, 150, 9000),
    "telegraph": (0, None, 90, None), "bell_small": (0, None, 200, None), "hatch_close": (0, None, 40, None),
    "headphones_on": (0, None, 90, None), "spanner_1": (0, 0.9, 90, None), "spanner_2": (0.28, None, 70, None),
    "step_plate_1": (0, None, 60, 7000), "step_plate_2": (0, None, 60, 7000), "step_plate_3": (0, None, 70, 7000),
    "step_ladder": (0, None, 90, None), "paper_chart": (0, None, 260, None), "page_turn": (0, None, 180, None),
    "pencil_mark": (0, 0.55, 700, 9000), "torpedo_fire_1": (0, None, 28, None), "torpedo_fire_2": (0, None, 28, None),
    "tube_load": (0, None, 40, None), "tube_door": (0.15, None, 40, None),
    "charge_splash_1": (0, None, 60, 2600), "charge_splash_2": (0, None, 60, 2600),
    "charge_near_1": (0, None, 25, None), "charge_near_2": (0, None, 25, None), "charge_near_3": (0.42, None, 25, None),
    "charge_mid_1": (0, None, 25, None), "charge_mid_2": (0, None, 25, None),
    "charge_far_1": (0, None, 30, None), "charge_far_2": (0, None, 30, None),
    "rattle_1": (0, None, 150, 9000), "rattle_2": (0, None, 60, None), "glass_1": (0, None, 150, None),
    "leak_burst": (0, None, 60, None), "spark": (0, None, 120, 9000), "gun_fire_1": (0, None, 30, None),
    "gun_far_1": (0, None, 40, None), "shell_splash": (0, None, 40, None), "torpedo_hit_1": (0, None, 25, None),
    "surface_break": (0, None, 45, None),
}
LOOPS = {
    "motors": (0, None, 35, 4000), "diesel": (0, None, 35, None), "vent_fan": (0, None, 60, 5000), "ballast_pump": (0, None, 50, 7000),
    "compressor": (0, None, 50, 5000), "air_blow": (0, None, 60, 11000), "tank_flood": (0, None, 40, None), "leak_spray": (0, None, 90, 10000),
    "bilge_water": (0, None, 90, None), "waves_hull": (0, None, 50, None), "periscope_hoist": (0, None, 60, None), "breaking_up_1": (4.3, 11.9, 40, None),
}


def filtered(x, lo, hi):
    x = sosfilt(butter(2, lo, "high", fs=SR, output="sos"), x)
    return sosfilt(butter(2, hi, "low", fs=SR, output="sos"), x) if hi else x


def decode(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(RAW, name + ".mp3"), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def encode(name, x, sr, quality, folder=LICENSED):
    x = np.asarray(x, np.float32)
    channels = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(sr), "-ac", str(channels), "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(quality), os.path.join(folder, name + ".ogg")], input=x.tobytes(), check=True)


def one_shot(name):
    start, end, lo, hi = ONE_SHOTS[name]
    x = decode(name)
    x = x[int(start * SR) : int(end * SR) if end else None]
    x = filtered(x - x.mean(), lo, hi)
    level = np.sqrt(np.convolve(x**2, np.ones(240) / 240, "same"))
    on = max(0, int(np.argmax(level > level.max() * 0.03)) - 96)
    last = len(level) - int(np.argmax(level[::-1] > level.max() * 0.002))
    x = x[on : min(len(x), last + 2400)].copy()
    fade = min(len(x) // 4, int(0.25 * SR))
    x[:48] *= np.linspace(0, 1, 48)
    x[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade)) ** 2
    encode(name, x * 0.79 / np.abs(x).max(), SR, 5)


def loop(name):
    start, end, lo, hi = LOOPS[name]
    x = decode(name)
    x = x[int(start * SR) : int(end * SR) if end else None]
    cut = min(len(x) // 5, SR)
    warm = filtered(np.concatenate([x, x]) if not start else x, lo, hi)
    x = warm[len(x) :] if not start else warm
    if start:  # not made as a loop, so blend the end into the beginning
        ramp = np.linspace(0, np.pi / 2, cut)
        body = x[: len(x) - cut].copy()
        body[:cut] = body[:cut] * np.sin(ramp) + x[-cut:] * np.cos(ramp)
        x = body
    x = x * 10 ** (-22 / 20) / np.sqrt((x**2).mean())
    encode(name, np.tanh(x * 1.05) / 1.05, SR, 4)


def copy(path):
    x, sr = sf.read(path)
    encode(os.path.basename(path)[:-4], x, sr, 5 if x.ndim > 1 else 4, LIB)


os.makedirs(LIB, exist_ok=True)
os.makedirs(LICENSED, exist_ok=True)
with ThreadPoolExecutor(4) as pool:
    jobs = [pool.submit(one_shot, n) for n in ONE_SHOTS] + [pool.submit(loop, n) for n in LOOPS]
    for folder in (SYNTH, MUSIC):
        jobs += [pool.submit(copy, os.path.join(folder, f)) for f in sorted(os.listdir(folder)) if f.endswith(".wav")]
    for j in jobs:
        j.result()
