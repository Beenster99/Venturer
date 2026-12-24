"""Mess and wardroom furniture shared by the T-class living spaces."""
from room import *


def settee(L, d=.52, h=.44, back=.46, buttons=True, doors=True):
    """Locker seat along X facing +Z, its back at z = 0."""
    p = Part(); p.add("wood_dark", box(L, .10, d-.05, .003), T(0, .05, d/2-.02)); p.add("wood", box(L, h-.10, d, .004), T(0, .10+(h-.10)/2, d/2)); n = max(1, round(L/.62))
    for i in range(n):
        x = -L/2+L*(i+.5)/n; w = L/n-.02
        if doors: p.add("wood_dark", box(w, h-.18, .014, .004), T(x, .27, d+.004)); p.add("wood", box(w-.09, h-.27, .010, .003), T(x, .27, d+.012)); p.add("brass", torus(.017, .003, 16, 6), T(x, .35, d+.020)); p.add("brass", cyl(.007, .012, 10), T(x, .367, d+.014))
        p.put(cushion(L/n-.006, d-.06, .085), T(x, h, d/2+.03))
    if back: p.put(button_leather(L, back, .075) if buttons else Part().add("leather", box(L, back, .07, .015), T(0, back/2, .035)), T(0, h+.05, .0) @ R("x", -6))
    return p


def table(L, w, h=.74, top="slate", fiddle=.018, legs=False):
    """Mess table along X with a raised edge."""
    p = Part(); p.add("wood", box(L, .035, w, .004), T(0, h-.0175, 0)); p.add(top, box(L-.07, .004, w-.07, .001), T(0, h+.002, 0))
    for s in (-1, 1): p.add("wood_dark", box(L+.01, .035+fiddle, .022, .005), T(0, h-.0175+fiddle/2, s*w/2)); p.add("wood_dark", box(.022, .035+fiddle, w+.03, .005), T(s*L/2, h-.0175+fiddle/2, 0)); p.add("brass", box(.05, .003, .05, .001), T(s*(L/2-.02), h+fiddle+.001, 0))
    if legs:
        for a in (-1, 1): p.add("wood_dark", box(.05, h-.03, w*.7, .005), T(a*L*.36, (h-.03)/2, 0)); p.add("wood_dark", box(.07, .05, w*.85, .005), T(a*L*.36, .025, 0))
        p.add("wood_dark", box(L*.72, .09, .03, .004), T(0, .28, 0))
    return p


def pole(x, z, room, y0=0.0, r=.021):
    """Polished stanchion from deck to deckhead."""
    y1 = room.half(x, z)-.03; room.add("bright", cyl(r, y1-y0, 18, .001), T(x, y0, z) @ R("x", -90))
    for y, s in ((y0, 1), (y1-.10, -1)): room.add("brass", lathe([(r, 0), (r+.028, 0), (r+.028, .008), (r+.008, .018), (r+.006, .05), (r, .052)], 22, .001), T(x, y if s > 0 else y+.10, z) @ R("x", -90*s))


def chair():
    """Bent steel tube chair with a leather seat and back, facing -Z."""
    p = Part()
    for s in (-1, 1): p.add("bright", sweep(fillet([(s*.20, .012, -.20), (s*.20, .012, .20), (s*.20, .44, .19), (s*.20, .46, .17), (s*.20, .84, .25)], .06, 6), .0115, 10)); p.add("bright", sweep(fillet([(s*.20, .012, -.20), (s*.20, .45, -.19), (s*.20, .45, .17)], .06, 6), .0115, 10))
    p.add("bright", sweep(fillet([(-.20, .82, .245), (-.20, .87, .252), (.20, .87, .252), (.20, .82, .245)], .045, 6), .0115, 10)); p.add("bright", sweep([(-.2, .012, .19), (.2, .012, .19)], .0115, 10)); p.put(cushion(.42, .40, .055), T(0, .445, -.01)); p.put(cushion(.38, .24, .04), T(0, .72, .222) @ R("x", -78)); return p


def crockery(kind=0):
    p = Part(); up = R("x", -90)
    if kind == 0: p.add("enamel", lathe([(0, .004), (.07, .004), (.085, .010), (.118, .020), (.120, .022), (.117, .023), (.084, .014), (.07, .008), (0, .008)], 36, .0005), up)
    elif kind == 1: p.add("enamel", lathe([(0, 0), (.04, 0), (.045, .01), (.075, .055), (.077, .057), (.073, .056), (.043, .013), (0, .010)], 32, .0005), up)
    else: p.add("bright", lathe([(0, 0), (.055, 0), (.075, .03), (.078, .12), (.05, .15), (.025, .16), (.02, .175), (0, .178)], 28, .001), up); p.add("bright", sweep(fillet([(.076, .11, 0), (.12, .12, 0), (.12, .04, 0), (.074, .04, 0)], .03), .006, 8)); p.add("bright", sweep([(-.07, .05, 0), (-.11, .09, 0), (-.13, .13, 0)], .01, 8, radii=[.014, .010, .007]))
    return p


def sheet(uv, w, h, seed=0, lift=.006):
    """Paper lying flat, top towards -Z, with a slight curl."""
    q = np.random.default_rng(seed); a, b = q.random(2)*4; return Part().add("dials", quad(w, h, uv, .001, 8, 10, lambda x, y: .001+lift*(np.abs(x/w*2)**4+np.abs(y/h*2)**4)*.5+.001*np.sin(x*20+a+y*13)).moved(R("x", -90)))


def lampshade(w=.40, h=.25, n=8):
    """The wardroom's cloth shade: eight flat panels on a wire frame. Returns (fixed part, glowing part). Hangs along -Y from the origin."""
    p, g = Part(), Part(); a = np.radians(np.arange(n)*360/n+22.5); top, bot = w*.40, w*.52; V, N, F = [], [], []
    for i in range(n):
        q, r = a[i], a[(i+1) % n]; m = (q+a[i]+math.radians(45))/2; k = len(V); nn = (math.cos(m), .25, math.sin(m)); V += [(top*math.cos(q), 0, top*math.sin(q)), (top*math.cos(r), 0, top*math.sin(r)), (bot*math.cos(r), -h, bot*math.sin(r)), (bot*math.cos(q), -h, bot*math.sin(q))]; N += [nn]*4; F += [(k, k+1, k+2), (k, k+2, k+3)]
        p.add("canvas", sweep([V[k], V[k+3]], .0045, 6)); 
    for R0, y in ((top, 0), (bot, -h)): p.add("canvas", sweep([(R0*math.cos(t), y, R0*math.sin(t)) for t in a], .0055, 6, closed=True))
    [p.add("steel", sweep([(top*math.cos(t), 0, top*math.sin(t)), (0, .02, 0)], .002, 5)) for t in a[::2]]; g.add("shade", Geo(V, N, None, None, F)); return p, g


def escape_chamber():
    """Steel cylinder with a round-ended door facing +Z, where men flooded up and left by the hatch."""
    ch = Part(); up = R("x", -90)
    ch.add("cream", lathe([(.46, .0), (.46, 2.25)], 40, 0), up); [ch.add("cream", torus(.465, .014, 48, 8), T(0, y, 0) @ R("x", 90)) for y in (.06, .75, 1.45, 2.05)]
    d = [(x, y) for x, y in rect(.44, 1.30, .20, 6)]; ch.add("cream", sweep([(x, y+1.0, .47) for x, y in d], .024, 10, closed=True, up=(0, 0, 1))); ch.add("cream", extrude(d, .05, .010, z0=.435), T(0, 1.0, 0)); [ch.add("steel", box(.08, .03, .022, .003), T(s*.23, 1.0+y, .495)) for s in (-1, 1) for y in (-.4, 0, .4)]; ch.add("bright", torus(.10, .010, 30, 8), T(0, 1.05, .56)); ch.add("bright", cyl(.014, .09, 12), T(0, 1.05, .48)); ch.add("lens", dome(.05, .012, 24, 4, .485), T(0, 1.42, 0)); ch.add("brass", ring(.05, .068, .02, 28, .002, .480), T(0, 1.42, 0)); return ch
