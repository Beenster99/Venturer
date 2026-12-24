"""German light cruiser Karlsruhe, April 1940, traced from published side and plan views of her class after rebuilding: two funnels, a slim tube
mast, one triple 150 mm turret forward and two aft set off the centre line. 174.0 m by 16.6 m."""
from warship import *
S = Warship('karlsruhe', 174.0); L = 174.0; BREAK = 89.5
low = curve([0, 30, 90], [4.3, 4.25, 4.4]); top = curve([85, 120, 145, 162, 174], [7.05, 7.05, 7.25, 7.75, 8.4])
S.lines(16.6, curve([0, 3, 12, 28, 125, 162, 168, 174], [-.4, -1.1, -3.6, -5.8, -6.0, -5.9, -5.2, -1.6]), curve([-6, -4, 0, 4, 8.4], [166, 168.4, 170.6, 172.2, 174]), curve([-5.8, -1, 0, 4.3], [18, 3.6, 2.4, -.15]), 80, (1.75, .64), 1.45, .42, .15)
aft, fwd = S.stations(None, BREAK), S.stations(BREAK, None)
S.sides(aft, low); S.sides(fwd, top); S.weather_deck(aft, low, 'wood'); S.weather_deck(fwd, top, 'wood'); S.deck_break(BREAK, low, top, 5.6)
S.strake(28, 151, 1.7, .14); S.strake(92, 166, lambda x: 4.5, .05); S.scuttles(np.arange(5, 88, 2.2), 3.3, .19); S.scuttles(np.arange(91, 168, 2.4), 6.0, .19); S.scuttles(np.arange(92, 166, 2.4), 3.6, .19)
S.anchors(168.4, 5.9, 160.5, top, 1.55); S.screws(8.0, (2.9, -2.9), -4.2, 2.05); S.box(3.6, 7.0, -.18, .18, -5.6, -.6, 'hull')
S.deck_gear(low, (8, 22, 60, 84), ((20.6, 0), (14, 1.8), (14, -1.8)), ((26, 2.6),)); S.deck_gear(top, (98, 122, 151, 165), ((153.4, 0), (155.4, 1.8), (155.4, -1.8), (149.8, 0)), ((151.4, 2.4), (151.4, -2.4)))
S.deck_rail([1.0] + list(np.arange(4, 88, 6.0)) + [88.8], low, .15); S.deck_rail([90] + list(np.arange(95, 168, 6.0)) + [170, 172.8], top, .15)
for s in (1, -1):
    p = [(152.4 - 1.5 * t * t, s * t * 5.6, top(152) + .15) for t in np.linspace(0, 1, 7)]
    for a, b in zip(p[:-1], p[1:]): S.add([a, b, (b[0] + .35, b[1], b[2] + 1.1), (a[0] + .35, a[1], a[2] + 1.1)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)
# ---- three triple turrets, the after pair set to port and to starboard ----
TURRET = [(3.7, .45), (3.9, 1.3), (2.2, 2.9), (0, 3.15), (-3.9, 2.9)]
def turret(name, x, y, z, face):
    S.shield_gun(name, x, z, face, TURRET, 3.0, .125, 8.3, 3, 1.75, y=y, twin=(-1.5, 0, 1.5), back=True); S.part(name)
    S.lathe((x - face * 1.6, y, z + 3.0), [(.55, 0), (.55, .35), (.3, .5)], 'paint', 16); S.box(x - face * 2.6 - .5, x - face * 2.6 + .5, y - 3.6, y + 3.6, z + 2.0, z + 2.65, 'paint'); S.part('body')
turret('gun_aft', 33.2, 1.0, low(33), -1); turret('gun_aft_2', 47.4, -1.2, 7.3, -1); turret('gun_fore', 144.0, 0, top(144), 1)
# ---- after deckhouse, with its wide platform for the anti-aircraft guns ----
A = 7.2
S.house(mirrored([(40.6, 1.6), (41.6, 3.6), (44.0, 5.0), (50, 5.3), (89.6, 5.4), (89.6, .001)]), 4.2, A, port_x=np.arange(46, 88, 2.4), doors=(52, 60.6, 70, 79, 86), ports=6.0)
S.deck(mirrored([(64.5, 5.2), (69.4, 8.0), (73.6, 8.0), (80.5, 5.2), (80.5, .001)]), A + .06, 'wood', .2, 'paint'); 
for s in (1, -1): S.rail([(64.6, s * 5.3, A), (69.4, s * 7.9, A), (73.6, s * 7.9, A), (80.4, s * 5.3, A)]); [S.rod((x, s * 7.4, A - .1), (x, s * 6.6, low(x)), .1, 'paint') for x in (70, 73.2)]
S.house(mirrored([(65.0, 1.6), (66.4, 2.8), (82.4, 3.2), (82.8, .001)]), A, 9.4, port_x=np.arange(67.5, 82, 2.0), doors=(74.4,), ports=8.6)
S.house(mirrored([(69.4, 2.0), (76, 2.6), (80, 2.4), (80, .001)]), 9.4, 11.0, port_x=(71, 73), doors=(), ports=10.4)
S.lathe((72.2, 0, 11.0), [(1.3, 0), (1.2, .8), (1.7, .95), (1.7, 1.15)], 'paint', 26); S.rangefinder('director_aft', 72.2, 12.1, 3.0, 1.4, 1.3)
S.lathe((77.5, 0, 11.0), [(1.1, 0), (1.05, 3.0), (1.6, 3.1), (1.6, 3.3)], 'paint', 24); S.light('searchlight_aft', 77.5, 0, 14.3, .8); S.rod((80.6, 0, 9.3), (80.6, 0, 16.6), .08, 'paint'); S.yard((80.6, 0, 15.8), 1.6, .05)
AA = [(1.5, .3), (1.7, 1.0), (1.2, 2.2), (.3, 2.5), (-1.3, 2.5)]
for x, y, n in ((59.0, 0, 'c'), (72.0, 6.0, 's'), (72.0, -6.0, 'p')): S.shield_gun('flak_aft_' + n, x, A + .1, -1, AA, 1.4, .072, 4.3, 16, 1.6, y=y, twin=.36)
# ---- funnels, mainmast, catapult ----
S.house(mirrored([(89.8, 3.2), (100.8, 3.2), (100.8, .001)]), 7.0, 8.9, port_x=(92, 98), doors=(95,), ports=8.2, rail=False); S.funnel(95.0, 8.8, 18.4, 2.95, 1.75, .0, 1.2, .10, .4)
S.house(mirrored([(111.2, 3.0), (120.4, 3.0), (120.4, .001)]), 7.0, 8.9, port_x=(113, 118.6), doors=(115.8,), ports=8.2, rail=False); S.funnel(115.8, 8.8, 20.2, 2.8, 1.75, .0, 1.2, .10, .4)
m = S.tripod(91.7, 8.8, 29.0, 42.0, (2.4, 1.7), True, .27, 0); S.yard(m(27.6), 4.0, .08); S.deck(circ(91.7, 1.1), 27.2, 'deck', .12, 'paint'); S.rail([(x, y, 27.2) for x, y in circ(91.7, 1.0, 8)], closed=True)
S.lathe((104.8, 0, 7.05), [(1.5, 0), (1.3, .4), (1.3, 2.5)], 'paint', 24); S.part('catapult', (104.8, 0, 10))
for y in (-.65, .65):
    S.rod((98.4, y, 10.5), (111.0, y, 10.5), .1, 'metal'); S.rod((99, y, 9.75), (110.4, y, 9.75), .1, 'metal')
    for k in range(10): S.rod((98.8 + k * 1.2, y, 9.75 if k % 2 else 10.5), (100 + k * 1.2, y, 10.5 if k % 2 else 9.75), .055, 'metal', seg=5)
for k in range(8): S.rod((98.8 + k * 1.7, -.65, 10.5), (98.8 + k * 1.7, .65, 10.5), .055, 'metal', seg=5)
S.part('body')
for s in (1, -1):
    S.lathe((98.2, s * 5.0, 7.05), [(.6, 0), (.5, .4), (.42, 6.6), (.5, 6.9)], 'paint', 16); j0, j1 = np.array([98.2, s * 5.0, 8.6]), np.array([107.6, s * 5.6, 18.6])
    for dy, dz in ((-.28, 0), (.28, 0), (0, .5)): S.rod(j0 + [0, dy, dz], j1, .08, 'paint', seg=6)
    for k in range(9):
        q = j0 + (j1 - j0) * k / 9; w = 1 - k / 9
        for a, b in (((-.28, 0), (.28, 0)), ((.28, 0), (0, .5)), ((0, .5), (-.28, 0))): S.rod(q + [0, a[0] * w, a[1] * w], q + [0, b[0] * w, b[1] * w], .04, 'paint', seg=4)
    S.wires((j1, (98.2, s * 5.0, 13.9)), (j1, (j1[0], j1[1], 15.4)))
    for x, y, ln, bm in ((103.6, 5.7, 9.6, 2.6), (92.6, 5.6, 7.6, 2.2)): S.boat(x, s * y, 7.65, ln, bm); [S.box(x + d - .1, x + d + .1, s * y - .75, s * y + .75, 7.0, 7.85, 'paint') for d in (-2, 2)]
    S.tubes('tubes_aft_' + ('s' if s > 0 else 'p'), 83.0, s * 6.9, low(83) + .1, 3, 7.4, .3, .7); S.tubes('tubes_fore_' + ('s' if s > 0 else 'p'), 113.6, s * 5.7, 7.15, 3, 7.4, .3, .7)
    for x, z in ((95.0, 14.4), (115.8, 15.6)): S.deck([(x - 1.6, s * 1.7), (x + 1.6, s * 1.7), (x + 1.3, s * 3.6), (x - 1.3, s * 3.6)][::s], z, 'deck', .12, 'paint'); S.rail([(x - 1.6, s * 1.9, z), (x - 1.3, s * 3.5, z), (x + 1.3, s * 3.5, z), (x + 1.6, s * 1.9, z)]); S.light('light_%d%s' % (x, 's' if s > 0 else 'p'), x, s * 2.9, z, .62); S.rod((x, s * 3.4, z - .1), (x, s * 1.7, z - 2.0), .08, 'paint')
    for x in (55.4, 87.0, 124.6): S.gun_aa(x, s * 4.4, A if x < 90 else 9.4, 2, 2.2, 32, -1 if x < 100 else 1)
    for x, y in ((109.6, 1.7), (110.4, 2.8), (101.8, 2.2), (90.6, 2.6)): S.cowl(x, s * y, 7.05 if x > 101 else 8.9, 1.2, .38)
    S.box(116, 119.6, s * 6.9 - .35, s * 6.9 + .35, 7.05, 8.0, 'paint'); S.raft(121.8, s * 4.0, 10.4, 2.6, 1.4, tilt=s * 1.3); S.raft(76.5, s * 3.1, 8.4, 2.6, 1.4, tilt=s * 1.3)
# ---- bridge and the slim tube mast ----
S.house(mirrored([(119.8, 3.0), (121, 5.2), (136.6, 5.6), (139.4, 3.8), (140.2, 1.8), (140.2, .001)]), 7.0, 9.4, port_x=np.arange(122, 137, 2.0), doors=(126.6, 134), ports=8.5)
S.house(mirrored([(121.4, 2.8), (136.0, 4.0), (138.8, 2.8), (139.6, 1.4), (139.6, .001)]), 9.4, 11.6, port_x=np.arange(127, 136, 1.8), doors=(125,), ports=10.7)
S.house(mirrored([(127.4, 2.6), (131.0, 2.8), (131.0, .001)]), 11.6, 13.4, port_x=(), doors=(129,)); br = mirrored([(131.2, 2.9), (136.4, 3.2), (138.2, 2.2), (138.9, 1.0), (139.0, .001)]); S.prism(br, 11.6, 13.7, 'paint', top='deck'); S.windows(br, 12.75, 13.4, 1, 6, 133, .55, .18)
wing = mirrored([(130.0, 3.0), (131.6, 3.2), (131.8, 8.2), (133.4, 8.2), (133.8, 3.5), (138.0, 2.6), (139.6, 1.2), (139.8, .001)]); S.deck(wing, 13.8, 'deck', .14, 'paint'); S.bulwark(wing, 13.8, 1.05)
for s in (1, -1): S.rod((132.6, s * 7.8, 13.7), (132.2, s * 4.0, 9.8), .1, 'paint'); S.box(130.6, 131.0, s * 2.85 - .12, s * 2.85 + .12, 12.4, 12.85, 'red' if s < 0 else 'green'); S.gun_aa(123.0, s * 2.0, 11.65, 1, 1.4, 38); S.ladder((123.7, s * .5, 11.6), (123.8, s * .5, 25.0))
S.lathe((135.0, 0, 13.8), [(1.35, 0), (1.35, .9), (1.6, 1.0), (1.6, 1.15)], 'paint', 26); S.rangefinder('director', 135.0, 14.95, 3.0, 1.4, 1.35)
S.lathe((125.2, 0, 11.6), [(1.35, 0), (1.25, 3), (1.1, 8), (1.0, 14.2)], 'paint', 28)
for z, r, dx in ((16.4, 2.5, .7), (19.4, 1.9, .9), (22.8, 1.8, -.3)): S.deck(circ(125.2 + dx, r, 22), z, 'deck', .16, 'paint'); S.bulwark(circ(125.2 + dx, r, 22), z, .95)
S.light('searchlight', 127.0, 0, 19.5, .75); S.lathe((125.4, 0, 25.6), [(1.2, 0), (2.4, .2), (2.4, .4)], 'paint', 28); S.rail([(x, y, 26.0) for x, y in circ(125.4, 2.3, 12)], closed=True); S.lathe((125.4, 0, 26.0), [(1.2, 0), (1.2, .9)], 'paint', 22); S.rangefinder('director_top', 125.4, 26.9, 3.1, 1.45, 1.4)
f = S.tripod(123.0, 22.8, 33, 36.6, (.6, .3), False, .16, 0); S.yard(f(31.6), 3.8, .07); S.yard(f(34), 1.9, .05)
for s in (1, -1):
    S.aerial((123, s * 3.2, 31.6), (91.7, s * 3.0, 27.6), 1.4, 12); S.wires((m(28), (84, s * 2.8, 9.4)), (m(28), (81, s * 2.8, 9.4)), (f(31), (121, s * 2.6, 11.7)))
    for k in range(5): S.wires(((123, s * (1.2 + .5 * k), 31.6), (124.4 + .2 * k, s * 2.6, 14.2)), r=.01)
S.wires((m(41), (123, 0, 36)), (f(36), (172, 0, 10.4)), (m(38), (2, 0, 9.4))); S.rod((172.4, 0, 8.3), (172.8, 0, 13.0), .06, 'paint'); S.rod((1.0, 0, 4.3), (-3.0, 0, 10.6), .08, 'paint')
S.men((138.4, .9, 13.8, 0, 'look'), (138.5, -.7, 13.8, .2, 'look'), (132.6, 7.4, 13.8, 1.4, 'look'), (132.6, -7.3, 13.8, -1.3, 'look'), (126.8, 1.4, 16.4, .5, 'look'), (125.6, -1.4, 22.8, -.6, 'look'), *[(x, y, top(x) + .15, a) for x, y, a in ((157, 2.2, 2.6), (150, -3.0, .4), (163, 1.0, 0), (104, -7.6, -1.5), (121, 6.9, 1.4))], *[(x, y, low(x) + .15, a) for x, y, a in ((24, 2.4, 3), (22.6, -2.6, 2.8), (12, 1.2, 3.2), (64, 7.0, 1.4), (52, -6.8, -1.5))], (62.0, 3.0, A, 2.8), (76, 4.6, A, 1.2), (98.6, 1.6, 8.9, .4))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
