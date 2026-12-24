"""Cuts the filmed shots to 30 seconds, with titles, and joins the sound.

    python3 cut.py <folder of shots> <sound.wav> <out.mp4> [height, 2160]     --look 12 writes one still in twelve instead
A sound of "none" leaves the film silent, to have its sound joined later. FFMPEG in the environment names the ffmpeg to use.
"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "../../ui/theme/fonts")
FPS, BEAT = 24, 20
look = int(sys.argv[sys.argv.index("--look") + 1]) if "--look" in sys.argv else 0
folder, sound, out = sys.argv[1:4]
H = int(sys.argv[4]) if len(sys.argv) > 4 and sys.argv[4].isdigit() else 2160
W, PH = H * 16 // 9, round(H * 1608 / 2160)          # the picture is 2.39 to 1, with black above and below
TOP = (H - PH) // 2
# shot, beats long, seconds skipped at its start
EDIT = [("passing", 5, 0.0), ("diving", 3, 0.15), ("control", 3, 0.2), ("listening", 2, 0.1), ("periscope", 3, 0.2), ("firing", 1.5, 0.1), ("torpedo", 1.5, 0.3),
        ("hit", 3, 0.0), ("hunter", 2.5, 0.1), ("charges", 2, 0.35), ("shaken", 1.5, 0.1), ("burning", 1, 0.15), ("flooding", 1, 0.2), ("moonlight", 6, 0.0)]
GOLD, PALE = (222, 178, 104), (232, 226, 212)


def words(text, font, size, colour, spacing, y, weight=None, x_mid=0.5):
    """A line of spaced capitals centred on x_mid, across the picture, with a soft shadow so that it reads on bright sky."""
    f = ImageFont.truetype(os.path.join(FONTS, font), round(size * H / 1080))
    if weight:
        f.set_variation_by_axes([weight] if len(f.get_variation_axes()) == 1 else [weight, 100])
    gap = spacing * f.size
    wide = sum(f.getlength(c) + gap for c in text) - gap
    pad = f.size
    im = Image.new("L", (round(wide) + 2 * pad, f.size * 3), 0)
    d, x = ImageDraw.Draw(im), pad
    for c in text:
        d.text((x, pad), c, font=f, fill=255)
        x += f.getlength(c) + gap
    small = im.resize((im.width // 8, im.height // 8))
    from PIL import ImageFilter
    shade = small.filter(ImageFilter.GaussianBlur(f.size / 8 * 0.28)).resize(im.size, Image.BILINEAR)
    at = (round(W * x_mid) - im.width // 2, round(y * PH) - im.height // 2)
    return np.asarray(im, np.float32)[..., None] / 255, np.minimum(np.asarray(shade, np.float32)[..., None] / 255 * 1.3, 0.7), np.array(colour, np.float32), at


# words, first picture, last picture, pictures to fade in and out
TITLES = [(words("THE MEDITERRANEAN, 1942", "Cabin.ttf", 38, PALE, 0.28, 0.85, 500, 0.23), 26, 92, 14, 14),
          (words("ONE BOAT.  ONE CREW.", "Cabin.ttf", 38, PALE, 0.28, 0.85, 500), 168, 214, 8, 8),
          (words("EVERY DECISION IS YOURS.", "Cabin.ttf", 38, PALE, 0.28, 0.85, 500), 446, 486, 8, 8),
          (words("VENTURER", "Cabin.ttf", 118, GOLD, 0.30, 0.30, 600), 606, 720, 16, 1),
          (words("CREW WANTED", "Cabin.ttf", 40, PALE, 0.42, 0.48, 500), 640, 720, 14, 1)]

frames, black = [], {}
for shot, beats, skip in EDIT:
    first = round(skip * FPS)
    for i in range(round(beats * BEAT)):
        frames.append(os.path.join(folder, shot, "%04d.jpg" % (first + i)))
assert len(frames) == 720
START = {}
n = 0
for shot, beats, _ in EDIT:
    START[shot] = n
    n += round(beats * BEAT)


def light(i):
    """How far the picture is up from black."""
    up = min(1.0, i / 20)
    up *= min(1.0, (720 - 1 - i) / 16)
    a = START["hunter"]
    if a - 7 <= i < a:
        up *= (a - 1 - i) / 7
    elif a <= i < a + 14:
        up *= (i - a) / 14
    a = START["moonlight"]
    if a - 3 <= i < a:
        up *= 0
    elif a <= i < a + 14:
        up *= (i - a + 1) / 15
    return up


def make(i):
    im = Image.open(frames[i]).convert("RGB")
    if im.size != (W, PH):
        im = im.resize((W, PH), Image.LANCZOS)
    up = light(i)
    if up < 1:
        im = im.point([round(v * up) for v in range(256)] * 3)
    p = np.array(im)
    for (ink, shade, colour, (x, y)), a, b, fade_in, fade_out in TITLES:
        if a <= i < b:
            k = min(1.0, (i - a + 1) / fade_in, (b - i) / fade_out) * (up if i > 700 else 1)
            part = p[y: y + ink.shape[0], x: x + ink.shape[1]]
            f = part.astype(np.float32) * (1 - shade * k)
            part[:] = (f * (1 - ink * k) + colour * ink * k + 0.5).astype(np.uint8)
    full = np.zeros((H, W, 3), np.uint8)
    full[TOP: TOP + PH] = p
    return full


if look:
    os.makedirs(out, exist_ok=True)
    for i in range(look // 2, 720, look):
        Image.fromarray(make(i)).save(os.path.join(out, "%03d.jpg" % i), quality=90)
    sys.exit()
size = ["-crf", "18", "-maxrate", "40M", "-bufsize", "60M"] if H > 1200 else ["-crf", "17"]
silent = sound == "none"
enc = subprocess.Popen([os.environ.get("FFMPEG", "ffmpeg"), "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-"]
                       + ([] if silent else ["-i", sound, "-c:a", "aac", "-b:a", "320k"])
                       + ["-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p", "-c:v", "libx264", "-preset", "slow", *size, "-profile:v", "high",
                          "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-t", "30", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
with ThreadPoolExecutor(3) as pool:
    for i in range(0, 720, 6):
        for p in pool.map(make, range(i, min(i + 6, 720))):
            enc.stdin.write(p.tobytes())
enc.stdin.close()
sys.exit(enc.wait())
