"""A wooden motor fishing cutter of 15 m with a small wheelhouse aft and one mast. A type; no plan was at hand. 15 m by 4.5 m."""
from warship import *
S = Warship('fishing_boat', 15); L = 15
S.port = 'glass'; deck = curve([0, 4, 8, 12, 15], [1.0, .72, .75, 1.15, 1.75]); top = lambda x: deck(x) + .62
S.aft = (2.0, 1.2); S.lines(4.5, curve([0, .7, 2, 8, 12.5, 14.2, 15], [-.7, -1.7, -1.85, -1.6, -1.35, -1.0, -.4]), curve([-1.9, -1, 0, 1.2, 2.4], [12.6, 13.9, 14.4, 14.8, 15.05]), curve([-1.9, -.6, .3, 1.7], [1.1, .6, .3, -.05]), 7.0, (2.1, .72), 1.0, .9, .1)
xs = S.stations(None, None, 1.5); S.sides(xs, top); S.weather_deck(xs, deck, 'wood', .08)
for s in (1, -1):       # the inside of the bulwark, its capping rail and two rubbing strakes
    q = np.linspace(.35, 14.5, 22); r = [[(x, s * (S.half(x, top(x)) - .07), top(x)), (x, s * max(S.half(x, deck(x)) - .07, .01), deck(x))] for x in q]; S.loft(r if s > 0 else [e[::-1] for e in r], 'paint', cap=False, closed=False)
    S.pipe([(x, s * max(S.half(x, top(x)) - .035, .0), top(x) + .02) for x in np.linspace(.0, 14.95, 26)], .06, 'trim', 6)
    for h in (.12, .42): S.pipe([(x, s * (S.half(x, deck(x) + h - .1) + .015), deck(x) + h - .1) for x in np.linspace(.5, 14.6, 24)], .04, 'trim', 5)
    for x in np.arange(2, 13.5, 1.15): S.box(x - .04, x + .04, s * (S.half(x, deck(x)) - .12) - .03, s * (S.half(x, deck(x)) - .12) + .03, deck(x), top(x), 'paint')
    for x in np.arange(3, 12, 2.4): S.box(x, x + .5, s * S.half(x, deck(x) + .1) - .02, s * S.half(x, deck(x) + .1) + .02, deck(x) + .05, deck(x) + .16, 'dark')
S.screws(1.5, (0,), -1.1, .5, 3); S.box(.25, .95, -.04, .04, -1.7, -.2, 'under'); S.rod((.6, 0, -.3), (.6, 0, deck(.6) + .5), .05, 'metal')
# ---- wheelhouse, engine casing, exhaust ----
z = deck(3); wh = mirrored([(2.4, .95), (4.3, .95), (4.65, .6), (4.7, .001)]); S.prism(wh, z - .05, z + 2.15, 'house', top='deck'); S.windows(wh, z + 1.25, z + 1.8, 0, 6, 3.4, .42, .14); S.deck([(x + (.14 if x > 3.4 else -.14), y * 1.14) for x, y in wh], z + 2.22, 'deck', .07, 'trim'); S.door(3.0, .95, z - .1, 1, .55, 1.6)
S.prism(mirrored([(4.7, .8), (6.3, .8), (6.3, .001)]), z - .05, z + .65, 'house', top='deck'); S.box(5.0, 6.0, -.5, .5, z + .65, z + .78, 'wood'); S.rod((2.1, .55, z), (2.05, .55, z + 3.0), .08, 'soot', seg=10); S.rod((2.05, .55, z + 3.0), (1.85, .55, z + 3.2), .08, 'soot', seg=10)
S.box(3.3, 3.5, .97, 1.02, z + 1.5, z + 1.7, 'green'); S.box(3.3, 3.5, -1.02, -.97, z + 1.5, z + 1.7, 'red'); S.lathe((3.9, 0, z + 2.25), [(.09, 0), (.09, .25), (.13, .3), (.03, .4)], 'brass', 10)
# ---- mast, boom, steadying sail furled along it, net gallows and winch ----
m = deck(8.6); S.rod((8.6, 0, m), (8.35, 0, m + 7.0), .11, 'mast', r1=.055, seg=12); S.rod((8.4, 0, m + 1.7), (4.9, 0, m + 2.95), .065, 'mast', r1=.045, seg=8); S.lathe((8.2, 0, m + 1.85), [(.05, 0), (.13, .3), (.15, 1.5), (.12, 2.8), (.04, 3.1)], 'canvas', 9, (-3.5, 0, 1.25)); S.wires(((8.38, 0, m + 6.4), (4.95, 0, m + 2.95)), ((8.37, 0, m + 6.7), (14.8, 0, top(14.8))), ((8.37, 0, m + 6.7), (.2, 0, top(.3) + .1)), r=.012)
for s in (1, -1):
    for k in (-.5, .5): S.wires(((8.4, 0, m + 6.0), (8.5 + k, s * (S.half(8.5, top(8.5)) - .05), top(8.5))), r=.012)
    S.pipe([(6.9, s * 1.95, deck(7)), (6.95, s * 1.98, deck(7) + 1.35), (7.3, s * 1.98, deck(7) + 1.65), (7.65, s * 1.98, deck(7) + 1.35), (7.7, s * 1.95, deck(7))], .055, 'metal', 6)
S.lathe((9.6, -.5, deck(9.6) + .45), [(.26, 0), (.26, .06), (.12, .08), (.12, .92), (.26, .94), (.26, 1.0)], 'metal', 12, (0, 1, 0)); S.box(9.35, 9.85, -.62, .62, deck(9.6), deck(9.6) + .35, 'metal')
S.box(10.6, 12.0, -.7, .7, deck(11), deck(11) + .4, 'house'); S.box(10.55, 12.05, -.75, .75, deck(11) + .4, deck(11) + .48, 'wood'); S.lathe((13.2, 0, deck(13.2)), [(.12, 0), (.12, .55), (.18, .58), (.16, .68)], 'metal', 10)
rng = np.random.default_rng(4)
for x, y, k in ((6.75, .55, 3), (6.75, -.1, 2), (6.75, -.75, 3), (7.6, -.95, 1)):      # fish boxes
    for j in range(k): S.box(x - .22, x + .22, y - .3, y + .3, deck(x) + .03 + j * .23, deck(x) + .23 + j * .23, 'crate')
N = [[(1.45 + .5 * math.cos(a) * (1 - u) * (1 + .1 * math.sin(3 * a + u * 5)), -.1 + .85 * math.sin(a) * (1 - u) * (1 + .1 * math.cos(2 * a)), deck(1.4) + .02 + .75 * u ** .7) for a in np.linspace(0, 2 * pi, 18, endpoint=False)] for u in np.linspace(0, .97, 7)]; S.loft(N, 'net')
for k in range(9): a = rng.random() * 6.3; S.lathe((1.45 + .3 * math.cos(a), -.1 + .55 * math.sin(a), deck(1.4) + .38 + rng.random() * .15), [(.01, 0), (.09, .04), (.09, .12), (.01, .16)], 'cork', 8)
for s in (1, -1): S.lathe((11.4, s * (S.half(11.4, top(11.4)) + .03), top(11.4) - .3), [(.24, -.06), (.31, 0), (.24, .06), (.17, 0), (.24, -.06)], 'canvas', 16, (0, 1, 0), False)
S.crew(5.4, 1.35, deck(5.4), 1.2, mat='oilskin'); S.crew(8.0, -1.2, deck(8), 2.6, mat='wool'); S.crew(10.2, .95, deck(10.2), -.6, mat='oilskin')
S.bulb(8.36 + .12, 0, m + 5.2, 3); S.bulb(3.4, 1.1, z + 1.9); S.bulb(3.4, -1.1, z + 1.9)
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048))); S.write_lamps()
