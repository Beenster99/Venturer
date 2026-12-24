"""Shared fittings for every boat: valves, gauges, pipes, lamps, periscopes. Each function returns a Part facing +Z, back at z = 0."""
from kit import *

M_PAINT, M_BLACK, M_BRASS, M_STEEL, M_BRIGHT = "cream", "black", "brass", "steel", "bright"


def bolt(r=0.006, h=0.006):
    """A chamfered hexagon head: flat sides, few triangles, because a boat has tens of thousands."""
    a = np.radians(np.arange(6)*60); c = np.stack([np.cos(a), np.sin(a)], 1); V, N, W, F = [], [], [], []
    for i in range(6):
        p, q = c[i]*r, c[(i+1) % 6]*r; n = (p+q)/np.linalg.norm(p+q); k = len(V); V += [(*p, 0), (*q, 0), (*q, h*.8), (*p, h*.8), (*q, h*.8), (*p, h*.8), (*(q*.84), h), (*(p*.84), h)]; N += [(*n, 0)]*4+[(*(n*.7), .71)]*4; W += [0, 0, .8, .8, .8, .8, 1, 1]
        F += [(k, k+1, k+2), (k, k+2, k+3), (k+5, k+4, k+6), (k+5, k+6, k+7)]
    k = len(V); V += [(*(q*r*.84), h) for q in c]; N += [(0, 0, 1)]*6; W += [.8]*6; F += [(k, k+i, k+i+1) for i in range(1, 5)]
    return Geo(V, N, None, W, F)


def rivet(r=0.008):
    return dome(r, r*.6, 6, 2)


def bolts(n, R0, r=0.006, h=0.006, z=0.0, a0=0.0):
    return merge([bolt(r, h).moved(T(R0*math.cos(a), R0*math.sin(a), z)) for a in np.radians(a0+np.arange(n)*360/n)])


def screw_corners(w, h, z, r=0.004):
    return merge([dome(r, r*.5, 8, 2).moved(T(x*w/2, y*h/2, z)) for x in (-1, 1) for y in (-1, 1)])


# ---------- wheels and valves ----------
def handwheel(d=0.12, spokes=5, mat=M_STEEL, hub=M_BRASS, rim=None, dish=0.18, z=0.0):
    p = Part(); R0 = d/2; rr = rim or max(0.0045, d*.052); zr = z+d*dish
    p.add(mat, torus(R0-rr, rr, max(20, int(d*170)), 8).moved(T(0, 0, zr)))
    for i in range(spokes):
        a = 2*math.pi*i/spokes; c, s = math.cos(a), math.sin(a)
        path = [((d*.07+t*(R0-rr-d*.07))*c, (d*.07+t*(R0-rr-d*.07))*s, z+d*dish*(3*t*t-2*t**3)) for t in np.linspace(0, 1, 6)]
        p.add(mat, sweep(path, section=[(-rr*.5, -rr*1.0), (rr*.5, -rr*1.0), (rr*.5, rr*1.0), (-rr*.5, rr*1.0)], up=(c, s, .0001) if False else (0, 0, 1), cap=False))
    p.add(mat, lathe([(0, z-d*.05), (d*.115, z-d*.05), (d*.105, z+d*.07), (0, z+d*.07)], 14, .001))
    p.add(hub, bolt(d*.055, d*.06).moved(T(0, 0, z+d*.07)))
    return p


def valve(d=0.12, body=M_PAINT, wheel=M_STEEL, spokes=5, hub=M_BRASS, stem=0.10, with_wheel=True, flange=True, s=None):
    """Globe valve on a pipe along X, its wheel towards +Z. Pipe centre at the origin."""
    p = Part(); r = s or d*.23
    p.add(body, lathe([(0, -r*1.5), (r*1.15, -r*1.5), (r*1.5, -r*.6), (r*1.5, r*.6), (r*1.15, r*1.4), (r*1.0, r*1.8)], 18, .001))
    for sx in (-1, 1):
        m = T(0, 0, 0) @ R("y", 90*sx)
        p.add(body, lathe([(r*.95, 0), (r*.95, r*2.2)]+([(r*1.75, r*2.2), (r*1.75, r*2.8), (0, r*2.8)] if flange else [(0, r*2.2)]), 16, .001), m)
        if flange: p.add(M_STEEL, bolts(6, r*1.42, r*.2, r*.18, r*2.8 if False else r*2.0), m)
    p.add(body, lathe([(r*1.55, r*1.8), (r*1.55, r*2.3), (r*.9, r*2.3)], 18, .001)); p.add(M_STEEL, bolts(6, r*1.25, r*.2, r*.2, r*2.3))
    p.add(M_BRASS, lathe([(r*.85, r*2.3), (r*.85, r*2.9), (0, r*2.9)], 6, .0008))
    p.add(M_BRIGHT, cyl(r*.32, stem, 10, .0005, r*2.8, False))
    if with_wheel: p.put(handwheel(d, spokes, wheel, hub), T(0, 0, r*2.8+stem*.75))
    return p


def cock(L=0.09, handle="red"):
    """A quarter-turn cock with a lever handle."""
    p = Part(); p.add(M_BRASS, lathe([(0, -.016), (.014, -.016), (.018, 0), (.014, .02), (.009, .024), (.009, .034), (0, .034)], 14, .0008))
    p.add(M_BRASS, extrude([(-.009, -.009), (.009, -.009), (.006, L), (-.006, L)], .006, .0015).moved(T(0, 0, .03))); p.add(handle, sweep([(0, L*.45, .033), (0, L*1.15, .033)], .0085, 10))
    return p


# ---------- pipework ----------
def pipe(pts, r, mat=M_PAINT, bend=None, seg=None, cap=True):
    path = fillet(pts, bend or r*3.2, 6) if len(pts) > 2 else np.array(pts, float)
    return Part().add(mat, sweep(path, r, seg or (8 if r < .012 else 12 if r < .03 else 18), cap=cap))


def flange(r, mat=M_PAINT, n=6):
    p = Part(); t = max(.007, r*.28); R0 = r*1.0+max(.016, r*.55)
    for s in (1, -1): p.add(mat, lathe([(r*.98, 0.0006), (R0, 0.0006), (R0, t), (r*1.12, t), (r*1.0, t*2.1)], 20, .001), S(1, 1, s))
    for s in (1, -1): p.add(M_STEEL, bolts(n, (R0+r)/2+.001, max(.0045, r*.12), max(.004, r*.1), t), S(1, 1, s))
    return p


def union(r, mat=M_BRASS):
    return Part().add(mat, lathe([(r*1.02, -r*1.6), (r*1.65, -r*1.6), (r*1.65, r*.5), (r*1.4, r*.5), (r*1.4, r*1.5), (r*1.02, r*1.5)], 6, .0008))


def clip(r, mat=M_STEEL):
    """Saddle clip over a pipe along Z, foot towards -Y."""
    w = .016; a = np.radians(np.linspace(-20, 200, 12)); path = [((r+.002)*math.cos(t), (r+.002)*math.sin(t), 0) for t in a]
    path = [(r+.02, -r*.9, 0), (r+.003, -r*.9, 0)]+path[1:-1]+[(-r-.003, -r*.9, 0), (-r-.02, -r*.9, 0)]
    return Part().add(mat, sweep(path, section=[(-.0013, -w/2), (.0013, -w/2), (.0013, w/2), (-.0013, w/2)], up=(0, 0, 1)) if False else sweep(path, section=[(-w/2, -.0013), (w/2, -.0013), (w/2, .0013), (-w/2, .0013)], up=(0, 0, 1)))


def cable_run(paths, r=0.006, mat="cable"):
    p = Part()
    for q in paths: p.add(mat, sweep(fillet(q, r*7, 5), r, 7))
    return p


# ---------- instruments ----------
def gauge(d, uv, rim=M_BRASS, case=None, bolts_n=0, needle=None, depth=None, glass=True):
    """A round instrument. The face sits at z = depth. Returns (body, face z)."""
    p = Part(); r = d/2; dp = depth or max(.035, d*.22); t = max(.006, d*.035); case = case or rim
    p.add(case, lathe([(0, 0), (r*.92, 0), (r*.92, dp-t*2)], 40, .0015))
    p.add(rim, lathe([(r*.92, dp-t*2.2), (r*1.04, dp-t*2.2), (r*1.04, dp-t*.2), (r*.985, dp+t*.9), (r*.90, dp+t*.9), (r*.875, dp-t*.6), (r*.875, dp-t*2)], 48, .0012))
    p.add("dials", disc(r*.885, dp-t*1.7, 48, uv))
    if glass: p.add("glass", disc(r*.885, dp+t*.15, 32))
    if bolts_n: p.add(M_BRIGHT, bolts(bolts_n, r*.945, max(.003, d*.012), .004, dp+t*.8))
    return p, dp-t*1.7


def needle(L, mat="needle", z=0.004, w=None, tail=.28):
    w = w or L*.045; p = Part()
    p.add(mat, extrude([(-w*.55, -L*tail), (w*.55, -L*tail), (w*.75, 0), (w*.55, L*.72), (0, L), (-w*.55, L*.72), (-w*.75, 0)], .0014, .0003).moved(T(0, 0, z)))
    p.add(M_BRASS, lathe([(w*2.1, z-.002), (w*2.1, z+.003), (w*1.2, z+.005), (0, z+.005)], 18, .0004)); return p


def plate(uv, w, h, t=.0025):
    p = Part(); p.add(M_BLACK, box(w, h, t, .0006).moved(T(0, 0, t/2))); p.add("dials", quad(w*.985, h*.97, uv, t+.0004)); return p


# ---------- electrical ----------
def gland(r=0.011):
    return Part().add(M_BRASS, lathe([(r*1.5, 0), (r*1.5, r*.7), (r*1.15, r*.75), (r*1.15, r*1.5), (r*.75, r*2.1)], 6, .0006))


def junction_box(w=.16, h=.12, d=.07, mat=M_PAINT, glands=(2, 0), lid=True):
    p = Part(); p.add(mat, box(w, h, d*.8, .003, .008).moved(T(0, 0, d*.4)))
    if lid:
        p.add(mat, box(w+.012, h+.012, d*.2, .002, .01).moved(T(0, 0, d*.9))); p.add(M_BRIGHT, screw_corners(w-.008, h-.008, d))
    for k, s in zip(glands, (-1, 1)):
        for i in range(k):
            p.put(gland(), T(w*((i+.5)/k-.5), s*h/2, d*.4) @ R("x", 90 if s < 0 else -90))
    for s in (-1, 1): p.add(mat, box(.03, .035, .006, .001).moved(T(0, s*(h/2+.012), .003))); p.add(M_STEEL, bolt(.006, .005).moved(T(0, s*(h/2+.018), .006)))
    return p


def switch_box(w=.15, h=.2, d=.08, mat=M_PAINT):
    """Ironclad switch with a side handle."""
    p = junction_box(w, h, d, mat, (2, 1)); p.add(M_BLACK, cyl(.016, .03, 12).moved(T(w/2, 0, d*.5) @ R("y", 90)))
    p.add(M_STEEL, sweep([(w/2+.025, 0, d*.5), (w/2+.027, .075, d*.55)], .006, 8)); p.add("red", ball(.013, 12, 6).moved(T(w/2+.027, .08, d*.55))); return p


def bulkhead_lamp(d=.17):
    """Domed ship's lamp: a cast ring, a frosted glass and a wire guard. The glass is separate so it can glow."""
    p = Part(); r = d/2
    p.add(M_PAINT, lathe([(0, 0), (r*1.12, 0), (r*1.12, .012), (r*1.0, .018), (r*1.0, .036), (r*.8, .036)], 28, .0015)); p.add(M_STEEL, bolts(6, r*1.03, .004, .004, .016))
    for a in (0, 90):
        q = np.radians(np.linspace(4, 176, 14)); p.add(M_STEEL, sweep([(r*.96*math.cos(t), 0, .034+r*.80*math.sin(t)) for t in q], .0028, 6).moved(R("z", a+45)))
    p.add(M_STEEL, torus(r*.70, .0026, 28, 6).moved(T(0, 0, .034+r*.55))); g = Part(); g.add("lamp_white", dome(r*.80, r*.66, 24, 7, .034)); return p, g


def bare_lamp():
    """Lampholder and clear bulb with a small enamelled shade, hanging along +Z."""
    p = Part(); p.add(M_BRASS, lathe([(0, 0), (.022, 0), (.022, .012), (.014, .016), (.014, .05), (.017, .052), (.017, .062), (.012, .064)], 18, .001))
    p.add("enamel", lathe([(.018, .046), (.03, .05), (.085, .088), (.088, .088), (.031, .046), (.018, .042)], 28, .0006)); g = Part()
    g.add("lamp_white", lathe([(.012, .062), (.015, .072), (.026, .092), (.029, .108), (.024, .126), (.012, .135), (0, .137)], 18, 0)); return p, g


def dial_lamp(L=.13):
    """Little tubular reading lamp over a gauge, along X, light falling towards -Y."""
    p = Part(); p.add(M_BRIGHT, lathe([(0, 0), (.017, 0), (.02, .004), (.02, L-.004), (.017, L), (0, L)], 18, .001).moved(T(-L/2, 0, 0) @ R("y", 90)))
    p.add(M_BRASS, sweep(fillet([(-L/2+.02, .01, 0), (-L/2+.02, .05, 0), (-L/2+.02, .05, -.08)], .02), .005, 8)); g = Part(); g.add("lamp_white", box(L*.72, .003, .018, .0005).moved(T(0, -.0195, 0))); return p, g


def telephone():
    p = Part(); p.add(M_BLACK, box(.15, .2, .07, .004, .02).moved(T(0, 0, .035))); p.add(M_BRASS, screw_corners(.12, .17, .07)); p.add(M_BRASS, box(.05, .012, .03, .002).moved(T(0, .075, .085)))
    p.add(M_BLACK, sweep(fillet([(-.09, .05, .10), (-.09, .075, .115), (-.09, -.075, .115), (-.09, -.05, .10)], .02), .012, 12)); q = lathe([(0, 0), (.014, 0), (.027, .012), (.03, .026), (.024, .03), (.02, .024), (0, .022)], 18, .001)
    for y in (.055, -.055): p.add(M_BLACK, q.moved(T(-.09, y, .098) @ R("x", 0 if y > 0 else 0) @ R("y", 180) @ T(0, 0, 0)))
    p.add(M_BLACK, sweep([(-.09+.012*math.cos(t*2.6), -.085-t*.012, .11+.012*math.sin(t*2.6)) for t in np.linspace(0, 9, 60)], .0028, 5)); return p


def voice_pipe(pts, r=.021, mouth=.062, mat=M_BRASS, flip=False):
    """Voice pipe ending in a trumpet mouth at the last point."""
    p = pipe(pts, r, mat, .07); a, b = np.array(pts[-2], float), np.array(pts[-1], float)
    prof = [(r*1.02, -.02), (r*1.02, 0), (r*1.25, .02), (r*1.7, .045), (mouth*.85, .07), (mouth, .082), (mouth*1.03, .084), (mouth*1.0, .087), (mouth*.82, .072), (r*1.55, .047), (r*.95, .02), (0, .018)]
    p.add(mat, lathe(prof, 26, .0006), frame(b, b-a, (0, 1, 0) if abs((b-a)[1]) < .9*np.linalg.norm(b-a) else (0, 0, 1))); return p


# ---------- structure ----------
def louvre(w, h, n=6, mat=M_PAINT):
    p = Part(); hole = rect(w*.8, h*.72)[::-1]; p.add(mat, extrude(rect(w, h, .006), .004, .001, holes=[hole])); p.add("dark", box(w*.8, h*.72, .001).moved(T(0, 0, -.004)))
    for i in range(n): p.add(mat, box(w*.8, h*.72/n*.75, .002, .0004).moved(T(0, h*.72*((i+.5)/n-.5), .001) @ R("x", 38)))
    p.add(M_BRIGHT, screw_corners(w*.92, h*.88, .004, .003)); return p


def ladder(L=2.6, w=.34, rungs=9, mat=M_BRIGHT):
    """Stands on the origin and rises along +Y, climbed from +Z."""
    p = Part()
    for s in (-1, 1): p.add(mat, box(.012, L, .075, .002).moved(T(s*w/2, L/2, 0))); p.add(M_STEEL, box(.05, .012, .1, .002).moved(T(s*w/2, .006, 0)))
    for i in range(rungs):
        y = .22+i*(L-.35)/(rungs-1)
        for z in (-.016, .016):
            p.add(mat, sweep([(-w/2, y, z), (w/2, y, z)], .0085, 10, cap=False))
            for s in (-1, 1): p.add(mat, dome(.013, .006, 12, 3).moved(T(s*(w/2+.006), y, z) @ R("y", 90*s)))
    return p


def cushion(w, d, h=.06, mat="leather"):
    """Padded leather squab, top at +Y."""
    n = 15; x = np.linspace(-1, 1, n); xx, zz = np.meshgrid(x, x); e = np.clip(1-np.maximum(np.abs(xx), np.abs(zz))**6, 0, 1)**.5
    puff = h*(.62+.38*(1-xx**2*.55-zz**2*.55))*np.where(e > 0, .35+.65*e, .35)+.0015*np.sin(xx*7+zz*3); X, Z = xx*w/2, zz*d/2
    gx = np.gradient(puff, x*w/2, axis=1); gz = np.gradient(puff, x*d/2, axis=0); N = np.stack([-gx, np.ones_like(gx), -gz], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    p = Part(); p.add(mat, Geo(np.stack([X, puff, Z], -1), N, None, (1-e)*.8, _gf(n)))
    p.add(mat, extrude(rect(w, d, .02), h*.36, .004).moved(R("x", -90))); path = [(q[0], h*.34, q[1]) for q in rect(w*1.0, d*1.0, .02)]; p.add(mat, sweep(path, .0045, 6, closed=True, up=(0, 1, 0))); return p


def _gf(n):
    from kit import _grid_faces
    return _grid_faces(n, n, False)


def cloth(w, h, folds=5, depth=.035, mat="cloth", seed=1, flare=.25, nx=40, ny=20):
    """Hanging cloth, top edge at y = 0, both sides visible."""
    q = np.random.default_rng(seed); ph = q.random(3)*6; u = np.linspace(0, 1, nx+1); v = np.linspace(0, 1, ny+1); uu, vv = np.meshgrid(u, v)
    X = (uu-.5)*w*(1-.06*np.sin(vv*3)+flare*.2*vv); a = uu*folds*2*math.pi; Z = depth*((.35+.65*vv)*np.sin(a+ph[0]+vv*.8)+.35*np.sin(a*.53+ph[1]+vv*2)); Y = -h*vv+.012*np.sin(a*.5+ph[2])*vv
    P = np.stack([X, Y, Z], -1); du = np.gradient(P, axis=1); dv = np.gradient(P, axis=0); N = np.cross(dv, du); N /= np.linalg.norm(N, axis=-1, keepdims=True)+1e-9
    if N[..., 2].mean() < 0: N = -N
    from kit import _grid_faces
    f = _grid_faces(ny+1, nx+1, False); p = Part(); p.add(mat, Geo(P, N, np.stack([uu*w, vv*h], -1), None, f)); p.add(mat, Geo(P-N*.004, -N, np.stack([uu*w, vv*h], -1), None, f)); return p


def coat(seed=1, mat="cloth_navy", h=1.0, w=.42):
    p = Part(); p.add(M_BRASS, sweep(fillet([(0, .03, -.05), (0, .03, .0), (0, .0, .02), (0, -.02, .0)], .015), .004, 6))
    body = cloth(w, h, 3, .05, mat, seed, .5); p.put(body, T(0, -.02, .05)); 
    for s in (-1, 1): p.add(mat, sweep([(s*w*.36, -.05, .05), (s*w*.52, -.18, .06), (s*w*.55, -.38, .07), (s*w*.5, -.58, .08)], .05, 10, radii=[.045, .06, .056, .048]))
    p.add(mat, sweep([(-w*.40, -.05, .05), (-w*.2, -.0, .05), (0, .01, .035), (w*.2, -.0, .05), (w*.40, -.05, .05)], .04, 10, radii=[.035, .045, .05, .045, .035])); return p


def mug(mat="enamel"):
    p = Part(); p.add(mat, lathe([(0, 0), (.036, 0), (.039, .004), (.040, .082), (.0385, .084), (.037, .082), (.036, .006), (0, .005)], 24, .0006)); p.add(mat, sweep(fillet([(.038, .07, 0), (.068, .068, 0), (.066, .02, 0), (.038, .02, 0)], .018), .005, 8), R("x", 90)); p.add("tea", disc(.0365, .066, 24)); return p


def book(w=.15, h=.21, t=.03, mat="book_red"):
    p = Part(); p.add("paper", box(w-.006, h-.008, t-.006, .0005).moved(T(.001, 0, t/2)))
    for z in (.0015, t-.0015): p.add(mat, box(w, h, .003, .0008).moved(T(0, 0, z)))
    p.add(mat, sweep([(-w/2+.001, -h/2, t/2), (-w/2+.001, h/2, t/2)], section=[(t/2*math.cos(a), t*.28*math.sin(a)) for a in np.radians(np.arange(0, 360, 30))], up=(0, 0, 1))); return p


# ---------- periscope ----------
def periscope(tube=.095, search=True):
    """The lower end of a periscope. Origin on the axis at eyepiece height, looking towards -Z, so the eyepiece faces +Z.
    Returns (fixed-to-hoist part, turning part, handle left, handle right)."""
    hoist, turn = Part(), Part(); r = tube
    turn.add("tube", cyl(r, 3.2, 40, .002, .62, False).moved(R("x", -90)))
    body = [(0, -.23), (r*.95, -.23), (r*1.15, -.20), (r*1.15, -.12), (r*1.5, -.10), (r*1.5, .13), (r*1.72, .15), (r*1.72, .19), (r*1.5, .21), (r*1.5, .42), (r*1.85, .45), (r*1.85, .52), (r*1.55, .55), (r*1.2, .62), (r*1.02, .63)]
    turn.add("gloss", lathe(body, 44, .003).moved(R("x", -90)))
    for y, R0, n in ((.19, r*1.6, 12), (.52, r*1.72, 12)): turn.add("gloss", bolts(n, R0, .007, .007, y), R("x", -90))
    for a in (45, 135, 225, 315):  # cast ribs
        turn.add("gloss", box(.02, .2, .03, .004).moved(R("y", a) @ T(0, .31, r*1.5)))
    turn.add("gloss", box(r*2.1, .24, .10, .008, .012).moved(T(0, .01, r*1.42))); turn.add("gloss", box(r*1.7, .16, .05, .006, .02).moved(T(0, .02, r*1.42+.07))); turn.add(M_BRASS, screw_corners(r*1.9, .21, r*1.42+.05, .005))
    zf = r*1.42+.095
    eyes = (-.0325, .0325) if search else (0.0,)
    for x in eyes:
        turn.add("gloss", lathe([(.024, 0), (.027, .004), (.027, .03), (.022, .034), (.022, .05)], 24, .001).moved(T(x, 0, zf))); turn.add("rubber", lathe([(.018, .046), (.024, .046), (.0275, .056), (.0275, .074), (.022, .074), (.017, .058)], 24, .001).moved(T(x, 0, zf)))
        turn.add("lens", dome(.0175, .005, 20, 4, .048).moved(T(x, 0, zf)))
    turn.add("gloss", sweep(fillet([(-.06, .05, zf), (-.05, .075, zf+.055), (.05, .075, zf+.055), (.06, .05, zf)], .02), .007, 8))   # brow rest
    turn.add("rubber", sweep([(-.05, .076, zf+.056), (0, .079, zf+.062), (.05, .076, zf+.056)], .012, 10))
    turn.add(M_BRASS, cyl(.022, .02, 20).moved(T(.075, -.06, zf-.02))); turn.add(M_BLACK, lathe([(0, 0), (.019, 0), (.019, .018), (.015, .022), (0, .022)], 16).moved(T(.075, -.06, zf)))
    turn.add(M_BRASS, torus(r*1.62, .004, 40, 6).moved(T(0, .235, 0) @ R("x", 90)))
    for s in (-1, 1):
        turn.add("gloss", cyl(.036, .06, 22, .003).moved(T(s*r*1.25, -.02, 0) @ R("y", 90*s))); turn.add("gloss", extrude([(-.03, -.03), (.03, -.03), (.03, .03), (-.03, .03)], .05, .004).moved(T(s*(r*1.25+.05), -.02, 0) @ R("y", 90*s)))
    # Handwheel under the head
    for i in range(5):
        a = math.radians(72*i+18); turn.add("gloss", sweep([(.03*math.cos(a), -.235, .03*math.sin(a)), (.10*math.cos(a), -.25, .10*math.sin(a)), (.17*math.cos(a), -.245, .17*math.sin(a))], .008, 8))
    turn.add("gloss", torus(.172, .0125, 48, 12).moved(T(0, -.245, 0) @ R("x", 90))); turn.add("gloss", lathe([(0, -.29), (.028, -.29), (.034, -.26), (.034, -.22)], 18, .002).moved(R("x", -90)))
    grips = []
    for s in (-1, 1):
        h = Part(); q = R("y", 90*s); h.add("gloss", cyl(.021, .05, 18, .002).moved(q)); h.add("rubber", lathe([(.019, .05), (.0235, .055)]+[(.0235-.0016*(i % 2), .062+i*.007) for i in range(19)]+[(.022, .198), (.017, .204), (0, .204)], 20, 0).moved(q)); h.add(M_BRASS, torus(.0225, .003, 20, 6).moved(q @ T(0, 0, .052))); grips.append(h)
    # Hoist crosshead: wire ropes and sheave block ride with the scope
    hoist.add("gloss", lathe([(r*1.05, .66), (r*1.9, .66), (r*1.9, .74), (r*1.05, .74)], 40, .003).moved(R("x", -90)))
    for s in (-1, 1): hoist.add("gloss", box(.06, .09, .05, .005).moved(T(s*r*2.0, .70, 0))); hoist.add("rope", sweep([(s*r*2.1, .70, 0), (s*r*2.1, 3.2, 0)], .0065, 8, cap=False)); hoist.add(M_STEEL, lathe([(.01, 0), (.014, .02), (.012, .07)], 12).moved(T(s*r*2.1, .74, 0) @ R("x", -90)))
    return hoist, turn, grips[0], grips[1]


# ---------- weapons ----------
def torpedo(L=6.58, r=.2665):
    """A 21-inch Mark VIII, nose towards -Z, its middle at the origin."""
    p = Part(); m = R("y", 180) @ T(0, 0, -L/2); nose = [(r*math.cos(t)**.62 if t < 1.55 else 0, L-.34+.34*math.sin(t)) for t in np.linspace(0, math.pi/2, 13)]
    p.add("warhead", lathe([(r*.99, L-1.62), (r, L-1.615)]+nose, 48, .001), m); p.add("brass", lathe([(0, L-.02), (.05, L-.02), (.045, L+.03), (.02, L+.05), (0, L+.05)], 20, .002), m)
    for a, b in ((1.55, 2.35), (2.352, 3.9), (3.902, L-1.622)): p.add("torpedo", lathe([(r*.985, a), (r, a+.006), (r, b-.006), (r*.985, b)], 48, .001), m)
    p.add("torpedo", lathe([(.062, .30), (.085, .42), (.14, .72), (.195, 1.0), (.24, 1.26), (r*.985, 1.545), (r*.985, 1.55)], 48, .001), m); p.add("bronze", lathe([(.03, .02), (.055, .04), (.062, .30)], 24, .001), m)
    for z in (1.51, 2.31, 2.39, 3.86, 3.94, L-1.66, L-1.58): p.add("steel", merge([dome(.006, .002, 7, 1).moved(R("z", a) @ T(r-.0005 if z > 1.52 else r*.985, 0, z) @ R("y", 90)) for a in range(0, 360, 15)]), m)
    for z, a, w in ((2.6, 90, .10), (3.1, 90, .06), (3.5, 60, .08), (1.9, 120, .07), (4.4, 90, .05)):       # pocket covers
        p.add("steel", cyl(w/2, .003, 20, .001, r-.001), m @ T(0, 0, z) @ R("z", a) @ R("y", 90)); p.add("dark", cyl(w*.12, .001, 10, .0003, r+.0022), m @ T(0, 0, z) @ R("z", a) @ R("y", 90))
    for a in range(0, 360, 90):     # fins with their rudders
        f = [(.05, .30), (.06, .16), (.24, .16), (.255, .22), (.255, .46), (.225, .62), (.10, .72)]; p.add("bronze", extrude([(x, z) for x, z in f][::-1] if False else f[::-1], .010, .003, True, -.005), m @ R("z", a) @ frame((0, 0, 0), (0, 1, 0), (0, 0, 1)) @ S(-1, 1, 1) if False else m @ R("z", a) @ np.array([[1., 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1]]))
    for z, sg in ((.20, 1), (.09, -1)):
        for a in range(0, 360, 90):
            n = 7; V = []; N = []
            for i in range(n):
                q = i/(n-1); rr = .05+.165*q; c = .055*math.sin(math.pi*(.22+.70*q))+.012; tw = math.radians(52-30*q)*sg
                for s in (-1, 0, 1): V.append((rr, s*c*math.cos(tw), z+s*c*math.sin(tw)*.6)); N.append((0, -math.sin(tw), math.cos(tw)))
            f = _gfr(n, 3); V, N = np.array(V), np.array(N); mm = m @ R("z", a+(20 if sg > 0 else 60)); p.add("bronze", Geo(V+N*.002, N, None, [1, 0, 1]*n, f), mm); p.add("bronze", Geo(V-N*.002, -N, None, [1, 0, 1]*n, f), mm)
        p.add("bronze", ring(.05, .068, .05, 24, .002, z-.025), m)
    return p


def _gfr(rows, cols):
    from kit import _grid_faces
    return _grid_faces(rows, cols, False)


def tube_mouth(r=.33):
    """After end of a torpedo tube: the ring the rear door shuts on, and the dark bore behind it."""
    p = Part(); p.add("cream", lathe([(r*1.02, -.5), (r*1.02, -.02), (r*1.22, -.02), (r*1.22, .03), (r*.86, .035)], 48, .003)); p.add("steel", bolts(20, r*1.13, .010, .010, .03)); p.add("brass", ring(r*.86, r*.96, .02, 48, .002, .03))
    g = lathe([(r*.85, -.5), (r*.85, .035)], 48, 0); g.n *= -1; p.add("bronze", g); p.add("dark", disc(r*.85, -.5, 40)); [p.add("bronze", box(.02, .016, .5, .003), R("z", a) @ T(r*.835, 0, -.23)) for a in (0, 90, 180, 270)]
    for a in range(0, 360, 45): p.add("steel", box(.05, .045, .05, .005), R("z", a+22.5) @ T(r*1.17, 0, .055)); p.add("bright", bolt(.012, .012), R("z", a+22.5) @ T(r*1.17, 0, .08))
    p.add("steel", box(.07, .30, .05, .006), T(-r*1.24, 0, .05)); return p


def tube_door(r=.33):
    """Rear door of a torpedo tube, facing +Z. Origin on the hinge; the tube's axis lies at x = r * 1.24."""
    q = Part(); c = T(r*1.24, 0, 0); q.add("brass", lathe([(r*.80, .052), (r*.99, .052), (r*.99, .085), (r*.88, .095)], 56, .003), c); q.add("cream", lathe([(0, .055), (r*.80, .055), (r*.90, .075), (r*.88, .095)]+[(r*.86*math.cos(t), .095+.075*math.sin(t)) for t in np.linspace(.1, math.pi/2, 9)], 48, .002), c)
    for a in range(0, 360, 45): q.add("steel", box(.06, .05, .03, .005), c @ R("z", a+22.5) @ T(r*.93, 0, .10))
    q.add("steel", box(r*2.15, .055, .035, .006), T(r*1.02, 0, .185)); q.add("steel", cyl(.02, .34, 14, .002, -.17), T(0, 0, .115) @ R("x", 90)); q.add("steel", box(.05, .10, .10, .006), T(0, 0, .14)); q.put(handwheel(.20, 4, "bright", "brass"), c @ T(r*.35, -r*.35, .165)); q.add("brass", lathe([(0, .19), (.055, .19), (.055, .215), (.03, .225), (0, .225)], 24, .001), c); return q


# ---------- things people live with ----------
def button_leather(w, h, t=.07, mat="leather", pitch=.13):
    """Deep-buttoned upholstery standing upright and facing +Z, its foot at y = 0."""
    nx, ny = max(8, int(w/.018)), max(8, int(h/.018)); x, y = np.linspace(-w/2, w/2, nx+1), np.linspace(h, 0, ny+1); yy, xx = np.meshgrid(y, x, indexing="ij"); u, v = xx/pitch, yy/(pitch*.62)
    a, b = (u+v)/2, (u-v)/2; da, db = np.abs(a-np.round(a)), np.abs(b-np.round(b)); fold = np.minimum(da, db); pit = np.hypot(da, db); e = np.minimum(np.minimum(xx+w/2, w/2-xx), np.minimum(yy, h-yy))
    zz = t*(.55+.45*np.clip(fold*2.6, 0, 1)**.6*np.clip(pit*3, 0, 1)**.5)*np.clip(e/.03, .15, 1)**.5; gy, gx = np.gradient(zz, y, x); N = np.stack([-gx, -gy, np.ones_like(gx)], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    p = Part(); p.add(mat, Geo(np.stack([xx, yy, zz], -1), N, None, np.clip(1-e/.02, 0, 1)*.7, _gfr(ny+1, nx+1))); B = []
    for i in range(int(-w/pitch)-2, int(w/pitch)+3):
        for j in range(0, int(h/(pitch*.62))+2):
            if (i+j) % 2 == 0:
                X, Y = i*pitch, j*pitch*.62
                if abs(X) < w/2-.03 and .03 < Y < h-.03: B.append(dome(.009, .006, 9, 2).moved(T(X, Y, t*.52)))
    if B: p.add(mat, merge(B))
    p.add("wood_dark", box(w+.02, .03, t*.9, .004), T(0, h+.01, t*.35)); return p


def mattress(L, d=.62, h=.10, mat="blanket", seed=1):
    """A bunk mattress under a rumpled blanket. Long side along X, top at +Y."""
    q = np.random.default_rng(seed); nx, nz = 42, 16; x, z = np.linspace(-L/2, L/2, nx+1), np.linspace(-d/2, d/2, nz+1); zz, xx = np.meshgrid(z, x, indexing="ij"); e = np.minimum(np.minimum(xx+L/2, L/2-xx), np.minimum(zz+d/2, d/2-zz)); ph = q.random(6)*6
    y = h*np.clip(e/.05, 0, 1)**.45+.010*np.sin(xx*9+ph[0]+zz*6)*np.sin(zz*11+ph[1])+.007*np.sin(xx*23+ph[2]+3*np.sin(zz*8+ph[3])); y[0] = y[-1] = 0; y[:, 0] = y[:, -1] = 0
    gz, gx = np.gradient(y, z, x); N = np.stack([-gx, np.ones_like(gx), -gz], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True); p = Part(); p.add(mat, Geo(np.stack([xx, y, zz], -1), N, None, None, _gfr(nz+1, nx+1)))
    n = 14; a = np.linspace(-1, 1, n+1); aa, bb = np.meshgrid(a, a); yy = .055*np.clip(1-np.maximum(abs(aa), abs(bb))**4, 0, 1)**.6+.004*np.sin(aa*5+ph[4])*np.sin(bb*4+ph[5]); X, Z = aa*.17, bb*.24; gy, gx = np.gradient(yy, a*.24, a*.17); N = np.stack([-gx, np.ones_like(gx), -gy], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
    p.add("canvas", Geo(np.stack([X-L/2+.24, yy+h*.96, Z], -1), N, None, None, _gfr(n+1, n+1))); return p


def bunk(L=1.88, d=.60, seed=1, mat="blanket"):
    """Pipe-framed bunk along X: canvas, mattress and lee rail. Back edge at z = 0, mattress base at y = 0."""
    p = Part(); f = fillet([(-L/2, 0, .02), (L/2, 0, .02), (L/2, 0, d), (-L/2, 0, d)], .05, 5, True); p.add("steel", sweep(f, .015, 10, closed=True)); p.add("canvas", box(L-.05, .01, d-.05, .003), T(0, .004, d/2+.01)); p.put(mattress(L-.05, d-.04, .10, mat, seed), T(0, .012, d/2+.01))
    p.add("steel", sweep(fillet([(-L*.36, 0, d+.012), (-L*.36, .20, d+.012), (L*.28, .20, d+.012), (L*.28, 0, d+.012)], .05), .009, 8)); return p


def shackle_chain(a, b, r=.018, w=.004, mat="steel", sag=0.0):
    """Chain from a to b."""
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b-a)+sag; n = max(2, int(L/(r*2.5))); p = Part(); g = sweep([(r*.62*math.cos(t), r*1.25*math.sin(t), 0) for t in np.linspace(0, 2*math.pi, 13)[:-1]], w, 6, closed=True)
    pt = lambda t: a+(b-a)*t+np.array([0, -sag*4*t*(1-t), 0])
    for i in range(n): t = (i+.5)/n; d = pt(min(1, t+.02))-pt(max(0, t-.02)); m = frame(pt(t), d) @ R("x", 90); p.add(mat, g, m @ R("y", 90*(i % 2)))
    return p


def hoist_block(mat="red_paint"):
    """Chain hoist: hook, gear case and chain wheel, hanging from the origin."""
    p = Part(); hk = [(0, 0, 0), (0, -.05, 0), (0, -.08, 0)]; p.add("steel", torus(.03, .008, 20, 8), T(0, -.03, 0)); p.add(mat, lathe([(0, -.05), (.07, -.05), (.085, -.03), (.085, .03), (.07, .05), (0, .05)], 28, .004), T(0, -.14, 0)); p.add("steel", torus(.10, .010, 32, 8), T(0, -.14, .07)); p.add(mat, box(.05, .14, .15, .006), T(0, -.12, 0)); p.add("steel", bolts(6, .06, .006, .005, .05), T(0, -.14, 0)); return p


def saucepan(r=.11, h=.12, mat="bright", lid=False):
    p = Part(); up = R("x", -90); p.add(mat, lathe([(0, 0), (r*.97, 0), (r, .008), (r, h), (r+.006, h+.003), (r-.003, h), (r-.004, .008), (0, .006)], 32, .001), up); p.add("steel", sweep([(r, h*.8, 0), (r+.09, h*.95, 0), (r+.19, h, 0)], .009, 8))
    if lid: p.add(mat, lathe([(r+.004, h+.002), (r*.9, h+.012), (.012, h+.02), (.012, h+.034), (.018, h+.036), (.018, h+.044), (0, h+.046)], 32, .001), up)
    return p


def bottle(mat="green_enamel", h=.28):
    return Part().add(mat, lathe([(0, 0), (.034, 0), (.036, .006), (.036, h*.6), (.030, h*.70), (.013, h*.80), (.012, h*.95), (.015, h*.955), (.015, h), (0, h)], 20, .001), R("x", -90))


def stowed_kitbag(mat="canvas", s=1.0):
    p = Part(); p.add(mat, lathe([(0, 0), (.13, .005), (.155, .06), (.16, .30), (.13, .46), (.05, .53), (.07, .58), (0, .59)], 22, .01), R("x", -90) @ S(s)); p.add("rope", torus(.052*s, .007, 18, 6), T(0, .53*s, 0) @ R("x", 90)); return p


def typewriter():
    p = Part(); p.add("gloss", box(.32, .06, .33, .012, .03), T(0, .045, 0)); p.add("gloss", box(.30, .10, .14, .015, .03), T(0, .12, -.07)); p.add("rubber", cyl(.022, .34, 20, .002, -.17), T(0, .185, -.12) @ R("y", 90))
    for s in (-1, 1): p.add("black", cyl(.018, .02, 18, .002), T(s*.17, .185, -.12) @ R("y", 90*s))
    for r_ in range(4):
        for i in range(10): x = -.125+i*.027+r_*.006; p.add("bright", cyl(.0085, .003, 12, .0006, .004), T(x, .080+.013*r_, .135-.024*r_) @ R("x", -78)); p.add("black", cyl(.0072, .0012, 12, .0002, .0068), T(x, .080+.013*r_, .135-.024*r_) @ R("x", -78))
    p.add("gloss", box(.15, .012, .016, .003), T(0, .074, .158)); p.add("paper", quad(.21, .24, bend=lambda x, y: -.05*(y/.12-.2)**2*(y > 0)), T(0, .30, -.135) @ R("x", -14)); p.add("bright", sweep([(-.17, .20, -.10), (-.23, .21, -.05)], .004, 6)); return p


# ---------- machinery ----------
def diesel(n=6, pitch=.95, w=.80, h=1.10, base=-.62):
    """A big slow diesel along Z, one hooded box per cylinder. Local +X is the gangway side, y = 0 the deck, z from 0."""
    p = Part(); L = n*pitch; prof = [(-w/2, .02), (w/2, .02), (w/2, h-.30)]+[(w/2-.22+.22*math.cos(a), h-.22+.22*math.sin(a)-.0) for a in np.linspace(.15, math.pi/2, 6)]+[(-w/2+.22+.22*math.cos(a), h-.22+.22*math.sin(a)) for a in np.linspace(math.pi/2, math.pi-.15, 6)]+[(-w/2, h-.30)]
    big = [(x*1.035, .02+(y-.02)*1.025) for x, y in prof]; mid = [(x*.985, .02+(y-.02)*.985) for x, y in prof]
    p.add("engine", extrude(mid, L, .004, True)); p.add("engine", box(w+.16, .10, L+.1, .006), T(0, -.03, L/2)); p.add("engine", box(w+.05, -base-.08, L, .010), T(0, (base-.08)/2, L/2))
    for i in range(n+1): p.add("cream" if 0 < i < n else "engine", extrude(big, .05, .008, True), T(0, 0, min(max(i*pitch-.025, 0), L-.05)))
    for i in range(n):
        c = (i+.5)*pitch; q = T(w/2*.985, 0, c) @ R("y", 90)      # gangway side: crankcase door below, cylinder door above
        for y, hh, k in ((-.33, .42, 8), (.33, .50, 10)):
            p.add("engine", box(pitch*.74, hh, .035, .008, .05), q @ T(0, y, .015)); p.add("steel", merge([bolt(.012, .012).moved(T(a*pitch*.33, y+b*hh*.43, .034)) for a in (-1, 0, 1) for b in (-1, 1)])); p.add("bright", sweep(fillet([(-.07, y, .03), (-.07, y, .075), (.07, y, .075), (.07, y, .03)], .02), .009, 8), q)
        p.add("steel", box(pitch*.5, .016, .05, .003), q @ T(0, .70, .03)); 
        for dz in (-.20, .20):      # studs, valve gear and springs along the crown
            p.add("steel", cyl(.030, .09, 14, .003), T(-.10, h-.01, c+dz) @ R("x", -90)); p.add("bright", merge([torus(.024, .0045, 14, 5).moved(T(0, 0, .09+.014*k)) for k in range(5)]), T(-.10, h-.01, c+dz) @ R("x", -90)); p.add("steel", box(.24, .035, .035, .005), T(-.02, h+.16, c+dz)); p.add("bright", cyl(.010, .30, 10, .001), T(.10, h-.14, c+dz) @ R("x", -90))
        p.add("steel", cyl(.055, .10, 18, .004), T(0, h-.01, c) @ R("x", -90)); p.add("brass", cyl(.026, .10, 6, .002, .10), T(0, h-.01, c) @ R("x", -90)); p.add("copper", sweep(fillet([(0, h+.18, c), (0, h+.24, c), (.26, h+.22, c), (.36, h+.02, c), (.40, h-.18, c)], .06), .0085, 8)); p.put(cock(.06, "black"), T(.20, h-.02, c+.06) @ R("x", -90)); p.add("steel", merge([bolt(.016, .02).moved(T(x, h-.002, c+dz) @ R("x", -90)) for x in (-.16, .16) for dz in (-.36, .36)]))
    p.add("steel", cyl(.018, L, 14, .002), T(-.02, h+.185, 0)); p.add("bright", cyl(.016, L+.1, 14, .002, -.05), T(w/2+.10, h-.10, 0)); [p.add("steel", box(.12, .02, .03, .003), T(w/2+.05, h-.11, z)) for z in np.arange(.3, L, pitch)]
    p.add("copper", cyl(.022, L, 12, .002), T(w/2+.035, .62, 0)); p.add("brass", cyl(.013, L, 10, .001), T(w/2+.045, .555, 0)); p.add("bright", cyl(.022, L, 12, .002), T(w/2+.06, .06, 0)); return p


def knife_switch(w=.07, h=.30, closed=True, poles=2, handle="black"):
    """Open knife switch on a slate base, facing +Z: copper clips, blades and a crossbar handle."""
    p = Part(); p.add("slate", box(w*poles+.03, h, .022, .002), T(0, 0, .011)); a = 0 if closed else 58; b = T(0, -h*.32, .055) @ R("x", a)
    for i in range(poles):
        x = (i-(poles-1)/2)*w
        for y in (-h*.32, h*.24): p.add("copper", box(.030, .045, .010, .0008), T(x, y, .027)); [p.add("copper", box(.004, .036, .045, .0006), T(x+d, y, .050)) for d in (-.010, .010)]; p.add("brass", bolt(.007, .008), T(x, y+(.034 if y > 0 else -.034), .022)); p.add("copper", box(.026, .03, .004, .0005), T(x, y+(.034 if y > 0 else -.034), .022))
        p.add("copper", box(.010, h*.62, .022, .0008), b @ T(x, h*.29, 0))
    p.add("black", box(w*(poles-1)+.04, .018, .020, .003), b @ T(0, h*.60, .004)); p.add(handle, lathe([(0, 0), (.011, 0), (.014, .02), (.012, .075), (0, .082)], 14, .001), b @ T(0, h*.60, .012)); return p


def main_motor(r=.60, L=1.9):
    """Main motor along Z, its shaft on the axis, z from 0."""
    p = Part(); p.add("engine", lathe([(.16, 0), (r*.62, 0), (r*.92, .10), (r*.97, .14), (r*.97, .34)], 48, .006)); p.add("engine", lathe([(r, .34), (r, L-.52)], 56, 0)); p.add("engine", lathe([(r*.97, L-.52), (r*.97, L-.20), (r*.90, L-.12), (r*.55, L), (.16, L)], 48, .006))
    for z in (.32, .62, L-.80, L-.54): p.add("engine", lathe([(r, z), (r*1.06, z), (r*1.06, z+.05), (r, z+.05)], 56, .004)); 
    for z in (.35, L-.51): p.add("steel", bolts(28, r*1.03, .011, .012, z), None or I4)
    for a in range(0, 360, 30):     # louvred covers over the commutator
        for z in (.24, L-.36): p.add("dark", box(.17, .002, .14, .0003), R("z", a) @ T(0, r*.972, z)); [p.add("bright", box(.17, .003, .010, .0005), R("z", a) @ T(0, r*.978, z+d)) for d in (-.06, -.03, 0, .03, .06)]
    p.add("bright", cyl(.10, .8, 28, .003, -.8)); p.add("steel", lathe([(.10, -.42), (.27, -.42), (.27, -.36), (.27, -.30), (.10, -.30)], 32, .004)); p.add("steel", bolts(10, .21, .016, .018, -.30)); p.add("engine", box(r*1.5, .5, L*.8, .01), T(0, -r-.10, L/2)); return p
