"""Hospital ship of about 7,000 gross tons: a passenger liner of before 1914 taken over by a navy, painted white with a green band broken by red crosses.
A type, not one named ship. Such ships carried the markings of the Tenth Hague Convention of 1907 and burned lights along their sides at night to show them.
No plan or photograph was at hand; the layout is a composite of single-funnel liners of that age. 130 m by 16.4 m."""
from warship import *
S = Warship('hospital_ship', 130); L = 130; S.port = 'cabin'; S.pane = 'cabin'
top = curve([0, 25, 62, 100, 130], [6.5, 5.65, 5.4, 6.2, 8.3]); PROM, BOAT, ROOF = 8.05, 10.6, 13.1; POOP, FC = 13.0, 113.0; up = lambda x: top(x) + 2.2
S.lines(16.4, curve([0, 3, 9, 16, 120, 127, 130], [-1.2, -2.6, -6.2, -6.9, -6.9, -6.8, -6.0]), curve([-6.9, -5, 0, 6, 10.5], [127.2, 128.6, 129.3, 129.8, 130]), curve([-6.9, -3, -1, 0, 1.5, 4, 8.5], [12.5, 9, 7, 5.2, 2.6, .8, -.2]), 62, (2.5, .60), 1.5, .4, .05)
for a, b, h in ((None, POOP, up), (POOP, FC, top), (FC, None, up)): xs = S.stations(a, b); S.sides(xs, h); S.weather_deck(xs, h, 'wood', .2)
S.bulkhead(POOP, top, up); S.bulkhead(FC, top, up)
# ---- marks: the green band, broken by three red crosses on each side ----
C = (27.0, 65.0, 103.0); Z = 3.05; ends = [7.0] + [q for c in C for q in (c - 3.3, c + 3.3)] + [122.0]
for a, b in zip(ends[::2], ends[1::2]): S.mark(a, b, Z - .75, Z + .75, 'band')
for c in C: S.cross(c, Z + .02, 4.5)
S.strake(5, 125, 5.0, .07); S.strake(6, 124, .95, .06)
clear = lambda x, r=3.0: all(abs(x - c) > r for c in C)
S.scuttles([x for x in np.arange(12, 118, 1.55) if clear(x)], 4.5, .17); S.scuttles([x for x in np.arange(15, 115, 1.55) if clear(x)], 1.75, .17); S.scuttles(np.arange(3, 12, 1.6), lambda x: top(x) + .9, .17); S.scuttles(np.arange(115, 124, 1.8), lambda x: top(x) + .9, .17)
S.anchors(125.4, 6.6, 120, up, 1.35); S.screws(10.4, (2.9, -2.9), -4.3, 2.3, 4)
S.add([(x, y, z) for y in (-.16, .16) for x, z in ((8.6, -1.0), (8.9, -6.6), (5.0, -6.4), (5.2, -1.0))], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], 'hull', False, solid=True)
S.deck_rail((.9, 4, 8, 12.8), up, .15); S.deck_rail((FC + .3, 117, 121, 125, 128, 129.4), up, .15); S.deck_rail(np.arange(POOP + .4, 35, 3), top, .15); S.deck_rail(np.arange(98, FC, 2.8), top, .15)
S.deck_gear(up, (3, 10, 117, 126), ((116, 0),), ((119, 2.6), (119, -2.6), (11.4, 3), (11.4, -3))); S.deck_gear(top, (15.5, 32, 99.5, 111.5))
# ---- holds, masts and derricks before and abaft the accommodation ----
for a, b in ((16, 21.4), (26.6, 32.4), (99.5, 104), (108.2, 112)): S.hatch(a, b, 2.9, top((a + b) / 2), .9)
for x, zt in ((24.0, 33.5), (106.2, 35.0)):
    z = top(x); S.box(x - 1.5, x + 1.5, -2.2, 2.2, z, z + 2.2, 'paint'); S.deck([(x - 1.7, -2.4), (x + 1.7, -2.4), (x + 1.7, 2.4), (x - 1.7, 2.4)], z + 2.3, 'deck', .1, 'paint')
    rk = lambda q: x - .035 * (q - z); S.rod((x, 0, z), (rk(22), 0, 22), .34, 'mast', r1=.24, seg=14); S.rod((rk(22), 0, 22), (rk(zt), 0, zt), .16, 'mast', r1=.06, seg=10); S.box(rk(21) - .4, rk(21) + .4, -1.2, 1.2, 20.9, 21.1, 'mast'); S.ladder((x + .42, 0, z + 2.3), (rk(20) + .34, 0, 20.5))
    for s in (1, -1):
        for d, ln in ((1, 6.6), (-1, 6.6)): S.derrick((x + d * .5, s * 1.3, z + 2.7), (x + d * ln, s * 1.7, z + 6.6), (rk(20.9) + d * .2, s * 1.1, 20.9), .14)
        S.lathe((x + .9, s * 1.5 - .5, z + 2.8), [(.38, 0), (.38, .08), (.2, .1), (.2, .9), (.38, .92), (.38, 1.0)], 'metal', 14, (0, 1, 0))
        for k in range(5): S.wires(((rk(21), s * .2, 21.5), (x - 3.6 + k * 1.4, s * (S.half(x, z) - .12), z + .2)), r=.02)
        S.wires(((rk(zt), 0, zt - .5), (rk(21), s * 1.15, 21.1)), r=.012)
# ---- accommodation: two decks with an open promenade each side, boats above ----
A, B = 35.5, 96.0; wide = lambda x: S.half(x, top(x)) - .06
def tier(x0, x1, inn, z0, z1, nose):      # the house itself, set in from the side
    return mirrored([(x0, inn), (x1 - nose, inn), (x1 - nose * .3, inn * .72), (x1, .001)])
low = tier(A, B, 5.6, 0, 0, 3.0); S.prism(low, top(65) - .5, PROM, 'paint'); mid_ = tier(38.5, 93.5, 5.2, 0, 0, 3.0); S.prism(mid_, PROM, BOAT, 'paint')
for z, x0, x1 in ((PROM, A - .6, B + .7), (BOAT, 38, 94.4)):
    xs = np.linspace(x0, x1, 24); o = [(x, min(wide(x), 8.12) if x < x1 - 1.4 else min(wide(x), 8.12) - (x - x1 + 1.4) * .8) for x in xs]; S.deck(mirrored([(x0, .001)] + o + [(x1, .001)]), z + .06, 'wood', .16, 'paint')
    S.rail([(x, y - .1, z + .06) for x, y in o], closed=False); S.rail([(x, -y + .1, z + .06) for x, y in o], closed=False)
for z0, z1, inn, x0, x1 in ((None, PROM, 5.6, 37, 92), (PROM + .06, BOAT, 5.2, 40, 90)):
    for s in (1, -1):
        for x in np.arange(x0, x1, 3.05):
            b = z0 or top(x); S.rod((x, s * (min(wide(x), 8.12) - .14), b), (x, s * (min(wide(x), 8.12) - .14), z1 - .1), .055, 'paint', seg=6)
        S.windows([(x1 + .2, s * inn), (x0, s * inn)], z1 - 1.75, z1 - .85, 0, 1, 65, .62, 1.05, S.pane)
        for x in np.arange(x0 + 6, x1 - 3, 12.2): S.door(x + .8, s * inn, (z0 or top(x)) - .1, s)
        for x in np.arange(x0 + 1.5, x1, 6.1): S.bulb(x, s * (min(wide(x), 8.12) - .55), z1 - .22)
# boats along both sides on their own stretch of deck
for s in (1, -1):
    for x in (45.6, 54.4, 63.2, 72.0, 80.8):
        S.boat(x, s * 6.75, BOAT + .75, 7.8, 2.35); S.davits(x, s * 6.7, BOAT + .06, s, 7.8, 3.6)
        for d in (-2.3, 2.3): S.box(x + d - .1, x + d + .1, s * 6.75 - .8, s * 6.75 + .8, BOAT + .06, BOAT + 1.0, 'paint')
    for x in (50, 58.8, 67.6, 76.4): S.raft(x, s * 5.6, BOAT + .7, tilt=s * 1.25)
# deckhouses on the boat deck, funnel casing, ventilators, skylights
S.house(mirrored([(56.0, 3.3), (74.0, 3.3), (74.0, .001)]), BOAT, ROOF, port_x=(58, 61, 68, 71.6), doors=(64.5,), ports=BOAT + 1.6); S.house(mirrored([(42, 2.7), (51, 2.7), (51, .001)]), BOAT, ROOF - .1, port_x=(43.6, 46.6, 49.4), doors=(45.1,), ports=BOAT + 1.6)
S.funnel(64.6, ROOF + .05, 28.4, 2.05, 1.55, .055, 2.4, 0, .3)
def on_funnel(x0, x1, z0, z1, mat):      # the same cross on the round of the funnel
    for s in (1, -1):
        R = []
        for x in np.linspace(x0, x1, 7):
            r = []
            for z in np.linspace(z0, z1, 6):
                c = 64.6 - .055 * (z - ROOF - .05); k = abs(x - 64.0) / 2.08; r.append((c + x - 64.0, s * (1.55 * math.sqrt(max(1 - k ** (2 / .85), 0)) + .06), z))
            R.append(r)
        S.loft(R if s > 0 else [q[::-1] for q in R], mat, cap=False, closed=False)
S.cross(64.0, 21.9, 3.1, 'red', on_funnel)
for x in (57.4, 59.2, 70.0, 71.8): S.box(x, x + 1.2, -1.5, 1.5, ROOF + .06, ROOF + .55, 'glass')
for x, y, h, r in ((61.2, 2.5, 2.5, .55), (68.4, 2.5, 2.5, .55), (55.0, 2.2, 1.9, .45), (52.6, 2.0, 1.8, .42), (76.2, 2.2, 1.9, .45), (40.6, 2.4, 1.6, .4)):
    for s in (1, -1): S.cowl(x, s * y, ROOF + .06 if 56 < x < 74 else BOAT + .06, h, r)
# a cross for the sky to see, painted on a white square of canvas over the after house
S.box(43.0, 50.0, -2.5, 2.5, ROOF, ROOF + .06, 'canvas')
for a, b, c, d in ((45.75, 47.25, -2.2, 2.2), (44.3, 45.75, -.75, .75), (47.25, 48.7, -.75, .75)): S.box(a, b, c, d, ROOF + .02, ROOF + .09, 'red')
# ---- bridge ----
S.house(mirrored([(83.0, 4.0), (90.6, 4.0), (92.0, 2.8), (92.4, .001)]), BOAT, ROOF, port_x=(84.4, 87, 89.4), doors=(85.7,), ports=BOAT + 1.6)
wh = mirrored([(86.4, 2.9), (90.2, 2.9), (91.2, 1.8), (91.4, .001)]); S.prism(wh, ROOF, 15.5, 'paint', top='deck'); S.windows(wh, 14.2, 15.0, 1, 5, 88)
w = mirrored([(85.8, 3.2), (87.8, 3.2), (87.8, 8.1), (90.6, 8.1), (91.4, 4.4), (92.6, 2.4), (92.8, .001)]); S.deck(w, ROOF + .1, 'wood', .12, 'paint'); S.bulwark(w, ROOF + .1, 1.1)
S.deck([(x + (.2 if x > 88 else -.2), y * 1.06) for x, y in wh], 15.62, 'deck', .1, 'paint'); S.rail([(x, y, 15.62) for x, y in wh], closed=True); S.lathe((89.0, 0, 15.62), [(.22, 0), (.18, .1), (.18, .9), (.3, 1.0), (.3, 1.25), (.1, 1.4)], 'brass', 16)
for s in (1, -1):
    S.rod((89.4, s * 7.8, ROOF), (89.4, s * 7.7, BOAT), .08, 'paint'); S.box(88.2, 89.0, s * 8.15 - .1, s * 8.15 + .1, ROOF + .3, ROOF + .85, 'red' if s < 0 else 'nav'); S.bulb(88.9, s * 8.3, ROOF + .6, 1 if s < 0 else 2)
# ---- lamps on outriggers that light the crosses, and lamps along the rails fore and aft ----
for s in (1, -1):
    for c in C:
        for d in (-2.6, 2.6): y = S.half(c + d, 5.3); S.rod((c + d, s * y, 5.7), (c + d, s * (y + 1.5), 6.1), .035, 'metal', seg=5); S.lathe((c + d, s * (y + 1.5), 5.85), [(.22, 0), (.16, .18), (.05, .26)], 'metal', 10, cap=False); S.bulb(c + d, s * (y + 1.5), 5.87)
    for x in list(np.arange(15, 34, 6)) + list(np.arange(99, 112, 6)): S.bulb(x, s * (S.half(x, top(x)) - .1), top(x) + 1.2)
    for x in (4, 9, 116, 122): S.bulb(x, s * (S.half(x, up(x)) - .1), up(x) + 1.2)
    S.bulb(64.0, s * 3.4, ROOF + .5); S.bulb(61.0, s * 3.4, ROOF + .5)
S.bulb(24.0 - .035 * 24, 0, 30.6, 3); S.bulb(106.2 - .035 * 16, .0, 24.0, 3); S.bulb(.4, 0, 10.4)
# ---- flags: the red cross at the main, her own ensign aft ----
S.flag(23.1, 0, 32.9, 4.2, 2.8, lambda u, v: 'red' if (abs(u - .5) < .10 and abs(v - .5) < .42) or (abs(v - .5) < .15 and abs(u - .5) < .28) else 'cloth')
S.rod((.5, 0, 8.6), (-1.0, 0, 13.0), .06, 'mast'); S.flag(-.95, 0, 12.8, 3.6, 2.4, lambda u, v: 'band' if u < .333 else 'cloth' if u < .667 else 'red')
S.aerial((23.0, 0, 33), (105.2, 0, 34.3), 1.8, 16); S.wires(((105.3, 0, 34), (129.4, 0, 10.9)), ((23.1, 0, 32.5), (1, 0, 10)))
S.men((90.2, 3.6, ROOF + .1, 0, 'look'), (89.6, -7.0, ROOF + .1, -.8, 'look'), (48, 7.2, PROM + .06, 1.4), (49, 7.1, PROM + .06, 1.7), (60, -7.3, PROM + .06, -1.5), (77, 7.3, PROM + .06, 1.4), (38.6, 6.8, BOAT + .06, 1.2), (31, -6.2, top(31), -1.6), (118, 2.4, up(118), .4), (7.6, 3.0, up(7), 2.8))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048))); S.write_lamps()
