"""The folding two-seat canoe that British landing parties took from submarines: rubbered canvas on a wooden frame.
Size after the Cockle Mark I*: 16 ft 4 in by 30 in (coppsurvey.uk/canoes). Paddlers, paddles, sheer and cockpit are estimates.
body = the canoe, man_0..2 = one paddler from the hips up with his double paddle; they turn about the seat."""
from warship import *
S = Warship('folboat', 0); HL, HB = 2.49, .381
b = lambda t: HB * max(1 - abs(t) ** 2.3, 0) ** .92 + .008
sheer = lambda t: .165 + .10 * abs(t) ** 2.6
rows = []
for t in np.linspace(-1, 1, 41):
    w, h, k = b(t), sheer(t), -.115 + .20 * abs(t) ** 7; ridge = h + .055 * (1 - abs(t) ** 4)
    half = [(0, k), (w * .45, k + .018), (w * .80, k + .055), (w * .95, k + .12), (w, h - .012), (w * .97, h + .004), (w * .55, h + (ridge - h) * .65), (0, ridge)]
    ring = half + [(-y, z) for y, z in half[-2:0:-1]]
    rows.append([(t * HL, y, z) for y, z in ring])
n = len(rows[0]); hull = [[r[(j + 12) % n] for j in range(0, 0)] for r in rows]
S.loft([r[-4:] + r[:5] for r in rows], 'hull', cap=False, closed=False)               # skin below the gunwale
S.loft([r[4:11] for r in rows], 'cover', cap=False, closed=False)                      # the deck
for s in (1, -1): S.pipe([(t * HL, s * b(t) * 1.005, sheer(t) - .004) for t in np.linspace(-1, 1, 41)], .011, 'trim', 6)
# Long cockpit with a bent coaming, and the spray cover drawn over what the men leave free.
c = [(1.45 * np.sign(math.cos(a)) * abs(math.cos(a)) ** .5, .235 * np.sign(math.sin(a)) * abs(math.sin(a)) ** .62) for a in np.linspace(0, 2 * pi, 49)]
S.pipe([(x, y, .235 + .012 * abs(x)) for x, y in c], .016, 'trim', 6)
S.loft([[(x, y, .20) for x, y in c[:-1]], [(x, y, .246 + .012 * abs(x)) for x, y in c[:-1]], [(x * .5, y * .5, .262) for x, y in c[:-1]], [(x * .01, y * .01, .265) for x, y in c[:-1]]], 'cover', cap=False)
for x in (2.0, -2.0): S.lathe((x, 0, sheer(x / HL) + .02), [(.03, 0), (.035, .02), (.015, .04)], 'metal', 8)
S.pipe([(x, .10 + .02 * math.sin(x * 9), sheer(x / HL) + .047) for x in np.linspace(1.55, 2.3, 9)], .007, 'rope', 5); S.lathe((-1.85, 0, .235), [(.10, 0), (.14, .05), (.13, .13), (.05, .17)], 'pack', 12)
def man(cap):
    q = lambda f, r, u: np.array([f, r, u]); lean = lambda h: -.02 + .16 * max(h - .1, 0)
    prof = ((.0, .16, .20), (.12, .15, .195), (.28, .135, .185), (.42, .15, .21), (.52, .145, .215), (.575, .11, .17), (.615, .065, .08), (.67, .055, .058))
    S.loft([[q(lean(h) + a * math.cos(t), e * math.sin(t), h + .20) for t in np.linspace(0, 2 * pi, 18, endpoint=False)] for h, a, e in prof], 'wool')
    S.lathe(q(lean(.62), 0, .80), [(.075, 0), (.088, .02), (.088, .05), (.07, .07)], 'wool', 14)                 # roll neck
    H = q(lean(.7) + .02, 0, .955)
    S.lathe(H - [0, 0, .115], [(.045, 0), (.07, .03), (.081, .08), (.087, .125), (.085, .17), (.07, .21), (.03, .235)], 'face', 14)
    S.lathe(H - [.012, 0, -.018], [(.093, 0), (.098, .02), (.095, .055), (.08, .095), (.045, .125), (.001, .132)], cap, 14, cap=False); S.rod(H + [.078, 0, -.02], H + [.098, 0, -.045], .013, 'face', seg=6)
    for r in (-1, 1):
        sh, el, ha = q(lean(.52) + .01, r * .20, .725), q(.19, r * .36, .50), q(.47, r * .33, .565)
        S.lathe(sh - [0, 0, .065], [(.02, 0), (.062, .025), (.07, .065), (.062, .10), (.02, .125)], 'wool', 10)
        S.rod(sh, el, .058, 'wool', r1=.047, seg=9); S.lathe(el - [0, 0, .048], [(.01, 0), (.043, .02), (.048, .048), (.043, .076), (.01, .096)], 'wool', 8); S.rod(el, ha, .046, 'wool', r1=.036, seg=9); S.lathe(ha - [0, 0, .042], [(.015, 0), (.038, .02), (.038, .06), (.015, .084)], 'face', 8)
    S.rod(q(.47, -.78, .575), q(.47, .78, .575), .0155, 'paddle', seg=8)
    for r in (-1, 1):
        u = [(0, .017), (.06, .055), (.16, .083), (.30, .088), (.42, .078), (.47, .045), (.485, .004)]
        S.loft([[q(.47 + d, r * (.76 + a), .575 + w * k) for d, k in ((-.006, -1), (-.006, 1), (.006, 1), (.006, -1))][::r] for a, w in u], 'paddle')
for i, m in enumerate(('hat', 'hat', 'wool')): S.part('man_%d' % i, (0, 0, .22)); man(m)
if __name__ == '__main__': S.build(int(os.environ.get('AO', 512)))
