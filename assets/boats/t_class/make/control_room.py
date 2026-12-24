"""Builds the T-class control room after HMS Tribune's 1942 photographs. Run: python3 control_room.py [--fast]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, "../../../parts/make"))
from parts import *
import dials as D

FAST = "--fast" in sys.argv
HR = 2.44                      # pressure hull radius, centre on the deck line
Z0, Z1 = -1.6, 4.6             # open control room, bow end to after end
ZF, ZA = -4.8, 6.4             # the passages beyond
rnd = np.random.default_rng(76)
nodes, chunks = [], {}
SOLID = []                     # (centre, size, yaw) collision boxes


def put(part, m=I4, swap=None):
    """Add fixed geometry to the chunk of room it stands in."""
    pt = m[:3, 3]
    if np.allclose(pt, 0) and part.items:
        v = np.concatenate([g.v for _, g in part.items]); pt = (m @ np.append((v.min(0)+v.max(0))/2, 1))[:3]
    k = (int((pt[2]+6)//1.7), "p" if pt[0] < 0 else "s")
    if k not in chunks: chunks[k] = Node(f"Fixed_{k[1]}{k[0]}"); nodes.append(chunks[k])
    chunks[k].part.put(part, m, swap)


def solid(c, s, yaw=0.0): SOLID.append((c, s, yaw))


def node(name, m, parent=None, part=None, **meta):
    n = Node(name, m, parent, part, **meta); nodes.append(n); return n


def control(cid, title, m, part, area, lo=0.0, hi=90.0, axis=(0, 0, 1), slide=None, parent=None, kind="lever", **meta):
    """area = (centre xyz, size xyz) in the control's own space."""
    e = dict(control_id=cid, title=title, axis=list(axis), kind=kind, area=[*area[0], *area[1]], **meta)
    e.update({"slide_m": slide} if slide else {"min_deg": lo, "max_deg": hi}); return node("Ctl_"+cid, m, parent, part, **e)


def pointer(path, m, L, lo, hi, vlo, vhi, mat="needle", parent=None, z=.004, w=None, part=None):
    return node("Needle_"+path.replace(".", "_")+f"_{len(nodes)}", m, parent, part or needle(L, mat, z, w), gauge=path, axis=[0, 0, 1], min_deg=lo, max_deg=hi, min_value=vlo, max_value=vhi)


def hull(side, y, z, out=0.0):
    """Frame on the hull side, +Z pointing into the room, +Y up along the plating."""
    a = math.asin(np.clip(y/HR, -1, 1)); n = np.array([-side*math.cos(a), -math.sin(a), 0]); o = np.array([side*HR*math.cos(a), y, z])+n*out
    return frame(o, n, (0, 1, 0))


def over(phi, z, out=0.0):
    """Frame overhead, phi degrees from the crown (starboard positive), +Z down into the room, +Y towards the bow."""
    a = math.radians(phi); n = np.array([-math.sin(a), -math.cos(a), 0]); return frame(-n*(HR-out)+np.array([0, 0, z]), n, (0, 0, -1))


def pc(phi, rr, z): a = math.radians(phi); return (rr*math.sin(a), rr*math.cos(a), z)


# ---------- printed faces ----------
A = D.Atlas()
A.add("deep", D.dial(900, 0, 500, 50, 10, ink="blue", title="", num=.095, unit="FEET", seed=2, mid=[("DEEP", -.30, .10)], r_num=.71))
A.add("shallow", D.dial(900, 0, 100, 10, 2, ink="blue", unit="FEET", num=.115, seed=3, mid=[("SHALLOW", -.30, .10)]))
A.add("speed", D.dial(420, 0, 16, 2, .5, ink="blue", unit="KNOTS", title="SPEED", num=.15, seed=4))
A.add("trim", D.dial(560, -20, 20, 5, 1, a0=-110, a1=110, ink="white", fmt=lambda v: f"{abs(v):g}", unit="DEGREES", title="", mid=[("BOW DOWN        BOW UP", .12, .085)], num=.13, seed=5))
A.add("rudder", D.dial(420, -30, 30, 10, 2, a0=-120, a1=120, ink="white", fmt=lambda v: f"{abs(v):g}", title="RUDDER", mid=[("PORT             STBD", .12, .1)], num=.15, seed=6))
A.add("rpm", D.dial(420, 0, 400, 50, 10, ink="white", title="SHAFT", unit="REVS PER MIN", num=.12, seed=7))
A.add("battery", D.dial(800, 0, 100, 10, 2, ink="white", title="MAIN BATTERY", unit="PER CENT CHARGE", num=.115, seed=8, reds=[(0, 20, (168, 40, 26))]))
A.add("ballast", D.dial(800, 0, 1, .25, .05, ink="white", labels=["EMPTY", "\u00bc", "\u00bd", "\u00be", "FULL"], title="MAIN BALLAST", unit="FLOODED", num=.10, seed=9, r_num=.66))
A.add("hpair", D.dial(420, 0, 4000, 1000, 200, ink="white", title="H.P. AIR", unit="LB PER SQ IN", num=.13, seed=10, reds=[(0, 800, (168, 40, 26))]))
A.add("air", D.dial(420, 0, 1, .5, .1, ink="white", labels=["FOUL", "FAIR", "GOOD"], title="AIR IN BOAT", num=.13, seed=11, reds=[(0, .3, (168, 40, 26))]))
A.add("heavy", D.dial(420, -10, 10, 5, 1, a0=-110, a1=110, ink="white", fmt=lambda v: f"{abs(v):g}", title="TRIM", mid=[("LIGHT          HEAVY", .12, .1), ("TONS", .33, .1)], num=.14, seed=12))
A.add("noise", D.dial(420, 0, 1, 1/3, 1/15, ink="black", labels=["SILENT", "QUIET", "NOTICE-\nABLE", "LOUD"], title="OWN NOISE", num=.095, seed=13, r_num=.62))
for i, (t, hi, mj, mn) in enumerate((("LB PER SQ IN", 60, 10, 2), ("LB PER SQ IN", 5000, 1000, 200), ("GALLONS", 800, 100, 50), ("AMPS X 10", 500, 100, 20), ("VOLTS", 250, 50, 10), ("TONS", 12, 2, .5))):
    A.add(f"small{i}", D.dial(320, 0, hi, mj, mn, ink="white" if i % 3 else "black", unit=t, num=.135 if hi < 1000 else .11, seed=20+i))
A.add("tgp", D.telegraph(620, "PORT", 31)); A.add("tgs", D.telegraph(620, "STARBOARD", 32))
A.add("compass", D.compass(640, 33)); A.add("bearing", D.compass(560, 34, "white", False)); A.add("clock", D.clock(480))
arc = D.arcscale(1000); A.add("arc", arc.crop((0, 0, 1000, 500)))
A.add("range", D.dial(420, 0, 6000, 1000, 200, ink="black", title="RANGE", unit="YARDS", num=.115, seed=41)); A.add("tcourse", D.compass(420, 42, "black", False))
A.add("tspeed", D.dial(420, 0, 30, 5, 1, ink="black", title="ENEMY SPEED", unit="KNOTS", num=.14, seed=43)); A.add("angle", D.dial(560, -60, 60, 10, 2, a0=-120, a1=120, ink="white", fmt=lambda v: f"{abs(v):g}", title="DIRECTOR ANGLE", mid=[("LEFT             RIGHT", .12, .09)], num=.115, seed=44))
A.add("tdepth", D.dial(320, 0, 42, 6, 2, ink="black", title="TORPEDO", unit="DEPTH  FEET", num=.15, seed=45)); A.add("salvo", D.dial(320, 0, 7, 1, 1, labels=["1", "2", "3", "4", "5", "6", "8", "10"], ink="black", title="SALVO", unit="TUBES", num=.17, seed=46, maker=False))
A.add("chart", D.chart())
P_TXT = {"fore_planes": "FORE PLANES", "after_planes": "AFTER PLANES", "main_vents": "MAIN VENTS\nSHUT          OPEN", "blow_main": "BLOW ALL\nMAIN BALLAST", "q_tank": "Q TANK\nBLOW         FLOOD", "trim_pump": "TRIM PUMP\nOFF  IN  OUT  FWD  AFT  AUTO",
         "silent": "SILENT ROUTINE", "light": "LAMPS\nWHITE       RED", "compressor": "AIR COMPRESSOR", "klaxon": "DIVING ALARM", "search": "SEARCH PERISCOPE\nUP     DOWN", "attack": "ATTACK PERISCOPE\nUP     DOWN", "hyd": "HYDROPHONE TRAINING", "sweep": "SWEEP\nOFF     ON", "solve": "SOLVE", "plot": "FROM PLOT\nOFF     ON",
         "fire": "FIRE ON ANGLE", "firenow": "FIRE NOW", "ext": "EXTERNAL TUBES", "prop": "MAIN MOTORS\nMOTOR  DIESEL  CHARGE", "course": "ORDERED COURSE", "depth": "ORDERED DEPTH", "director": "TORPEDO DIRECTOR", "tubes": "BOW CAPS       SHUT  -  OPEN", "maker": "H.M. DOCKYARD\nPATT. 4417   1938", "f69": "69", "f98": "98",
         "aster": "ASTERN", "whisper": "CARELESS NOISE COSTS THE BOAT", "hv": "DANGER\n220 VOLTS", "vp": "VOICE PIPE\nBRIDGE", "vp2": "VOICE PIPE\nTORPEDO SPACE"}
for k, t in P_TXT.items():
    long = max(len(l) for l in t.split("\n")); A.add("p_"+k, D.plate(t, 128 if k in ("f69", "f98") else 200 if long < 9 else 300 if long < 20 else 400, 96, "red" if k in ("klaxon", "firenow", "hv") else "brass" if k in ("maker", "vp", "vp2") else "white" if k in ("f69", "f98", "whisper") else "black", .26 if "\n" in t else .34, seed=len(k)+long))
for i, t in enumerate(("TUBE SPACE", "STOWAGE", "ACCOMM.", "CONTROL RM", "ENGINE RM", "MOTOR RM", "AFTER ENDS")): A.add(f"p_b{i}", D.plate(t, 220, 56, "brass", .46, seed=70+i, border=False))
for i in range(1, 7): A.add(f"p_t{i}", D.plate(f"{i}", 96, 96, "black", .5, border=False))
for i, t in enumerate(("No. 1 MAIN", "No. 2 MAIN", "No. 3 MAIN", "No. 4 MAIN", "No. 5 MAIN", "No. 6 MAIN", "Q", "O", "A", "B", "M", "Z", "H.P. RING", "L.P. BLOW", "VENT", "BILGE")): A.add(f"p_v{i}", D.plate(t, 160, 56, "brass" if i % 4 == 1 else "black", .42, seed=i, border=False))
A.add("n_dive", D.notice("DIVING STATIONS", ["1. Clear the bridge.", "2. Shut upper hatch.", "3. Open main vents.", "4. Motors half ahead.", "5. Foreplanes hard", "   to dive.", "6. Report hatch shut.", "7. Shut main vents.", "8. Catch trim.", "", "Report all defects to", "the First Lieutenant."], seed=51))
A.add("n_watch", D.notice("WATCH BILL", ["RED     WHITE    BLUE", "-----------------------", "0000    0400     0800", "1200    1600     1800", "2000    2200     2400", "", "Helm        ........", "Planes      ........", "Panel       ........", "Hydrophone  ........", "Lookouts    ........"], seed=52))
A.add("n_rec", D.notice("SIGNALS", ["Keep silence when", "ordered. Soft shoes", "will be worn.", "", "No pumps, no fans,", "no loose gear.", "", "Pass orders by mouth."], 384, 440, 53))
A.add("n_log", D.notice("CONTROL ROOM LOG", ["Time  Course Speed Depth"]+[f"{h:02d}{m:02d}   {c:03d}    {s}    {d}" for h, m, c, s, d in ((0, 0, 285, "2.5", 80), (1, 0, 285, "2.5", 80), (2, 0, 290, "2.5", 80), (3, 0, 290, "2.0", 100), (4, 0, 305, "2.0", 60), (4, 40, 305, "2.5", 30), (5, 10, 310, "2.5", 30), (6, 0, 310, "2.5", 80))], 512, 384, 54))
A.add("n_damage", D.notice("PUMPING AND FLOODING", ["", "", "", "", "", "", "", "", "", ""], 900, 520, 55))
uv = A.pack()
from PIL import Image, ImageDraw
im = A.im; x0, y0, x1, y1 = [int(q*A.size) for q in uv["n_damage"]]; d = ImageDraw.Draw(im); w, h = x1-x0, y1-y0    # hull plan on the damage board
cx = lambda f: x0+w*(.05+.9*f); cy = y0+h*.56; top = [(0, .10), (.05, .17), (.2, .21), (.5, .22), (.8, .2), (.93, .1), (1, .01)]
d.polygon([(cx(a), cy-h*b) for a, b in top]+[(cx(a), cy+h*b) for a, b in reversed(top)], outline=(30, 28, 26), fill=(206, 198, 172))
for a in (.10, .20, .36, .55, .70, .85): d.line((cx(a), cy-h*.215, cx(a), cy+h*.215), fill=(120, 24, 16), width=4)
for a, t in ((.05, "TUBE\nSPACE"), (.15, "TORPEDO\nSTOWAGE"), (.28, "ACCOMM-\nODATION"), (.455, "CONTROL\nROOM"), (.625, "ENGINE\nROOM"), (.775, "MOTOR\nROOM"), (.91, "AFTER\nENDS")): d.multiline_text((cx(a), cy), t, font=D.font("Cabin", 19, 700), fill=(30, 28, 26), anchor="mm", align="center")
d.text((x0+w/2, y0+h*.88), "Shut watertight doors before pumping.   Report water to the control room.", font=D.font("Cabin", 20, 600), fill=(60, 30, 24), anchor="mm")
im.save(os.path.join(HERE, "../dials_t_class.png"))


def face(p, name, w, h, m): return p.put(plate(uv[name], w, h), m)


# ---------- shell, frames, deck ----------
def shell():
    zs = np.arange(ZF, ZA+.05, .1); ph = np.radians(np.arange(-93, 93.1, 2.5)); r = HR-.012
    zz, pp = np.meshgrid(zs, ph, indexing="ij"); v = np.stack([r*np.sin(pp), r*np.cos(pp), zz], -1); n = np.stack([-np.sin(pp), -np.cos(pp), 0*pp], -1)
    from kit import _grid_faces
    f = _grid_faces(len(zs), len(ph), False); V = v.reshape(-1, 3); c = V[f].mean(1)
    keep = ~((np.hypot(c[:, 0], c[:, 2]-1.05) < .74) & (c[:, 1] > 0)); f = f[keep]; c = c[keep]; N = n.reshape(-1, 3)
    for a in np.arange(ZF, ZA, 1.7):
        s = f[(c[:, 2] >= a) & (c[:, 2] < a+1.7)]
        if len(s): put(Part().add("cork", Geo(V, N, None, None, s)))
    for i, z in enumerate(np.arange(ZF+.26, ZA, .52)):
        if .3 < z < 1.8: spans = [(-90, -20), (20, 90)]
        else: spans = [(-90, 90)]
        for a0, a1 in spans:
            a = np.radians(np.arange(a0, a1+.1, 4 if not FAST else 10)); path = np.stack([(HR-.075)*np.sin(a), (HR-.075)*np.cos(a), 0*a+z], 1)
            t = .008; W = .038; H = .07; sec = [(-W, H-t), (-t/2, H-t), (-t/2, -H), (t/2, -H), (t/2, H-t), (W, H-t), (W, H), (-W, H)]
            p = Part().add("cream", sweep(path, section=sec, up=(0, 0, 1)))
            q = np.radians(np.arange(a0+1.5, a1, 3.0)); rv = rivet(.0085)
            for s in (-1, 1):
                p.add("cream", merge([rv.moved(over(math.degrees(k), z+s*.022, .147)) for k in q]))
                p.add("cream", merge([rivet(.010).moved(over(math.degrees(k), z+s*.06, .012)) for k in q]))
            put(p)
    # hull seam strakes with paired rivet lines
    for phi in (-58, -30, 30, 58):
        for z in np.arange(ZF, ZA, .52): put(Part().add("cork", box(.16, .5, .012, .003).moved(over(phi, z+.26+.26, .016))))


def deck():
    from kit import _grid_faces
    holes = [circle(.33, 40, 0, 0, True), circle(.27, 40, 0, -2.3, True)]
    outline = [(-2.4, -ZA), (2.4, -ZA), (2.4, -ZF), (-2.4, -ZF)]
    put(Part().add("lino", extrude(outline, .012, .001, holes=holes).moved(T(0, -.012, 0) @ R("x", -90))))
    p = Part()
    for x in (-.40, .62): p.add("brass", box(.022, .004, Z1-Z0, .0008).moved(T(x, .001, (Z0+Z1)/2)))
    for z in (-1.0, .62, 1.75, 2.75, 3.7): p.add("brass", box(3.0, .004, .022, .0008).moved(T(0, .0012, z)))
    for x in (-.40, .62):
        for z in np.arange(Z0+.1, Z1, .16): p.add("brass", dome(.004, .0012, 6, 1).moved(T(x, .003, z) @ R("x", -90)))
    put(p)
    for x, z, r in ((-.02, 3.35, .24), (.36, -3.0, .22)):   # battery and store hatches
        h = Part(); h.add("steel", ring(r-.02, r+.02, .006, 44).moved(R("x", -90))); h.add("steel", cyl(r-.024, .005, 44).moved(R("x", -90)))
        for a in range(0, 360, 60): h.add("brass", dome(.009, .003, 10, 2).moved(T((r-.05)*math.cos(math.radians(a)), .005, (r-.05)*math.sin(math.radians(a))) @ R("x", -90)))
        put(h, T(x, .0015, z))
    # periscope wells
    for z, r, coam in ((0, .33, True), (2.3, .27, False)):
        w = Part(); w.add("dark", lathe([(r, -1.25), (r, 0)], 40, 0).moved(R("x", -90))); w.items[-1][1].n[:] *= -1; w.add("dark", disc(r, -1.25, 40).moved(R("x", -90)))
        if coam:
            w.add("black", lathe([(r, 0), (r+.10, 0), (r+.10, .09), (r+.085, .10)], 56, .003).moved(R("x", -90))); w.add("white_worn", lathe([(r+.085, .10), (r+.105, .105), (r+.105, .165), (r+.085, .185), (r+.02, .185), (r, .17), (r, 0)], 56, .004).moved(R("x", -90)))
            solid((0, .09, 0), (.86, .18, .86))
        else: w.add("brass", ring(r-.005, r+.045, .010, 48).moved(R("x", -90))); w.add("bright", bolts(12, r+.02, .006, .003, .009), R("x", -90))
        put(w, T(0, 0, z))
    solid((0, -.05, .8), (5, .1, 11.4))


def trunk():
    p = Part(); m = T(0, 0, 1.05) @ R("x", -90); g = lathe([(.70, 2.2), (.70, 4.35)], 48, 0); g.n *= -1; p.add("cream", g, m)
    p.add("cream", lathe([(.70, 2.24), (.80, 2.24), (.80, 2.47)], 56, .004), m); p.add("steel", bolts(28, .75, .010, .010, -2.24), T(0, 0, 1.05) @ R("x", 90))
    p.add("cream", disc(.70, 0, 40).moved(T(0, 4.35, 1.05) @ R("x", 90))); p.add("bright", torus(.12, .012, 30, 8).moved(T(0, 4.27, 1.05) @ R("x", 90)))
    for y in (2.75, 3.3, 3.85): p.add("cream", torus(.69, .012, 48, 6).moved(T(0, y, 1.05) @ R("x", 90)))
    # lower hatch, hung open against the hull on its hinge
    h = Part(); h.add("cream", lathe([(0, .0), (.69, .0), (.71, .02), (.71, .05), (.5, .075), (.2, .10), (0, .105)], 48, .004)); h.add("rubber", torus(.66, .012, 48, 8).moved(T(0, 0, -.002))); h.add("bright", torus(.13, .011, 30, 8).moved(T(0, 0, .15)))
    for a in (0, 90, 180, 270): h.add("bright", sweep([(0, 0, .10), (.13*math.cos(math.radians(a)), .13*math.sin(math.radians(a)), .15)], .007, 8))
    put(h, T(.98, 2.02, 1.05) @ R("z", -62) @ R("y", 0) @ S(.62, .62, .7) @ R("x", 90)) if False else None
    put(p); put(ladder(2.95, .34, 10), T(.24, 0, 1.42) @ R("z", 3) @ R("x", -8)); solid((.24, .9, 1.38), (.42, 1.8, .16))


def bulkhead(z, side, plan, door, name):
    """Transverse bulkhead with a doorway. side = +1 faces aft, -1 faces forward."""
    x0, x1, h = door; a = np.radians(np.arange(0, 180.1, 3)); arcp = [((HR-.02)*math.cos(t), (HR-.02)*math.sin(t)) for t in a]
    r = .16; hole = [(x0, .02), (x0, h-r)]+[(x0+r-r*math.cos(t), h-r+r*math.sin(t)) for t in np.radians(np.arange(10, 90, 10))]+[(x0+r, h), (x1-r, h)]+[(x1-r+r*math.sin(t), h-r+r*math.cos(t)) for t in np.radians(np.arange(10, 90, 10))]+[(x1, h-r), (x1, .02)]
    m = T(0, 0, z) @ (I4 if side > 0 else R("y", 180)); mx = 1 if side > 0 else -1; hole = [(mx*q, y) for q, y in hole]
    if mx < 0: hole = hole[::-1]
    p = Part(); p.add("cream", extrude([(HR-.02, 0)]+arcp[1:-1]+[(-HR+.02, 0)], .012, .001, holes=[hole]))
    p.add("cream", sweep([(q, y, .02) for q, y in hole], section=[(-.022, -.03), (.022, -.03), (.022, .03), (-.022, .03)], up=(0, 0, 1)))
    for x in plan: 
        lo, hi = 0.0, math.sqrt(HR**2-x*x)-.05; 
        if min(x0, x1)*mx-.03 < x < max(x0, x1)*mx+.03 or (mx*x > x0-.05 and mx*x < x1+.05): lo = h+.05
        p.add("cream", box(.012, hi-lo, .07, .002).moved(T(x, (lo+hi)/2, .045))); p.add("cream", box(.06, hi-lo, .010, .002).moved(T(x, (lo+hi)/2, .082)))
        for y in np.arange(lo+.06, hi, .11):
            for s in (-.02, .02): p.add("cream", rivet(.007).moved(T(x+s, y, .087)))
    put(p, m)
    for a0, a1 in ((-HR, x0), (x1, HR)): solid(((a0+a1)/2, 1.2, z), (a1-a0, 2.4, .1))
    solid((0, h+.3, z), (4, .6, .1))


def passage(z0, z1, x0, x1, light, door_plate):
    """Panelled passage seen through a doorway, closed by a watertight door."""
    L = abs(z1-z0); zc = (z0+z1)/2; p = Part()
    for x, s in ((x0-.02, 1), (x1+.02, -1)):
        m = T(x, 0, zc) @ R("y", 90*s); p.add("wood", box(L, 2.1, .03, .002).moved(m @ T(0, 1.05, -.015)))
        for i in np.arange(-L/2+.4, L/2-.05, .62): p.add("wood_dark", box(.05, 2.1, .018, .003).moved(m @ T(i, 1.05, .008)))
        for y, hh in ((.08, .16), (1.0, .05), (2.02, .07)): p.add("wood_dark", box(L, hh, .022, .003).moved(m @ T(0, y, .010)))
        solid((x, 1, zc), (.1, 2, L))
    p.add("cream", box(x1-x0+.1, .02, L, .001).moved(T((x0+x1)/2, 2.12, zc)))
    sgn = 1 if z1 < z0 else -1; m = T((x0+x1)/2, 0, z1) @ (I4 if sgn > 0 else R("y", 180))
    p.add("cream", box(1.1, 2.2, .02).moved(m @ T(0, 1.1, 0)))
    ov = [((.27)*math.cos(t), (.27 if abs(math.sin(t)) < 2 else 0)*math.sin(t)+(.50 if math.sin(t) >= 0 else -.50)) for t in np.radians(np.arange(0, 360, 12))]
    dm = m @ T(0, 1.02, .012); p.add("cream", extrude(ov, .05, .008).moved(dm)); p.add("steel", sweep([(q*1.12, y*1.04, .02) for q, y in ov], .022, 10, closed=True, up=(0, 0, 1)).moved(dm))
    for q in ov[::3]: p.add("steel", box(.05, .022, .02, .003).moved(dm @ T(q[0]*1.0, q[1]*.99, .058) @ R("z", math.degrees(math.atan2(q[1], q[0])))))
    p.add("bright", sweep([(0, -.18, .10), (0, .18, .10)], .012, 10).moved(dm)); p.add("bright", cyl(.03, .07, 16).moved(dm @ T(0, 0, .04)))
    put(p); put(plate(uv[door_plate], .10, .075), m @ T(0, 1.9, .014)); solid(((x0+x1)/2, 1, z1), (1, 2, .1))


# ---------- overhead ----------
def longs():
    """The bundles of pipe and cable that follow the hull."""
    specs = []
    for side in (-1, 1):
        ph = 22.5
        for r in (.034, .018, .018, .011, .011, .011, .024, .014, .014, .036, .012, .012, .012, .020, .016, .011, .011, .026):
            half = math.degrees((r+.004)/(HR-.18)); ph += half; specs.append((side*ph, r, HR-.158-r)); ph += half+rnd.random()*.45
            if ph > (35 if side < 0 else 41): break
    for phi, r, rr in specs:
        z = Z0+.02; pts = [pc(phi, rr, z)]; cur = rr
        while z < Z1-.7:
            z += .55+rnd.random()*1.1
            if rnd.random() < .4 and z < Z1-.4 and r < .025:
                nr = rr-(0 if cur != rr else r*2.4+.012); pts += [pc(phi, cur, z), pc(phi, nr, z+.10)]; cur = nr; z += .1
        pts.append(pc(phi, cur, Z1-.02)); mat = "cream" if rnd.random() < .86 else ["brass", "red_paint", "green_paint", "copper"][int(rnd.random()*4)]
        path = fillet(pts, r*4, 4); g = sweep(path, r, 8 if r < .013 else 12 if r < .025 else 16, cap=False)
        for a in np.arange(ZF, ZA, 1.7):           # keep each length in its own chunk for culling
            c = g.v[g.f].mean(1)[:, 2]; s = g.f[(c >= a) & (c < a+1.7)]
            if len(s): put(Part().add(mat, Geo(g.v, g.n, g.uv, g.w, s)))
        for zf in np.arange(Z0+.3+rnd.random()*1.2, Z1-.2, 1.5+rnd.random()*1.6):
            i = np.argmin(np.abs(path[:, 2]-zf)); j = min(i, len(path)-2); k = np.interp(zf, path[:, 2], np.hypot(path[:, 0], path[:, 1])); m = frame(pc(phi, k, zf), (0, 0, 1), (0, 1, 0))
            put(flange(r) if r > .019 else union(r, "brass" if rnd.random() < .5 else "cream"), m)
    for side in (-1, 1):        # a second, lower layer of larger pipes and lagged mains
        for ph, r, mat, z0, z1 in ((24.5, .030, "cream", Z0+.02, Z1-.02), (27.6, .024, "cream", Z0+.02, 2.2), (30.2, .034, "cream", Z0+.02, Z1-.02), (33.2, .015, "copper", -.6, Z1-.02), (34.4, .015, "cream", -.6, 3.1)) if side < 0 else ((25, .026, "cream", Z0+.02, 3.3), (28, .038, "cream", Z0+.02, Z1-.02), (31.5, .020, "red_paint", .2, Z1-.02), (34, .030, "cream", Z0+.02, Z1-.02), (37.2, .018, "cream", -.4, 2.6)):
            rr = HR-.262-r; pts = [pc(side*ph, rr, z0)]
            if z0 > Z0+.1: pts.insert(0, pc(side*ph, rr+.11, z0-.05))
            pts += [pc(side*ph, rr, z1)]+([pc(side*ph, rr+.11, z1+.05)] if z1 < Z1-.1 else [])
            put(pipe(pts, r, mat))
            for zf in np.arange(z0+.35+rnd.random()*.6, z1-.1, 1.25): put(flange(r, mat) if r > .022 else union(r), frame(pc(side*ph, rr, zf), (0, 0, 1)))
        for z in np.arange(Z0+.3, Z1, 1.04):
            a = np.radians(np.arange(22, 40.1, 3)); path = np.stack([(HR-.345)*np.sin(a)*side, (HR-.345)*np.cos(a), 0*a+z], 1); put(Part().add("steel", sweep(path, section=[(-.012, -.0015), (.012, -.0015), (.012, .0015), (-.012, .0015)], up=(0, 0, 1))))
            for e in (22, 39.5): put(Part().add("steel", sweep([pc(side*e, HR-.02, z), pc(side*e, HR-.35, z)], .006, 8)))
    for z in np.arange(Z0+.52, Z1, 1.04):    # hanger straps across the bundles
        for side in (-1, 1):
            a = np.radians(np.arange(22, 43, 3)); path = np.stack([(HR-.235)*np.sin(a)*side, (HR-.235)*np.cos(a), 0*a+z], 1); put(Part().add("steel", sweep(path, section=[(-.012, -.0015), (.012, -.0015), (.012, .0015), (-.012, .0015)], up=(0, 0, 1))))
            for e in (22, 42): put(Part().add("steel", sweep([pc(side*e, HR-.02, z), pc(side*e, HR-.24, z)], .006, 8)))


def crown():
    """Cross pipes, valves, trunking, lamps' neighbours and cable looms between the bundles."""
    for z, x0, x1, y, r in ((-1.15, -1.2, 1.25, 2.02, .032), (-.62, -1.0, 1.1, 2.09, .022), (-.55, -1.1, .9, 2.10, .014), (2.85, -1.15, 1.2, 2.02, .036), (3.55, -1.2, 1.1, 2.08, .024), (3.63, -1.0, 1.2, 2.09, .014), (4.25, -1.2, 1.2, 2.0, .030)):
        put(pipe([(x0, y-.32, z), (x0+.18, y, z), (x1-.18, y, z), (x1, y-.32, z)], r)); 
        for x in (x0*.45, x1*.55): put(flange(r), frame((x, y, z), (1, 0, 0)))
    for x, z, y, d in ((-.32, -1.15, 2.02, .16), (.55, -1.15, 2.02, .14), (-.5, 2.85, 2.02, .17), (.62, 2.85, 2.02, .13), (.25, 3.55, 2.08, .12), (-.55, 4.25, 2.0, .15), (.5, 4.25, 2.0, .15)):
        put(valve(d, wheel="black" if rnd.random() < .6 else "steel", stem=.09), frame((x, y, z), (0, -.72, .69 if z < 3 else -.69), (0, 1, 0)))
    # ventilation trunk to starboard with grilles, as in TR498
    vt = Part(); a = math.radians(66); n = np.array([-math.sin(a), -math.cos(a), 0]); c = np.array([math.sin(a), math.cos(a), 0])*(HR-.24)
    for z0, z1 in ((Z0+.02, .1), (.1, 1.8), (1.8, 3.4), (3.4, Z1-.02)):
        vt = Part(); m = frame(c+np.array([0, 0, (z0+z1)/2]), n, (0, 1, 0)); vt.add("cream", box(z1-z0-.012, .20, .16, .008, .02).moved(m)); vt.add("cream", box(.03, .225, .185, .003, .02).moved(m @ T((z1-z0)/2-.02, 0, 0))); put(vt)
        for q in np.arange(-(z1-z0)/2+.35, (z1-z0)/2-.2, .8): put(louvre(.24, .13), m @ T(q, 0, .081))
    m = frame(np.array([-math.sin(math.radians(68))*(HR-.22), math.cos(math.radians(68))*(HR-.22), 3.4]), (1, -.45, 0), (0, 1, 0)); put(Part().add("cream", box(2.2, .17, .14, .008, .02)), m)
    for q in (-.6, .2, .8): put(louvre(.22, .11), m @ T(q, 0, .071))
    # cable looms with cord lashings
    for phi, zs in ((-17.5, (Z0+.05, .25)), (17.5, (Z0+.05, .25)), (-16, (1.9, Z1-.05)), (16, (1.9, Z1-.05)), (-8, (2.7, Z1-.05)), (7, (2.7, Z1-.05)), (-8, (Z0+.05, -.45)), (7, (Z0+.05, -.45))):
        for k in range(7):
            o = (k % 4-1.5)*.55; rr = HR-.165-.0145*(k//4)*1.0; w = [pc(phi+o+rnd.normal(0, .06), rr-.004*abs(math.sin(z*3+k)), z) for z in np.arange(zs[0], zs[1]+.01, .3)]
            put(Part().add("cable" if k % 3 else "cream", sweep(w, .0068, 7, cap=False)))
        for z in np.arange(zs[0]+.2, zs[1], .33): m = over(phi, z, .18); put(Part().add("rope", torus(.036, .0032, 20, 5).moved(m @ R("x", 90) @ S(1.15, .72, 1))))
    # boxes, telephone, loudspeaker and instruments hung from the frames
    put(junction_box(.26, .22, .13, "cream", (3, 1)), over(-33, 2.72, .30)); put(junction_box(.2, .28, .1, "cream", (2, 2)), over(-31, -.35, .28)); put(switch_box(.16, .22, .09), over(34, -.62, .30)); put(junction_box(.3, .2, .11, "cream", (4, 0)), over(33, 3.0, .29)); put(junction_box(.14, .14, .08, "black", (1, 1)), over(-41, 1.1, .3))
    put(plate(uv["p_hv"], .12, .06), over(33, 3.0, .29) @ T(0, .02, .111)); sp = Part(); sp.add("black", lathe([(0, 0), (.06, 0), (.095, .05), (.1, .055), (.1, .065), (.085, .065)], 32, .002)); sp.add("dark", disc(.086, .058, 30)); sp.add("steel", torus(.05, .002, 24, 5).moved(T(0, 0, .064))); put(sp, over(-37, 3.65, .27))
    for z, y, x, d in ((.62, 1.93, -.80, .11), (1.55, 1.92, -.78, .13), (.45, 1.92, .80, .12), (1.2, 1.90, .86, .15), (3.2, 1.95, -.82, .12), (3.35, 1.9, .9, .13), (-.9, 1.92, .88, .12), (-1.0, 1.9, -.9, .13)):   # hanging valves on droppers
        put(pipe([(x*1.25, y+.18, z-.02), (x, y+.03, z)], .016)); put(valve(d, wheel=["black", "steel", "brass"][int(rnd.random()*3)], stem=.07, s=.024), frame((x, y, z), (-np.sign(x)*.75, -.55, .3), (0, 1, 0)))


def lamp(name, m, bare=False, energy=1.0, rng_m=3.2, shadow=True, color="white", spot=None, scale=1.0):
    p, g = bare_lamp() if bare else bulkhead_lamp(); put(p, m @ S(scale)); lm = {"white": "lamp_white", "red": "lamp_red"}[color]; q = Part(); q.put(g, S(scale), {"lamp_white": lm})
    node(f"Lamp_{color}_{name}", m, None, q, lamp=color, energy=energy, range=rng_m, shadow=int(shadow), offset=.16*scale if bare else .12*scale, **({"spot": spot} if spot else {}))


def lamps():
    lamp("helm", over(-9, -.86, .16), True, .72, 3.4); lamp("chart", over(24, -.98, .27) @ R("x", 0), False, .55, 2.6, False); lamp("planes", over(-19.0, .40, .30), True, .62, 3.0); lamp("panel", over(27, 1.42, .31), False, .66, 3.0)
    lamp("after", over(4, 3.05, .17), True, .68, 3.4); lamp("phones", over(30, 3.95, .30), False, .5, 2.6, False)
    lamp("attack", over(-24, 3.48, .37), False, .55, 2.6, False); lamp("passage", T(.40, 2.10, -3.3) @ R("x", 90), False, .55, 3.0, True); lamp("aft_passage", T(0, 2.10, 5.5) @ R("x", 90), False, .4, 2.4, False)
    for n, phi, z, o, e in (("a", -20, -1.05, .30, .95), ("b", 19, .95, .36, .95), ("c", -19, 3.25, .30, .95)): lamp(n, over(phi, z, o), False, e, 2.7, True, "red", None, .8)


# ---------- helm ----------
def spoked_helm(R0=.27):
    p = Part(); p.add("black", torus(R0, .016, 52, 12)); p.add("brass", torus(R0, .0045, 52, 6).moved(T(0, 0, .016))); p.add("brass", lathe([(0, -.03), (.05, -.03), (.055, .02), (.04, .035), (0, .04)], 28, .002)); p.add("steel", bolt(.018, .016).moved(T(0, 0, .04)))
    for i in range(8):
        a = math.radians(45*i); m = R("z", 45*i) @ R("y", 90)
        p.add("brass", lathe([(.009, .04), (.013, .06), (.010, .13), (.013, R0-.03), (.011, R0)], 14, 0).moved(m)); p.add("wood_dark", lathe([(.011, R0+.012), (.014, R0+.02), (.0175, R0+.055), (.013, R0+.085), (.016, R0+.105), (.010, R0+.12), (0, R0+.122)], 14, 0).moved(m))
    return p


def helm():
    b = Z0+.09; p = Part(); p.add("cream", box(1.0, 1.35, .03, .004).moved(T(-.45, 1.02, b))); p.add("cream", screw_corners(.94, 1.29, .015, .008), T(-.45, 1.02, b)); put(p); f = b+.015
    st = Part(); st.add("cream", lathe([(0, 0), (.19, 0), (.19, .05), (.16, .08), (.10, .10), (.07, .16), (.055, .2)], 40, .003)); st.add("steel", bolts(8, .172, .009, .009, .05)); st.add("bright", cyl(.02, .09, 18, .001, .18)); put(st, T(-.42, 1.0, f))
    control("helm_wheel", "Helm", T(-.42, 1.0, f+.26), spoked_helm(), ((0, 0, 0), (.78, .78, .12)), 270, -270, kind="wheel")
    # gyro repeater, course order, rudder, shaft revolutions, clock
    g, z = gauge(.25, uv["compass"], "brass", bolts_n=6, depth=.07); put(g, T(-.42, 1.50, f)); pointer("boat.heading_deg", T(-.42, 1.50, f+z), .095, 0, -360, 0, 360)
    k = Part(); k.add("brass", lathe([(0, 0), (.026, 0), (.028, .006), (.028, .018), (.022, .024), (0, .024)], 24, .001)); k.add("red", box(.004, .02, .002, .0003).moved(T(0, .014, .025))); control("course_order", "Ordered course", T(-.42, 1.335, f+.02), k, ((0, 0, .02), (.09, .09, .07)), 0, -360, kind="knob"); put(plate(uv["p_course"], .13, .032), T(-.42, 1.292, f))
    g, z = gauge(.17, uv["rudder"], "brass", bolts_n=4); put(g, T(-.68, 1.47, f)); pointer("boat.rudder_deg", T(-.68, 1.47, f+z), .06, 120, -120, -30, 30)
    g, z = gauge(.15, uv["rpm"], "brass"); put(g, T(-.17, 1.47, f)); pointer("boat.rpm", T(-.17, 1.47, f+z), .053, 135, -135, 0, 400)
    # strip compass housing over the wheel, as in the photographs
    s = Part(); s.add("white_worn", box(.36, .075, .11, .005, .01)); s.add("dark", box(.22, .026, .004).moved(T(0, 0, .055))); s.add("brass", box(.24, .004, .008).moved(T(0, .017, .057))); s.add("brass", box(.24, .004, .008).moved(T(0, -.017, .057))); put(s, T(-.42, 1.70, f+.05))
    # telegraphs
    for i, (x, u, cid, t) in enumerate(((-.92, "tgp", "telegraph_port", "Port telegraph"), (-1.25, "tgs", "telegraph_starboard", "Starboard telegraph"))):
        g, z = gauge(.29, uv[u], "brass", "cream", bolts_n=8, depth=.09, glass=False); m = T(x, 1.10, f); put(g, m); put(Part().add("cream", lathe([(.05, 0), (.05, .5), (.09, .52)], 20, .002).moved(R("x", 90))), T(x, 1.0, f+.05) if False else T(x, .98, f+.045))
        h = Part(); h.add("brass", lathe([(0, 0), (.03, 0), (.03, .02), (.018, .026), (0, .026)], 24, .001)); h.add("brass", extrude([(-.012, 0), (.012, 0), (.008, .15), (-.008, .15)], .010, .002).moved(T(0, 0, .010))); h.add("wood_dark", lathe([(.008, 0), (.013, .006), (.016, .03), (.012, .05), (0, .055)], 16, 0).moved(T(0, .15, .012) @ R("x", 0))); h.add("needle", extrude([(-.007, -.03), (.007, -.03), (0, -.07)][::-1], .002, .0004).moved(T(0, 0, .004)))
        control(cid, t, m @ T(0, 0, z+.004), h, ((0, 0, .02), (.30, .34, .10)), 120, -120)
    put(Part().add("cream", box(.72, 1.0, .03, .004).moved(T(-1.33, 1.10, b))))
    g, z = gauge(.19, uv["clock"], "brass", bolts_n=0); put(g, T(-1.02, 1.55, f)); pointer("clock.hour", T(-1.02, 1.55, f+z), .045, 0, -360, 0, 12, "needle_dark", w=.006); pointer("clock.minute", T(-1.02, 1.55, f+z), .072, 0, -360, 0, 60, "needle_dark", z=.007, w=.004)
    # diving alarm
    a = Part(); a.add("black", lathe([(0, 0), (.045, 0), (.045, .03), (.032, .036), (.032, .045)], 28, .002)); put(a, T(-.72, 1.02, f)); kb = Part(); kb.add("red", lathe([(0, 0), (.024, 0), (.024, .014), (.019, .02), (0, .022)], 22, .001)); control("klaxon", "Diving alarm", T(-.72, 1.02, f+.04), kb, ((0, 0, .01), (.10, .10, .08)), slide=-.010, kind="button"); put(plate(uv["p_klaxon"], .11, .036), T(-.72, .945, f))
    put(voice_pipe([(-.12, 2.15, b-.01), (-.12, 1.32, b-.01), (-.12, 1.25, b+.11)]), I4); put(plate(uv["p_vp"], .08, .032), T(-.12, 1.40, f+.004)); put(voice_pipe([(-.80, 2.1, b-.01), (-.80, 1.33, b), (-.79, 1.26, b+.10)], .018, .05)); 
    put(junction_box(.20, .20, .09, "cream", (4, 1)), T(-.46, 1.90, f)); put(plate(uv["p_maker"], .10, .045), T(-.46, 1.93, f+.092)); put(junction_box(.16, .26, .07, "steel", (2, 0)), T(-.72, .62, f)); put(plate(uv["p_f69"], .09, .065), T(.40, 1.96, b-.01))
    for i, x in enumerate((-.60, -.56, -.52, -.40, -.36)): put(cable_run([[(x, 1.80, f+.045), (x, 1.62+.02*(i % 2), f+.055), (x+(.08 if x > -.45 else -.06), 1.58, f+.03), (x+(.1 if x > -.45 else -.1), 1.30-.05*i, f+.012), (x+(.1 if x > -.45 else -.1), .5, f+.012)]], .0055))
    put(telephone(), T(-1.52, 1.42, f+.05) @ R("y", 24)); put(plate(uv["n_dive"], .16, .213), T(-1.36, 1.76, f) @ R("z", 1.5))
    put(seat(False), T(-.42, 0, -.66) @ R("y", 0)); solid((-.42, .25, -.66), (.40, .5, .36)); solid((-.42, .8, Z0+.2), (.7, 1.6, .25))


def seat(back=True, w=.40, d=.36, h=.46):
    """Wooden box seat with a leather squab; the backrest stands at +Z."""
    p = Part(); p.add("wood_dark", box(w, h-.03, d, .004).moved(T(0, h/2, 0))); p.add("wood_dark", box(w+.02, .05, d+.02, .004).moved(T(0, .025, 0))); p.add("wood_dark", box(w+.012, .02, d+.012, .003).moved(T(0, h-.01, 0)))
    for s in (-1, 1): p.add("wood", box(w*.78, h*.62, .006, .003).moved(T(0, h*.5, s*(d/2+.002))))
    for s in (-1, 1): p.add("brass", box(.012, .05, .05, .002).moved(T(s*w/2, h-.05, 0)))
    p.put(cushion(w+.01, d+.01), T(0, h, 0))
    if back:
        for s in (-1, 1): p.add("steel", sweep(fillet([(s*w*.30, h*.35, d/2+.008), (s*w*.30, h+.02, d/2+.014), (s*w*.30, h+.08, d/2+.05), (s*w*.30, h+.50, d/2+.085)], .04), section=[(-.004, -.014), (.004, -.014), (.004, .014), (-.004, .014)], up=(1, 0, 0) if False else (0, 0, 1)))
        p.add("steel", bolts(2, .02, .006, .005), T(0, h*.6, d/2+.012)); p.put(cushion(w*.98, .17, .05), T(0, h+.42, d/2+.075) @ R("x", -97) @ R("x", 180) @ R("z", 180)); p.add("wood_dark", box(w*.98, .17, .018, .004).moved(T(0, h+.42, d/2+.088) @ R("x", -7) if False else T(0, h+.42, d/2+.090) @ R("x", 7)))
    return p


# ---------- planes ----------
def planes_wheel(R0=.36):
    p = Part(); p.add("bright", torus(R0, .0135, 60, 12)); p.add("bright", lathe([(0, -.05), (.05, -.05), (.058, -.02), (.058, .02), (.045, .045), (.03, .055), (.026, .075), (0, .085)], 32, .003))
    for i in range(6):
        a = math.radians(60*i+30); c, s = math.cos(a), math.sin(a); p.add("bright", sweep([(.045*c, .045*s, 0), (R0*c, R0*s, 0)], .0125, 12, cap=False)); p.add("bright", ball(.026).moved(T(R0*c, R0*s, 0)))
    c, s = math.cos(math.radians(30)), math.sin(math.radians(30)); p.add("wood_dark", lathe([(0, .02), (.013, .02), (.018, .05), (.016, .10), (.019, .13), (.012, .145), (0, .147)], 18, 0).moved(T(R0*c, R0*s, 0))); return p


def planes():
    face_p = (1, -.10, 0)
    for z, cid, title, path in ((.55, "fore_planes", "Fore planes", "boat.fore_planes_deg"), (1.85, "after_planes", "After planes", "boat.after_planes_deg")):
        m = frame((-1.24, .80, z), (1, 0, 0)); control(cid, title, m, planes_wheel(), ((0, 0, .03), (.80, .80, .16)), -360, 360, kind="wheel")
        g = Part(); g.add("steel", cyl(.026, .42, 20, .001, -.44).moved(I4)); g.add("cream", lathe([(0, -.36), (.07, -.36), (.085, -.30), (.085, -.20), (.05, -.17), (.05, -.10)], 26, .003))
        teeth = [((.075 if i % 2 else .06)*math.cos(math.radians(i*9)), (.075 if i % 2 else .06)*math.sin(math.radians(i*9))) for i in range(40)]; g.add("steel", extrude(teeth, .03, .001, True).moved(T(0, 0, -.135))); g.add("steel", extrude(teeth, .03, .001, True).moved(T(0, -.085, -.17) @ R("x", 90))); g.add("steel", cyl(.018, .62, 16).moved(T(0, -.10, -.17) @ R("x", 90))); g.add("cream", box(.16, .5, .06, .006).moved(T(0, -.30, -.42))); put(g, m)
        # curved angle scale over the wheel, with its pointer
        sm = m @ T(0, .03, -.13); a = np.radians(np.arange(-66, 66.1, 6)); u0, v0, u1, v1 = uv["arc"]; ri, ro = .385, .475
        def arcpt(r, t, zz): return (r*math.sin(t), r*math.cos(t), zz)
        V = [arcpt(r, t, 0) for r in (ri, ro) for t in a]; U = [(u0+(u1-u0)*(.5+.5*.98*(r/ro)*math.sin(t)), v0+(v1-v0)*(1-.98*(r/ro)*math.cos(t))) for r in (ri, ro) for t in a]; n = len(a)
        p = Part(); from kit import _grid_faces
        p.add("dials", Geo(V, np.tile([0, 0, 1.], (2*n, 1)), U, None, _grid_faces(2, n, False)))
        for r in (ri-.006, ro+.006): p.add("bright", sweep([arcpt(r, t, .004) for t in a], section=[(-.007, -.006), (.007, -.006), (.007, .006), (-.007, .006)], up=(0, 0, 1)))
        p.add("orange_wood", sweep([arcpt((ri+ro)/2, t, -.032) for t in a], section=[(-.030, -.055), (.030, -.055), (.030, .055), (-.030, .055)], up=(0, 0, 1))); p.add("steel", box(.03, .40, .012, .002).moved(T(0, .2, -.07))); put(p, sm)
        h = Part(); h.add("needle_dark", extrude([(-.004, .25), (.004, .25), (.003, .468), (0, .473), (-.003, .468)], .002, .0004)); pointer(path, sm @ T(0, 0, .010), .5, 60, -60, -30, 30, part=h)
        put(plate(uv["p_"+cid], .20, .045), sm @ T(0, .335, .02))
        put(seat(True), T(-.62, 0, z) @ R("y", 90)); solid((-.62, .25, z), (.36, .5, .40)); solid((-.42, .7, z), (.08, .55, .38)); solid((-1.34, .75, z), (.16, 1.4, .86))
    # gauge board
    for z, u, path, hi, ln in ((.55, "shallow", "boat.depth_m", 100*.3048, "Shallow"), (1.85, "deep", "boat.depth_m", 500*.3048, "Deep")):
        g, zz = gauge(.50, uv[u], "blue_grey", "cream", bolts_n=16, depth=.10); m = frame((-1.60, 1.545, z), face_p); put(g, m); pointer(path, m @ T(0, 0, zz), .19, 135, -135, 0, hi, z=.012)
        for s in (-1, 1): put(pipe([(-1.58, 1.33, z+s*.10), (-1.62, 1.18, z+s*.10), (-1.90, 1.02, z+s*.10), (-1.96, .5, z+s*.10)], .010, "copper" if s > 0 else "cream")); put(union(.010), frame((-1.60, 1.24, z+s*.10), (0, 1, .0)))
        lp, lg = dial_lamp(.15); lm = m @ T(0, .290, zz+.10); put(lp, lm); node(f"Lamp_dial_{ln}", lm, None, lg, lamp="dial", energy=.34, range=1.1, shadow=0, offset=0, spot=62)
    for z, u, path, a0, a1, lo, hi in ((1.07, "speed", "boat.speed_kn", 135, -135, 0, 16), (1.33, "heavy", "systems.trim_error_t", 110, -110, -10, 10)):
        g, zz = gauge(.225, uv[u], "black", "brass", bolts_n=6); m = frame((-1.60, 1.57, z), face_p); put(g, m); pointer(path, m @ T(0, 0, zz), .082, a0, a1, lo, hi)
    g, zz = gauge(.33, uv["trim"], "black", "cream", bolts_n=8); m = frame((-1.60, 1.27, 1.20), face_p); put(g, m); pointer("boat.pitch_deg", m @ T(0, 0, zz), .125, 110, -110, -20, 20)
    k = Part(); k.add("brass", lathe([(0, 0), (.032, 0), (.034, .008), (.034, .022), (.026, .03), (0, .03)], 26, .001)); k.add("red", box(.005, .024, .002, .0003).moved(T(0, .017, .031))); m = frame((-1.46, 1.00, 1.20), (1, .15, 0)); put(Part().add("cream", box(.17, .15, .30, .006, .02).moved(T(0, -.01, -.155))), m); control("depth_order", "Ordered depth", m, k, ((0, 0, .02), (.11, .11, .08)), 135, -135, kind="knob"); put(plate(uv["p_depth"], .13, .032), m @ T(0, -.058, 0))
    b = Part()
    for y in (1.36, 1.72): b.add("steel", box(1.95, .035, .008, .002).moved(frame((-1.66, y, 1.2), (1, 0, 0))))
    for z in (.18, .82, 1.58, 2.2): b.add("steel", sweep([(-1.66, 1.10, z), (-1.66, 1.76, z)], .012, 10)); b.add("steel", sweep([(-1.80, 1.88, z), (-1.52, 2.0-.16, z)], .009, 8)) if False else None
    put(b)
    for i in range(9):   # small-bore air and gauge lines behind the board
        z = .2+i*.24; put(pipe([(-1.93, .35, z), (-1.93, 1.0, z), (-1.86, 1.25+.03*(i % 3), z+.05), (-1.76, 1.62, z+.05), (-1.48, 1.80, z+.03)], .008 if i % 3 else .013, "cream" if i % 4 else "copper"))
        put(clip(.008 if i % 3 else .013), frame((-1.93, .72, z), (0, 1, 0), (1, 0, 0)))
    for z in (.02, 1.2, 2.42): put(valve(.14, wheel="steel", stem=.08), frame((-1.72, .72, z), (1, .1, 0)))
    for z0, z1 in ((-.15, .95), (.98, 2.42)):   # lockers along the ship's side
        L = z1-z0; k = Part(); k.add("wood_dark", box(L, .46, .52, .004).moved(T(0, .23, -.26)))
        for q in np.arange(-L/2+.02, L/2-.2, .36): k.add("wood", box(.33, .34, .012, .004).moved(T(q+.175, .24, .004))); k.add("brass", torus(.018, .003, 16, 6).moved(T(q+.175, .24, .012)))
        put(k, frame((-1.62, 0, (z0+z1)/2), (1, 0, 0)))
    solid((-1.95, 1.0, 1.1), (.5, 2.0, 3.0))


# ---------- starboard ----------
def lever(L=.26, grip="red", w=.016, flat=True):
    p = Part(); p.add("steel", lathe([(0, -.014), (w*1.7, -.014), (w*1.7, .014), (0, .014)], 22, .0015)); p.add("bright", extrude([(-w*.8, 0), (w*.8, 0), (w*.5, L*.62), (-w*.5, L*.62)], .012, .002, True, -.006)); p.add(grip, lathe([(0, L*.58), (w*.7, L*.58), (w*.95, L*.68), (w*.85, L*.9), (w*.6, L), (0, L+.004)], 16, .001).moved(R("x", -90))); return p


def knob(r=.022, mat="black", mark="needle"):
    p = Part(); pts = [((r if i % 2 else r*.93)*math.cos(math.radians(i*11.25)), (r if i % 2 else r*.93)*math.sin(math.radians(i*11.25))) for i in range(32)]; p.add(mat, extrude(pts, r*.9, .001)); p.add("brass", lathe([(r*1.15, 0), (r*1.15, .003), (0, .003)], 24, .0005)); p.add(mark, box(r*.13, r*.7, .0016, .0002).moved(T(0, r*.55, r*.9))); return p


def blowing_panel():
    zc = .82; W = 1.78; m = frame((1.60, 1.12, zc), (-1, -.05, 0)); p = Part()      # local +X runs aft
    p.add("cream", box(W, 1.12, .016, .003)); p.add("steel", box(W+.03, .05, .05, .004).moved(T(0, -.58, -.02))); p.add("cream", bolts(4, .02, .007, .006, .008))
    for x in np.arange(-W/2+.05, W/2, .28):
        for y in (-.54, .54): p.add("steel", bolt(.009, .008).moved(T(x, y, .008)))
    put(p, m); solid((1.80, 1.0, zc), (.62, 2.0, W))
    # bank of blow valves with manifolds behind the wheels
    k = 0
    for r, y in enumerate((-.42, -.26, -.10)):
        put(pipe([(-W/2+.06, y, .055), (.36, y, .055)], .022, "cream"), m); put(flange(.022), m @ T(-.20, y, .055) @ R("y", 90))
        for c in range(7):
            x = -W/2+.13+c*.165; d = .108 if (c+r) % 5 else .125; v = Part(); v.add("brass", lathe([(.018, .02), (.03, .03), (.03, .075), (.022, .082), (.022, .10), (.014, .104)], 14, .001)); v.add("bright", cyl(.0065, .05, 8, .0004, .10, False)); v.put(handwheel(d, 5, "steel" if (c*3+r) % 4 else "brass", "brass" if c % 2 else "black"), T(0, 0, .135) @ R("z", rnd.random()*72))
            put(v, m @ T(x, y, 0)); put(plate(uv[f"p_v{k % 16}"], .062, .022), m @ T(x, y-.078, .009)); k += 1
    for i in range(7): x = -W/2+.13+i*.165; put(pipe([(x, -.42, .055), (x, -.62, .04), (x, -.80, -.02)], .012, "copper" if i % 3 == 0 else "cream"), m)
    # gauges along the top
    for i, (x, d, u, path, a0, a1, lo, hi) in enumerate(((-.78, .15, "small0", None, 0, 0, 0, 0), (-.61, .15, "small1", None, 0, 0, 0, 0), (-.40, .20, "hpair", "systems.hp_air", 135, -135, 0, 1), (-.17, .20, "air", "systems.air_quality", 135, -135, 0, 1), (.03, .15, "small2", None, 0, 0, 0, 0))):
        g, z = gauge(d, uv[u], "brass", bolts_n=4 if d > .18 else 0); q = m @ T(x, .44, 0); put(g, q)
        if path: pointer(path, q @ T(0, 0, z), d*.36, a0, a1, lo, hi)
        else: put(needle(d*.36), q @ T(0, 0, z) @ R("z", 120-60*i))
        put(pipe([(x, .44-d*.5, .02), (x, .25, .02), (x+.03, .16, .03)], .006, "copper"), m)
    for i, x in enumerate((-.78, -.61, -.40, -.17, .03)): put(valve(.06, wheel="brass", stem=.035, s=.010, flange=False), m @ T(x, .24, .02))
    # the working controls, grouped at the after end of the panel
    x = .50; q = Part(); q.add("cream", box(.17, .30, .05, .006, .015).moved(T(0, .02, .025))); q.add("dark", box(.020, .24, .003).moved(T(0, .04, .051))); put(q, m @ T(x, .28, .008))
    # Lever plates: the lever swings about the panel's X axis, up to down
    control("main_vents", "Main vents", m @ T(x, .28, .045) @ R("y", 90) @ R("z", 90), lever(.19, "red"), ((0, .11, 0), (.30, .26, .14)), -38, 38); put(plate(uv["p_main_vents"], .16, .052), m @ T(x, .095, .009))
    put(q, m @ T(x+.25, .28, .008)); control("q_tank", "Q tank", m @ T(x+.25, .28, .045) @ R("y", 90) @ R("z", 90), lever(.19, "black"), ((0, .11, 0), (.30, .26, .14)), -38, 38); put(plate(uv["p_q_tank"], .16, .052), m @ T(x+.25, .095, .009))
    bv = Part(); bv.add("brass", lathe([(.05, 0), (.05, .02), (.035, .03), (.035, .07), (.02, .08), (.02, .10)], 22, .002)); bv.add("steel", bolts(6, .043, .005, .005, .02)); put(bv, m @ T(x, -.10, .008)); control("blow_main", "Blow main ballast", m @ T(x, -.10, .105), handwheel(.21, 5, "red_paint", "brass"), ((0, 0, .03), (.24, .24, .10)), 0, -540, kind="valve"); put(plate(uv["p_blow_main"], .14, .046), m @ T(x, -.245, .009))
    put(bv, m @ T(x+.25, -.10, .008) @ S(.8)); control("compressor", "Air compressor", m @ T(x+.25, -.10, .085), handwheel(.15, 5, "green_paint", "brass"), ((0, 0, .03), (.18, .18, .10)), 0, -360, kind="valve"); put(plate(uv["p_compressor"], .14, .036), m @ T(x+.25, -.225, .009))
    tb = Part(); tb.add("black", lathe([(0, 0), (.085, 0), (.085, .025), (.075, .032), (0, .032)], 36, .002)); put(tb, m @ T(x+.125, -.40, .008)); control("trim_pump", "Trim pump", m @ T(x+.125, -.40, .045) , (lambda h: (h.add("brass", extrude([(-.012, -.03), (.012, -.03), (.007, .085), (-.007, .085)], .012, .002)), h.add("red", dome(.013, .02, 14, 5).moved(T(0, .075, .010))), h)[-1])(Part()), ((0, 0, .02), (.18, .18, .08)), 75, -75); put(plate(uv["p_trim_pump"], .24, .056), m @ T(x+.125, -.522, .009))
    # floor-standing chest under the panel
    c = Part(); c.add("black", box(W, .46, .34, .005).moved(T(0, .23, -.17)))
    for i in range(4): c.add("black", box(.36, .34, .012, .004).moved(T(-W/2+.25+i*.43, .24, .004))); c.add("steel", box(.05, .012, .02, .002).moved(T(-W/2+.25+i*.43, .36, .012)))
    put(c, frame((1.62, 0, zc), (-1, 0, 0)))


def chart_table():
    z0, z1 = -1.48, -.16; zc = (z0+z1)/2; L = z1-z0; m = frame((1.10, 0, zc), (-1, 0, 0)); D0 = .80; c = Part()    # front faces inboard, depth behind it
    c.add("wood_dark", box(L, .10, D0-.05, .003).moved(T(0, .05, -D0/2-.02))); c.add("wood", box(L, .78, D0, .004).moved(T(0, .49, -D0/2))); c.add("wood_dark", box(L+.04, .035, D0+.05, .006).moved(T(0, .915, -D0/2)))
    for i, (y, h) in enumerate(((.80, .10), (.68, .10), (.56, .10), (.30, .36))):
        for s in (-1, 1): c.add("wood", box(L*.47, h, .016, .004).moved(T(s*L*.245, y, .006))); c.add("brass", box(.075, .022, .006, .001).moved(T(s*L*.245, y+.006, .016))); c.add("brass", sweep(fillet([(s*L*.245-.03, y+.004, .016), (s*L*.245-.028, y-.008, .032), (s*L*.245+.028, y-.008, .032), (s*L*.245+.03, y+.004, .016)], .008), .0035, 8))
    for x in (-L/2-.012, L/2+.012): c.add("wood_dark", box(.02, .05, D0+.05, .004).moved(T(x, .94, -D0/2)))
    c.add("wood_dark", box(L+.04, .03, .015, .004).moved(T(0, .94, .02))); put(c, m); solid((1.52, .5, zc), (.88, 1.0, L))
    cm = m @ T(0, .9345, -D0/2+.01) @ R("x", -90); w, h = 1.02, .728
    ch = Part(); ch.add("dials", quad(w, h, uv["chart"], 0, 26, 18, lambda x, y: .0005+.010*np.clip(np.abs(x/(w/2))-.86, 0, 1)**1.5*6+.0012*np.sin(x*9+y*5))); node("Ctl_chart_table", cm, None, ch, control_id="chart_table", title="Chart table", kind="surface", axis=[0, 0, 1], min_deg=0.0, max_deg=0.0, area=[0, 0, .02, 1.05, .75, .10])
    t = Part()    # parallel rule, dividers, pencil, protractor, rubber, mug, log
    for y in (-.02, .035): t.add("wood_dark", box(.38, .036, .006, .001).moved(T(-.1, y, .006) @ R("z", 0)))
    for x in (-.2, 0): t.add("brass", box(.012, .075, .002).moved(T(x, .008, .010) @ R("z", 18)))
    t2 = Part(); t2.put(t, T(.02, -.03, .002) @ R("z", 24)); a = T(.27, .08, .006) @ R("z", -50)
    for s in (-1, 1): t2.add("brass", sweep([(0, .07, 0), (s*.018, 0, 0)], .0035, 8), a); t2.add("bright", sweep([(s*.018, 0, 0), (s*.030, -.055, 0)], .0018, 6), a)
    t2.add("brass", cyl(.008, .008, 14).moved(T(0, .07, -.004)), a); t2.add("orange_wood", sweep([(-.30, -.22, .005), (-.15, -.27, .005)], .0036, 6)); t2.add("paper", quad(.2, .15, z=.004).moved(T(-.38, .24, 0) @ R("z", 12))); t2.add("dials", quad(.25, .19, uv["n_log"], .0055).moved(T(.38, .20, 0) @ R("z", -9))); t2.put(mug(), T(-.44, -.22, .001)); t2.put(book(.15, .21, .03, "book_blue"), T(-.42, .22, .004) @ R("z", 100)); put(t2, cm)
    # Gooseneck chart lamp
    lp = Part(); lp.add("brass", lathe([(0, 0), (.045, 0), (.045, .012), (.014, .02), (.014, .04)], 26, .001).moved(R("x", -90))); neck = fillet([(0, .02, 0), (0, .36, 0), (0, .46, .12), (0, .42, .24)], .10, 8); lp.add("brass", sweep(neck, .0075, 10)); sh = frame((0, .425, .24), (0, -.93, .36), (0, 0, 1)); lp.add("green_enamel", lathe([(.018, -.03), (.022, -.028), (.03, .0), (.075, .055), (.077, .055), (.077, .058), (.030, .004), (.018, -.026)], 30, .0005).moved(sh)); lp.add("enamel", lathe([(.073, .055), (.028, .001)], 30, 0).moved(sh)); lm = m @ T(.40, .932, -D0+.10) @ R("y", -28); put(lp, lm)
    g = Part(); g.add("lamp_white", lathe([(.012, -.01), (.018, .015), (.022, .032), (.012, .048), (0, .051)], 18, 0)); node("Lamp_white_table", lm @ sh, None, g, lamp="chart", energy=1.0, range=1.7, shadow=1, offset=.05, spot=66)
    # board with notices and bookshelf above
    nb = frame((1.88, 1.42, zc+.10), (-1, -.25, 0)); p = Part(); p.add("wood_dark", box(.62, .50, .02, .004)); p.add("cloth", box(.57, .45, .004).moved(T(0, 0, .011))); put(p, nb); put(Part().add("dials", quad(.20, .266, uv["n_watch"], .016, 6, 8, lambda x, y: .015+.018*np.clip(-y/.133, 0, 1)**2)), nb @ T(-.15, .04, 0) @ R("z", 2)); put(Part().add("dials", quad(.19, .218, uv["n_rec"], .016, 6, 8, lambda x, y: .015+.012*np.clip(-y/.11, 0, 1)**2)), nb @ T(.12, .06, 0) @ R("z", -3))
    for x, y in ((-.15, .165), (.12, .16)): put(Part().add("brass", dome(.006, .004, 10, 3)), nb @ T(x, y, .016))
    sm = frame((1.72, 1.03, -1.33), (-1, 0, 0)); s = Part(); s.add("wood_dark", box(.34, .02, .2, .003)); s.add("brass", sweep([(-.17, .06, .09), (.17, .06, .09)], .004, 8)); put(s, sm)
    x = -.15
    for i, (t0, h, mat) in enumerate(((.035, .23, "book_blue"), (.028, .21, "book_red"), (.045, .24, "book_navy"), (.022, .20, "book_red"), (.038, .235, "book_green"))): put(book(.15, h, t0, mat), sm @ T(x+t0, .01+h/2, 0) @ R("y", -90) @ T(0, 0, 0)); x += t0+.002
    hb = frame((1.03, 1.0, -.30), (-1, 0, 0)); hk = book(.17, .24, .022, "book_red"); hk.add("dials", quad(.11, .035, uv["p_maker"]).moved(T(0, .04, .0232))); control("handbook", "Handbook", cm @ T(.41, -.20, .002) @ R("z", 8), hk, ((0, 0, .02), (.20, .27, .06)), 0, 0, kind="surface")
    put(plate(uv["p_whisper"], .34, .05), frame((1.82, 1.76, zc+.1), (-1, -.5, 0))); put(switch_box(.14, .18, .08), frame((1.95, 1.18, -.30), (-1, -.1, 0)))


def tank_dials():
    z = 2.24; m = frame((1.60, 0, z), (-1, 0, 0)); p = Part(); p.add("steel", box(.62, 1.62, .03, .004).moved(T(0, 1.02, -.02))); p.add("steel", box(.62, .2, .3, .004).moved(T(0, .1, -.17))); put(p, m); solid((1.82, 1, z), (.5, 2, .66))
    for y, u, path, hi in ((1.50, "battery", "systems.battery", 1), (.90, "ballast", "systems.main_ballast", 1)):
        g, zz = gauge(.50, uv[u], "black", "black", bolts_n=12, depth=.10); put(g, m @ T(0, y, 0)); pointer(path, m @ T(0, y, zz), .185, 135, -135, 0, hi, "needle_dark", z=.010)
        put(pipe([(.27, y-.1, .02), (.27, y+.18, .02)], .009, "copper"), m)
    lp, lg = dial_lamp(.14); lm = m @ T(0, 1.78, .20); put(lp, lm); node("Lamp_dial_tanks", lm, None, lg, lamp="dial", energy=.34, range=1.2, shadow=0, offset=0, spot=62)
    put(valve(.12, wheel="brass", stem=.07), m @ T(.0, 1.20, .05))


def hydrophone():
    zc = 3.42; m = frame((1.42, 0, zc), (-1, 0, 0)); L = 1.46; p = Part(); p.add("wood", box(L, .035, .62, .005).moved(T(0, .74, -.25))); p.add("wood_dark", box(L, .70, .03, .004).moved(T(0, .36, -.42)))
    for x in (-L/2+.03, L/2-.03): p.add("wood_dark", box(.04, .72, .56, .004).moved(T(x, .36, -.25)))
    put(p, m); solid((1.72, .5, zc), (.70, 1.0, L)); solid((1.92, 1.2, zc), (.4, 1.6, L))
    # receiver set: a black crackle cabinet with dials and knobs
    c = Part(); c.add("black", box(.60, .56, .26, .006, .01).moved(T(0, .28, -.13))); c.add("black", box(.57, .53, .01, .002).moved(T(0, .28, .004))); c.add("bright", screw_corners(.53, .49, .009, .006), T(0, .28, 0))
    for s in (-1, 1): c.add("bright", sweep(fillet([(s*.27, .16, .008), (s*.27, .16, .045), (s*.27, .40, .045), (s*.27, .40, .008)], .012), .006, 8))
    for i, (x, y, r) in enumerate(((-.17, .13, .02), (-.08, .13, .02), (.01, .13, .028), (.12, .13, .02), (.19, .13, .014), (-.17, .06, .014), (-.10, .06, .014))): c.put(knob(r), T(x, y, .009) @ R("z", rnd.random()*200-100))
    for i in range(3): c.add("lens_red" if i else "lens_green", dome(.008, .007, 12, 4, .010).moved(T(.03+i*.04, .06, 0)))
    s = m @ T(.36, .758, -.22); put(c, s)
    for x, d, u, path in ((-.14, .17, "noise", "noise.level"), (.13, .17, "small3", "hydrophone.strength")):
        g, z = gauge(d, uv[u], "black", depth=.03); q = s @ T(x, .36, .006); put(g, q); pointer(path, q @ T(0, 0, z), .06, 135, -135, 0, 1)
    # bearing pedestal with training wheel
    b = Part(); b.add("cream", box(.40, .62, .20, .008, .03).moved(T(0, .31, -.10))); bm = m @ T(-.32, .758, -.16); put(b, bm)
    g, z = gauge(.32, uv["bearing"], "brass", "cream", bolts_n=8, depth=.05); q = bm @ T(0, .43, 0); put(g, q); pointer("hydrophone.bearing_deg", q @ T(0, 0, z), .12, 0, -360, 0, 360, "needle_red")
    put(Part().add("steel", cyl(.018, .08, 16)), bm @ T(0, .13, 0)); hw = handwheel(.24, 5, "black", "brass"); hw.add("wood_dark", lathe([(0, 0), (.011, 0), (.014, .03), (.011, .06), (0, .062)], 14, 0).moved(T(.10, 0, .045))); control("hydrophone_train", "Hydrophone bearing", bm @ T(0, .13, .07), hw, ((0, 0, .04), (.28, .28, .12)), 0, -720, kind="wheel"); put(plate(uv["p_hyd"], .18, .034), bm @ T(0, .242, .001))
    sw = Part(); sw.add("black", box(.08, .12, .05, .005, .01).moved(T(0, 0, .025))); w0 = bm @ T(.27 if False else -.27, .20, -.02); put(sw, w0); tg = Part(); tg.add("bright", lathe([(.007, 0), (.004, .01), (.0065, .035), (0, .038)], 12, 0)); control("hydrophone_sweep", "Automatic sweep", w0 @ T(0, .01, .05), tg, ((0, 0, .02), (.09, .13, .08)), -24, 24, axis=(1, 0, 0), kind="switch"); put(plate(uv["p_sweep"], .075, .036), w0 @ T(0, -.036, .0505))
    # headphones, pad, pencil, mug
    hp = Part(); a = np.radians(np.arange(0, 181, 12)); hp.add("bright", sweep([(.085*math.cos(t), .09*math.sin(t), 0) for t in a], .0035, 8))
    for q in (-1, 1): hp.add("black", lathe([(0, -.014), (.034, -.014), (.036, .0), (.034, .016), (.012, .018)], 24, .002).moved(T(q*.085, -.012, 0) @ R("y", -90*q)))
    put(hp, m @ T(.02, .79, .0) @ R("x", -78) @ R("z", 20)); put(cable_run([[(.09, .765, .02), (.16, .762, .05), (.22, .762, -.02), (.30, .775, -.12), (.33, .80, -.21)]], .0035), m); put(Part().add("dials", quad(.15, .20, uv["n_rec"]).moved(R("x", -90))), m @ T(.30, .7595, -.02) @ R("y", 8)); put(mug(), m @ T(.60, .758, -.05) @ R("x", -90)); put(Part().add("orange_wood", sweep([(.24, .764, .02), (.36, .764, .04)], .0036, 6)), m)
    put(seat(False, .36, .34, .44), T(.86, 0, zc-.02) @ R("y", 90)); solid((.86, .24, zc-.02), (.34, .48, .36)); put(junction_box(.22, .16, .09, "cream", (3, 0)), frame((1.86, 1.62, zc-.4), (-1, -.4, 0)))
    for i in range(5): put(pipe([(1.98, .8, zc-.6+i*.05), (1.90, 1.4, zc-.6+i*.05), (1.70, 1.78, zc-.6+i*.05)], .007, "cream"))


# ---------- port, aft ----------
def fruit_machine():
    zc = 2.98; m = frame((-1.38, 0, zc), (1, 0, 0)); c = Part(); W = .78            # local +X runs forward
    c.add("black", box(W, .72, .44, .006, .01).moved(T(0, .36, -.24))); c.add("grey", box(W, .86, .36, .010, .02).moved(T(0, 1.15, -.20))); c.add("grey", box(W-.06, .80, .010, .003, .01).moved(T(0, 1.15, -.016))); c.add("bright", screw_corners(W-.10, .75, -.010, .006), T(0, 1.15, 0)); put(c, m); solid((-1.62, 1, zc), (.52, 2, W))
    for x, y, d, u, path, a0, a1, lo, hi in ((-.23, 1.40, .20, "range", "solution.inputs.range_m", 135, -135, 0, 6000*.9144), (.0, 1.40, .20, "tcourse", "solution.inputs.course_deg", 0, -360, 0, 360), (.23, 1.40, .20, "tspeed", "solution.inputs.speed_kn", 135, -135, 0, 30), (-.13, 1.03, .27, "angle", "solution.director_angle_deg", 120, -120, -60, 60)):
        g, z = gauge(d, uv[u], "brass", bolts_n=6, depth=.035); q = m @ T(x, y, -.012); put(g, q); pointer(path, q @ T(0, 0, z), d*.37, a0, a1, lo, hi, "needle" if u != "angle" else "needle_dark")
    for x, cid, t, a in ((-.23, "solution_range", "Target range", 135), (0, "solution_course", "Target course", 180), (.23, "solution_speed", "Target speed", 135)): control(cid, t, m @ T(x, 1.235, -.011), knob(.026), ((0, 0, .02), (.09, .09, .07)), a, -a, kind="knob")
    cr = Part(); cr.add("brass", lathe([(0, 0), (.022, 0), (.022, .02), (0, .022)], 20, .001)); cr.add("bright", extrude([(-.009, 0), (.009, 0), (.007, .085), (-.007, .085)], .008, .0015).moved(T(0, 0, .012))); cr.add("wood_dark", lathe([(.007, 0), (.013, .012), (.014, .045), (0, .052)], 16, 0).moved(T(0, .078, .018))); put(Part().add("black", lathe([(0, 0), (.05, 0), (.05, .014), (.03, .02)], 28, .002)), m @ T(.20, 1.02, -.012)); control("solve", "Work out the shot", m @ T(.20, 1.02, .006), cr, ((0, 0, .03), (.20, .20, .10)), 0, -360, kind="crank"); put(plate(uv["p_solve"], .09, .034), m @ T(.20, .935, -.011))
    sw = Part(); sw.add("black", box(.07, .09, .02, .003, .01).moved(T(0, 0, .01))); q = m @ T(.32, 1.10, -.012); put(sw, q); tg = Part(); tg.add("bright", lathe([(.007, 0), (.004, .01), (.0065, .035), (0, .038)], 12, 0)); control("solution_plot", "Take values from the plot", q @ T(0, .012, .02), tg, ((0, 0, .02), (.09, .10, .08)), -24, 24, axis=(1, 0, 0), kind="switch"); put(plate(uv["p_plot"], .066, .030), q @ T(0, -.026, .0205)); put(plate(uv["p_director"], .26, .042), m @ T(0, .80, -.011))
    lp, lg = dial_lamp(.20); lm = m @ T(0, 1.60, .09); put(lp, lm); node("Lamp_dial_fruit", lm, None, lg, lamp="dial", energy=.36, range=1.1, shadow=0, offset=0, spot=64)


def torpedo_panel():
    zc = 3.98; m = frame((-1.38, 0, zc), (1, 0, 0)); W = 1.08; c = Part(); c.add("black", box(W, .60, .40, .006).moved(T(0, .30, -.22))); c.add("cream", box(W, .95, .10, .006, .015).moved(T(0, 1.13, -.07))); c.add("bright", screw_corners(W-.07, .88, -.020, .007), T(0, 1.13, 0)); put(c, m); solid((-1.62, 1, zc), (.52, 2, W)); y = 1.32
    put(Part().add("steel", box(.96, .26, .016, .004).moved(T(0, y+.03, -.012))), m); put(plate(uv["p_tubes"], .34, .046), m @ T(-.12, 1.52, -.018))
    for i in range(7):
        x = -.42+i*.14; s = Part(); s.add("dark", box(.016, .15, .003).moved(T(0, 0, .003))); s.add("brass", torus(.012, .0025, 16, 6).moved(T(0, .115, .002))); s.add("lens_red", dome(.0095, .007, 14, 4).moved(T(0, .115, .001))); q = m @ T(x, y, -.004); put(s, q)
        cid, t = (f"tube_{i+1}", f"Tube {i+1} bow cap") if i < 6 else ("tubes_external", "External tubes"); control(cid, t, q @ T(0, 0, -.004) @ R("y", 90) @ R("z", 90), lever(.13, "black" if i < 6 else "green_paint", .011), ((0, .06, 0), (.20, .18, .125)), -36, 36)
        put(plate(uv[f"p_t{i+1}"] if i < 6 else uv["p_ext"], .034 if i < 6 else .11, .034), q @ T(0, -.115, -.008))
    for x, u, cid, t, lo in ((-.40, "tdepth", "torpedo_depth", "Torpedo running depth", 109.3), (-.20, "salvo", "salvo_size", "Torpedoes in the salvo", 135)): put(Part().add("dials", disc(.062, .004, 40, uv[u])).add("brass", ring(.060, .070, .012, 36)), m @ T(x, .98, -.020)); control(cid, t, m @ T(x, .98, -.014), knob(.020), ((0, 0, .02), (.13, .13, .07)), lo, -135, kind="knob")
    for x, cid, t, col, u, sl in ((.06, "fire", "Fire on the angle", "brass", "p_fire", -.012), (.33, "fire_now", "Fire now", "red", "p_firenow", -.012)):
        h = Part(); h.add("black", lathe([(0, 0), (.055, 0), (.055, .02), (.040, .028), (.040, .04)], 32, .002)); h.add("steel", bolts(4, .048, .004, .004, .02)); q = m @ T(x, .985, -.020); put(h, q); k = Part(); k.add(col, lathe([(0, 0), (.030, 0), (.030, .016), (.024, .024), (0, .027)], 28, .001)); control(cid, t, q @ T(0, 0, .032), k, ((0, 0, .02), (.13, .13, .10)), slide=sl, kind="button"); put(plate(uv[u], .13, .036), m @ T(x, .88, -.020))
        if cid == "fire_now":
            g = Part(); g.add("bright", sweep(fillet([(-.055, .05, .0), (-.055, .05, .075), (.055, .05, .075), (.055, .05, 0)], .012), .004, 8)); g.add("bright", sweep(fillet([(-.055, -.05, .0), (-.055, -.05, .075), (.055, -.05, .075), (.055, -.05, 0)], .012), .004, 8)); put(g, q)
    put(voice_pipe([(-1.75, 2.02, zc-.44), (-1.55, 1.75, zc-.44), (-1.30, 1.66, zc-.44)], .018, .05)); put(plate(uv["p_vp2"], .09, .036), m @ T(.44, 1.58, -.018))
    for i in range(6): put(pipe([(-1.44, 1.60, zc-.42+i*.14), (-1.46, 1.72, zc-.42+i*.14), (-1.66, 1.86, zc-.42+i*.14)], .009, "cable"))


def after_end():
    b = Z1-.10; m = T(0, 0, b) @ R("y", 180)                 # faces the bow: local +X runs to port
    dm = m @ T(-1.06, 1.42, .0); p = Part(); p.add("wood_dark", box(.98, .62, .03, .005)); put(p, dm); q = Part(); q.add("dials", quad(.93, .55, uv["n_damage"], .0165)); node("Ctl_damage_board", dm, None, q, control_id="damage_board", title="Pumping and flooding board", kind="surface", axis=[0, 0, 1], min_deg=0.0, max_deg=0.0, area=[0, 0, .03, .98, .62, .08])
    f = m @ T(.88, 1.30, 0); c = Part(); c.add("cream", box(.62, .72, .05, .006, .02)); c.add("bright", screw_corners(.56, .66, .025, .007)); put(c, f); g, z = gauge(.24, uv["small4"], "brass", bolts_n=6); 
    d = Part(); d.add("black", lathe([(0, 0), (.09, 0), (.09, .02), (.075, .03), (0, .03)], 36, .002)); put(d, f @ T(-.14, .12, .025)); h = Part(); h.add("brass", extrude([(-.014, -.035), (.014, -.035), (.008, .11), (-.008, .11)], .013, .002)); h.add("wood_dark", lathe([(.006, 0), (.014, .01), (.015, .04), (0, .05)], 16, 0).moved(T(0, .095, .010))); control("propulsion", "Main motors", f @ T(-.14, .12, .058), h, ((0, 0, .03), (.22, .24, .10)), 50, -50); put(plate(uv["p_prop"], .20, .05), f @ T(-.14, -.03, .026))
    g, z = gauge(.18, uv["small4"], "brass"); put(g, f @ T(.14, .14, .025)); put(needle(.062), f @ T(.14, .14, .025+z) @ R("z", 20)); g, z = gauge(.13, uv["small3"], "brass"); put(g, f @ T(.14, -.06, .025)); put(needle(.045), f @ T(.14, -.06, .025+z) @ R("z", 80))
    s = Part(); s.add("black", box(.12, .16, .05, .006, .012).moved(T(0, 0, .025))); w = f @ T(-.14, -.22, .025); put(s, w); control("silent_running", "Silent routine", w @ T(0, .01, .045) @ R("y", 90) @ R("z", 90), lever(.10, "red", .010), ((0, .04, 0), (.18, .16, .13)), -40, 40, kind="switch"); put(plate(uv["p_silent"], .15, .034), w @ T(0, -.10, .001))
    w = f @ T(.14, -.22, .025); put(s, w); control("lighting", "Lighting, white or red", w @ T(0, .01, .045) @ R("y", 90) @ R("z", 90), lever(.10, "black", .010), ((0, .04, 0), (.18, .16, .13)), -40, 40, kind="switch"); put(plate(uv["p_light"], .15, .034), w @ T(0, -.10, .001))
    bar = Part(); bar.add("cream", box(1.0, .20, .03, .004)); put(bar, m @ T(-1.06, .98, 0)); put(pipe([(-1.52, 1.03, .05), (-.60, 1.03, .05)], .016), m)
    for i, (cid, t) in enumerate((("tube_space", "Tube space"), ("torpedo_stowage", "Torpedo stowage"), ("accommodation", "Accommodation"), ("control_room", "Control room"), ("engine_room", "Engine room"), ("motor_room", "Motor room"), ("after_ends", "After ends"))):
        q = m @ T(-1.48+i*.14, 1.03, .015); b2 = Part(); b2.add("brass", lathe([(.022, 0), (.026, .02), (.026, .05), (.014, .06), (.014, .07)], 14, .001)); put(b2, q); control("pump_"+cid, t+" bilge pump", q @ T(0, 0, .07), handwheel(.085, 5, "steel", "brass"), ((0, 0, .015), (.12, .12, .08)), 0, -270, kind="valve"); put(plate(uv["p_b%d" % i], .10, .026), m @ T(-1.48+i*.14, .925, .016))
    put(plate(uv["p_f98"], .09, .065), m @ T(0, 1.97, -.01)); 
    lk = Part(); lk.add("grey", box(.98, .62, .34, .006)); [lk.add("grey", box(.46, .55, .012, .004).moved(T(s*.24, 0, .175))) for s in (-1, 1)]; [lk.add("brass", torus(.018, .003, 16, 6).moved(T(s*.06, .12, .186))) for s in (-1, 1)]; put(lk, m @ T(-1.06, .33, .17)); solid((1.06, .33, Z1-.24), (.98, .66, .36))
    for x, y, w, h, d, mat, g in ((-.70, 1.88, .2, .16, .09, "cream", (3, 0)), (-1.02, 1.86, .26, .14, .09, "cream", (4, 1)), (.62, 1.84, .18, .2, .09, "cream", (3, 0)), (.92, 1.80, .24, .16, .09, "black", (3, 1)), (.88, .62, .3, .36, .12, "cream", (0, 4)), (1.28, .8, .2, .26, .1, "steel", (2, 2))): put(junction_box(w, h, d, mat, g), m @ T(x, y, .02))
    put(cable_run([[(.62+i*.05, 1.72, .06), (.62+i*.05, 1.66, .02), (.80+i*.05, 1.64, .02), (.80+i*.05, 1.55, .04)] for i in range(3)]+[[(.78+i*.06, .82, .08), (.78+i*.06, .94, .03)] for i in range(4)], .006), m)
    for i, x in enumerate((1.52, 1.60, 1.70, -1.70, -1.80)): put(pipe([(x, .1, .06), (x, 1.2, .06), (x*.93, 1.62, .06), (x*.80, 1.90, .06)], (.02, .012, .026, .024, .014)[i], ("cream", "copper", "cream", "cream", "red_paint")[i]), m)
    fx = Part(); fx.add("red_paint", lathe([(0, 0), (.055, 0), (.06, .01), (.06, .36), (.045, .42), (.02, .44), (.02, .48)], 26, .003).moved(R("x", -90))); fx.add("steel", torus(.062, .005, 24, 6).moved(T(0, .25, 0) @ R("x", 90))); put(fx, T(.52, .02, Z1-.17))


def scopes():
    for z, name, cid, title, tube, sr in ((0, "search", "periscope", "Search periscope hoist", .098, True), (2.3, "attack", "periscope_attack", "Attack periscope hoist", .080, False)):
        ho, tu, gl, gr = periscope(tube, sr); H = node(f"Scope_{name}", T(0, 1.55, z), None, ho, scope=name, hoist_travel_m=2.0); suf = "" if sr else "_attack"
        t = node(f"Scope_{name}_turn", I4, H, tu, scope_part="turn")
        control("periscope_train"+suf, title.replace(" hoist", ""), I4, None, ((0, 0, .06), (.50, .40, .40)), 0, 0, axis=(0, 1, 0), parent=t, kind="scope")
        for s, g in ((-1, gl), (1, gr)): node(f"Scope_{name}_grip_{'l' if s < 0 else 'r'}", T(s*(tube*1.25+.09), -.02, 0), t, g, fold_axis=[0, 0, 1], fold_deg=88.0*s)
        node(f"Eyepiece_{name}", T(0, 0, tube*1.42+.20), t, None, marker="eyepiece"); k = Part(); k.add("red", lathe([(0, 0), (.012, 0), (.012, .008), (0, .010)], 16, .001)); control("periscope_mark"+suf, "Mark the target", T(-tube*.62, -.07, tube*1.42+.095), k, ((0, 0, .01), (.05, .05, .05)), slide=-.004, parent=t, kind="button")
        # crown gland the tube passes through, and hoist guide
        c = Part(); c.add("gloss", lathe([(tube+.003, 2.10), (.20, 2.10), (.21, 2.12), (.21, 2.18), (.25, 2.19), (.25, 2.24), (.17, 2.26), (.17, 2.46)], 44, .003).moved(R("x", -90))); c.add("steel", bolts(12, .23, .011, .010, -2.19), R("x", 90)); c.add("brass", torus(.150, .006, 40, 6).moved(T(0, 2.10, 0) @ R("x", 90)))
        for s in (-1, 1): c.add("gloss", torus(.075, .016, 28, 8).moved(T(s*.31, 2.18, 0))); c.add("gloss", box(.03, .20, .09, .004).moved(T(s*.31, 2.24, 0)))
        put(c, T(0, 0, z))
        # hoist control: a lever box hung from the deckhead to starboard
        b = Part(); b.add("black", box(.13, .13, .10, .006, .012)); b.add("steel", sweep([(0, .06, 0), (0, .36, 0)], .012, 10)); b.add("dark", box(.016, .10, .003).moved(T(0, 0, .051))); hm = T(.46, 1.90, z-.34) @ R("y", -28) @ R("x", 14); put(b, hm); control(cid, title, hm @ T(0, 0, .045) @ R("y", 90) @ R("z", 90), lever(.15, "red" if sr else "black", .012), ((0, .05, 0), (.22, .26, .16)), -55, 55); put(plate(uv["p_"+name], .125, .042), hm @ T(0, -.088, .049))


def dressing():
    # coats and curtain in the passage, stowage and small things
    put(coat(1), T(.11, 1.74, -2.0) @ R("y", 90)); put(coat(2, "cloth_oil", 1.15), T(.11, 1.76, -2.5) @ R("y", 90)); put(coat(3, "cloth"), T(.69, 1.72, -2.9) @ R("y", -90)); cu = Part(); cu.put(cloth(.34, 1.85, 4, .03, "cloth_green", 5, .05)); put(cu, T(.60, 1.98, -3.7)); put(Part().add("brass", sweep([(.03, 2.0, -3.7), (.75, 2.0, -3.7)], .008, 8)))
    cu = Part(); cu.put(cloth(.42, 1.86, 5, .035, "cloth_green", 7, .05)); put(cu, T(-.14, 1.96, 4.82)); put(Part().add("brass", sweep([(-.36, 1.97, 4.82), (.36, 1.97, 4.82)], .008, 8)))
    # kitbag and cable coil against the lockers
    for i in range(5): put(Part().add("rope", torus(.12-.004*i, .010, 32, 8).moved(R("x", 90))), T(-1.52, .02+i*.019, -1.0))
    b = Part(); b.add("cloth", lathe([(0, 0), (.15, .005), (.17, .06), (.165, .30), (.13, .42), (.05, .47), (.07, .52), (0, .53)], 24, .01).moved(R("x", -90))); b.add("rope", torus(.052, .007, 20, 6).moved(T(0, .47, 0) @ R("x", 90))); put(b, T(-1.35, 0, -1.20) @ R("z", 7)); solid((-1.45, .3, -1.1), (.5, .6, .6)); put(mug(), T(-1.52, .465, 1.16) @ R("x", -90)); 
    for z in (-.95, -.45): put(junction_box(.2, .3, .1, "cream", (2, 1)), hull(-1, 1.15, z, .22)); put(plate(uv["p_hv"], .12, .05), hull(-1, 1.15, z, .325))
    for i in range(6): z = -1.25+i*.17; put(pipe([(-2.05, .1, z), (-1.98, .9, z), (-1.75, 1.45, z), (-1.35, 1.82, z)], .011 if i % 2 else .018, "cream" if i != 3 else "red_paint"))
    lk = Part(); lk.add("grey", box(.95, .85, .4, .006)); [lk.add("grey", box(.44, .77, .012, .004).moved(T(s*.235, 0, .205))) for s in (-1, 1)]; [lk.add("bright", box(.012, .06, .018, .002).moved(T(s*.05, .05, .215))) for s in (-1, 1)]; put(lk, frame((-1.88, .43, -.72), (1, 0, 0))); solid((-1.9, .7, -.8), (.6, 1.6, 1.4))
    for i in range(3): put(Part().add("bright", lathe([(0, 0), (.05, 0), (.05, .13), (.046, .135), (0, .13)], 24, .002).moved(R("x", -90))), T(-1.85, .86, -1.02+i*.12))


def fill():
    """Boxes, conduit and pipe that cover the plating, as they do in every photograph."""
    b = Z0+.05
    for i, x in enumerate((-1.98, -1.90, -1.83, -1.77, -1.72)): r = (.022, .012, .018, .009, .014)[i]; put(pipe([(x, .05, b+.05), (x, 1.05-.05*i, b+.05), (x+.18, 1.35, b+.05), (x+.20, 1.60, b+.06)], r, ("cream", "copper", "cream", "red_paint", "cream")[i])); put(clip(r), frame((x, .6, b+.05), (0, 1, 0), (0, 0, 1)))
    for x, y, w, h, d, mat, g in ((-.16, 1.90, .16, .14, .08, "black", (2, 0)), (-.86, 1.86, .22, .18, .10, "cream", (4, 0)), (-1.17, 1.88, .16, .16, .08, "cream", (3, 1)), (-1.02, .68, .20, .24, .09, "cream", (1, 3)), (-1.33, .70, .26, .30, .10, "steel", (0, 4)), (-.15, .82, .12, .20, .07, "black", (1, 2)), (.98, 1.72, .22, .18, .10, "cream", (3, 0)), (1.28, 1.60, .18, .26, .09, "cream", (3, 0)), (.90, 1.36, .10, .16, .06, "black", (2, 1))): put(junction_box(w, h, d, mat, g), T(x, y, b+.06))
    for x, d, u in ((-1.38, .11, "small4"), (-1.24, .11, "small5"), (.90, .13, "small1")): g, z = gauge(d, uv[u], "brass"); y = 1.36 if x < 0 else 1.56; put(g, T(x, y, b+.055)); put(needle(d*.36), T(x, y, b+.055+z) @ R("z", 70+90*x))
    runs = [[(-1.10, .80, b+.10), (-1.10, .93, b+.08), (-1.13, 1.0, b+.07)], [(-1.42, .85, b+.10), (-1.46, 1.0, b+.08), (-1.46, 1.30, b+.07)], [(-.86, 1.77, b+.11), (-.86, 1.70, b+.09), (-.79, 1.66, b+.08), (-.79, .2, b+.07)], [(-.81, 1.77, b+.11), (-.81, 1.68, b+.09), (-.77, 1.64, b+.08), (-.77, .2, b+.07)], [(-.16, 1.83, b+.10), (-.16, 1.72, b+.08), (-.05, 1.62, b+.08), (-.05, .1, b+.07)], [(-.12, 1.83, b+.10), (-.12, 1.74, b+.08), (-.025, 1.62, b+.08), (-.025, .1, b+.07)], [(.93, 1.63, b+.10), (.93, 1.50, b+.08), (.82, 1.42, b+.08), (.82, .1, b+.07)], [(1.0, 1.63, b+.10), (1.0, 1.02, b+.08)], [(1.26, 1.47, b+.10), (1.26, 1.02, b+.08)], [(1.32, 1.47, b+.10), (1.36, 1.02, b+.08)]]
    put(cable_run(runs, .0065)); put(cable_run([[(x+.02, y, z+.012) for x, y, z in q] for q in runs[:7]], .005, "cream"))
    lp = Part()      # wandering lead, looped as in A10904
    lp.add("rubber", sweep(fillet([(-1.02, 1.80, -1.05), (-1.0, 1.50, -1.02), (-.95, 1.22, -1.0), (-.84, 1.16, -1.02), (-.74, 1.26, -1.08), (-.72, 1.55, -1.2), (-.72, 1.76, b+.13)], .10, 8), .0055, 8)); put(lp)
    # hull sides between and behind the stations
    for side, z0, z1, ys in ((-1, 2.50, 4.5, (1.72, 1.80)), (1, 2.70, 4.5, (1.52, 1.60, 1.68)), (1, -1.5, -.2, (1.10, 1.17, 1.24)), (-1, -1.5, -.1, (1.40, 1.48, 1.56))):
        for i, y in enumerate(ys): x = side*(math.sqrt(HR**2-y*y)-.19); r = (.014, .022, .011)[i % 3]; put(pipe([(x, y, z0), (x, y, z1)], r, ("cream", "cream", "copper")[i % 3])); [put(clip(r), frame((x, y, z), (0, 0, 1), (side*-.7, -.7, 0))) for z in np.arange(z0+.2, z1, .52)]; put(union(r), frame((x, y, z0+.8), (0, 0, 1)))
    for side, y, z, w, h, d, mat, g in ((1, 1.28, 2.78, .2, .26, .1, "cream", (2, 2)), (1, 1.40, 4.18, .24, .2, .1, "cream", (3, 1)), (1, 1.12, 4.30, .18, .24, .1, "black", (2, 1)), (-1, 1.42, -.15, .2, .2, .1, "cream", (3, 1)), (-1, 1.28, 2.52, .14, .22, .09, "black", (2, 0)), (1, 1.52, -.05, .16, .2, .08, "black", (2, 1))): m = hull(side, y, z, .20); put(junction_box(w, h, d, mat, g), m); put(cable_run([[(w*(k/3-.33)*.8, h/2+.02, d*.4), (w*(k/3-.33)*.8, h/2+.12, .02), (w*(k/3-.33)*.8, h/2+.30, -.05)] for k in range(3)], .0055, "cream"), m)
    # bilge and trim manifold low on the port quarter
    for i in range(4): put(valve(.13, wheel="steel" if i % 2 else "black", stem=.07), frame((-1.50, .62, -1.30+i*.0+.0, ), (1, .3, 0))) if False else None


def outer():
    solid((2.1, 1.0, .5), (.35, 2.2, 12)); solid((-2.1, 1.0, .5), (.35, 2.2, 12))
    for name, x, z, look, eye in (("helm", -.42, -.62, (0, -1), 1.15), ("planes", -.70, 1.20, (-1, 0), 1.35), ("ballast", 1.02, 1.05, (1, 0), 1.62), ("hydrophone", .86, 3.40, (1, 0), 1.15), ("periscope", 0, .62, (0, -1), 1.62), ("fruit_machine", -.82, 2.98, (-1, 0), 1.62), ("chart", .72, -.82, (1, 0), 1.62), ("torpedo", -.80, 3.98, (-1, 0), 1.62)):
        node("Stn_"+name, frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="station", eye_height=eye)
    for i, (x, z, yaw) in enumerate(((.45, 3.0, 0), (.12, 3.75, 0), (.85, 2.45, 20))): node(f"Spawn_{i+1}", T(x, 0, z) @ R("y", yaw), None, None, marker="spawn")
    for i, (x, z, look, pose) in enumerate(((-.42, -.66, (0, -1), "sit"), (-.62, .55, (-1, 0), "sit"), (-.62, 1.85, (-1, 0), "sit"), (1.08, .45, (1, 0), "stand"), (.86, 3.40, (1, 0), "sit"), (-.88, 4.05, (-1, 0), "stand"))): node(f"Crew_{i+1}", frame((x, 0, z), (-look[0], 0, -look[1])), None, None, marker="crew", pose=pose)


shell(); deck(); trunk(); bulkhead(Z0, 1, (-1.95, -1.05, 1.0, 1.55), (.05, .75, 1.88), "f69"); bulkhead(Z1, -1, (-1.6, -.55, .55, 1.6), (-.34, .34, 1.88), "f98"); passage(Z0, ZF+.02, .05, .75, None, "p_f69"); passage(Z1, ZA-.3, -.34, .34, None, "p_f98")
longs(); crown(); lamps(); helm(); planes(); blowing_panel(); chart_table(); tank_dials(); hydrophone(); fruit_machine(); torpedo_panel(); after_end(); scopes(); dressing(); fill(); outer()
for i, (c, s, y) in enumerate(SOLID): node(f"Solid_{i}", T(*c) @ R("y", y), None, None, solid=list(s))
tris = {}
for n in nodes:
    for m, g in n.part.items: tris[m] = tris.get(m, 0)+len(g.f)
print("triangles", sum(tris.values()), dict(sorted(tris.items(), key=lambda q: -q[1])[:8]), "nodes", len(nodes))
ao = bake_ao(nodes, 24 if FAST else 64); write_glb(os.path.join(HERE, "../control_room_mesh.glb"), nodes+shadow_nodes(nodes), ao); print("written", os.path.getsize(os.path.join(HERE, "../control_room_mesh.glb"))//1048576, "MB")
