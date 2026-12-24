"""Measures flicker in the pictures from steady.tscn: how much each point of sky jumps between frames.
python3 steady.py out_dir [map.png]"""
import sys, glob
import numpy as np
from PIL import Image
files = sorted(glob.glob(sys.argv[1] + "/*.png"))
h = Image.open(files[0]).height
sky = slice(0, int(h * 0.42))
stack = np.stack([np.asarray(Image.open(f).convert("L"))[sky] for f in files]).astype(np.int16)
step = np.abs(np.diff(stack, axis=0))
# A thing that slides past changes once; a thing that flickers goes back and forth.
turn = np.abs(stack[2:] - 2 * stack[1:-1] + stack[:-2])
print("mean step %.3f, points jumping by over 8: %.0f a frame, mean back-and-forth %.3f, whole-sky brightness swing %.3f" % (
    step.mean(), (step > 8).sum() / len(step), turn.mean(), np.ptp(stack.mean(axis=(1, 2)))))
print("frame by frame", np.round(step.mean(axis=(1, 2)), 3))
if len(sys.argv) > 2:
    Image.fromarray(np.clip(step.max(axis=0) * 6, 0, 255).astype(np.uint8)).save(sys.argv[2])
