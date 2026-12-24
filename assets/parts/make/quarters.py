"""The walls people live between: the officers' end of a boat, after photographs A10912 of HMS Tribune's wardroom (dark panelling to elbow
height, white paint above it, a lattice rack for letters under the gauges, books and coats everywhere), and a mess deck's notice wall.
Each is laid on a wall whose frame m has x along it, y up from the deck and z out into the room."""
from kit import *
from parts import *
from furniture import sheet                 # the T-class's, which every boat's scripts can find


def cap(top="canvas"):
    """An officer's cap as it hangs on a hook, crown outwards: white cover, black band, badge and patent peak."""
    p = Part(); p.add(top, lathe([(0, .092), (.060, .094), (.116, .082), (.124, .070), (.118, .056), (.090, .044)], 40, .002)); p.add("cloth_navy", lathe([(.090, .046), (.088, .010), (.084, 0), (.078, .004), (.080, .044)], 40, .001))
    p.add("brass", ball(.012, 14, 8), T(0, -.090, .030) @ S(1) @ R("x", 90)); a = np.linspace(math.radians(212), math.radians(328), 21); n = len(a)
    rim = [((.086+k*.052*math.sin(math.pi*i/(n-1))**.6)*math.cos(t), (.086+k*.052*math.sin(math.pi*i/(n-1))**.6)*math.sin(t), .006-.020*k) for k in (0, 1) for i, t in enumerate(a)]
    f = [(i, i+1, n+i+1) for i in range(n-1)]+[(i, n+i+1, n+i) for i in range(n-1)]; v = np.array(rim); f = np.array(f)
    for s in (1, -1): p.add("black", Geo(v+np.array([0, 0, .0012*s]), np.tile((0., -.3*s, s*1.), (len(v), 1))/np.hypot(1, .3), None, None, f if s > 0 else f[:, ::-1]))
    return p


def broadcast_set():
    """The wardroom's own receiver: a varnished cabinet with a cloth front, a small lit scale and three knobs."""
    p = Part(); p.add("wood", box(.36, .25, .17, .010, .02), T(0, .125, .085)); p.add("blanket", box(.17, .17, .004, .002), T(-.072, .135, .171)); [p.add("wood_dark", box(.007, .17, .010, .002), T(-.072+q*.042, .135, .174)) for q in (-1, 0, 1)]; p.add("wood_dark", box(.17, .007, .010, .002), T(-.072, .135, .1735))
    p.add("paper", box(.11, .05, .002, .0005), T(.092, .178, .171)); p.add("glass", box(.114, .054, .002, .0005), T(.092, .178, .174)); [p.add("brass", box(w, h, .008, .001), T(.092+x, .178+y, .173)) for x, y, w, h in ((0, .029, .124, .006), (0, -.029, .124, .006), (.060, 0, .006, .060), (-.060, 0, .006, .060))]; p.add("red", box(.0015, .044, .001, 0), T(.108, .178, .1725))
    [p.add("black", lathe([(0, .020), (.013, .020), (.015, .016), (.016, 0)], 24, .001), T(.055+.037*i, .082, .170)) for i in range(3)]; return p


def rack(uv, w=.46, h=.27, seed=1):
    """Crossed laths in a frame, with letters and signals pushed in behind them."""
    p = Part(); r = np.random.default_rng(seed); [p.add("orange_wood", box(a, b, .018, .002), T(x, y, .018)) for x, y, a, b in ((0, h/2, w+.02, .020), (0, -h/2, w+.02, .020), (w/2, 0, .020, h), (-w/2, 0, .020, h))]
    for s in (-1, 1):
        for c in np.arange(-w/2-h/2+.045, w/2+h/2, .075):              # laths at 45 degrees, cut off by the frame
            ends = [(x, s*(x-c)) for x in (-w/2, w/2) if abs(x-c) <= h/2]+[(c+s*y, y) for y in (-h/2, h/2) if abs(c+s*y) <= w/2]
            if len(ends) < 2: continue
            (x0, y0), (x1, y1) = min(ends), max(ends); L = math.hypot(x1-x0, y1-y0)
            if L > .03: p.add("wood", box(L, .009, .004, .001), T((x0+x1)/2, (y0+y1)/2, .017+.004*s) @ R("z", math.degrees(math.atan2(y1-y0, x1-x0))))
    for i, x in enumerate((-.15, -.04, .07, .16)): k = ("n_letter", "n_signal", "n_menu", "n_letter")[i]; a = (.13, .17, .12, .10)[i]; b = (.17, .13, .16, .13)[i]; p.put(sheet(uv[k], a, b, seed*10+i), T(x, .02+.07*r.random(), .004+.0015*i) @ R("z", float(r.normal(0, 6))) @ R("x", 90))
    return p


def panelling(x0, x1, h=1.12, wood="wood", trim="orange_wood"):
    """Varnished boarding to elbow height: raised panels between uprights, a skirting and a rail along the top."""
    p = Part(); L = x1-x0; xc = (x0+x1)/2; n = max(1, round(L/.40)); s = L/n; p.add(wood, box(L, h, .012, .001, .06), T(xc, h/2, .006)); p.add(trim, box(L, .10, .014, .003, .06), T(xc, .05, .016)); p.add(trim, box(L, .045, .040, .006, .06), T(xc, h, .020)); p.add(trim, box(L, .05, .012, .002, .06), T(xc, h-.05, .015))
    for i in range(n+1): p.add(trim, box(.05, h, .012, .002, .06), T(min(max(x0+i*s, x0+.025), x1-.025), h/2, .015))
    for i in range(n): p.add(wood, box(s-.11, h-.29, .010, .008, .06), T(x0+(i+.5)*s, h/2-.005, .014))
    return p


def pegs(m, things, rm):
    """Brass hooks on a board. things: (x, what hangs there)."""
    xs = [x for x, _ in things]; rm.put(Part().add("orange_wood", box(max(xs)-min(xs)+.16, .055, .016, .004), T((max(xs)+min(xs))/2, 0, .008)), m)
    for x, what in things:
        rm.put(Part().add("brass", sweep(fillet([(0, .012, .012), (0, .008, .050), (0, .040, .062)], .012), .004, 8)).add("brass", cyl(.013, .006, 16), T(0, .010, .014)), m @ T(x, 0, 0)); rm.put(what, m @ T(x, 0, .035))


def officers_wall(rm, uv, m, x0=-2.02, x1=.0, seed=1, set_at=-1.20, rack_at=-.62):
    """The wardroom's end wall, below and beside its gauges."""
    rm.put(panelling(x0, x1), m); rm.put(rack(uv, seed=seed), m @ T(rack_at, 1.36, 0))
    s = m @ T(set_at, 1.155, 0); rm.put(Part().add("orange_wood", box(.44, .020, .20, .004), T(0, 0, .10)).add("brass", sweep([(-.17, -.01, .16), (-.17, -.10, .02)], .005, 8)).add("brass", sweep([(.17, -.01, .16), (.17, -.10, .02)], .005, 8)), s); rm.put(broadcast_set(), s @ T(0, .010, .008))
    rm.put(cap(), s @ T(.02, .264, .10) @ R("y", 24) @ R("x", -90)); pegs(m @ T(0, 1.74, 0), ((-.13, coat(seed+70, "cloth_navy", .95, .34)),), rm)


def notice_wall(rm, uv, m, x0, x1, seed=1, board="baize"):
    """The mess side of a partition: a baize board of orders, menus and letters, coats on pegs, and a shelf of ditty boxes."""
    xc = x0+.42; w, h = .62, .44; p = Part(); p.add(board, box(w, h, .010, .001), T(0, 0, .008)); [p.add("orange_wood", box(a, b, .020, .003), T(x, y, .010)) for x, y, a, b in ((0, h/2, w+.04, .024), (0, -h/2, w+.04, .024), (w/2, 0, .024, h), (-w/2, 0, .024, h))]; r = np.random.default_rng(seed)
    for i, (k, x, y, a, b) in enumerate((("n_menu", -.21, .05, .15, .20), ("n_rounds", -.04, .06, .16, .184), ("n_letter", .13, .08, .11, .145), ("n_signal", .20, -.10, .17, .13), ("n_load", -.02, -.13, .14, .12), ("n_signal", -.20, -.14, .15, .115))):
        if k in uv: q = T(x, y, .0145+.0005*i) @ R("z", float(r.normal(0, 3))); p.put(sheet(uv[k], a, b, seed*20+i), q @ R("x", 90)); p.add("brass", ball(.004, 10, 6), q @ T(0, b/2-.012, .003))
    rm.put(p, m @ T(xc, 1.52, 0)); k = x0+.95; pegs(m @ T(0, 1.74, 0), tuple((k+.21*i, coat(seed+30+i, c, .88+.05*i)) for i, c in enumerate(("cloth_oil", "cloth", "cloth_navy")) if k+.21*i < x1-.08), rm)
