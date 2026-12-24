"""German heavy cruiser Prinz Eugen, 1942, traced from published side and plan views: clipper bow, one big capped funnel close to the tower,
four twin 203 mm turrets. 212.5 m overall, 21.7 m beam."""
from warship import *
S = Warship('prinz_eugen', 212.5); L = 212.5
top = curve([0, 20, 45, 110, 150, 175, 195, 212.5], [6.3, 6.0, 5.8, 5.8, 6.15, 7.0, 8.0, 9.0])
S.lines(21.7, curve([0, 4, 16, 34, 150, 198, 205, 212.5], [-.4, -1.3, -4.2, -7.0, -7.2, -7.1, -6.2, -1.5]), curve([-7.2, -5, 0, 5, 9], [201, 204.4, 207.0, 209.2, 212.5]), curve([-7, -1, 0, 6.3], [22, 3.4, 1.6, -.15]), 100, (1.75, .66), 1.5, .5, .1)
xs = S.stations(step=2.0); S.sides(xs, top, n=13); S.weather_deck(xs, top, camber=.3)
S.strake(14, 176, 2.3, .16); S.strake(6, 190, lambda x: top(x) - 1.5, .06)      # armour edge, boot line
S.scuttles(list(np.arange(9, 200, 2.6)), lambda x: top(x) - 1.0, .2); S.scuttles(list(np.arange(12, 60, 2.6)) + list(np.arange(135, 192, 2.6)), lambda x: top(x) - 3.0, .2)
S.anchors(204.0, 6.5, 194.0, top, 1.7); S.screws(9.5, (4.4, 0, -4.4), -4.6, 2.05); S.box(4.2, 8.4, -.2, .2, -6.6, -.8, 'hull')
S.deck_gear(top, (12, 26, 62, 105, 130, 178, 190, 200), ((30, 0), (24, 2.4), (24, -2.4), (181, 0), (185, 2.0), (185, -2.0), (176, 0)), ((34, 3), (34, -3), (178, 2.6), (178, -2.6)))
S.deck_rail([1.0] + list(np.arange(4, 209, 7.0)) + [211], top, .15)
for s in (1, -1):
    p = [(174.5 - 1.8 * t * t, s * t * 7.2, top(174) + .2) for t in np.linspace(0, 1, 7)]
    for a, b in zip(p[:-1], p[1:]): S.add([a, b, (b[0] + .4, b[1], b[2] + 1.2), (a[0] + .4, a[1], a[2] + 1.2)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)

# ---- main armament ----
TURRET = [(4.9, .55), (4.9, 1.5), (2.4, 3.35), (0, 3.6), (-4.9, 3.3)]
def turret(name, x, z, face, tall=0.0):
    if tall: S.lathe((x, 0, z), [(3.5, 0), (3.5, tall)], 'paint', 32)
    S.shield_gun(name, x, z + tall, face, TURRET, 3.5, .17, 9.6, 3, 1.95, twin=1.1, back=True)
    S.part(name)
    for y0, y1 in ((2.65, 4.45), (-4.45, -2.65)): S.box(x - face * 3.2 - .7, x - face * 3.2 + .7, y0, y1, z + tall + 2.2, z + tall + 3.0, 'paint')      # rangefinder ears
    S.part('body')
turret('gun_aft', 41.8, top(42), -1); turret('gun_aft_2', 53.0, 6.0, -1, 3.0); turret('gun_fore_2', 153.6, 6.1, 1, 3.0); turret('gun_fore', 165.2, top(165), 1)

# ---- long low superstructure deck ----
A = 9.0
S.house(mirrored([(47.0, .9), (49.5, 3.4), (57, 6.2), (78, 6.8), (118, 6.4), (134, 7.0), (146, 6.2), (157, 3.4), (159.2, .9)]), 5.7, A, port_x=np.arange(58, 146, 2.4), doors=(61, 74, 88, 104, 121, 133, 144), ports=7.7, r=.19)
# after superstructure
S.house(mirrored([(57.6, 2.2), (60, 4.0), (75.5, 4.2), (76.5, 3.0), (76.5, .001)]), A, 12.1, port_x=np.arange(61, 75, 2.0), doors=(68,), ports=10.7)
S.house(mirrored([(60.6, 2.0), (62, 3.0), (70, 3.0), (70, .001)]), 12.1, 14.4, port_x=(63, 65, 67), ports=13.4)
S.lathe((65.4, 0, 14.4), [(1.9, 0), (1.7, 1.6), (2.2, 1.7), (2.2, 1.95)], 'paint', 28); S.rangefinder('director_aft', 65.4, 16.4, 3.4, 1.8, 1.9); S.rod((65.2, 0, 18), (65.2, 0, 24), .07, 'paint')
S.box(71.5, 75.6, -1.6, 1.6, 12.1, 14.8, 'paint', .15)
# mainmast on its tower with the searchlight platform
S.house(mirrored([(79.4, 1.8), (80.4, 2.6), (86, 2.6), (87.2, 1.4), (87.2, .001)]), A, 17.6, ports=15.6, port_x=(81.4, 84.4), doors=(83,), rail=False)
S.deck(mirrored([(78.0, 2.8), (80, 4.0), (85.6, 4.0), (88, 2.4), (88, .001)]), 18.0, 'deck', .2, 'paint'); S.rail([(x, y, 18.0) for x, y in mirrored([(78.0, 2.8), (80, 4.0), (85.6, 4.0), (88, 2.4), (88, .001)])], closed=True)
for s in (1, -1): S.light('searchlight' if s > 0 else 'searchlight_p', 80.3, s * 2.4, 18.0, .85)
m = S.tripod(84.4, 18.0, 41, 50.6, (-2.4, 2.2), False, .34, 0); S.yard(m(39.6), 4.2, .09); S.deck(circ(84.4, 1.6), 28.4, 'deck', .14, 'paint'); S.rail([(x, y, 28.4) for x, y in circ(84.4, 1.5, 10)], closed=True); S.yard(m(28.8), 3.0, .08)
S.rod((84.4, 0, 28.2), (81.4, 0, 28.6), .1, 'paint'); S.rod((81.4, 0, 28.0), (81.4, 0, 31.4), .08, 'paint')
# four ball-shaped anti-aircraft directors
for x, z in ((84.4, 14.6), (125.2, 15.4)):
    for s in (1, -1):
        y = s * 5.5; S.lathe((x, y, A), [(1.5, 0), (1.35, .4), (1.25, z - A - .2), (1.75, z - A), (1.75, z - A + .3)], 'paint', 24); n = 'ball_%d%s' % (x, 's' if s > 0 else 'p'); S.part(n, (x, y, z + 1.9))
        S.lathe((x, y, z + .3), [(1.55 * math.sin(a) + .02, 1.55 * (1 - math.cos(a))) for a in np.linspace(.25, pi, 14)], 'paint', 24); S.rod((x, y - 1.95, z + 2.0), (x, y + 1.95, z + 2.0), .24, 'paint', seg=12); S.part('body')
# hangar, catapult, aircraft gear, cranes
S.prism([(88.6, -3.5), (106.5, -3.5), (106.5, 3.5), (88.6, 3.5)], A, 11.8, 'paint', top='deck'); S.box(88.5, 88.62, -2.9, 2.9, A + .1, 11.6, 'trim')
S.lathe((100.6, 0, 11.8), [(1.7, 0), (1.5, .5), (1.5, .9)], 'metal', 24); S.part('catapult', (100.6, 0, 12.8))
for y in (-.7, .7):
    S.rod((93.0, y, 13.6), (108.0, y, 13.6), .11, 'metal'); S.rod((93.6, y, 12.8), (107.4, y, 12.8), .11, 'metal')
    for k in range(12): S.rod((93.4 + k * 1.2, y, 12.8 if k % 2 else 13.6), (94.6 + k * 1.2, y, 13.6 if k % 2 else 12.8), .06, 'metal', seg=5)
for k in range(9): S.rod((93.4 + k * 1.8, -.7, 13.6), (93.4 + k * 1.8, .7, 13.6), .06, 'metal', seg=5)
S.part('body')
for s in (1, -1):
    S.lathe((108.2, s * 7.6, 5.8), [(.75, 0), (.6, .4), (.5, 5.2), (.6, 5.6)], 'paint', 18); j0, j1 = np.array([108.2, s * 7.6, 11.0]), np.array([120.2, s * 7.2, 17.2])       # crane jibs, stowed forward
    for dy, dz in ((-.35, 0), (.35, 0), (0, .6)): S.rod(j0 + [0, dy, dz], j1, .09, 'paint', seg=6)
    for k in range(9):
        q = j0 + (j1 - j0) * k / 9; w = 1 - k / 9
        for a, b in (((-.35, 0), (.35, 0)), ((.35, 0), (0, .6)), ((0, .6), (-.35, 0))): S.rod(q + [0, a[0] * w, a[1] * w], q + [0, b[0] * w, b[1] * w], .045, 'paint', seg=4)
    S.wires((j1, (108.2, s * 7.6, 15.0)), (j1, (j1[0], j1[1], 13.6)))
    for x, ln, bm in ((95.0, 9.5, 2.8), (112.6, 8.0, 2.4), (131.0, 9.0, 2.6)): S.boat(x, s * (7.9 if x > 120 else 5.2), A + .55 if x < 120 else 6.6, ln, bm); [S.box(x + d - .1, x + d + .1, s * (7.9 if x > 120 else 5.2) - .8, s * (7.9 if x > 120 else 5.2) + .8, A if x < 120 else 6.0, (A if x < 120 else 6.0) + .75, 'paint') for d in (-2, 2)]
    for x, f in ((72.4, -1), (91.6, -1), (139.0, 1)): S.lathe((x, s * 8.55, 5.8), [(1.7, 0), (1.6, 1.5)], 'paint', 24); S.shield_gun('flak_%s_%d%s' % ('fore' if f > 0 else 'aft', x, 's' if s > 0 else 'p'), x, 7.3, f, [(1.5, .3), (1.7, 1.0), (1.2, 2.3), (.3, 2.6), (-1.4, 2.6)], 1.55, .075, 4.4, 14, 1.6, y=s * 8.55, twin=.38, back=False)
    S.tubes('tubes_aft_' + ('s' if s > 0 else 'p'), 81.6, s * 8.7, 5.85, 3, 7.6); S.tubes('tubes_fore_' + ('s' if s > 0 else 'p'), 117.0, s * 8.9, 5.85, 3, 7.6)
    for x in (59.0, 78.4, 134.4, 148.4): S.lathe((x, s * 4.6, 9.05), [(1.25, 0), (1.25, .9)], 'paint', 20, cap=False); S.gun_aa(x, s * 4.6, 9.1, 2, 2.3, 32, -1 if x < 100 else 1)
    for x in (22, 188): S.quad20(x, s * 3.0, top(x) + .25, -1 if x < 100 else 1)
    for x in (64.5, 67.5, 121.6, 142.0): S.raft(x, s * (4.4 if x < 100 else 6.9), 10.4 if x < 100 else 7.7, 3.0, 1.6, tilt=s * 1.3)

# ---- funnel ----
S.house(mirrored([(107.4, 2.6), (109, 3.6), (119.6, 3.6), (120.6, 2.6), (120.6, .001)]), A, 11.6, doors=(114,), rail=False)
S.funnel(113.8, 11.6, 23.4, 4.5, 2.5, .0, 3.0, .30, .5)
for s in (1, -1):
    S.deck([(110.5, s * 2.4), (117.5, s * 2.4), (117.0, s * 5.0), (111.0, s * 5.0)][::s], 15.0, 'deck', .14, 'paint'); S.rail([(110.5, s * 2.6, 15), (111, s * 4.9, 15), (117, s * 4.9, 15), (117.5, s * 2.6, 15)]); S.light('light_mid_' + ('s' if s > 0 else 'p'), 114, s * 3.9, 15.0, .75)
    S.rod((112, s * 4.6, 14.9), (112, s * 2.4, 12.0), .09, 'paint'); S.rod((116, s * 4.6, 14.9), (116, s * 2.4, 12.0), .09, 'paint')
    S.pipe([(110.6, s * 1.9, 11.6), (110.6, s * 1.95, 24.4)], .16, 'paint'); S.pipe([(117.0, s * 1.9, 11.6), (117.0, s * 1.95, 25.4)], .13, 'paint')

# ---- forward superstructure: stepped house, armoured conning tower, bridge ----
S.house(mirrored([(121.6, 3.2), (123, 4.4), (143, 4.9), (147, 3.6), (147.8, 2.2), (147.8, .001)]), A, 11.9, port_x=np.arange(124.4, 145, 2.0), doors=(130, 140), ports=10.6)
S.house(mirrored([(123.0, 3.4), (141.5, 4.2), (145.4, 3.0), (146.4, 1.6), (146.4, .001)]), 11.9, 14.6, port_x=np.arange(126, 141, 1.9), doors=(133,), ports=13.4)
br = mirrored([(130.6, 3.4), (139.5, 3.7), (143.2, 2.7), (144.4, 1.4), (144.6, .001)]); S.prism(br, 14.6, 17.2, 'paint'); S.windows(br, 16.0, 16.75, 1, 6, 136, .62, .2); wing = mirrored([(131, 3.6), (138.2, 3.9), (138.4, 9.6), (140.2, 9.6), (140.6, 3.8), (144, 2.9), (145.3, 1.5), (145.5, .001)]); S.deck(wing, 17.3, 'deck', .14, 'paint'); S.bulwark(wing, 17.3, 1.1)
for s in (1, -1): S.rod((139.2, s * 9.2, 17.1), (138.6, s * 4.2, 13.0), .11, 'paint'); S.box(136, 136.5, s * 3.75 - .15, s * 3.75 + .15, 15.4, 15.9, 'red' if s < 0 else 'green')
S.lathe((137.4, 0, 17.3), [(1.9, 0), (1.9, 1.4), (1.7, 1.6)], 'paint', 28); S.rangefinder('director', 137.4, 18.9, 3.2, 1.6, 1.6); S.rod((137.4, 0, 20.5), (137.4, 0, 23.4), .06, 'paint')
# tower mast
def ring(cx, a, b, z, n=28): return [(cx + a * math.cos(t), b * math.sin(t), z) for t in np.linspace(0, 2 * pi, n, endpoint=False)]
S.loft([ring(127.4, 3.7, 3.0, 14.6), ring(127.4, 3.6, 2.9, 19.6), ring(127.2, 3.0, 2.5, 21), ring(127.0, 2.7, 2.3, 32)], 'paint')
def gallery(cx, a, b, z, h=1.05): o = [(p[0], p[1]) for p in ring(cx, a, b, 0, 24)]; S.deck(o, z, 'deck', .2, 'paint'); S.bulwark(o, z, h)
gallery(126.6, 5.0, 4.4, 20.8); gallery(127.0, 4.5, 3.9, 27.6); gallery(127.4, 3.4, 3.1, 24.2, .95)
adm = mirrored([(128.4, 2.0), (133.6, 1.7), (134.2, .8), (134.3, .001)]); S.prism(adm, 23.3, 25.4, 'paint', top='deck'); S.windows(adm, 24.35, 25.0, 1, 4, 130, .5, .16); S.rod((133, 0, 23.3), (129.6, 0, 20.9), .16, 'paint')
for s in (1, -1):
    for x in (124.6, 127.2, 129.6): S.porthole(x, s * 2.9 * math.sqrt(max(1 - ((x - 127.4) / 3.7) ** 2, .1)), 17.0, s)
    S.gun_aa(126.4, s * 3.4, 20.85, 1, 1.4, 38); S.ladder((123.9, s * 1.2, 14.7), (124.2, s * 1.0, 27.4))
S.lathe((127.6, 0, 31.8), [(2.0, 0), (2.3, .3), (2.3, .6)], 'paint', 28); S.rangefinder('director_top', 127.6, 32.4, 3.6, 1.95, 2.1)
S.part('director_top'); S.box(129.3, 129.5, -1.9, 1.9, 34.3, 36.3, 'metal')            # radar mattress
for k in range(7): S.rod((129.55, -1.9, 34.35 + k * .32), (129.55, 1.9, 34.35 + k * .32), .03, 'rail', seg=4)
S.part('body')
f = S.tripod(122.0, 20.8, 34, 43.4, (-.2, .1), False, .2, 0); S.yard(f(35), 4.4, .08); S.yard(f(38.5), 2.2, .06)
for s in (1, -1):
    S.aerial((122, s * 3.6, 35), (84.4, s * 3.4, 39.6), 1.6, 12); S.aerial((122, s * 1.6, 35), (84.4, s * 1.6, 39.6), 1.6, 12); S.wires((m(40), (78.6, s * 3.0, 18)), (m(40), (66, s * 2.6, 14.6)), (f(34), (121, s * 4.2, 11.9)))
    for k in range(5): S.wires(((122, s * (1.4 + .55 * k), 35), (124.5 + .2 * k, s * 4.0, 21.8)), r=.01)
S.wires((m(50), (122, 0, 43)), (f(43), (207, 0, 10.6)), (m(44), (3, 0, 10.6))); S.rod((210.6, 0, 8.9), (211.2, 0, 13.6), .06, 'paint'); S.rod((1.0, 0, 6.3), (-2.4, 0, 13.6), .09, 'paint')
S.men((143.6, 1.0, 17.3, 0, 'look'), (143.8, -.8, 17.3, .2, 'look'), (139.4, 8.6, 17.3, 1.4, 'look'), (139.3, -8.5, 17.3, -1.3, 'look'), (130.4, 1.2, 20.85, .3, 'look'), (129.8, 2.4, 27.6, .6, 'look'), (130.4, -1.4, 27.6, -.4, 'look'), *[(x, y, top(x) + .25, a) for x, y, a in ((190, 2.4, 2.6), (183, -2.2, .4), (171, 4.6, 0), (170.4, -5.0, .2), (30, 3.4, 3), (28.6, -2.4, 2.8), (17, 1.6, 3.2), (16.4, -.6, 3), (99, 8.6, 1.5), (102, -8.8, -1.5), (124, 9.0, 1.4), (66, -8.2, -1.6), (47.6, 7.0, 1.3))], (69.4, 3.2, 12.2, 1.4), (90.2, 1.6, 11.8, 2), (105.4, -2.4, 11.8, .3), (86.6, -2.2, 18.0, .4))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
