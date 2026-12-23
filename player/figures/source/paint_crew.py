"""Paints the crew's clothes and faces from MakeHuman's CC0 textures. Writes ../textures.

    python3 paint_crew.py <makehuman_system_assets folder>      (after build_crew.py, which records where beards grow)
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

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


def faces():
    for skin, growth in (("middleage_caucasian_male", .75), ("old_caucasian_male", 1.0), ("young_caucasian_male", .35), ("young_caucasian_male2", .6)):
        art = [f for f in glob.glob(os.path.join(A, "skins", skin, "*diffuse*"))][0]
        face = np.asarray(Image.open(art).convert("RGB").resize((N, N), Image.LANCZOS), np.float32) / 255
        quads = np.load("/tmp/skin_%s.npz" % skin)["tri"]
        p = quads[..., 2:]; top = p[..., 2].max()
        nose = p[(np.abs(p[..., 0]) < .012) & (p[..., 2] > top - .17) & (p[..., 2] < top - .09)]
        tip = nose[nose[:, 1].argmin()]                                  # the most forward point of the face
        mask = Image.new("L", (N, N)); draw = ImageDraw.Draw(mask)
        for q in quads:
            c = q[:, 2:].mean(0); below = tip[2] - c[2]; back = c[1] - tip[1]; side = abs(c[0])
            jaw = 1 if (.008 < below < .125 and back < .105 and not (below < .055 and side > .030 + .55 * max(0, below - .012) and back < .06 and side < .052)) else 0
            burns = 1 if (-.045 < below <= .06 and side > .058 and .055 < back < .098) else 0
            if jaw or burns: draw.polygon([(u * N, (1 - v) * N) for u, v in q[:, :2]], fill=255)
        grow = np.asarray(mask.resize((N // 4, N // 4)).filter(ImageFilter.GaussianBlur(5)).resize((N, N), Image.BICUBIC), np.float32) / 255
        red = face[..., 0] - face[..., 1]; lips = np.clip((red - np.median(red[grow > .5]) - .07) * 14, 0, 1)
        hairs = np.asarray(Image.fromarray((rng.random((N, N)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.8)), np.float32) / 255
        hairs = np.clip((hairs - .47) * 9, 0, 1)
        beard = (grow * (1 - lips) * growth * (.35 + .65 * hairs))[..., None]
        out = face * (1 - beard * np.array([.50, .47, .42]))
        out *= 1 - .12 * np.clip(clouds(120) * 1.8 - 1, 0, 1)[..., None]  # a day or two without much washing
        clothed = (x < .60 * N) & (y > .19 * N) & (y < .80 * N)           # never seen, so not worth carrying
        out = np.where(clothed[..., None], np.median(face.reshape(-1, 3)[::97], axis=0), out)
        save("skin_%s.jpg" % skin, out)


def small_things():
    for hair in ("short02", "short04"):
        a = load("hair/%s/%s_diffuse.png" % (hair, hair), "RGBA", 1024)
        g = lum(a[..., :3]); a[..., :3] = (g / max(.01, np.percentile(g[a[..., 3] > .5], 70)))[..., None] * .55   # tinted in the game
        save("hair_%s.png" % hair, a)
        Image.open(os.path.join(A, "hair", hair, hair + "_normal.png")).convert("RGB").resize((1024, 1024)).save(os.path.join(OUT, "hair_%s_normal.png" % hair)) if os.path.exists(os.path.join(A, "hair", hair, hair + "_normal.png")) else None
    for folder in sorted(glob.glob(os.path.join(A, "eyebrows", "eyebrow00[1-4]"))):
        Image.open(glob.glob(folder + "/*.png")[0]).convert("RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, os.path.basename(folder) + ".png"))
    Image.open(glob.glob(os.path.join(A, "eyelashes", "eyelashes01", "*.png"))[0]).convert("RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "eyelashes.png"))
    for eye in ("brown", "blue", "grey", "green"):
        found = glob.glob(os.path.join(A, "eyes", "materials", "*%s*eye*.png" % eye)) + glob.glob(os.path.join(A, "eyes", "materials", "*%s*.png" % eye))
        if found: Image.open(found[0]).convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "eye_%s.jpg" % eye), quality=92)
    Image.open(glob.glob(os.path.join(A, "clothes", "shoes03", "*diffuse*"))[0]).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, "shoes.jpg"), quality=88)


for job in (jersey_and_trousers, working_dress, faces, small_things): job()
