"""A steam trawler of the 1930s, taken up as an auxiliary patrol vessel: 42 m by 7.4 m, one gun on the bow, tall funnel behind the wheelhouse.
A type, not one named ship. She also lies on the sea floor as the smaller wreck."""
from warship import *
S = Warship('trawler', 42); L = 42.0
top = curve([0, 5, 14, 24, 33, 42], [2.35, 1.75, 1.35, 1.55, 2.7, 4.1])
S.lines(7.4, curve([0, 1.6, 3.4, 4.4, 36, 40, 42], [.2, -.6, -1.6, -3.7, -3.0, -2.6, -1.4]), curve([-3, -1.5, 0, 2, 4.1], [39.4, 40.6, 41.2, 41.6, 42]), curve([-3.6, -1.2, 0, 1.2, 2.3], [5.2, 3.6, 2.2, .7, -.1]), 22, (2.0, .5), 1.4, .6, .16)
xs = S.stations(step=1.3); S.sides(xs, top); S.weather_deck(xs, top, 'wood', .16)
for s in (1, -1):        # bulwarks all round with freeing ports
    q = np.linspace(.6, 41.2, 34); h = lambda x: S.half(x, top(x)); r = [[(x, s * (h(x) + .01), top(x) - .02), (x, s * (h(x) + .03), top(x) + .85), (x, s * max(h(x) - .06, .01), top(x) + .85), (x, s * max(h(x) - .06, .01), top(x) - .02)] for x in q]
    S.loft(r if s > 0 else [p[::-1] for p in r], 'hull', cap=False, closed=False); S.pipe([(x, s * h(x), top(x) + .87) for x in q], .08, 'wood', 6)
    for x in np.arange(8, 30, 3.1): S.box(x, x + .9, s * h(x) - .04, s * h(x) + .04, top(x) + .08, top(x) + .34, 'dark')
    for x in (13.0, 27.2):       # the gallows that carried her trawl boards
        y = s * (h(x) - .35); S.pipe([(x - .9, y, top(x)), (x - .7, y, top(x) + 2.0), (x - .3, y, top(x) + 2.6), (x + .3, y, top(x) + 2.6), (x + .7, y, top(x) + 2.0), (x + .9, y, top(x))], .11, 'paint', 8); S.lathe((x, y - .06, top(x) + 2.2), [(.22, 0), (.22, .12)], 'metal', 14, (0, 1, 0))
S.strake(3, 39, .9, .1); S.scuttles((36, 37.4, 38.8), 2.1, .15); S.anchors(39.6, 2.4, 37.2, top, .7); S.screws(4.0, (0,), -2.0, 1.25, 4); S.box(1.7, 3.0, -.09, .09, -3.3, -.4, 'hull')
S.deck_gear(top, (4, 11, 30, 38), ((33.6, 0),), ((35.2, 1.0), (35.2, -1.0))); S.hatch(28.4, 31.6, 1.3, top(30), .6)
# winch before the wheelhouse
S.box(23.4, 25.0, -1.4, 1.4, top(24), top(24) + .35, 'metal'); S.lathe((24.2, -1.7, top(24) + .85), [(.3, 0), (.6, .06), (.6, .16), (.24, .2), (.24, 1.5), (.6, 1.54), (.6, 1.86), (.24, 1.9), (.24, 3.2), (.6, 3.24), (.6, 3.34), (.3, 3.4)], 'metal', 18, (0, 1, 0))
D = 1.4
S.house(mirrored([(6.6, 1.6), (7.2, 2.1), (22.0, 2.1), (22.0, .001)]), D - .1, 3.5, port_x=(9, 11, 13.6, 16.4, 19), doors=(12.2, 20.6), ports=2.8, r=.13)
S.house(mirrored([(18.0, 1.7), (22.4, 1.7), (22.9, .9), (23.0, .001)]), 3.5, 5.4, port_x=(19.2, 21), doors=(20.1,), ports=4.7, rail=False, r=.13)
wh = mirrored([(19.2, 1.8), (22.6, 1.8), (23.2, 1.0), (23.3, .001)]); S.prism(wh, 5.4, 7.5, 'wood', top='deck'); S.windows(wh, 6.45, 7.1, 1, 4, 20); S.deck([(x, y * 1.08) for x, y in wh], 7.62, 'deck', .1, 'paint'); S.lathe((21, 0, 7.6), [(.18, 0), (.15, .8), (.24, .9), (.24, 1.1), (.06, 1.2)], 'brass', 14)
S.funnel(16.6, 3.5, 9.3, .8, .75, .05, 1.0, 0, .2); S.box(9.2, 11.6, -.9, .9, 3.5, 4.2, 'paint')
for x, y in ((14.8, 1.2), (14.8, -1.2), (18, 1.4), (18, -1.4)): S.cowl(x, y, 3.5, 1.1, .3)
S.boat(9.6, 0, 4.2, 4.8, 1.7); S.davits(9.6, 1.0, 3.5, 1, 4.8, 2.4)
for x, z, h in ((32.4, top(32), 14.6), (7.4, 3.5, 11.6)): S.rod((x, 0, z - .2), (x - .3, 0, h), .19, 'mast', r1=.08, seg=12); [S.wires(((x - .25, 0, h - 1.4), (x - 1.0 + k, s * 1.7 if x < 10 else s * (S.half(x - 1 + k, 2.5) - .1), z + (.1 if x < 10 else .7))), r=.012) for s in (1, -1) for k in (0, 1, 2)]
S.derrick((32.1, 0, top(32) + .6), (25.6, .4, 7.8), (32.1, 0, 13.4), .1); S.aerial((32.1, 0, 14.4), (7.1, 0, 11.4), .8, 8); S.wires(((32.1, 0, 14.2), (41.6, 0, 5.0)))
S.lathe((36.6, 0, top(36.6)), [(1.4, 0), (1.4, 1.0), (1.6, 1.1), (1.6, 1.2)], 'paint', 24); S.shield_gun('gun_fore', 36.6, top(36.6) + 1.2, 1, SHIELD_105, .85, .055, 3.2, 6)
S.part('flak_aft', (5.0, 0, 3.4)); S.part('body'); S.lathe((5.0, 0, 1.6), [(.9, 0), (.9, 1.6), (1.2, 1.7), (1.2, 1.8)], 'paint', 20); S.part('flak_aft', (5.0, 0, 3.4)); S.gun_aa(5.0, 0, 3.4, 1, 1.5, 35, -1); S.part('body')
S.charge_rack(.4, 3.4, .0, lambda x: top(x) + .02)
S.men((22.6, 1.1, 5.4 + 2.2, .2, 'look'), (35.0, 1.0, top(35), .3), (26.6, 2.2, top(26), 1.4), (3.6, 1.2, top(3.6), 3))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
