"""Cuts the raw takes from voices.py into pieces, cleans and levels them, and writes them with an index for pack_voices.gd.

    python3 voice_align.py <raw folder>
    python3 voice_bank.py <raw folder> <output folder>
    godot --headless --script res://audio/source/pack_voices.gd -- <output folder> <bank .res>
"""
import concurrent.futures as cf, glob, json, os, subprocess, sys
import numpy as np
import voices
from scipy.signal import butter, sosfiltfilt
SR = 44100
LEVEL = 0.11      # RMS of the loud half of a line. A shout keeps some of its lead over calm speech.
LEAD = {None: 1.0, voices.URGENT: 1.2, voices.SHOUT: 1.35, voices.TENSE: 0.75, voices.CHAT["hunted"]: 0.6, voices.CHAT["shock"]: 1.2, voices.CHAT["hit"]: 1.2}
ENDING = {None: "", voices.URGENT: "!", voices.SHOUT: "!", voices.TENSE: "~"}  # Which way of speaking a piece is; anything else is talk.
HOP = SR // 200


def decode(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ar", str(SR), "-ac", "1", "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return sosfiltfilt(butter(2, 85, "highpass", fs=SR, output="sos"), np.frombuffer(raw, np.float32).astype(np.float64)).astype(np.float32)


def envelope(x):
    n = len(x) // HOP
    return np.sqrt((x[: n * HOP].reshape(n, HOP) ** 2).mean(1) + 1e-12)


def quietest(env, a, b):
    """The quietest moment between two times, in samples."""
    i, j = int(a * SR / HOP), max(int(a * SR / HOP) + 1, int(b * SR / HOP))
    j = min(j, len(env))
    return (min(i, j - 1) + int(np.argmin(env[min(i, j - 1): j]))) * HOP


def cut(x, a, b, first, last):
    y = x[a:b].copy()
    fade = lambda n: np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    n = min(len(y) // 4, int(SR * (0.012 if first else 0.006)))
    y[:n] *= fade(n)
    n = min(len(y) // 4, int(SR * (0.05 if last else 0.012)))
    y[-n:] *= fade(n)[::-1]
    return y


def main(raw, out):
    lines = json.load(open(f"{raw}/lines.json"))
    os.makedirs(out, exist_ok=True)
    index, jobs, doubtful = {}, [], []
    for f in sorted(glob.glob(f"{raw}/*_*.json")):
        batch = json.load(open(f)); x = decode(f[:-5] + ".mp3"); env = envelope(x)
        text = "".join(batch["alignment"]["characters"])
        words = batch["words"]  # From voice_align.py: [place in the text, word, start, end, score].
        order = sorted(batch["lines"].items(), key=lambda p: p[1])
        for id, at in order:
            if id not in lines:  # A line since struck out.
                continue
            line = lines[id]; spans = []
            for said, _ in line["parts"]:
                i = text.index(said, at if not spans else spans[-1][1])
                spans.append((i, i + len(said)))
            inside = [[w for w in words if a <= w[0] < b] for a, b in spans]
            before = max([w[3] for w in words if w[0] < spans[0][0]], default=0.0)
            after = min([w[2] for w in words if w[0] >= spans[-1][1]], default=len(x) / SR)
            start, end = max(before + 0.12, inside[0][0][2] - 0.2), min(after - 0.06, inside[-1][-1][3] + 0.6)
            quiet = env[int(start * SR / HOP): int(end * SR / HOP)].max() * 10 ** (-38 / 20)
            i, j = int(start * SR / HOP), int(end * SR / HOP)
            # Out from the words to the first real silence, so that breaths and stray sounds stay behind.
            still = lambda at, step: all(env[n] < quiet for n in range(at, at + 12 * step, step) if 0 <= n < len(env))
            first, last = int(inside[0][0][2] * SR / HOP), int(inside[-1][-1][3] * SR / HOP) + 6
            while first > i and not still(first - 1, -1): first -= 1
            while last < j and not still(last, 1): last += 1
            a, b = max(0, first * HOP - int(0.02 * SR)), min(len(x), last * HOP + int(0.05 * SR))
            marks = [a]
            for one, two in zip(inside, inside[1:]):
                marks.append(max(marks[-1] + int(0.11 * SR), quietest(env, min(one[-1][3], two[0][2] - 0.02), two[0][2])))
            marks.append(b)
            ends = marks[1:]
            # "Five oh" runs together with no quiet between: end the one and begin the other close to where each is heard.
            for n, (one, two) in enumerate(zip(inside, inside[1:])):
                if two[0][1][0] in "AEIOU" and two[0][1] != "ONE" and two[0][2] - one[-1][3] > 0.07:
                    ends[n] = min(marks[n + 1], int((one[-1][3] + 0.035) * SR)); marks[n + 1] = max(marks[n + 1], int((two[0][2] - 0.045) * SR))
            whole = envelope(x[a:b]); loud = whole[whole > np.median(whole)]
            gain = LEVEL * LEAD.get(line["mood"], 0.9) / np.sqrt((loud ** 2).mean())
            gain = min(gain, 0.95 / np.abs(x[a:b]).max()) if gain * np.abs(x[a:b]).max() > 1.6 else gain
            ending = ENDING.get(line["mood"], "|c")
            for n, (_, key) in enumerate(line["parts"]):
                p, q = marks[n], ends[n]
                if q - p < 0.06 * SR:
                    print("SHORT", (q - p) / SR, id, line["parts"])
                y = np.tanh(cut(x, p, q, n == 0, n == len(line["parts"]) - 1) * gain * 1.05) / 1.05
                name = f"{line['who']}_{id}_{n}"
                full = f"{key}{ending}"
                if key == "0@2" and line["parts"][n - 1][1] == "0@1":
                    continue
                if min(w[4] for w in inside[n]) < 0.1:  # The aligner was not sure of it: only for want of another.
                    doubtful.append((line["who"], full, name))
                else:
                    index.setdefault(line["who"], {}).setdefault(full, []).append(name)
                jobs.append((name, y))
    for who, full, name in doubtful:
        if full not in index[who]:
            index[who][full] = [name]
    used = {name for keys in index.values() for names in keys.values() for name in names}
    jobs = [j for j in jobs if j[0] in used]
    print("doubtful", [d[:2] for d in doubtful])
    def encode(job):
        name, y = job
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", f"{out}/{name}.ogg"], input=y.astype("<f4").tobytes(), check=True)
    with cf.ThreadPoolExecutor(4) as pool:
        list(pool.map(encode, jobs))
    json.dump(index, open(f"{out}/index.json", "w"), indent=0, ensure_ascii=False)
    print(len(jobs), "pieces,", round(sum(len(y) for _, y in jobs) / SR), "s,", {w: len(k) for w, k in index.items()})


main(*sys.argv[1:3])
