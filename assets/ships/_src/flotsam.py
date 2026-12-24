"""What floats after a sinking, and mines that broke loose. Every piece is a part of its own at the origin, at the waterline; Flotsam picks one.
The raft is the oval float of copper drums under canvas that most navies carried, 3.6 m by 2.2 m, with a slatted floor slung in it."""
from warship import *
S = Warship('flotsam', 0)
rnd = np.random.default_rng(5)

def ring(a, b, r, z, mat, n=40):
    rows = []
    for t in np.linspace(0, 2 * pi, n + 1):
        c = np.array([a * np.sign(math.cos(t)) * abs(math.cos(t)) ** .72, b * np.sign(math.sin(t)) * abs(math.sin(t)) ** .72, z]); o = np.array([math.cos(t) * b, math.sin(t) * a, 0]); o /= np.linalg.norm(o)
        rows.append([c + r * (math.cos(q) * o + math.sin(q) * np.array([0, 0, 1.0])) for q in np.linspace(0, 2 * pi, 14, endpoint=False)])
    S.loft(rows, mat, cap=False)

def raft():
    ring(1.52, .84, .27, .10, 'canvas')
    for t in np.linspace(0, 2 * pi, 12, endpoint=False):      # lashings, and the grab line looped between them
        c = np.array([1.52 * np.sign(math.cos(t)) * abs(math.cos(t)) ** .72, .84 * np.sign(math.sin(t)) * abs(math.sin(t)) ** .72, .10]); o = np.array([math.cos(t) * .84, math.sin(t) * 1.52, 0]); o /= np.linalg.norm(o)
        S.pipe([c + .285 * (math.cos(q) * o + math.sin(q) * np.array([0, 0, 1.0])) for q in np.linspace(0, 2 * pi, 15)], .018, 'trim', 5)
        t2 = t + pi / 6; c2 = np.array([1.52 * np.sign(math.cos(t2)) * abs(math.cos(t2)) ** .72, .84 * np.sign(math.sin(t2)) * abs(math.sin(t2)) ** .72, .10]); o2 = np.array([math.cos(t2) * .84, math.sin(t2) * 1.52, 0]); o2 /= np.linalg.norm(o2)
        a, b = c + o * .29, c2 + o2 * .29; S.pipe([a + (b - a) * u + (o + o2) * .5 * .12 * math.sin(pi * u) - np.array([0, 0, .22 * math.sin(pi * u)]) for u in np.linspace(0, 1, 7)], .012, 'trim', 4)
    for y in np.linspace(-.62, .62, 8): S.box(-1.28, 1.28, y - .045, y + .045, -.10, -.075, 'wood')
    for x in (-1.0, 0, 1.0): S.box(x - .05, x + .05, -.7, .7, -.075, -.05, 'wood')
    S.rod((.2, -.5, .0), (1.6, .75, .42), .025, 'wood', seg=6); S.box(1.45, 1.95, .62, .80, .39, .42, 'wood')     # a paddle

def man(x, y, face, bow, up, mat):
    """Sitting with his knees drawn up. bow = how far he hangs his head, up = one arm raised."""
    c, s = math.cos(face), math.sin(face); q = lambda f, r, u: np.array([x + c * f - s * r, y + s * f + c * r, u])
    lean = lambda h: .02 + bow * (h - .12) ** 1.3
    rows = []
    for h, a, b in ((.0, .13, .19), (.10, .155, .205), (.25, .135, .18), (.40, .15, .205), (.50, .145, .215), (.56, .11, .17), (.60, .06, .075), (.66, .052, .056)):
        rows.append([q(lean(h) + a * math.cos(t), b * math.sin(t), h) for t in np.linspace(0, 2 * pi, 14, endpoint=False)])
    S.loft(rows, mat)
    rows = []          # the kapok waistcoat, in three fat rolls
    for h, k in ((.17, .9), (.20, 1.0), (.25, 1.05), (.29, .98), (.33, 1.06), (.375, .98), (.42, 1.06), (.47, 1.0), (.50, .86)):
        rows.append([q(lean(h) + .185 * k * math.cos(t), .235 * k * math.sin(t), h) for t in np.linspace(0, 2 * pi, 16, endpoint=False)])
    S.loft(rows, 'vest')
    H = q(lean(.66) + .025 + bow * .12, 0, .775); ax = np.array([c * bow * 1.1, s * bow * 1.1, 1.0]); ax /= np.linalg.norm(ax)
    S.lathe(H - ax * .125, [(.045, 0), (.07, .03), (.083, .08), (.090, .13), (.088, .18), (.07, .225), (.03, .25)], 'skin', 14, ax)
    S.lathe(H + ax * .005 - np.array([c, s, 0]) * .012, [(.094, 0), (.097, .045), (.082, .10), (.04, .13)], 'hair', 14, ax); S.rod(H + q(.09, 0, 0) - q(0, 0, 0) - ax * .02, H + q(.108, 0, 0) - q(0, 0, 0) - ax * .045, .014, 'skin', seg=6)
    for r in (-1, 1):
        hip, knee, foot = q(.06, r * .10, .09), q(.43, r * .13, .37 + .04 * r * bow), q(.55, r * .12, -.02)
        S.rod(hip, knee, .085, mat, r1=.068, seg=10); S.lathe(knee - [0, 0, .066], [(.02, 0), (.058, .02), (.07, .066), (.058, .112), (.02, .132)], mat, 10); S.rod(knee, foot, .064, mat, r1=.045, seg=10); S.rod(foot + [0, 0, .02], q(.70, r * .13, .0), .045, 'dark', r1=.038, seg=8)
        sh = q(lean(.52), r * .20, .52)
        if up and r > 0: el, ha = q(.10, .36, .78), q(.16, .30, 1.06)
        else: el, ha = q(.24, r * .27, .33), q(.42, r * .02, .36)
        S.lathe(sh - [0, 0, .06], [(.02, 0), (.058, .025), (.066, .06), (.058, .095), (.02, .12)], mat, 10); S.rod(sh, el, .056, mat, r1=.047, seg=9); S.rod(el, ha, .047, mat, r1=.036, seg=9); S.lathe(ha - [0, 0, .04], [(.015, 0), (.036, .02), (.036, .06), (.015, .08)], 'skin', 8)

raft()
for i, (x, y, f, b, u, m) in enumerate(((.95, .46, -2.2, .30, 0, 'uniform'), (-.95, -.44, .75, .42, 0, 'duffel'), (.1, .60, -1.65, .18, 1, 'uniform'), (-1.0, .42, -.55, .55, 0, 'uniform'), (.75, -.55, 2.3, .26, 0, 'oilskin'), (-.1, -.60, 1.5, .50, 0, 'uniform'))):
    S.part('man_%d' % i); man(x, y, f, b, u, m)
S.part('mine'); R = .57; S.lathe((0, 0, -R), [(R * math.sin(a), R - R * math.cos(a)) for a in np.linspace(.03, pi - .03, 26)], 'iron', 40)
S.lathe((0, 0, -.03), [(R, 0), (R + .02, .0), (R + .02, .06), (R, .06)], 'iron', 40, cap=False)
for e, n, k in ((.95, 4, .3), (.32, 6, 0), (-.5, 4, .7)):
    for i in range(n):
        a = 2 * pi * i / n + k; d = np.array([math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)]); S.lathe(d * (R - .01), [(.075, 0), (.075, .03), (.045, .035), (.042, .15), (.03, .175), (.0, .18)], 'horn', 14, d)
S.lathe((0, 0, R - .01), [(.13, 0), (.13, .03), (.05, .035), (.05, .06)], 'iron', 18); S.pipe([(.09 * math.cos(a), 0, R + .03 + .09 * math.sin(a)) for a in np.linspace(0, pi, 9)], .014, 'iron', 6)
S.part('hatch')
for i in range(5): S.box(-1.25, 1.25, -.55 + i * .222, -.55 + i * .222 + .212, -.03, .035, 'wood')
for x in (-.95, .95): S.box(x - .06, x + .06, -.55, .55, .035, .085, 'wood'); S.pipe([(x, .14 * math.cos(a), .085 + .06 * math.sin(a)) for a in np.linspace(0, pi, 7)], .012, 'metal', 5)
S.part('planks')
for i in range(5):
    a = rnd.uniform(-.5, .5) + (pi / 2 if i == 3 else 0); ln, w = rnd.uniform(.7, 1.9), .10; d = np.array([math.cos(a), math.sin(a), 0]); n = np.array([-d[1], d[0], 0]); c = np.array([rnd.uniform(-.5, .5), rnd.uniform(-.6, .6), -.01 + i * .022])
    ends = []       # splintered at one end
    for z in (-.02, .02): ends.append([c - d * ln - n * w + [0, 0, z], c + d * (ln - rnd.uniform(0, .3)) - n * w + [0, 0, z], c + d * (ln - .1) - n * .03 + [0, 0, z], c + d * (ln + .1) + n * .02 + [0, 0, z], c + d * (ln - .25) + n * .05 + [0, 0, z], c + d * ln + n * w + [0, 0, z], c - d * ln + n * w + [0, 0, z]])
    k = 7; S.add(ends[0] + ends[1], [tuple(range(k - 1, -1, -1)), tuple(range(k, 2 * k))] + [(j, (j + 1) % k, k + (j + 1) % k, k + j) for j in range(k)], 'wood', False, solid=True)
S.part('cask'); S.lathe((-.45, 0, -.10), [(.24, 0), (.245, .03), (.285, .22), (.30, .45), (.285, .68), (.245, .87), (.24, .90), (.215, .90), (.215, .86), (.0, .86)], 'wood', 26, (1, 0, 0))
for x, r in ((-.42, .25), (-.24, .29), (.24, .29), (.40, .25)): S.lathe((x - .02, 0, -.10), [(r, 0), (r + .012, .0), (r + .012, .045), (r, .045)], 'metal', 26, (1, 0, 0), cap=False)
S.part('crate'); S.box(-.55, .55, -.36, .36, -.45, .22, 'wood')
for x in (-.55, .55): [S.box(x - .02, x + .02, y - .045, y + .045, -.47, .24, 'wood') for y in (-.31, .31)]; S.box(x - .02, x + .02, -.36, .36, .15, .24, 'wood')
for y in (-.36, .36): [S.box(x - .05, x + .05, y - .02, y + .02, -.47, .24, 'wood') for x in (-.5, .5)]; S.box(-.57, .57, y - .02, y + .02, .15, .24, 'wood')
S.part('boat')        # a ship's boat, bottom up, keel and strakes showing
rows = []
for t in np.linspace(-1, 1, 21):
    b = 1.0 * (1 - abs(t) ** 2.8) + .015; h = .66 * (1 - .45 * abs(t) ** 3); rows.append([(t * 3.0, b * math.cos(a), -.18 + h * max(math.sin(a), 0) ** .62) for a in np.linspace(0, pi, 19)])
S.loft(rows, 'boat', cap=False, closed=False)
for k in (3, 5, 7, 11, 13, 15): S.pipe([r[k] for r in rows[1:-1]], .012, 'boat', 5)
S.loft([[(t * 3.02, y, .44 - .20 * abs(t) ** 4 + z) for y, z in ((-.03, 0), (.03, 0), (.03, .09), (-.03, .09))] for t in np.linspace(-1, 1, 21)], 'wood')
S.part('belt'); 
rows = [[((.30 + .075 * math.cos(q)) * math.cos(t), (.30 + .075 * math.cos(q)) * math.sin(t), .02 + .05 * math.sin(q)) for q in np.linspace(0, 2 * pi, 10, endpoint=False)] for t in np.linspace(0, 2 * pi, 33)]; S.loft(rows, 'belt', cap=False)
# Set apart while they are shaded, so that they do not darken each other; Flotsam brings each back to the middle.
for i, n in enumerate(k for k in S.groups if k != 'body' and not k.startswith('man')):
    g = S.groups[n]; g['v'] = [(a + 12.0 * (i + 1), b, c) for a, b, c in g['v']]; g['pivot'] = np.array([12.0 * (i + 1), 0, 0])
if __name__ == '__main__': S.build(int(os.environ.get('AO', 1024)))
