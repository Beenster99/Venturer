"""A small single-hold coasting steamer with engine, funnel and bridge aft. A type, not one named ship: no plan was at hand, the layout is a composite of
North Sea and Mediterranean coasters of the 1920s. 55 m by 8.9 m. decoy_steamer.py builds the same ship with guns behind the deck cargo and in the steering house."""
from warship import *
D = getattr(Warship, 'decoy', False); S = Warship('decoy_steamer' if D else 'coaster', 55); L = 55; Q, FC = 19.0, 45.4
main = curve([0, 19, 30, 45, 55], [1.75, 1.45, 1.45, 1.9, 2.7]); isle = lambda x: main(x) + 2.0
S.lines(8.9, curve([0, 1.5, 4.5, 7, 50, 53.6, 55], [-.6, -1.2, -3.2, -3.5, -3.4, -3.3, -2.7]), curve([-3.5, -2.6, 0, 5], [53.6, 54.3, 54.7, 55]), curve([-3.5, -1.4, -.4, .4, 1.2, 3.8], [5.6, 3.9, 2.6, 1.2, .3, -.2]), 27, (2.7, .52), 1.4, .34, 0)
for a, b, h in ((None, Q, isle), (Q, FC, main), (FC, None, isle)): xs = S.stations(a, b, 1.6); S.sides(xs, h); S.weather_deck(xs, h, 'wood' if h is isle else 'deck', .12)
for x in (Q, FC): S.bulkhead(x, main, isle, (-.45, .45) if x == FC else (0,))
for s in (1, -1):       # bulwarks along the well deck
    xs = np.linspace(Q, FC, 14); r = [[(x, s * (S.half(x, main(x)) + .01), main(x) - .02), (x, s * (S.half(x, main(x)) + .01), main(x) + 1.0), (x, s * (S.half(x, main(x)) - .07), main(x) + 1.0), (x, s * (S.half(x, main(x)) - .07), main(x) - .02)] for x in xs]
    S.loft(r if s > 0 else [q[::-1] for q in r], 'hull', cap=False, closed=False); S.pipe([(x, s * (S.half(x, main(x)) - .03), main(x) + 1.02) for x in xs], .07, 'hull', 6)
    for x in np.arange(Q + 1.6, FC - 2, 3.9): S.box(x, x + 1.0, s * S.half(x, main(x)) - .02, s * S.half(x, main(x)) + .02, main(x) + .08, main(x) + .4, 'dark')
S.strake(1.5, 53, 1.2, .08); S.scuttles((2.6, 4.2, 6, 8, 10.6, 13, 15.4), lambda x: main(x) + 1.05, .15); S.scuttles((47, 49), lambda x: main(x) + 1.05, .15)
S.anchors(52.6, 3.2, 50.4, isle, .75); S.screws(3.6, (0,), -2.2, 1.25, 4); S.add([(x, y, z) for y in (-.09, .09) for x, z in ((2.7, -.5), (2.8, -3.3), (1.2, -3.2), (1.3, -.5))], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], 'hull', False, solid=True)
S.deck_rail((.7, 2, 5, 9, 13, 18.6), isle, .12); S.deck_rail((FC + .3, 48, 51, 53.4, 54.6), isle, .12); S.deck_gear(isle, (1.6, 17.6, 47, 53), ((48.6, 0),), ((49.6, 1.4), (49.6, -1.4))); S.deck_gear(main, (21, 43.6))
S.hatch(20.8, 32.8, 2.5, main(27), 1.05)
# ---- mast with two derricks at the break of the hold ----
z = main(35); S.box(34.3, 36.5, -1.4, 1.4, z, z + .35, 'metal'); S.rod((35.2, 0, z), (34.9, 0, 13.0), .23, 'mast', r1=.17, seg=14); S.rod((34.9, 0, 13.0), (34.75, 0, 17.6), .1, 'mast', r1=.045, seg=10); S.ladder((35.5, 0, z + .4), (35.15, 0, 12.6))
for s in (1, -1):
    S.derrick((34.8, s * .7, z + 1.4), (24.5, s * 1.1, z + 2.6), (34.9, s * .3, 12.7), .13); S.rod((35.2, s * .7, z + .3), (34.8, s * .7, z + 1.5), .1, 'metal'); S.rod((24.5, -1.4, z + 1.2), (24.5, 1.4, z + 1.2), .06, 'metal')
    S.lathe((36.0, s * 1.0 - .4, z + .8), [(.32, 0), (.32, .07), (.17, .09), (.17, .7), (.32, .72), (.32, .8)], 'metal', 14, (0, 1, 0))
    for k in range(3): S.wires(((34.9, s * .15, 12.8), (33.4 + k * 1.6, s * (S.half(35, z) - .1), z + 1.0)), r=.016)
S.wires(((34.75, 0, 17.3), (54.5, 0, 5.6)), ((34.75, 0, 17.3), (10.6, 0, 12.2)))
# ---- engine casing, funnel, cabins and wheelhouse, all aft ----
P = isle(10) - .05
S.house(mirrored([(7.2, 1.9), (13.8, 1.9), (13.8, .001)]), P, 6.0, port_x=(8.4, 12.4), doors=(10.4,), ports=5.1); S.box(11.6, 13.4, -.9, .9, 6.05, 6.5, 'paint'); S.box(11.8, 13.2, -.7, .7, 6.5, 6.6, 'dark')
S.funnel(9.6, 6.05, 12.6, .78, .72, .05, .95, 0, .15)
S.house(mirrored([(13.8, 2.9), (17.2, 2.9), (17.7, 1.9), (17.8, .001)]), P, 6.0, port_x=(14.7, 16.4), doors=(15.5,), ports=5.1)
wh = mirrored([(14.6, 1.75), (16.7, 1.75), (17.2, 1.1), (17.3, .001)]); S.prism(wh, 6.0, 8.2, 'wood', top='deck'); S.windows(wh, 7.1, 7.75, 1, 5, 15.5, .5, .15)
w = mirrored([(14.4, 1.9), (15.2, 1.9), (15.2, 4.3), (16.8, 4.3), (17.3, 2.3), (17.9, 1.4), (18.0, .001)]); S.deck(w, 6.12, 'wood', .1, 'paint'); S.bulwark(w, 6.1, 1.05); S.deck([(x + (.2 if x > 16 else -.2), y * 1.1) for x, y in wh], 8.32, 'deck', .1, 'paint'); S.lathe((15.8, 0, 8.32), [(.16, 0), (.14, .8), (.24, .9), (.24, 1.1), (.08, 1.25)], 'brass', 14)
for s in (1, -1):
    S.rod((16.0, s * 4.1, 6.0), (16.0, s * 3.9, P), .06, 'paint'); S.box(15.7, 16.1, s * 4.35 - .08, s * 4.35 + .08, 6.5, 6.9, 'red' if s < 0 else 'green'); S.boat(10.4, s * 3.1, P + .45, 4.9, 1.75); S.davits(10.4, s * 3.0, P + .05, s, 4.9, 2.5)
    for d in (-1.3, 1.3): S.box(10.4 + d - .07, 10.4 + d + .07, s * 3.1 - .6, s * 3.1 + .6, P, P + .6, 'paint')
    S.cowl(13.0, s * 1.45, 6.05, 1.7, .33); S.cowl(7.7, s * 1.3, 6.05, 1.2, .27)
# ---- a big crated load on the fore deck, and the steering house on the poop ----
def boxed(name, x0, x1, w, z0, z1, mat, lid):
    """Four walls and a lid, each a part of its own hinged at its foot, so that a ship with something to hide can drop them."""
    for n, a, b, c, d in (('p', x0, x1, -w, -w + .06), ('s', x0, x1, w - .06, w), ('f', x1 - .06, x1, -w + .07, w - .07), ('a', x0, x0 + .06, -w + .07, w - .07)):
        S.part('cover_%s_%s' % (n, name), ((a + b) / 2, (c + d) / 2, z0)); S.box(a, b, c, d, z0, z1, mat)
        o = {'p': -1, 's': 1, 'f': 1, 'a': -1}[n]
        for q in np.linspace(0, 1, 6 if n in 'ps' else 4):      # battens
            if n in 'ps': x = a + .06 + (b - a - .12) * q; y = (c if o < 0 else d); S.box(x - .06, x + .06, y - .035, y + .035, z0, z1, 'trim')
            else: y = c + (d - c) * q; x = (a if o < 0 else b); S.box(x - .035, x + .035, y - .06, y + .06, z0, z1, 'trim')
    S.part('cover_top_' + name, ((x0 + x1) / 2, 0, z1)); S.box(x0 - .08, x1 + .08, -w - .08, w + .08, z1, z1 + .08, lid); S.part('body')
zf = main(40) + .35; S.box(37.0, 43.0, -1.9, 1.9, main(38), zf, 'wood'); boxed('fore', 37.2, 42.7, 1.75, zf, zf + 2.35, 'crate', 'canvas')
za = isle(4) + .08; boxed('aft', 1.5, 6.4, 1.6, za, za + 2.3, 'paint', 'deck')
if D: S.shield_gun('gun_fore', 38.6, zf - .05, 1, SHIELD_105, .95, .055, 3.2, 2, 1.25); S.shield_gun('gun_aft', 5.3, za - .05, -1, SHIELD_105, .95, .055, 3.2, 2, 1.25)
S.rod((.3, 0, 3.7), (-.7, 0, 6.6), .045, 'mast'); S.rod((54.5, 0, 4.6), (54.7, 0, 6.8), .04, 'mast')
S.men((16.4, 3.0, 6.12, 0, 'look'), (15.6, -3.4, 6.12, -.9), (29, 3.6, main(29), 1.3), (44.2, -2.4, main(44), 2.8), (50.2, 1.4, isle(50), .5), (8, -2.4, P, -1.4))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
