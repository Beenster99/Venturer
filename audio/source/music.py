"""Composes and renders Venturer's original score from CC0 orchestral samples.

    python3 music.py <VSCO-2-CE folder> <output folder> [piece ...]

Samples: Versilian Studios Chamber Orchestra 2, Community Edition (CC0),
https://github.com/sgossner/VSCO-2-CE. Notes are written as (beat, length, pitch, velocity).
Loops are rendered with their reverb tail wrapped onto the start, so they repeat without a seam.
"""
import glob, os, re, sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt

SR = 48000
LIB, OUT = sys.argv[1], sys.argv[2]
NAMES = {n: i for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
FLAT = {"Bb": "A#", "Eb": "D#", "Ab": "G#", "Db": "C#", "Gb": "F#"}
# name: (folder, octave correction in semitones, pan -1..1, distance 0 close .. 1 far, gain dB)
INSTRUMENTS = {
    "bass": ("Strings/Solo Contrabass/SusVib", 12, 0.35, 0.35, -4),
    "bass_short": ("Strings/Solo Contrabass/Spic", 12, 0.35, 0.3, 0),
    "cello": ("Strings/Cello Section/susvib", 12, 0.28, 0.35, 0),
    "cello_short": ("Strings/Cello Section/spic", 12, 0.25, 0.3, 0),
    "cello_trem": ("Strings/Cello Section/trem", 12, 0.28, 0.4, 0),
    "viola": ("Strings/Viola Section/susvib", 12, 0.08, 0.4, 0),
    "viola_trem": ("Strings/Viola Section/trem", 12, 0.08, 0.45, 0),
    "violin": ("Strings/Violin Section/susVib", 12, -0.3, 0.4, 0),
    "violin_trem": ("Strings/Violin Section/Trem", 12, -0.3, 0.45, 0),
    "harp": ("Strings/Harp", 0, -0.4, 0.35, 0),
    "horn": ("Brass/F Horn/sus", 12, -0.15, 0.6, 0),
    "tuba": ("Brass/Tuba/sus", 12, 0.2, 0.6, 0),
    "trombone": ("Brass/Tenor Trombone/sus", 12, 0.25, 0.6, 0),
    "clarinet": ("Woodwinds/Clarinet/susLong", 12, 0.05, 0.45, 0),
    "oboe": ("Woodwinds/Oboe/Vib", 12, -0.05, 0.45, 0),
    "piano": ("Keys/Upright Nr1", 0, -0.1, 0.4, 0),
}
_cache = {}


def midi(p):
    m = re.fullmatch(r"([A-G][#b]?)(\d)", p)
    return NAMES[FLAT.get(m[1], m[1])] + 12 * (int(m[2]) + 1)


def bank(inst):
    if inst not in _cache:
        folder, shift = INSTRUMENTS[inst][:2]
        notes = {}
        for f in sorted(glob.glob(os.path.join(LIB, folder, "*.wav"))):
            m = re.search(r"_([A-G]#?)(\d)_", os.path.basename(f))
            if m:
                notes.setdefault(NAMES[m[1]] + 12 * (int(m[2]) + 1) + shift, []).append(f)
        _cache[inst] = notes
    return _cache[inst]


def load(path):
    if path not in _cache:
        x, sr = sf.read(path, always_2d=True)
        x = x.mean(1).astype(np.float32)
        if sr != SR:
            x = resample_poly(x, SR, sr).astype(np.float32)
        body = np.sqrt((x[: SR * 2] ** 2).mean()) + 1e-9
        level = np.convolve(x**2, np.ones(480) / 480, "same")
        start = max(0, int(np.argmax(level > level.max() * 0.01)) - 240)
        _cache[path] = x[start:] * (0.06 / body)  # every note starts at the same loudness
    return _cache[path]


def note(inst, pitch, seconds, vel, rng, attack, release):
    """One note, tuned from the nearest sample. Long notes change bow, overlapping themselves."""
    notes = bank(inst)
    want = midi(pitch) if isinstance(pitch, str) else pitch
    near = min(notes, key=lambda n: (abs(n - want), n))
    files = notes[near]
    layer = min(len(files) - 1, int(vel * len(files)))
    x = load(files[layer])
    cents = rng.normal(0, 2.5)
    ratio = 2 ** ((want - near + cents / 100) / 12)
    pos = np.arange(int((len(x) - 1) / ratio)) * ratio
    y = np.interp(pos, np.arange(len(x)), x).astype(np.float32)
    total = int((seconds + release) * SR)
    plucked = inst in ("harp", "piano", "bass_short", "cello_short")
    if len(y) < total and not plucked:
        usable = max(int(len(y) * 0.72), SR)
        fade = min(int(1.1 * SR), usable // 3)
        out = np.zeros(total + len(y), np.float32)
        at, first = 0, True
        while at < total:
            seg = y[:usable].copy()
            if not first:
                seg[:fade] *= np.sin(np.linspace(0, np.pi / 2, fade))
            seg[-fade:] *= np.cos(np.linspace(0, np.pi / 2, fade))
            out[at : at + usable] += seg
            at += usable - fade
            first = False
        y = out
    y = y[:total].copy() if len(y) >= total else np.pad(y, (0, total - len(y)))
    a, r = max(1, int(attack * SR)), max(1, int(release * SR))
    a = min(a, len(y) // 2)
    y[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    y[-r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    soft = 700 + 9000 * vel**1.3  # quieter playing is darker
    y = sosfilt(butter(1, soft, "low", fs=SR, output="sos"), y)
    return y * (0.12 + 0.88 * vel**1.6)


def hall(seconds=3.4, seed=5):
    """A large dark stereo hall: exponentially decaying noise, high notes dying sooner."""
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for lo, hi, life in ((60, 300, 1.0), (300, 1200, 0.9), (1200, 3500, 0.62), (3500, 9000, 0.34)):
        band = sosfilt(butter(2, (lo, hi), "band", fs=SR, output="sos"), rng.normal(size=(n, 2)), axis=0)
        out += band * np.exp(-6.9 * t / (seconds * life))[:, None]
    rise = int(0.03 * SR)
    out[:rise] *= np.linspace(0, 1, rise)[:, None]
    return np.vstack([np.zeros((int(0.022 * SR), 2)), out]) / np.sqrt((out**2).sum(0).mean())


HALL = hall()


class Score:
    def __init__(self, bpm, bars, seed=1, tail=6.0, loop=True):
        self.beat = 60 / bpm
        self.length = int(bars * 4 * self.beat * SR)
        self.n = self.length + int(tail * SR)
        self.dry = np.zeros((self.n, 2))
        self.wet = np.zeros((self.n, 2))
        self.loop, self.rng = loop, np.random.default_rng(seed)

    def place(self, y, start, pan, distance, gain):
        at = max(0, int(start * SR))
        y = y[: self.n - at] * 10 ** (gain / 20)
        angle = (pan + 1) * np.pi / 4
        stereo = np.outer(y, (np.cos(angle), np.sin(angle)))
        self.dry[at : at + len(y)] += stereo * (1 - 0.55 * distance)
        self.wet[at : at + len(y)] += stereo * (0.12 + 0.5 * distance)

    def play(self, inst, notes, gain=0.0, attack=0.06, release=0.5, bar=0, vel=1.0):
        _, _, pan, distance, trim = INSTRUMENTS[inst]
        for start, length, pitches, v in notes:
            for p in pitches.split():
                late = max(0.0, self.rng.normal(0.012, 0.012))
                y = note(inst, p, length * self.beat, min(1, v * vel), self.rng, attack, release)
                self.place(y, (bar * 4 + start) * self.beat + late, pan, distance, gain + trim)

    def hit(self, files, start_beat, gain, pan=0.0, distance=0.6, low=None, bar=0, reverse=False):
        found = sorted(glob.glob(os.path.join(LIB, files)))
        y = load(found[self.rng.integers(len(found))]).copy()
        if low:
            y = sosfilt(butter(2, low, "low", fs=SR, output="sos"), y)
        self.place(y, (bar * 4 + start_beat) * self.beat, pan, distance, gain)

    def sea(self, gain, period=11.0):
        """Slow surf under the menu, periodic over the loop."""
        n = self.length
        t = np.arange(n) / SR
        cycles = max(1, round(n / SR / period))
        for side in (0, 1):
            spec = np.fft.rfft(np.random.default_rng(40 + side).normal(size=n))
            f = np.fft.rfftfreq(n, 1 / SR)
            spec *= 1 / (1 + (f / 420) ** 1.5) * (f > 45)
            x = np.fft.irfft(spec, n)
            x /= np.sqrt((x**2).mean())
            swell = 0.45 + 0.35 * np.sin(2 * np.pi * (cycles * t / (n / SR) + 0.08 * side)) + 0.2 * np.sin(2 * np.pi * ((cycles * 2 + 1) * t / (n / SR)))
            x *= np.clip(swell, 0.05, None) * 10 ** (gain / 20) * 0.1
            self.dry[:n, side] += x

    def mix(self, lufs_like=-20.0):
        wet = np.stack([fftconvolve(self.wet[:, c], HALL[:, c])[: self.n] for c in (0, 1)], 1)
        out = self.dry + wet * 0.8
        out = sosfilt(butter(2, 28, "high", fs=SR, output="sos"), out, axis=0)
        if self.loop:
            out[: self.n - self.length] += out[self.length :]
            out = out[: self.length]
        else:
            fade = int(1.5 * SR)
            out[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
        level = np.sqrt((out**2).mean())
        out *= 10 ** (lufs_like / 20) / level
        return np.tanh(out * 0.9) / 0.9  # only the loudest peaks are rounded

    def save(self, name, level=-20.0, audio=None):
        audio = self.mix(level) if audio is None else audio
        peak = np.abs(audio).max()
        if peak > 0.89:
            audio = audio * 0.89 / peak
        sf.write(os.path.join(OUT, name + ".wav"), audio.astype(np.float32), SR)
        print(name, round(len(audio) / SR, 1), "s peak", round(float(np.abs(audio).max()), 2), "rms dB", round(20 * np.log10(np.sqrt((audio**2).mean())), 1), flush=True)


def melody(text, vel=0.6):
    """'D4:2 A4:2' becomes notes laid end to end. '-' rests."""
    out, at = [], 0.0
    for word in text.replace("|", " ").split():
        p, length = word.split(":")
        length = float(length)
        if p != "-":
            out.append((at, length, p, vel))
        at += length
    return out


def octave(text, up):
    """The same tune, moved by whole octaves."""
    return re.sub(r"([A-G][#b]?)(\d):", lambda m: f"{m[1]}{int(m[2]) + up}:", text)


THEME_A = "D4:2 A4:2 | G4:1 F4:1 E4:1 C4:1 | D4:3 F4:1 | A4:2 C5:2 | Bb4:3 A4:1 | F4:2 E4:2 | D4:2 E4:2 | D4:4"
CHORDS_A = [("D2", "A3 D4 F4"), ("C2", "G3 C4 E4"), ("Bb1", "F3 Bb3 D4"), ("F2", "A3 C4 F4"),
            ("G2", "Bb3 D4 G4"), ("A1", "A3 D4 F4"), ("Bb1", "F3 Bb3 D4"), ("D2", "A3 D4 F4")]
THEME_B = "D5:3 C5:1 | C5:2 A4:2 | Bb4:3 A4:1 | F4:2 A4:2 | G4:2 Bb4:2 | D5:2 Bb4:2 | A4:2 D5:2 | C#5:4"
CHORDS_B = [("Bb1", "F3 Bb3 D4"), ("A1", "F3 A3 C4"), ("G1", "D3 G3 Bb3"), ("D2", "F3 A3 D4"),
            ("Eb2", "G3 Bb3 Eb4"), ("D2", "F3 Bb3 D4"), ("A1", "E3 A3 D4"), ("A1", "E3 A3 C#4")]


def pads(s, chords, bar, gain, vel, upper=("viola",), low=True):
    for i, (root, chord) in enumerate(chords):
        parts = chord.split()
        for inst in upper:
            s.play(inst, [(0, 4.15, chord, vel)], gain, attack=0.55, release=1.0, bar=bar + i)
        s.play("cello", [(0, 4.15, parts[0], vel)], gain, attack=0.5, release=1.0, bar=bar + i)
        if low:
            s.play("bass", [(0, 4.1, root, vel)], gain + 1, attack=0.35, release=0.9, bar=bar + i)


def harp_figure(s, chords, bar, gain, vel):
    for i, (root, chord) in enumerate(chords):
        a, b, c = chord.split()
        up = midi(a) + 12
        run = [(0, a), (1, b), (1.5, c), (2.5, up), (3.25, c)]
        for at, p in run:
            _, _, pan, dist, _ = INSTRUMENTS["harp"]
            y = note("harp", p, 3.0, vel * s.rng.uniform(0.85, 1.1), s.rng, 0.002, 1.2)
            s.place(y, ((bar + i) * 4 + at) * s.beat + abs(s.rng.normal(0, 0.012)), pan, dist, gain)


def menu():
    """Main menu: low sea and drone, then the Venturer theme on horn, strings, and both together."""
    s = Score(66, 40, seed=11)
    s.sea(-15)
    for b in range(0, 8, 2):
        s.play("bass", [(0, 8.2, "D2", 0.35)], 0, attack=1.4, release=1.8, bar=b)
        s.play("cello", [(0, 8.2, "D3", 0.3), (0, 8.2, "A3", 0.24)], -4, attack=1.8, release=1.8, bar=b)
    s.play("piano", melody("-:2 D5:2 | A4:4 | -:2 C5:2 | G4:4 | -:2 Bb4:2 | F4:4 | -:2 A4:2 | E4:4", 0.34), 1, 0.002, 2.5)
    s.play("violin", [(16, 16.2, "A5", 0.2)], -13, attack=4, release=3)
    pads(s, CHORDS_A, 8, -5, 0.4)
    harp_figure(s, CHORDS_A, 8, -8, 0.42)
    s.play("horn", melody(THEME_A, 0.46), 6, 0.05, 0.45, bar=8)
    pads(s, CHORDS_B, 16, -4, 0.5)
    harp_figure(s, CHORDS_B, 16, -9, 0.42)
    s.play("violin", melody(THEME_B, 0.55), 4, 0.12, 0.5, bar=16)
    s.play("cello", melody(octave(THEME_B, -1), 0.5), -2, 0.12, 0.5, bar=16)
    s.hit("Percussion/Timpani/Rolls/Timpani3_Roll_v3*", 0, -15, bar=23)
    pads(s, CHORDS_A, 24, -3, 0.66, upper=("viola",))
    harp_figure(s, CHORDS_A, 24, -7, 0.5)
    s.play("horn", melody(THEME_A, 0.7), 5, 0.04, 0.4, bar=24)
    s.play("violin", melody(octave(THEME_A, 1), 0.62), -3, 0.12, 0.5, bar=24)
    for i, (root, _) in enumerate(CHORDS_A):
        s.play("tuba", [(0, 3.9, root, 0.45)], -6, 0.12, 0.6, bar=24 + i)
        s.hit("Percussion/BDrumNewhit_v2*", 0, -11, bar=24 + i, low=300)
    s.play("clarinet", melody("-:2 D5:2 | C5:1 A4:3 | -:2 Bb4:2 | A4:1 F4:3 | -:2 G4:2 | F4:2 E4:2 | D4:8", 0.42), 3, 0.08, 0.6, bar=32)
    for i, (root, chord) in enumerate([CHORDS_A[0], CHORDS_A[2], CHORDS_A[4], CHORDS_A[0]]):
        s.play("viola", [(0, 8.2, chord, 0.3)], -7, attack=1.2, release=1.8, bar=32 + 2 * i)
        s.play("bass", [(0, 8.2, root, 0.35)], -1, attack=1, release=1.8, bar=32 + 2 * i)
    s.save("menu_theme", -21)


def underway():
    """Two quiet cues for long passages, played now and then with silence between."""
    s = Score(60, 20, seed=21, tail=7, loop=False)
    for i, (root, chord) in enumerate([CHORDS_B[0], CHORDS_B[3], CHORDS_A[4], CHORDS_A[3], CHORDS_B[0], CHORDS_A[1], CHORDS_A[0], CHORDS_A[0]]):
        s.play("viola", [(0, 8.3, chord, 0.3)], -5, 1.5, 2, bar=2 * i)
        s.play("bass", [(0, 8.2, root, 0.3)], -3, 1.5, 2, bar=2 * i)
        harp_figure(s, [(root, chord), (root, chord)], 2 * i, -7, 0.36)
    s.play("clarinet", melody("F4:3 G4:1 | A4:4 | -:2 A4:1 C5:1 | D5:4 | Bb4:3 A4:1 | G4:4 | -:1 F4:1 G4:1 A4:1 | C5:4 | D5:3 C5:1 | Bb4:4 | -:1 G4:1 E4:1 G4:1 | A4:8", 0.42), 6, 0.08, 0.6, bar=2)
    s.play("viola", [(0, 14, "D3 A3 D4", 0.26)], -7, 1.5, 4, bar=16)
    s.save("underway_1", -23)
    s = Score(56, 18, seed=22, tail=7, loop=False)
    s.play("bass", [(0, 16.3, "D2", 0.28), (16, 16.3, "Bb1", 0.28), (32, 8.3, "G1", 0.28), (40, 8.3, "A1", 0.3), (48, 20, "D2", 0.28)], -2, 1.6, 2.5)
    s.play("viola", [(8, 8.3, "A3 D4", 0.26), (16, 16.3, "F3 D4", 0.26), (32, 8.3, "G3 Bb3", 0.28), (40, 8.3, "E3 C#4", 0.3), (48, 20, "F3 A3 D4", 0.24)], -6, 1.6, 2.5)
    s.play("cello", melody("-:4 | A3:3 Bb3:1 | A3:2 F3:2 | E3:1 F3:1 G3:2 | F3:3 G3:1 | A3:2 D4:2 | C4:1 Bb3:1 A3:2 | Bb3:3 A3:1 | G3:2 D3:2 | E3:2 G3:2 | A3:4 | C#4:4 | D4:12", 0.46), 0, 0.12, 0.55)
    s.play("piano", [(20, 4, "D5", 0.26), (36, 4, "Bb4", 0.26), (52, 4, "A4", 0.28), (56, 4, "F4", 0.24), (60, 4, "D4", 0.24)], -7, 0.002, 3)
    s.save("underway_2", -23)


def tension():
    """Three layers of one 80 second piece, kept in step and faded in as danger grows."""
    bpm, bars = 72, 24
    harmony = ["D", "D", "D", "D", "Eb", "Eb", "D", "D", "Bb", "Bb", "A", "A", "D", "D", "F", "F", "Eb", "Eb", "G", "G", "Bb", "Bb", "A", "A"]
    colour = {"D": "A3 D4 F4", "Eb": "Bb3 Eb4 G4", "Bb": "Bb3 D4 F4", "A": "A3 C#4 G4", "F": "Ab3 C4 F4", "G": "G3 Bb3 Eb4"}
    # 1: uncertain. Bare low strings, a slow piano note, air.
    s = Score(bpm, bars, seed=31)
    for b in range(0, bars, 4):
        s.play("bass", [(0, 16.3, "D2", 0.34)], 1, 1.5, 2, bar=b)
        s.play("cello", [(0, 16.3, "D2", 0.26)], -4, 1.8, 2, bar=b)
        s.play("piano", [(0, 6, "D2", 0.34), (6, 6, ("Eb4", "D4", "F4")[(b // 4) % 3], 0.22)], -5, 0.002, 3, bar=b)
    for b, p in ((2, "A4 Bb4"), (8, "D4 Eb4"), (14, "C5 Db5"), (19, "A4 Bb4")):
        s.play("violin", [(0, 14, p, 0.18)], -11, 4, 4, bar=b)
    for b in range(1, bars, 3):
        s.hit("Percussion/gongscrape_pp.wav", 0, -26, bar=b, low=1800, distance=0.9)
    s.save("tension_1", -26)
    # 2: hunted. Low ostinato and a heartbeat drum.
    s = Score(bpm, bars, seed=32)
    for b, h in enumerate(harmony):
        root = midi(h + "2")
        for e in range(8):
            step = (0, 0, 12, 0, 0, 1 if b % 4 == 3 else 0, 12, 0)[e]
            accent = (0.55, 0.3, 0.42, 0.28, 0.48, 0.34, 0.4, 0.28)[e]
            for inst, g, up in (("cello_short", -2, 0), ("bass_short", -3, 0)):
                y = note(inst, root + step + up, 0.5, accent * s.rng.uniform(0.9, 1.08), s.rng, 0.002, 0.25)
                _, _, pan, dist, _ = INSTRUMENTS[inst]
                s.place(y, (b * 4 + e / 2) * s.beat + abs(s.rng.normal(0, 0.006)), pan, dist, g)
        s.hit("Percussion/BDrumNewhit_v2*", 0, -9, bar=b, low=220)
        s.hit("Percussion/BDrumNewhit_v1*", 0.75, -13, bar=b, low=220)
        s.play("viola", [(0, 4.2, colour[h], 0.34)], -10, 0.7, 1, bar=b)
    s.save("tension_2", -23)
    # 3: under attack. Tremolo strings, brass swells, timpani.
    s = Score(bpm, bars, seed=33)
    for b, h in enumerate(harmony):
        s.play("violin_trem", [(0, 4.2, " ".join(p[:-1] + str(int(p[-1]) + 1) for p in colour[h].split()), 0.5)], -8, 0.3, 0.7, bar=b)
        s.play("viola_trem", [(0, 4.2, colour[h], 0.5)], -7, 0.3, 0.7, bar=b)
        if b % 2 == 0:
            s.play("trombone", [(0, 7.2, h + "3", 0.5)], -4, 1.6, 1, bar=b)
            s.play("tuba", [(0, 7.2, h + "2", 0.5)], -5, 1.2, 1, bar=b)
        for at, g in ((0, -7), (1.5, -13), (2, -10), (3.5, -13)):
            s.hit("Percussion/Timpani/Timpani%d_Hit_v3*" % (1 if h in "D Eb" else 2), at, g, bar=b)
        if b % 8 == 7:
            s.hit("Percussion/Timpani/Rolls/Timpani2_Roll_v5*", 0, -11, bar=b)
    s.play("horn", melody("-:4 | -:4 | D4:2 Eb4:2 | D4:4 | -:4 | G4:3 F4:1 | D4:8 | F4:2 D4:2 | Bb3:4 | C#4:2 E4:2 | A3:4 | -:8 | Ab4:4 | F4:4 | G4:2 Eb4:2 | Bb3:4 | G4:4 | Eb4:4 | F4:2 D4:2 | Bb4:4 | A4:4 | C#4:4", 0.66), -1, 0.06, 0.4)
    s.save("tension_3", -21)


def cues():
    """Short pieces for the moments the crew will remember."""
    s = Score(60, 2, seed=41, tail=6, loop=False)
    s.play("horn", [(0, 3, "D3", 0.3), (1.5, 4, "Eb3", 0.32)], -2, 0.5, 2)
    s.play("bass", [(0, 6, "D2", 0.4)], 0, 0.4, 2.5)
    s.play("piano", [(0, 5, "D2 D3", 0.42), (1.5, 5, "Bb4", 0.3)], -3, 0.002, 3)
    s.save("cue_contact", -25)

    s = Score(72, 4, seed=42, tail=6, loop=False)
    s.hit("Percussion/Timpani/Timpani1_Hit_v3*", 0, -4)
    for inst, notes, g in (("trombone", "D3 A3", -2), ("tuba", "D2", -2), ("horn", "D4 F4", 0)):
        s.play(inst, [(0, 3.6, notes, 0.8), (4, 3.6, {"trombone": "Bb2 F3", "tuba": "Bb1", "horn": "D4 F4"}[inst], 0.7), (8, 6, {"trombone": "D3 A3", "tuba": "D2", "horn": "D4 F#4"}[inst], 0.6)], g, 0.04, 1.2)
    s.play("violin_trem", [(0, 14, "D5 A5", 0.5)], -9, 0.5, 2.5)
    s.save("cue_hit", -20)

    s = Score(60, 6, seed=43, tail=7, loop=False)
    s.play("viola", [(0, 8.3, "G3 Bb3 D4", 0.36), (8, 8.3, "F3 A3 C4", 0.36), (16, 8, "F#3 A3 D4", 0.34)], -4, 1.2, 2.5)
    s.play("bass", [(0, 8.2, "G1", 0.34), (8, 8.2, "F2", 0.34), (16, 8, "D2", 0.34)], 0, 1.2, 2.5)
    s.play("clarinet", melody("-:2 D5:2 | Bb4:3 A4:1 | C5:4 | A4:2 G4:2 | F#4:8", 0.4), -2, 0.08, 1)
    harp_figure(s, [("G2", "G3 Bb3 D4"), ("G2", "G3 Bb3 D4"), ("F2", "F3 A3 C4"), ("F2", "F3 A3 C4"), ("D2", "F#3 A3 D4")], 0, -7, 0.38)
    s.save("cue_evaded", -23)

    s = Score(72, 9, seed=44, tail=7, loop=False)
    major = [("D2", "A3 D4 F#4"), ("C2", "G3 C4 E4"), ("Bb1", "F3 Bb3 D4"), ("F2", "A3 C4 F4"), ("G2", "Bb3 D4 G4"), ("A1", "A3 D4 E4"), ("Bb1", "F3 Bb3 D4"), ("C2", "G3 C4 E4")]
    pads(s, major, 0, -2, 0.66)
    harp_figure(s, major, 0, -6, 0.55)
    tune = "D4:2 A4:2 | G4:1 F#4:1 E4:1 C4:1 | D4:3 F4:1 | A4:2 C5:2 | Bb4:3 A4:1 | D4:2 E4:2 | F4:2 D4:2 | G4:2 E4:2 | F#4:4"
    s.play("horn", melody(tune, 0.74), 2, 0.04, 0.5)
    s.play("violin", melody(octave(tune, 1), 0.62), -3, 0.1, 0.6)
    s.play("viola", [(32, 6, "F#3 A3 D4 F#4", 0.66)], -3, 0.2, 3)
    s.play("trombone", [(32, 5, "D3 A3", 0.6)], -3, 0.1, 2.5)
    s.play("bass", [(32, 6, "D2", 0.66)], 0, 0.1, 3)
    for b in (0, 4, 8):
        s.hit("Percussion/Timpani/Timpani1_Hit_v3*", 0, -8, bar=b)
    s.hit("Percussion/Timpani/Rolls/Timpani1_Roll_v3*", 0, -13, bar=7)
    s.save("cue_success", -20)

    s = Score(54, 7, seed=45, tail=8, loop=False)
    low = [("D2", "A3 D4 F4"), ("Bb1", "F3 Bb3 D4"), ("G1", "G3 Bb3 D4"), ("Eb2", "G3 Bb3 Eb4"), ("A1", "E3 A3 C#4"), ("D2", "F3 A3 D4")]
    pads(s, low, 0, -4, 0.4)
    s.play("cello", melody("A3:3 F3:1 | D4:2 Bb3:2 | G3:3 A3:1 | Bb3:2 G3:2 | A3:2 C#4:2 | D3:8", 0.55), 2, 0.14, 0.9)
    s.hit("Percussion/gongHit_p.wav", 0, -18, bar=5, low=1500, distance=0.9)
    s.hit("Percussion/BDrumNewhit_v2*", 0, -10, bar=5, low=200)
    s.save("cue_loss", -22)


def films():
    """The two harbour films: 27 seconds, three shots of nine. At 80 beats a minute a shot is three bars."""
    s = Score(80, 9, seed=51, tail=6, loop=False)  # setting out: one horn, then the quay, then open sea
    out = [("D2", "A3 D4 F4"), ("C2", "G3 C4 E4"), ("Bb1", "F3 Bb3 D4"), ("F2", "A3 C4 F4"), ("G2", "Bb3 D4 G4"), ("A1", "A3 D4 E4"),
           ("Bb1", "F3 Bb3 D4"), ("C2", "G3 C4 E4"), ("D2", "A3 D4 A4")]
    pads(s, out[:3], 0, -8, 0.34)
    pads(s, out[3:6], 3, -5, 0.5)
    pads(s, out[6:], 6, -2, 0.68, upper=("viola", "violin"))
    harp_figure(s, out[3:], 3, -8, 0.46)
    s.play("horn", melody("D4:2 A4:2 | G4:1 F4:1 E4:1 C4:1 | D4:3 F4:1", 0.5), 4, 0.05, 0.45)
    s.play("violin", melody("A4:2 C5:2 | Bb4:3 A4:1 | F4:2 E4:2", 0.56), 3, 0.12, 0.5, bar=3)
    s.play("horn", melody("D4:2 E4:2 | G4:2 E4:2 | D4:4", 0.76), 4, 0.04, 1.6, bar=6)
    s.play("violin", melody("D5:2 E5:2 | G5:2 E5:2 | D5:4", 0.66), 1, 0.1, 1.8, bar=6)
    for b, g in ((6, -9), (8, -7)):
        s.hit("Percussion/Timpani/Timpani1_Hit_v3*", 0, g, bar=b)
        s.play("tuba", [(0, 4, out[b][0], 0.5)], -5, 0.1, 1.5, bar=b)
    s.save("film_setting_out", -21)

    s = Score(80, 9, seed=52, tail=7, loop=False)  # coming home: broad from above, quiet on the water, warm on the quay
    home = [("G2", "B3 D4 G4"), ("D2", "A3 D4 F#4"), ("A1", "A3 C#4 E4"), ("B1", "F#3 B3 D4"), ("G2", "G3 B3 D4"), ("A1", "E3 A3 D4"),
            ("G2", "G3 B3 D4"), ("A1", "G3 A3 C#4"), ("D2", "F#3 A3 D4")]
    pads(s, home[:3], 0, -4, 0.56, upper=("viola", "violin"))
    pads(s, home[3:6], 3, -7, 0.36)
    pads(s, home[6:], 6, -5, 0.46)
    harp_figure(s, home, 0, -7, 0.46)
    s.play("horn", melody("D4:2 G4:2 | F#4:3 D4:1 | E4:4", 0.62), 4, 0.05, 0.5)
    s.play("clarinet", melody("D5:2 F#4:2 | B4:3 A4:1 | D4:2 E4:2", 0.46), 4, 0.08, 0.6, bar=3)
    s.play("violin", melody("D5:2 B4:2 | A4:3 E4:1 | F#4:4", 0.5), 3, 0.14, 2.2, bar=6)
    s.play("cello", melody("G3:4 | A3:2 G3:2 | F#3:4", 0.46), -1, 0.14, 2.2, bar=6)
    s.play("piano", [(32, 6, "D5 A5", 0.24)], -6, 0.002, 4)
    s.save("film_coming_home", -22)


PIECES = {"films": films, "menu": menu, "underway": underway, "tension": tension, "cues": cues}
os.makedirs(OUT, exist_ok=True)
for piece in sys.argv[3:] or PIECES:
    PIECES[piece]()
