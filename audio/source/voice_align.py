"""Finds where each word of the raw takes really begins and ends, by forced alignment, for voice_bank.py.
The times that come with the takes are too loose to cut between figures. Needs torch and torchaudio.

    python3 voice_align.py <raw folder>
"""
import glob, json, re, subprocess, sys
import numpy as np, torch, torchaudio
import torchaudio.functional as F
bundle = torchaudio.pipelines.WAV2VEC2_ASR_BASE_960H
model = bundle.get_model().eval(); labels = {c: i for i, c in enumerate(bundle.get_labels())}
for f in sorted(glob.glob(f"{sys.argv[1]}/*_*.json")):
    d = json.load(open(f))
    if "words" in d: continue
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f[:-5] + ".mp3", "-ar", "16000", "-ac", "1", "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = torch.from_numpy(np.frombuffer(raw, np.float32).copy())[None]
    with torch.inference_mode():
        p = torch.log_softmax(model(x)[0], -1)
    text = "".join(d["alignment"]["characters"]); start = min(d["lines"].values())
    words = [(m.start(), re.sub("[^A-Z']", "", m[0].upper().replace("Ö", "O"))) for m in re.finditer(r"[^\s-]+", text) if m.start() >= start]
    words = [w for w in words if w[1]]
    seq = []; span = []
    for _, w in words:
        if seq: seq.append(labels["|"])
        span.append((len(seq), len(seq) + len(w))); seq += [labels[c] for c in w]
    path, score = F.forced_align(p, torch.tensor([seq]), blank=0)
    t = F.merge_tokens(path[0], score[0].exp()); step = x.shape[1] / p.shape[1] / 16000
    d["words"] = [[at, w, round(t[a].start * step, 3), round(t[b - 1].end * step, 3), round(float(np.mean([s.score for s in t[a:b]])), 2)] for (at, w), (a, b) in zip(words, span)]
    json.dump(d, open(f, "w"))
    print(f.split("/")[-1], len(words), "weakest", sorted((w[4], w[1]) for w in d["words"])[:4], flush=True)
