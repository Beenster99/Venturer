"""Draws the pictures the coast is painted with, from numbers alone. Run: python make_land_pictures.py
ground.png  one tile: R rock with cracks and ledges, G heath and scrub, B boulders and shingle, A soft patches.
trees.png   eight trees and bushes on clear ground (4 by 2), trees_n.png the way their leaves face."""
import os, numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../coast')
rng = np.random.default_rng(3); N = 1024

def fbm(slope, low=1, sx=1.0, sy=1.0):
    f = np.fft.fftfreq(N) * N; X, Y = np.meshgrid(f * sx, f * sy); k = np.hypot(X, Y); k[0, 0] = 1
    a = np.where(k >= low, k ** -slope, 0) * np.exp(2j * np.pi * rng.random((N, N))); a[0, 0] = 0
    h = np.fft.ifft2(a).real; return norm(h)
def norm(h):
    a, b = np.percentile(h, (.5, 99.5)); return np.clip((h - a) / (b - a), 0, 1)
def cells(n, warp=0.0, squash=1.0):
    p = rng.random((n, 2)) * [1, 1]; y, x = np.mgrid[0:N, 0:N] / N
    if warp: x = (x + warp * (fbm(2.0, 3) - .5)) % 1; y = (y + warp * (fbm(2.0, 3) - .5)) % 1
    t = cKDTree(p * [1, squash], boxsize=[1, squash]); d, i = t.query(np.stack([x.ravel(), (y.ravel() % 1) * squash], 1), k=2)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), i[:, 0].reshape(N, N)
def rock():
    h = np.zeros((N, N))
    for n, w, s in ((60, .5, 2.2), (420, .3, 1.8), (2600, .16, 1.4)):      # slabs broken into blocks broken into stones
        a, b, i = cells(n, .10, s); lift = rng.random(n)[i]; edge = np.clip((b - a) * np.sqrt(n) * 2.2, 0, 1) ** .5
        h += w * (.55 * lift + .45) * edge
    return norm(h + .35 * fbm(1.3, 4) + .12 * fbm(.8, 30))
def scrub():
    h = np.zeros((N, N))
    for n, w in ((500, .5), (3000, .4), (14000, .3)):
        a, b, i = cells(n, .03); r = .35 + .65 * rng.random(n)[i]; h += w * r * np.sqrt(np.clip(1 - (a * np.sqrt(n) * 1.5) ** 2, 0, 1))
    return norm(h + .25 * fbm(1.0, 6))
def stones():
    h = np.zeros((N, N))
    for n, w in ((260, .6), (2200, .38), (15000, .22)):
        a, b, i = cells(n, .015); r = rng.random(n)[i]; h = np.maximum(h, w * (.4 + .6 * r) * np.sqrt(np.clip(1 - (a * np.sqrt(n) * (1.55 - .4 * r)) ** 2, 0, 1)))
    return norm(h + .05 * fbm(.8, 20))
Image.fromarray((np.stack([rock(), scrub(), stones(), fbm(1.7, 1)], -1) * 255).astype(np.uint8), 'RGBA').save(f'{OUT}/ground.png')

# ---- trees: thousands of leaf sprays in space, nearest last ----
S = 256; SS = 2
def draw(sprays, trunk, leaf_px):
    """sprays: x, y (0..1, up), z towards us, size, shade, r, g, b, nx, ny, nz"""
    M = S * SS; c = np.zeros((M, M, 3)); a = np.zeros((M, M)); nn = np.zeros((M, M, 3)); nn[..., 2] = 1
    def line(p, q, w0, w1, col):
        for t in np.linspace(0, 1, 260):
            x, y = (p[0] + (q[0] - p[0]) * t) * M, (1 - (p[1] + (q[1] - p[1]) * t)) * M; w = max((w0 + (w1 - w0) * t) * M / 2, .8); x0, x1, y0, y1 = int(max(x - w, 0)), int(min(x + w + 1, M)), int(max(y - 1, 0)), int(min(y + 2, M))
            for xi in range(x0, x1):
                k = (xi - x) / w; c[y0:y1, xi] = np.array(col) * (.75 + .25 * rng.random()); a[y0:y1, xi] = 1; nn[y0:y1, xi] = [np.clip(k, -.9, .9), 0, .45]
    for l in trunk: line(*l)
    for s in sprays[np.argsort(sprays[:, 2])]:
        x, y = s[0] * M, (1 - s[1]) * M; r = s[3] * M; n = int(leaf_px)
        px = x + rng.normal(0, r * .5, n); py = y + rng.normal(0, r * .38, n)
        for u, v in zip(px.astype(int), py.astype(int)):
            if 1 <= u < M - 2 and 1 <= v < M - 2:
                k = s[4] * (.78 + .44 * rng.random()); c[v:v + 2, u:u + 2] = s[5:8] * k; a[v:v + 2, u:u + 2] = 1; nn[v:v + 2, u:u + 2] = s[8:11]
    a2 = a.reshape(S, SS, S, SS).mean((1, 3)); w = np.maximum(a2, 1e-3)[..., None]
    c2 = (c * a[..., None]).reshape(S, SS, S, SS, 3).mean((1, 3)) / w; n2 = (nn * a[..., None]).reshape(S, SS, S, SS, 3).mean((1, 3)) / w
    for _ in range(12):         # colours run out under the clear parts, so far copies keep no dark rim
        g = [gaussian_filter(a2, 2)] ; m = np.maximum(g[0], 1e-4)[..., None]; f = np.stack([gaussian_filter(c2[..., i] * a2, 2) for i in range(3)], -1) / m; fn = np.stack([gaussian_filter(n2[..., i] * a2, 2) for i in range(3)], -1) / m
        e = (a2 < .02)[..., None]; c2 = np.where(e & (g[0][..., None] > 1e-3), f, c2); n2 = np.where(e & (g[0][..., None] > 1e-3), fn, n2); break
    return c2, a2, n2
def crown(n, shape, col, size, var=.18, lumps=0, low=.0):
    """shape(h) = half width at height h 0..1; returns sprays for a crown between y0 and y1."""
    out = []; lump = rng.random((max(lumps, 1), 3))
    y0, y1 = shape.y
    while len(out) < n:
        h = rng.random(); w = shape(h)
        if rng.random() * shape.most > w: continue
        t = rng.random() * 2 * np.pi; r = np.sqrt(rng.random()) if rng.random() < .35 else .82 + .2 * rng.random()
        x, z = w * r * np.cos(t), w * r * np.sin(t)
        if lumps:            # foliage gathers in boughs with gaps between
            q = np.sin(t * 2 + lump[0, 0] * 6 + h * 11) + np.sin(h * lumps * 2 * np.pi + t + lump[0, 1] * 6)
            if q < low: continue
        nv = np.array([np.cos(t) * .85, .25 + .55 * (h - .4), np.sin(t) * .85]); nv /= np.linalg.norm(nv)
        shade = (.42 + .58 * r) * (.62 + .38 * h) * (.8 + .2 * nv[1]); k = 1 + var * rng.normal(size=3) * [1, .8, .6]
        out.append([.5 + x, y0 + (y1 - y0) * h, z, size * (.7 + .6 * rng.random()), shade, *(np.array(col) * k), nv[0], nv[1], nv[2]])
    return np.array(out)
def form(y0, y1, f, most):
    g = lambda h: f(h); g.y = (y0, y1); g.most = most; return g
egg = lambda w, p=.55: (lambda h: w * max(np.sin(np.pi * min(max(h, .01), .99) ** p), 0) ** .8)
white, bark, pine = (.42, .40, .37), (.16, .12, .09), (.34, .19, .11)
def twigs(x, y0, y1, w, n, col):
    return [((x, y0 + (y1 - y0) * h), (x + rng.choice((-1, 1)) * w * rng.uniform(.4, 1) * (1.15 - h), y0 + (y1 - y0) * min(h + rng.uniform(.1, .3), 1.02)), .009, .002, col) for h in np.linspace(.08, .9, n)]
T = [
 (crown(900, form(.24, .98, egg(.24, .7), .24), (.17, .22, .07), .022, lumps=5, low=-.5), [((.5, 0), (.52, .5), .028, .016, white), ((.52, .5), (.5, .95), .016, .004, white)] + twigs(.51, .25, .9, .2, 9, white), 20),
 (crown(700, form(.20, .96, egg(.28, .75), .28), (.18, .21, .075), .022, lumps=4, low=-.2), [((.46, 0), (.40, .6), .022, .008, white), ((.5, 0), (.56, .8), .024, .006, white), ((.53, 0), (.68, .55), .016, .005, white)] + twigs(.5, .3, .85, .24, 9, white), 24),
 (crown(1100, form(.34, .99, lambda h: .21 * (1 - h) ** .55 * (.75 + .25 * np.sin(h * 34)) + .015, .21), (.055, .085, .045), .021, lumps=6, low=-.35), [((.5, 0), (.49, .55), .034, .026, pine), ((.49, .55), (.5, .96), .024, .006, pine)] + twigs(.5, .3, .8, .2, 7, pine), 15),
 (crown(1500, form(.04, 1.0, lambda h: .23 * (1 - h) ** .9 * (.72 + .28 * np.sin(h * 52)) + .006, .23), (.038, .065, .038), .017), [((.5, 0), (.5, .97), .026, .006, bark)], 15),
 (crown(1100, form(.0, .62, egg(.42, .42), .42), (.105, .115, .055), .032, lumps=3, low=-.9), [], 30),
 (crown(900, form(.22, .80, egg(.36, .6), .36), (.20, .215, .14), .030, lumps=4, low=-.5), [((.5, 0), (.44, .3), .055, .035, bark), ((.46, .2), (.62, .5), .03, .01, bark), ((.44, .3), (.32, .55), .03, .01, bark)], 26),
 (crown(1500, form(.03, 1.0, lambda h: .085 * np.sin(np.pi * min(h * .93 + .07, 1)) ** .6 + .004, .09), (.036, .056, .030), .014), [((.5, 0), (.5, .5), .02, .01, bark)], 10),
 (crown(1300, form(.60, .92, egg(.42, .5), .42), (.07, .105, .045), .026, lumps=2, low=-1.0), [((.5, 0), (.53, .45), .034, .024, pine), ((.53, .45), (.34, .72), .018, .008, pine), ((.53, .45), (.70, .72), .018, .008, pine), ((.53, .45), (.52, .75), .02, .01, pine)], 18)]
A = np.zeros((S * 2, S * 4, 4)); B = np.zeros((S * 2, S * 4, 3))
for i, t in enumerate(T):
    c, a, n = draw(*t); r, q = i // 4 * S, i % 4 * S; A[r:r + S, q:q + S, :3] = np.clip(c, 0, 1) ** (1 / 2.2); A[r:r + S, q:q + S, 3] = a; n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), .01); B[r:r + S, q:q + S] = n * .5 + .5
Image.fromarray((np.clip(A, 0, 1) * 255).astype(np.uint8), 'RGBA').save(f'{OUT}/trees.png'); Image.fromarray((np.clip(B, 0, 1) * 255).astype(np.uint8)).save(f'{OUT}/trees_n.png')
