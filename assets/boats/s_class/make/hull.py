"""The S-class pressure hull as the crew sees it: bare painted plating, riveted, with no cork. She is an older kind of boat."""
from room import *
from kit import _grid_faces

LAPS = (-72, -44, 44, 72)              # where the plates overlap, in degrees from the crown


def bare(RM, bands=((-93, -66, "grey"), (-66, 66, "white_worn"), (66, 93, "grey")), hole=None, pitch=.49, first=.22):
    """Lines a room. bands = (from, to, paint) in degrees from the crown; hole = (x, z, radius) of a tower that stands on the hull."""
    z0, z1 = RM.z0, RM.z1; low, high = bands[0][0], bands[-1][1]; fine = not RM.fast; zs = np.arange(z0, z1+.05, .1); rr = np.array([RM.r(z)-.012 for z in zs])[:, None]
    for lo, hi, mat in bands:
        ph = np.radians(np.linspace(lo, hi, max(2, int((hi-lo)/(3 if fine else 4.5))+1))); zz, pp = np.meshgrid(zs, ph, indexing="ij")
        V = np.stack([rr*np.sin(pp), rr*np.cos(pp), zz], -1).reshape(-1, 3); N = np.stack([-np.sin(pp), -np.cos(pp), 0*pp], -1).reshape(-1, 3); f = _grid_faces(len(zs), len(ph), False); c = V[f].mean(1)
        if hole: keep = ~((np.hypot(c[:, 0]-hole[0], c[:, 2]-hole[1]) < hole[2]+.03) & (c[:, 1] > 0)); f, c = f[keep], c[keep]
        for a in np.arange(z0, z1, RM.chunk):
            q = f[(c[:, 2] >= a) & (c[:, 2] < a+RM.chunk)]
            if len(q): RM.add(mat, Geo(V, N, None, None, q))
    rv = rivet(.0085); t, W, H = .008, .034, .065
    for zf in np.arange(z0+first, z1-.05, pitch):
        r = RM.r(zf); near = hole and abs(zf-hole[1]) < hole[2]+.06; gap = math.degrees(math.asin(math.sqrt((hole[2]+.06)**2-(zf-hole[1])**2)/r)) if near else 0
        for a0, a1 in (((low+3, -gap), (gap, high-3)) if gap else ((low+3, high-3),)):
            a = np.radians(np.linspace(a0, a1, max(4, int((a1-a0)/(4 if fine else 9))))); path = np.stack([(r-.070)*np.sin(a), (r-.070)*np.cos(a), 0*a+zf], 1); q = np.arange(a0+1.5, a1, 3.1)
            p = Part().add("white_worn", sweep(path, section=[(-W, H-t), (-t/2, H-t), (-t/2, -H), (t/2, -H), (t/2, H-t), (W, H-t), (W, H), (-W, H)], up=(0, 0, 1)))
            for s in (-1, 1): p.add("white_worn", merge([rv.moved(RM.over(k, zf+s*.020, .136)) for k in q])); p.add("white_worn", merge([rivet(.010).moved(RM.over(k, zf+s*.055, .012)) for k in q]))
            RM.put(p)
    for phi in LAPS:                   # a double row of rivets on each
        for zf in np.arange(z0, z1-.2, .49): RM.put(Part().add("white_worn", box(.15, .47, .012, .003), RM.over(phi, zf+.245, .017)).add("white_worn", merge([rivet(.009).moved(RM.over(phi+s, zf+q, .024)) for s in (-1.2, 1.2) for q in np.arange(.06, .45, .075)])))
