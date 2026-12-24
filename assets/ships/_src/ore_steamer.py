"""A typical coal-burning ore steamer of about 5,000 gross tons, as ran down the Norwegian coast: three islands, straight stem, tall thin funnel,
loaded deep. A type, not one named ship, so the layout is a composite. 118 m by 16.2 m."""
from warship import *
N = getattr(Warship, 'neutral', False)      # neutral_steamer.py builds the same ship without guns, with lamps
S = Warship('neutral_steamer' if N else 'ore_steamer', 118); S.port = 'cabin' if N else 'dark'; L = 118; PO, B0, B1, FC = 13.0, 46.0, 69.0, 106.5
main = curve([0, 20, 59, 95, 118], [2.7, 2.15, 1.95, 2.3, 3.5]); isle = lambda x: main(x) + 2.45
S.lines(16.2, curve([0, 3, 9, 15, 108, 115, 118], [-1.4, -2.6, -6.4, -7.1, -7.1, -7.0, -6.2]), curve([-7.1, -5.5, 0, 6], [115.6, 116.9, 117.6, 118]), curve([-7.1, -3, -1, 0, 1.5, 5], [11, 7.5, 5.2, 2.8, .4, -.15]), 58, (3.1, .52), 1.6, .32, 0)
for a, b, top in ((None, PO, isle), (PO, B0, main), (B0, B1, isle), (B1, FC, main), (FC, None, isle)): xs = S.stations(a, b); S.sides(xs, top); S.weather_deck(xs, top, 'deck' if top is main else 'wood', .2)
for x in (PO, B0, B1, FC): S.bulkhead(x, main, isle)
for s in (1, -1):       # bulwarks along the well decks, with freeing ports
    for a, b in ((PO, B0), (B1, FC)):
        xs = np.linspace(a, b, 14); r = [[(x, s * (S.half(x, main(x)) + .01), main(x) - .02), (x, s * (S.half(x, main(x)) + .01), main(x) + 1.15), (x, s * (S.half(x, main(x)) - .09), main(x) + 1.15), (x, s * (S.half(x, main(x)) - .09), main(x) - .02)] for x in xs]
        S.loft(r if s > 0 else [q[::-1] for q in r], 'hull', cap=False, closed=False); S.pipe([(x, s * (S.half(x, main(x)) - .04), main(x) + 1.17) for x in xs], .09, 'hull', 6)
        for x in np.arange(a + 2.5, b - 2, 4.6): S.box(x, x + 1.4, s * S.half(x, main(x)) - .03, s * S.half(x, main(x)) + .03, main(x) + .1, main(x) + .5, 'dark')
S.strake(5, 112, 1.5, .09); S.scuttles(np.arange(4, 12, 2.0), 3.6, .2); S.scuttles(np.arange(48, 68, 2.4), 3.3, .2); S.scuttles((109, 111, 113), 4.4, .2)
S.anchors(114.4, 4.0, 110, isle, 1.3); S.screws(8.6, (0,), -4.4, 2.5, 4); S.add([(x, y, z) for y in (-.16, .16) for x, z in ((6.4, -1.2), (6.6, -6.8), (3.4, -6.6), (3.6, -1.2))], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], 'hull', False, solid=True)
S.deck_rail((1.2, 4, 8, 12.6), isle, .15); S.deck_rail((FC + .4, 109, 112, 115, 117.2), isle, .15); S.deck_rail((B0 + .3, 50, 56, 62, B1 - .3), isle, .15)
S.deck_gear(isle, (3, 10, 108, 115), ((108.4, 0),), ((107.4, 2.4), (107.4, -2.4), (11.6, 2.6), (11.6, -2.6))); S.deck_gear(main, (16, 43, 72, 103))
for a, b in ((17, 25), (32, 42.5), (73, 83.5), (90, 101)): S.hatch(a, b, 3.6, main((a + b) / 2), 1.0)
# ---- masts, derricks and winches between the hatches ----
for x, z in ((28.6, main(28)), (86.8, main(87))):
    S.box(x - 1.9, x + 1.9, -2.6, 2.6, z, z + 2.3, 'paint'); S.deck([(x - 2.1, -2.8), (x + 2.1, -2.8), (x + 2.1, 2.8), (x - 2.1, 2.8)], z + 2.4, 'deck', .1, 'paint')
    S.rod((x, 0, z), (x, 0, 18.5), .36, 'mast', r1=.26, seg=14); S.rod((x, 0, 18.5), (x, 0, 27.0), .16, 'mast', r1=.07, seg=10); S.box(x - .5, x + .5, -1.5, 1.5, 17.9, 18.1, 'mast'); S.ladder((x + .45, 0, z + 2.4), (x + .35, 0, 17.8))
    for s in (1, -1):
        for d, ln in ((1, 10.5), (-1, 9.5)): S.derrick((x + d * .6, s * 1.5, z + 3.0), (x + d * ln, s * 2.0, z + 4.4), (x + d * .3, s * 1.4, 18.0))
        S.lathe((x + 1.2, s * 1.7 - .6, z + 2.95), [(.45, 0), (.45, .08), (.24, .1), (.24, 1.1), (.45, 1.12), (.45, 1.2)], 'metal', 14, (0, 1, 0)); S.box(x - 1.6, x - .4, s * 1.8 - .5, s * 1.8 + .5, z + 2.4, z + 3.2, 'metal')
        for k in range(4): S.wires(((x, s * .2, 18.0), (x - 2.4 + k * 1.5, s * (S.half(x, z) - .15), z + 1.1)), r=.02)
S.lathe((86.8, 0, 16.2), [(.2, 0), (.6, .1), (.62, 1.1), (.56, 1.1), (.5, .15)], 'mast', 16, cap=False)
# ---- midships: engine casing, funnel, saloon and bridge ----
D = isle(58)
S.house(mirrored([(47.5, 3.6), (57.2, 3.6), (57.2, .001)]), D - .15, 6.9, port_x=(49, 51, 55), doors=(53,), ports=D + 1.6); S.box(49.6, 55.6, -2.2, 2.2, 6.9, 8.5, 'paint')
for x in (50.4, 51.8, 53.2): S.box(x, x + .9, -1.7, 1.7, 8.5, 8.75, 'dark')         # engine room skylight
S.funnel(57.0, 6.9, 20.2, 1.15, 1.1, .045, 1.5, 0, .25)
S.house(mirrored([(59.2, 5.0), (66.6, 5.0), (67.2, 3.6), (67.4, .001)]), D - .15, 7.0, port_x=(60.5, 62.2, 65), doors=(63.6,), ports=D + 1.6)
S.house(mirrored([(60.4, 3.9), (66.2, 3.9), (66.8, 2.8), (67.0, .001)]), 7.0, 9.4, port_x=(61.6, 64.6), doors=(63.1,), ports=8.6)
wh = mirrored([(62.4, 2.4), (65.9, 2.4), (66.5, 1.5), (66.6, .001)]); S.prism(wh, 9.4, 11.6, 'wood', top='deck'); S.windows(wh, 10.45, 11.15, 1, 5, 63)
w = mirrored([(62.0, 2.6), (63.6, 2.6), (63.6, 7.9), (66.0, 7.9), (66.6, 4.0), (67.2, 2.0), (67.3, .001)]); S.deck(w, 9.5, 'wood', .12, 'paint'); S.bulwark(w, 9.5, 1.1); S.deck([(x, y * 1.05) for x, y in wh], 11.75, 'deck', .1, 'paint'); S.rail([(x, y, 11.75) for x, y in wh], closed=True); S.lathe((64.6, 0, 11.75), [(.22, 0), (.18, .1), (.18, .9), (.3, 1.0), (.3, 1.25), (.1, 1.4)], 'brass', 16)
for s in (1, -1):
    S.rod((65.0, s * 7.6, 9.4), (65.0, s * 7.0, D), .08, 'paint'); S.box(64.4, 64.9, s * 7.95 - .1, s * 7.95 + .1, 9.9, 10.4, 'red' if s < 0 else 'green')
    for x in (49.2, 55.0): S.boat(x + 1.2, s * 5.2, 7.35, 5.5, 2.0); S.davits(x + 1.2, s * 5.0, 6.95, s, 5.5, 3.2); [S.box(x + 1.2 + d - .1, x + 1.2 + d + .1, s * 5.2 - .7, s * 5.2 + .7, 6.95, 7.5, 'paint') for d in (-1.7, 1.7)]
    S.deck([(47.4, s * 3.5), (59.0, s * 3.5), (59.0, s * 6.6), (47.4, s * 6.6)][::s], 6.95, 'deck', .1, 'paint'); S.rail([(47.5, s * 6.5, 6.95), (58.9, s * 6.5, 6.95)])
    for x in (48.4, 52, 58.6): S.rod((x, s * 6.4, D), (x, s * 6.4, 6.85), .06, 'paint', seg=6)
    for x, y, h, r in ((58.3, 2.6, 2.6, .5), (55.0, 2.7, 2.2, .45), (48.9, 2.4, 1.9, .42)): S.cowl(x, s * y, 7.0, h, r)
    S.raft(61, s * 5.15, 6.0, tilt=s * 1.3); N or S.gun_aa(61.2, s * 3.0, 9.5, 1, 1.4, 35)
# ---- poop: steering house, a gun on its platform ----
S.house(mirrored([(3.2, 2.6), (9.8, 3.4), (9.8, .001)]), isle(6) - .1, 7.4, port_x=(4.6, 6.4, 8.6), ports=6.4, doors=())
if not N: S.lathe((5.8, 0, 7.4), [(1.8, 0), (1.8, .3)], 'paint', 24); S.shield_gun('gun_aft', 5.8, 7.7, -1, SHIELD_105, 1.05, .07, 3.6)
S.aerial((28.6, 0, 26.5), (86.8, 0, 26.5), 1.6, 16); S.wires(((86.8, 0, 26), (117.4, 0, 7.4)), ((28.6, 0, 26), (1, 0, 9))); S.rod((117.5, 0, 6), (117.8, 0, 9), .05, 'mast'); S.rod((.6, 0, 5.1), (-1.0, 0, 8.6), .06, 'mast')
S.men((66.2, 3.2, 9.5, 0, 'look'), (65.4, -6.6, 9.5, -.8, 'look'), (65.8, 1.9, 9.5, 0), (110.6, 1.8, isle(110), 2.6), (104, 5.4, main(104), 1.4), (45, -5.6, main(45), -1.6), (22, 5.2, main(22), 1.2), (7.6, 1.6, 7.4, 3), (7.4, -1.7, 7.4, 2.8), (54.0, 5.9, 6.95, 1.5))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
