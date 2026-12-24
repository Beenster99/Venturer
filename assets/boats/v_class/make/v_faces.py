"""Faces of the V-class instruments that differ from her sisters', after the photographs of HMS Voracious."""
import dials as D
from PIL import Image, ImageDraw


def tube_orders(w=760, h=580):
    """The box of lit windows by which the control room tells the tube space what to do: a column for each tube, a knob under each."""
    s = 2; im = Image.new("RGB", (w*s, h*s), (26, 26, 27)); d = ImageDraw.Draw(im); f = lambda q: D.font("Cabin", q*s, 700); brass = (176, 168, 146)
    d.rounded_rectangle((8*s, 8*s, (w-8)*s, (h-8)*s), 14*s, outline=brass, width=5*s); d.text((w*s/2, 34*s), "TUBE ORDERS", font=f(30), fill=brass, anchor="mm")
    for c, n in enumerate("4213"):
        x = 100+c*187
        for r, t in enumerate(("BLOW UP", "STAND BY", "", "FIRED", "READY", "OPEN")):
            y = 88+r*56+(26 if r > 2 else 0); lit = (c, r) in ((1, 4), (2, 4)); d.rectangle(((x-58)*s, (y-22)*s, (x+58)*s, (y+22)*s), fill=(214, 176, 92) if lit else (120, 113, 92) if t else (40, 40, 38), outline=brass, width=4*s); d.text((x*s, y*s), t, font=f(20), fill=(20, 18, 14), anchor="mm")
        d.text((x*s, 466*s), n, font=f(34), fill=brass, anchor="mm")
    return D._age(im, 71).resize((w, h), Image.LANCZOS)


def order_fan(px, name):
    """The fan of orders on the big engine room telegraphs, read from below: the top half of a round face."""
    s = px*2; c = s/2; im = Image.new("RGB", (s, s), (222, 219, 205)); d = ImageDraw.Draw(im); R = c*.97; ink = (18, 18, 20)
    for i, t in enumerate(("FULL\nASTERN", "SLOW\nASTERN", "STOP", "SILENT", "SLOW\nAHEAD", "HALF\nAHEAD", "FULL\nAHEAD")):
        m = (i-3)*40; q = Image.new("L", (int(R*.62), int(R*.34)), 0); ImageDraw.Draw(q).multiline_text((q.width/2, q.height/2), t, font=D.font("Cabin", R*.13, 700), fill=255, anchor="mm", align="center"); q = q.rotate(-m, expand=True, resample=Image.BICUBIC); x, y = D.pol(c, R*.70, m)
        im.paste(Image.new("RGB", q.size, ink if i > 1 else (140, 24, 18)), (int(x-q.width/2), int(y-q.height/2)), q); d.line([D.pol(c, R*.96, m-20), D.pol(c, R*.44, m-20)], fill=ink, width=int(R*.012))
    d.line([D.pol(c, R*.96, 140), D.pol(c, R*.44, 140)], fill=ink, width=int(R*.012)); [d.ellipse((c-R*q, c-R*q, c+R*q, c+R*q), outline=ink, width=int(R*.016)) for q in (.96, .44)]; d.text((c, c+R*.80), name, font=D.font("Cabin", R*.12, 700), fill=ink, anchor="mm")
    return D._age(im, 72).resize((px, px), Image.LANCZOS)


def again(old, new):
    """A fresh atlas holding the old one's faces, with new ones added or put in their place."""
    A = D.Atlas(old.size); A.queue = [(n, im) for n, im in old.queue if n not in new]+list(new.items()); return A


BLACK = dict(shallow=lambda: D.dial(900, 0, 100, 10, 2, ink="black", unit="DEPTH IN FEET", num=.11, seed=103), deep=lambda: D.dial(700, 0, 350, 50, 10, ink="black", unit="DEPTH IN FEET", num=.105, seed=102), speed=lambda: D.dial(420, 0, 16, 2, .5, ink="black", unit="KNOTS", title="SPEED", num=.15, seed=104),
             trim=lambda: D.dial(560, -20, 20, 5, 1, a0=-110, a1=110, ink="black", fmt=lambda v: f"{abs(v):g}", unit="DEGREES", title="TRIM ANGLE", mid=[("BOW DOWN        BOW UP", .12, .085)], num=.13, seed=105), heavy=lambda: D.dial(420, -10, 10, 5, 1, a0=-110, a1=110, ink="black", fmt=lambda v: f"{abs(v):g}", title="LIGHT   HEAVY", unit="TONS", num=.14, seed=106),
             battery=lambda: D.dial(800, 0, 100, 10, 2, ink="black", title="MAIN BATTERY", unit="PER CENT CHARGE", num=.115, seed=108, reds=[(0, 20, (168, 40, 26))]), ballast=lambda: D.dial(800, 0, 1, .25, .05, ink="black", labels=["EMPTY", "¼", "½", "¾", "FULL"], title="MAIN BALLAST", unit="FLOODED", num=.13, seed=109))
