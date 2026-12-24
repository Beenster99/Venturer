"""Draws every dial, engraved plate, chart and notice into one picture atlas (4096 px)."""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SS = 2  # drawn at twice the size, then reduced
_f = {}


def font(name, px, wght=None):
    k = (name, int(px), wght)
    if k not in _f:
        f = ImageFont.truetype(f"{HERE}/fonts/{name}.ttf", int(px))
        if wght:
            ax = f.get_variation_axes(); f.set_variation_by_axes([wght if b"eight" in a["name"] else a["default"] for a in ax])
        _f[k] = f
    return _f[k]


INK = {"black": ((14, 16, 18), (236, 232, 214)), "white": ((226, 219, 196), (22, 20, 18)), "blue": ((13, 22, 30), (232, 232, 220)),
       "silver": ((176, 176, 170), (16, 16, 16))}


class Atlas:
    def __init__(self, size=4096):
        self.im = Image.new("RGB", (size, size), (120, 116, 104)); self.size = size; self.x = self.y = self.h = 0; self.queue = []; self.uv = {}

    def add(self, name, im):
        self.queue.append((name, im)); return name

    def pack(self):
        for name, im in sorted(self.queue, key=lambda q: -q[1].height):
            w, h = im.size
            if self.x+w+4 > self.size: self.x = 0; self.y += self.h+4; self.h = 0
            assert self.y+h <= self.size, "atlas full"
            self.im.paste(im, (self.x, self.y)); s = self.size
            self.uv[name] = ((self.x+1)/s, (self.y+1)/s, (self.x+w-1)/s, (self.y+h-1)/s)
            self.x += w+4; self.h = max(self.h, h)
        return self.uv


def _age(im, seed, amt=1.0):
    """Yellowing, specks and faint stains, so faces do not look printed yesterday."""
    r = np.random.default_rng(seed); w, h = im.size
    lo = Image.fromarray((r.random((7, 7))*255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    warm = Image.composite(Image.new("RGB", (w, h), (250, 246, 232)), Image.new("RGB", (w, h), (226, 212, 184)), lo.point(lambda v: int(255-(255-v)*.75*amt)))
    from PIL import ImageChops
    im = ImageChops.multiply(im, warm); d = ImageDraw.Draw(im, "RGBA")
    for _ in range(int(w*h/9000*amt)):
        x, y, s = r.random()*w, r.random()*h, r.random()*1.6+.3
        d.ellipse((x-s, y-s, x+s, y+s), fill=(60, 44, 24, int(30+r.random()*70)))
    return im


def pol(c, r, clock):
    a = math.radians(clock); return (c+r*math.sin(a), c-r*math.cos(a))


def dial(px, lo, hi, major, minor, a0=-135, a1=135, unit="", title="", ink="black", labels=None, fmt=None, num=.13, mid=None, reds=(), seed=1, maker=True, ring=True, face="Cabin", r_num=.70):
    """A round scale. Angles are clockwise from the top. Returns the finished face."""
    s = px*SS; c = s/2; bg, fg = INK[ink]; im = Image.new("RGB", (s, s), bg); d = ImageDraw.Draw(im); R = c*.955
    ang = lambda v: a0+(v-lo)/(hi-lo)*(a1-a0)
    for x0, x1, col in reds:
        d.arc((c-R*.93, c-R*.93, c+R*.93, c+R*.93), ang(x0)-90, ang(x1)-90, fill=col, width=int(R*.05))
    if ring:
        for q in (.97, .885): d.arc((c-R*q, c-R*q, c+R*q, c+R*q), a0-90, a1-90, fill=fg, width=max(2, int(R*.007)))
    n = int(round((hi-lo)/minor))
    for i in range(n+1):
        v = lo+i*minor; big = abs((v-lo)/major-round((v-lo)/major)) < 1e-6
        half = abs((v-lo)/(major/2)-round((v-lo)/(major/2))) < 1e-6
        d.line([pol(c, R*.97, ang(v)), pol(c, R*(.82 if big else .86 if half else .90), ang(v))], fill=fg, width=max(2, int(R*(.020 if big else .010))))
    f = font(face, R*num*1.45, 700 if face in ("Cabin", "Oswald") else None); k = int(round((hi-lo)/major))
    for i in range(k+1):
        v = lo+i*major; t = labels[i] if labels else (fmt(v) if fmt else f"{v:g}")
        if t is None: continue
        d.text(pol(c, R*r_num, ang(v)), t, font=f, fill=fg, anchor="mm")
    if mid:
        for t, dy, sz in mid: d.text((c, c+R*dy), t, font=font("Cabin", R*sz, 600), fill=fg, anchor="mm")
    if title: d.text((c, c-R*.30), title, font=font("Cabin", R*.115, 700), fill=fg, anchor="mm")
    if unit: d.text((c, c+R*.33), unit, font=font("Cabin", R*.105, 600), fill=fg, anchor="mm")
    if maker:
        d.text((c, c+R*.60), "PATT. %d" % (1200+seed*37 % 8000), font=font("Cabin", R*.055, 500), fill=fg, anchor="mm")
        d.text((c, c+R*.67), "A.P.  No. %d" % (40000+seed*7919 % 50000), font=font("Cabin", R*.05, 500), fill=fg, anchor="mm")
    return _age(im, seed).resize((px, px), Image.LANCZOS)


def clock(px, seed=5):
    s = px*SS; c = s/2; im = Image.new("RGB", (s, s), INK["white"][0]); d = ImageDraw.Draw(im); R = c*.955; fg = INK["white"][1]
    for i in range(60): d.line([pol(c, R*.95, i*6), pol(c, R*(.86 if i % 5 == 0 else .91), i*6)], fill=fg, width=int(R*(.022 if i % 5 == 0 else .008)))
    f = font("Cabin", R*.2, 700); g = font("Cabin", R*.085, 600)
    for i in range(1, 13):
        d.text(pol(c, R*.73, i*30), str(i), font=f, fill=fg, anchor="mm"); d.text(pol(c, R*.54, i*30), str(i+12 if i < 12 else 24), font=g, fill=(120, 20, 14), anchor="mm")
    d.text((c, c+R*.28), "ELLIOTT TYPE  LONDON", font=font("Cabin", R*.05, 500), fill=fg, anchor="mm")
    return _age(im, seed).resize((px, px), Image.LANCZOS)


def compass(px, seed=6, ink="black", names=True):
    s = px*SS; c = s/2; bg, fg = INK[ink]; im = Image.new("RGB", (s, s), bg); R = c*.955; d = ImageDraw.Draw(im)
    for i in range(360): d.line([pol(c, R*.97, i), pol(c, R*(.84 if i % 10 == 0 else .88 if i % 5 == 0 else .92), i)], fill=fg, width=max(2, int(R*(.014 if i % 10 == 0 else .006))))
    f = font("Cabin", R*.105, 700)
    for i in range(0, 360, 10 if px > 500 else 30):
        t = Image.new("L", (int(R*.4), int(R*.2)), 0); ImageDraw.Draw(t).text((t.width/2, t.height/2), f"{i:03d}" if i % 30 == 0 else f"{i//10}", font=f if i % 30 == 0 else font("Cabin", R*.06, 600), fill=255, anchor="mm")
        t = t.rotate(-i, expand=True, resample=Image.BICUBIC); x, y = pol(c, R*.75, i); im.paste(Image.new("RGB", t.size, fg), (int(x-t.width/2), int(y-t.height/2)), t)
    if names:
        for i, n in enumerate("NESW"):
            t = Image.new("L", (int(R*.3), int(R*.3)), 0); ImageDraw.Draw(t).text((t.width/2, t.height/2), n, font=font("Cabin", R*.22, 700), fill=255, anchor="mm")
            t = t.rotate(-90*i, resample=Image.BICUBIC); x, y = pol(c, R*.50, i*90); im.paste(Image.new("RGB", t.size, fg), (int(x-t.width/2), int(y-t.height/2)), t)
    return _age(im, seed).resize((px, px), Image.LANCZOS)


def telegraph(px, name, seed=8):
    """Seven orders, matching the simulation's telegraph from full astern to full ahead."""
    orders = ["FULL\nASTERN", "SLOW\nASTERN", "STOP", "SILENT", "SLOW\nAHEAD", "HALF\nAHEAD", "FULL\nAHEAD"]
    s = px*SS; c = s/2; im = Image.new("RGB", (s, s), INK["white"][0]); d = ImageDraw.Draw(im); R = c*.955; fg = INK["white"][1]
    step = 40; a = -3*step
    for i, o in enumerate(orders):
        m = a+i*step; col = (150, 28, 20) if i < 2 else (30, 30, 30) if i in (2,) else (22, 60, 40) if i == 3 else fg
        d.line([pol(c, R*.97, m-step/2), pol(c, R*.42, m-step/2)], fill=fg, width=int(R*.012))
        t = Image.new("L", (int(R*.62), int(R*.34)), 0); ImageDraw.Draw(t).multiline_text((t.width/2, t.height/2), o, font=font("Cabin", R*(.115 if i != 3 else .12), 700), fill=255, anchor="mm", align="center", spacing=2)
        t = t.rotate(-m, expand=True, resample=Image.BICUBIC); x, y = pol(c, R*.71, m); im.paste(Image.new("RGB", t.size, col), (int(x-t.width/2), int(y-t.height/2)), t)
    d.line([pol(c, R*.97, a+7*step-step/2), pol(c, R*.42, a+7*step-step/2)], fill=fg, width=int(R*.012))
    for q in (.97, .42): d.ellipse((c-R*q, c-R*q, c+R*q, c+R*q), outline=fg, width=int(R*.014))
    d.text((c, c+R*.84), name, font=font("Cabin", R*.09, 700), fill=fg, anchor="mm")
    return _age(im, seed).resize((px, px), Image.LANCZOS)


def arcscale(px, seed=9):
    """The curved plane-angle scale above each planes wheel. 120 degree sector, DIVE on the left to RISE on the right, 25 degrees each way. Full disc picture, only the band is used."""
    s = px*SS; c = s/2; im = Image.new("RGB", (s, s), (150, 146, 134)); d = ImageDraw.Draw(im); R = c*.98; fg = (16, 15, 14)
    for v in range(-30, 31):
        m = v*2.0
        d.line([pol(c, R, m), pol(c, R*(.945 if v % 5 == 0 else .965), m)], fill=fg, width=int(R*(.008 if v % 5 == 0 else .004)))
        if v % 5 == 0:
            t = Image.new("L", (int(R*.1), int(R*.07)), 0); ImageDraw.Draw(t).text((t.width/2, t.height/2), str(abs(v)), font=font("Cabin", R*.05, 700), fill=255, anchor="mm")
            t = t.rotate(-m, expand=True, resample=Image.BICUBIC); x, y = pol(c, R*.915, m); im.paste(Image.new("RGB", t.size, fg), (int(x-t.width/2), int(y-t.height/2)), t)
    for m, w, col in ((-37, "DIVE", (130, 24, 16)), (37, "RISE", (20, 60, 90))):
        t = Image.new("L", (int(R*.24), int(R*.07)), 0); ImageDraw.Draw(t).text((t.width/2, t.height/2), w, font=font("Cabin", R*.055, 700), fill=255, anchor="mm")
        t = t.rotate(-m, expand=True, resample=Image.BICUBIC); x, y = pol(c, R*.865, m); im.paste(Image.new("RGB", t.size, col), (int(x-t.width/2), int(y-t.height/2)), t)
    return _age(im, seed, 1.4).resize((px, px), Image.LANCZOS)


def plate(text, w=256, h=96, ink="black", size=.30, seed=3, border=True, screws=True, fontname="Cabin"):
    W, H = w*SS, h*SS; bg, fg = {"black": ((20, 19, 18), (222, 214, 190)), "brass": ((172, 136, 70), (24, 18, 10)), "white": ((214, 206, 182), (24, 22, 20)), "red": ((120, 22, 14), (236, 226, 206))}[ink]
    im = Image.new("RGB", (W, H), bg); d = ImageDraw.Draw(im)
    if border: d.rounded_rectangle((H*.05, H*.05, W-H*.05, H*.95), H*.08, outline=fg, width=max(2, int(H*.02)))
    f = font(fontname, H*size, 700 if fontname == "Cabin" else None)
    while max(d.textlength(l, font=f) for l in text.split("\n")) > W-H*.3: f = font(fontname, f.size-2, 700 if fontname == "Cabin" else None)
    d.multiline_text((W/2, H/2), text, font=f, fill=fg, anchor="mm", align="center", spacing=H*.03)
    if screws and border:
        for x in (H*.11, W-H*.11): d.ellipse((x-H*.045, H/2-H*.045, x+H*.045, H/2+H*.045), fill=tuple(int(q*.55) for q in fg)); d.line((x-H*.03, H/2-H*.03, x+H*.03, H/2+H*.03), fill=bg, width=3)
    return _age(im, seed, .8).resize((w, h), Image.LANCZOS)


def notice(title, lines, w=384, h=512, seed=4, typed=True):
    W, H = w*SS, h*SS; im = Image.new("RGB", (W, H), (216, 206, 178)); d = ImageDraw.Draw(im); fn = "SpecialElite-Regular" if typed else "Cabin"
    d.text((W/2, H*.07), title, font=font("Cabin", W*.066, 700), fill=(28, 24, 20), anchor="mm"); d.line((W*.08, H*.105, W*.92, H*.105), fill=(40, 34, 28), width=3)
    y = H*.14; step = min(H*.045, H*.82/max(1, len(lines)))
    for l in lines: d.text((W*.08, y), l, font=font(fn, min(step*.82, W*.047)), fill=(38, 32, 28)); y += step
    return _age(im, seed, 1.6).resize((w, h), Image.LANCZOS)


def chart(w=1400, h=1000, seed=21):
    """A period-style Admiralty chart of the Sicilian narrows, drawn from scratch. Coast shapes are simplified by hand from public geography."""
    s = SS; W, H = w*s, h*s; paper = (222, 212, 184); land = (201, 186, 140); ink = (44, 40, 38)
    im = Image.new("RGB", (W, H), paper); d = ImageDraw.Draw(im); lon0, lon1, lat0, lat1 = 9.6, 16.4, 34.9, 38.9
    P = lambda lo, la: ((lo-lon0)/(lon1-lon0)*W, (lat1-la)/(lat1-lat0)*H)
    r = np.random.default_rng(seed)

    def rough(pts, amp, it=4):
        p = [np.array(q, float) for q in pts]
        for _ in range(it):
            q = []
            for i in range(len(p)):
                a, b = p[i], p[(i+1) % len(p)]; q += [a, (a+b)/2+r.normal(0, amp*np.linalg.norm(b-a), 2)]
            p = q
        return [P(*q) for q in p]
    sicily = [(12.43, 37.8), (12.5, 38.02), (12.75, 38.18), (13.1, 38.19), (13.35, 38.18), (13.75, 37.98), (14.05, 38.03), (14.6, 38.07), (15.1, 38.13), (15.62, 38.27), (15.5, 38.05), (15.27, 37.8), (15.08, 37.5), (15.1, 37.32), (15.3, 37.05), (15.1, 36.68), (14.75, 36.72), (14.45, 36.8), (14.2, 37.07), (13.9, 37.1), (13.5, 37.28), (13.2, 37.45), (12.9, 37.57), (12.65, 37.56)]
    tunis = [(9.0, 37.2), (9.85, 37.33), (10.2, 37.2), (10.3, 36.85), (10.6, 36.85), (11.03, 37.07), (11.1, 36.88), (10.85, 36.6), (10.6, 36.4), (10.45, 36.1), (10.65, 35.8), (11.0, 35.6), (11.1, 35.2), (10.85, 34.9), (10.7, 34.5), (9.0, 34.5)]
    calab = [(15.65, 38.2), (15.65, 37.95), (16.05, 37.92), (16.2, 38.3), (16.6, 38.45), (16.6, 39.2), (16.0, 39.2), (16.1, 38.75), (15.85, 38.62), (15.9, 38.4)]
    polys = [rough(sicily, .035), rough(tunis, .03), rough(calab, .03)] + [rough([(x-a, y), (x, y+b), (x+a, y), (x, y-b)], .05, 3) for x, y, a, b in ((11.98, 36.78, .07, .05), (14.42, 35.9, .13, .07), (14.25, 36.05, .07, .035), (12.57, 35.5, .06, .025), (12.07, 37.95, .03, .03), (12.33, 37.93, .035, .02), (12.35, 38.0, .03, .015), (12.86, 35.86, .02, .02), (14.95, 38.42, .05, .04), (14.95, 38.55, .05, .04))]
    m = Image.new("L", (W, H), 0); md = ImageDraw.Draw(m)
    for p in polys: md.polygon(p, fill=255)
    for k, tone in ((46, (188, 200, 190)), (22, (170, 188, 184))):
        g = m.resize((W//8, H//8)).filter(ImageFilter.GaussianBlur(k/8*s)).point(lambda v: 255 if v > 22 else 0).resize((W, H)); im.paste(tone, (0, 0, W, H), g)
        e = g.filter(ImageFilter.FIND_EDGES); im.paste((120, 128, 122), (0, 0, W, H), e)
    d = ImageDraw.Draw(im)
    for p in polys: d.polygon(p, fill=land); d.line(p+[p[0]], fill=ink, width=3*s//2)
    mp = m.load(); f = font("Cabin", 13*s, 500)
    for _ in range(430):
        x, y = r.random()*W, r.random()*H
        if mp[int(x), int(y)] == 0 and not (.30*W < x < .68*W and y < .13*H): d.text((x, y), str(int(20+r.random()**2*700)), font=f, fill=(90, 84, 78), anchor="mm")
    for i in range(10, 17): d.line([P(i, lat0), P(i, lat1)], fill=(92, 86, 78), width=2); d.text((P(i, lat1)[0]+8, 40), f"{i}\u00b0", font=font("Cabin", 24*s, 600), fill=ink)
    for i in range(35, 39): d.line([P(lon0, i), P(lon1, i)], fill=(92, 86, 78), width=2); d.text((40, P(lon0, i)[1]+8), f"{i}\u00b0", font=font("Cabin", 24*s, 600), fill=ink)
    for x, y in ((11.6, 35.6), (15.8, 36.3)):
        cx, cy = P(x, y); R = 120*s
        for q in (1, .8): d.ellipse((cx-R*q, cy-R*q, cx+R*q, cy+R*q), outline=(120, 40, 70), width=3)
        for a in range(0, 360, 5): ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a)); L = .8 if a % 10 else .7; d.line((cx+R*ca, cy+R*sa, cx+R*L*ca, cy+R*L*sa), fill=(120, 40, 70), width=2)
        d.line((cx, cy+R*.7, cx, cy-R*1.15), fill=(120, 40, 70), width=4)
    for t, x, y, z, c in (("SICILY", 14.1, 37.55, 54, ink), ("TUNISIA", 9.95, 36.2, 40, ink), ("MALTA", 14.42, 35.72, 26, ink), ("Pantelleria", 11.98, 36.93, 20, ink), ("Lampedusa", 12.57, 35.38, 20, ink), ("SICILIAN  CHANNEL", 12.6, 36.6, 32, (70, 84, 92)), ("Palermo", 13.4, 38.04, 18, ink), ("Trapani", 12.75, 37.93, 18, ink), ("C. Bon", 10.75, 36.98, 18, ink), ("Bizerta", 9.8, 37.18, 18, ink)):
        d.text(P(x, y), t, font=font("Cabin", z*s, 600), fill=c, anchor="mm")
    pen = [(14.6, 35.95), (14.3, 36.3), (13.2, 36.55), (12.4, 37.1), (11.7, 37.65), (12.0, 38.35)]; q = [P(*a) for a in pen]
    d.line(q, fill=(60, 60, 70), width=4)
    for (x, y), t in zip(q, ("2200/11", "0430", "1300", "2015", "0510/13", "PATROL")): d.ellipse((x-9, y-9, x+9, y+9), outline=(60, 60, 70), width=4); d.text((x+16, y-26), t, font=font("Kalam-Regular", 21*s), fill=(60, 60, 70))
    x0, y0 = P(12.95, 38.83); d.text((x0, y0+20), "MEDITERRANEAN SEA", font=font("Cabin", 34*s, 700), fill=ink, anchor="ma"); d.text((x0, y0+66*s), "SICILY TO TUNIS AND MALTA", font=font("Cabin", 25*s, 600), fill=ink, anchor="ma"); d.text((x0, y0+100*s), "SOUNDINGS IN FATHOMS", font=font("Cabin", 15*s, 500), fill=ink, anchor="ma")
    for q in (10, 18): d.rectangle((q*s, q*s, W-q*s, H-q*s), outline=ink, width=3)
    return _age(im, seed, .9).resize((w, h), Image.LANCZOS)
