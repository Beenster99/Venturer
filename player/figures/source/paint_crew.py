"""Paints the crew's clothes, skin and hair from MakeHuman's CC0 textures. Writes ../textures.

    python3 paint_crew.py <makehuman_system_assets folder> [job ...]
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

A = os.path.abspath(sys.argv[1]); OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "textures"))
os.makedirs(OUT, exist_ok=True)
N = 2048
rng = np.random.default_rng(1942)


def load(path, mode="RGB", size=N): return np.asarray(Image.open(os.path.join(A, path)).convert(mode).resize((size, size), Image.LANCZOS), np.float32) / 255
def save(name, a): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, name), **({"quality": 90, "subsampling": 0} if name.endswith("jpg") else {}))


def clouds(scale, octaves=4):
    out = np.zeros((N, N), np.float32); total = 0
    for o in range(octaves):
        cells = max(2, int(N / scale) * 2 ** o); weight = .5 ** o
        small = Image.fromarray((rng.random((cells, cells)) * 255).astype(np.uint8))
        out += weight * np.asarray(small.resize((N, N), Image.BICUBIC), np.float32) / 255; total += weight
    out /= total
    return (out - out.min()) / (out.max() - out.min())


def normal_from(height, strength):
    dy, dx = np.gradient(height); n = np.dstack([-dx * strength, dy * strength, np.ones_like(height)])
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def blend_normals(a, b):
    n = np.dstack([a[..., 0] + b[..., 0], a[..., 1] + b[..., 1], a[..., 2] * b[..., 2]]); return n / np.linalg.norm(n, axis=2, keepdims=True)


y, x = np.mgrid[0:N, 0:N].astype(np.float32)
lum = lambda a: a @ np.array([.3, .59, .11], np.float32)
wide = lambda a, r: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((N // 4, N // 4)).filter(ImageFilter.GaussianBlur(r / 4)).resize((N, N), Image.BICUBIC), np.float32) / 255
grime, blotch = clouds(500), clouds(90)


def jersey_and_trousers():
    source, ao = load("clothes/male_casualsuit02/male_casualsuit02_diffuse.png"), load("clothes/male_casualsuit02/male_casualsuit02_ao.png", "L")
    folds = load("clothes/male_casualsuit02/male_casualsuit02_normal.png") * 2 - 1
    legs = (y > .412 * N) & (x < .742 * N) & (y / N < .985)
    # Thick oiled wool in broken rib. The pieces hang straight on the sheet, so ribs simply run downwards.
    wander = (clouds(300) - .5) * 9
    rib = np.abs(np.sin((x + wander) * np.pi / 13)) ** .7
    stitch = .5 + .5 * np.sin(y * 2 * np.pi / 7 + np.where(np.sin((x + wander) * np.pi / 13) > 0, 0, np.pi) + np.abs(((x + wander) % 6.5) - 3.25) * 1.1)
    fuzz = rng.random((N, N)).astype(np.float32)
    knit = .62 * rib + .3 * stitch * rib + .08 * fuzz
    shade = .62 + .38 * knit
    wool = shade[..., None] * (.82 + .18 * blotch[..., None]) * (1 - .30 * np.clip(grime - .5, 0, 1)[..., None] * 2)
    oil = .45 * np.clip(clouds(110) * 1.6 - 1.05, 0, 1)[..., None]
    crease = clouds(260, 3); ncloth = normal_from(crease * 26, 1.0)
    # Heavy blue serge from the denim: its creases without its fading.
    grey = lum(source); detail = np.clip(grey - wide(grey, 60) + .5, 0, 1)
    twill = .93 + .07 * np.sin((x + y) * 2 * np.pi / 5)
    serge = ((.35 + 1.0 * detail) * twill)[..., None] * np.array([.075, .088, .125], np.float32) * (1 + .5 * np.clip(grime - .55, 0, 1))[..., None]
    for name, colour in (("jersey_white", (.83, .80, .72)), ("jersey_navy", (.105, .125, .175))):
        top = wool * np.array(colour, np.float32) * (1 - .55 * oil * np.array([.8, .95, 1.0]))
        save(name + ".jpg", np.where(legs[..., None], serge, top) * (.35 + .65 * ao[..., None]))
    n = np.where(legs[..., None], blend_normals(folds, normal_from(twill, .8)), blend_normals(ncloth, normal_from(knit, 3.2)))
    save("jersey_normal.png", n * .5 + .5)


def working_dress():
    source, ao = load("clothes/male_casualsuit01/male_casualsuit01_diffuse.png"), load("clothes/male_casualsuit01/male_casualsuit01_ao.png", "L")
    grey = lum(source); detail = np.clip((grey - wide(grey, 50)) * 1.5 + .5, 0, 1)
    legs = (x > .355 * N) & (x < .712 * N)
    legs &= ~((x > .70 * N) & (y < .25 * N) & (y > .1 * N))
    shoes = (x < .305 * N) & (y < .31 * N) & (y > .05 * N) | (x > .72 * N) & (y > .12 * N) & (y < .20 * N)
    weave = .95 + .05 * np.sin(x * 2 * np.pi / 4) * np.sin(y * 2 * np.pi / 4)
    shirt = ((.45 + .85 * detail) * weave)[..., None] * np.array([.36, .45, .55], np.float32) * (.85 + .15 * blotch[..., None]) * (1 - .45 * np.clip(clouds(200) * 1.6 - 1, 0, 1))[..., None]
    serge = (.35 + detail)[..., None] * np.array([.07, .082, .118], np.float32)
    leather = (.2 + detail)[..., None] * np.array([.05, .045, .04], np.float32)
    out = np.where(shoes[..., None], leather, np.where(legs[..., None], serge, shirt))
    save("working_dress.jpg", out * (.35 + .65 * ao[..., None]))
    save("working_dress_normal.png", load("clothes/male_casualsuit01/male_casualsuit01_normal.png"))


def tile(noise, *sizes):
    """Noise that repeats without a seam, holding only features between the two sizes, in points. 0 to 1."""
    n = noise.shape[0]; f = np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None] ** 2
    fine, coarse = sizes; out = np.fft.ifft2(np.fft.fft2(noise) * (np.exp(-f * 2 * (np.pi * fine) ** 2) - np.exp(-f * 2 * (np.pi * coarse) ** 2))).real
    out = (out - out.mean()) / out.std(); return np.clip(out / 5 + .5, 0, 1).astype(np.float32)


def faces():
    """Bare skin only. Stubble, sweat and dirt are added in the game, differently for each man: see ../shaders/skin.gdshader."""
    for skin in ("middleage_caucasian_male", "old_caucasian_male", "young_caucasian_male", "young_caucasian_male2"):
        art = [f for f in glob.glob(os.path.join(A, "skins", skin, "*diffuse*"))][0]
        face = np.asarray(Image.open(art).convert("RGB").resize((N, N), Image.LANCZOS), np.float32) / 255
        clothed = (x < .60 * N) & (y > .19 * N) & (y < .80 * N)           # never seen, so not worth carrying
        out = np.where(clothed[..., None], np.median(face.reshape(-1, 3)[::97], axis=0), face)
        save("skin_%s.jpg" % skin, out)
        # Creases and folds stand out as they are painted: darker is deeper.
        depth = lum(out); fold = np.clip(depth - wide(depth, 40), -.12, .12) * 10
        n = normal_from(np.asarray(Image.fromarray(((fold + 1.2) / 2.4 * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255 * 2.4, 1.0) * .5 + .5
        Image.fromarray((n * 255 + .5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "skin_%s_normal.png" % skin))


def skin_detail():
    """About five centimetres of skin close up. Red and green: the lie of the surface. Blue: cut hairs. Alpha: slow blotches."""
    n = 512; raw = lambda: rng.standard_normal((n, n))
    pits = np.clip(tile(raw(), 1.6, 5) - .56, 0, 1) * 7                     # pores
    web = np.abs(tile(raw(), 3.5, 9) - .5) * 2.2                           # the fine net of lines between them
    normal = normal_from(-pits * 1.1 + np.clip(web, 0, .35) * 1.6 + tile(raw(), 6, 18) * .8, 1.0) * .5 + .5
    hairs = np.clip((tile(raw(), 1.0, 3) - .56) * 9, 0, 1)
    out = np.dstack([normal[..., 0], normal[..., 1], hairs, np.clip(tile(raw(), 22, 80) * 1.6 - .3, 0, 1)])
    Image.fromarray((out * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "skin_detail.png"))
    # Tufts for beards and cropped heads. Red: locks of two or three millimetres. Green: single hairs.
    out = np.dstack([tile(raw(), 5, 16), tile(raw(), 1.1, 4), tile(raw(), 30, 90)])
    Image.fromarray((out * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, "tufts.png"))


def ribbon():
    """The black ribbon of a rating's cap, once round. In wartime it gave no boat's name."""
    big = Image.new("RGB", (4096, 256), (7, 7, 9)); draw = ImageDraw.Draw(big)
    font = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf", 128)
    text = "H.M. SUBMARINES"; wide_ = sum(draw.textlength(c, font=font) + 16 for c in text); at = 2048 - wide_ / 2
    for c in text:
        draw.text((at, 128), c, font=font, fill=(186, 140, 58), anchor="lm"); at += draw.textlength(c, font=font) + 16
    big.resize((2048, 128), Image.LANCZOS).save(os.path.join(OUT, "cap_ribbon.png"))


def small_things():
    for hair in ("short01", "short02", "short04"):
        a = load("hair/%s/%s_diffuse.png" % (hair, hair), "RGBA", 1024)
        g = lum(a[..., :3]); a[..., :3] = (g / max(.01, np.percentile(g[a[..., 3] > .5], 70)))[..., None] * .55   # tinted in the game
        save("hair_%s.png" % hair, a)
        Image.open(os.path.join(A, "hair", hair, hair + "_normal.png")).convert("RGB").resize((1024, 1024)).save(os.path.join(OUT, "hair_%s_normal.png" % hair)) if os.path.exists(os.path.join(A, "hair", hair, hair + "_normal.png")) else None
    for folder in sorted(glob.glob(os.path.join(A, "eyebrows", "eyebrow0*"))):
        Image.open(glob.glob(folder + "/*.png")[0]).convert("RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, os.path.basename(folder) + ".png"))
    Image.open(glob.glob(os.path.join(A, "eyelashes", "eyelashes01", "*.png"))[0]).convert("RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "eyelashes.png"))
    for eye in ("brown", "blue", "grey", "green"):
        found = glob.glob(os.path.join(A, "eyes", "materials", "*%s*eye*.png" % eye)) + glob.glob(os.path.join(A, "eyes", "materials", "*%s*.png" % eye))
        if found: Image.open(found[0]).convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "eye_%s.jpg" % eye), quality=92)
    Image.open(glob.glob(os.path.join(A, "clothes", "shoes03", "*diffuse*"))[0]).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "shoes.jpg"), quality=88)


JOBS = (jersey_and_trousers, working_dress, faces, skin_detail, ribbon, small_things)
for job in JOBS:
    if not sys.argv[2:] or job.__name__ in sys.argv[2:]: job()
