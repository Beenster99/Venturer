"""German destroyer Hermes (ZG 3), built in Britain as the Greek Vasilefs Georgios on the lines of the Greyhound class: two funnels, four single 127 mm guns.
No plan of her was at hand; the layout follows published descriptions of the ship and her British half-sisters. 98.4 m overall."""
from warship import *
S = Warship('hermes', 98.4); L = 98.4; BREAK = 54.5
main = curve([0, 20, 54, 75, 98.4], [2.65, 2.4, 2.5, 2.7, 3.1]); fc = curve([50, 62, 74, 84, 92, 98.4], [4.95, 5.0, 5.25, 5.75, 6.3, 6.9])
S.lines(9.9, curve([0, 2, 8, 17, 66, 91, 95, 98.4], [-.3, -.5, -1.6, -2.8, -2.95, -2.9, -2.4, -1.0]), curve([-3, -2.4, 0, 3, 6.9], [92.6, 94.4, 95.9, 97.0, 98.4]), curve([-3, -.5, 0, 2.7], [10, 1.4, .6, -.15]), 47, (1.7, .60), 1.35)
aft, fwd = S.stations(None, BREAK), S.stations(BREAK, None)
S.sides(aft, main); S.sides(fwd, fc); S.weather_deck(aft, main); S.weather_deck(fwd, fc); S.deck_break(BREAK, main, fc)
S.strake(58, 93, 2.75); S.scuttles(np.arange(57, 91, 1.9), 3.95); S.scuttles(np.arange(64, 88, 1.9), 1.8); S.scuttles(np.arange(5, 27, 2.0), 1.4)
S.anchors(94.4, 5.2, 88.5, fc, 1.05); S.screws(6.0, (1.9, -1.9), -2.3, 1.45); S.box(1.8, 3.8, -.1, .1, -2.8, -.4, 'hull')
S.deck_gear(fc, (62, 82.5, 92.5), ((84.5, 0), (86.5, 0), (79, 1.7), (79, -1.7)), ((81, 1.2), (81, -1.2))); S.deck_gear(main, (4.5, 11, 28, 48), ((9.6, 0),), ((12.0, 1.8), (12.0, -1.8)))
S.deck_rail((55, 58, 62, 66, 70, 74, 78, 82, 86, 90, 93, 96, 97.6), fc); S.deck_rail((2.2, 5, 9, 14, 19, 24, 28), main); S.deck_rail((44, 47, 51), main)
for s in (1, -1):       # breakwater ahead of A gun
    p = [(85.2 - .7 * t * t, s * t * 3.6, fc(85) + .05) for t in np.linspace(0, 1, 6)]
    for a, b in zip(p[:-1], p[1:]): S.add([a, b, (b[0] + .25, b[1], b[2] + .8), (a[0] + .25, a[1], a[2] + .8)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)

# ---- forward: B gun deck, bridge ----
Bd = 7.75
S.house(mirrored([(79.0, .1), (78.7, 1.2), (77.6, 2.0), (71, 2.7), (60, 2.7), (60, .1)][::-1]), fc(70) - .15, Bd, port_x=(62, 64, 66.4, 69, 72, 74.4), doors=(67.6, 61), ports=6.7)
S.shield_gun('gun_fore', 81.2, fc(81) + .1, 1, SHIELD_127, 1.35, .095, 5.4); S.shield_gun('gun_fore_2', 75.6, Bd + .06, 1, SHIELD_127, 1.35, .095, 5.4)
lower = mirrored([(63.0, 1.8), (67.5, 2.55), (70.4, 2.3), (71.6, 1.2), (71.9, .001)]); S.prism(lower, Bd, 10.2, 'paint'); S.deck([(x * 1.0 + (.3 if x > 68 else -.3), y * 1.12) for x, y in lower], 10.3, 'deck', .12, 'paint')
wh = mirrored([(66.0, 1.9), (69.8, 2.1), (71.3, 1.1), (71.6, .001)]); S.prism(wh, 10.3, 12.3, 'paint', top='deck'); S.windows(wh, 11.25, 11.95, 1, 5, 68)
top = mirrored([(65.2, 2.0), (67.4, 2.35), (67.7, 4.4), (69.3, 4.4), (69.9, 2.4), (71.8, 1.3), (72.2, .001)]); S.deck(top, 12.42, 'deck', .12, 'paint'); S.bulwark(top, 12.4, 1.05)
for s in (1, -1):
    S.rod((68.3, s * 4.2, 12.3), (68.1, s * 2.4, 10.4), .06, 'paint'); S.gun_aa(68.5, s * 3.7, 12.42, 1, 1.4, 35); S.porthole(64.6, s * 2.02, 9.3, s); S.porthole(66.4, s * 2.32, 9.3, s); S.door(69, s * 2.42, Bd, s)
    S.lathe((71.0, s * 1.5, 12.5), [(.05, 0), (.05, 1.1), (.12, 1.2), (.12, 1.3)], 'metal', 10); S.box(66.6, 67.0, s * 2.45 - .1, s * 2.45 + .1, 11.3, 11.7, 'red' if s < 0 else 'green'); S.box(64.0, 65.6, s * 1.5 - .2, s * 1.5 + .2, 10.3, 11.4, 'wood')
    S.gun_aa(62.2, s * 2.0, Bd + .06, 1, 1.4, 40); S.boat(58.2, s * 3.75, fc(58) + .35, 7.4, 2.1); S.davits(58.2, s * 3.8, fc(58), s, 7.4, 3.2); S.boat(50.6, s * 3.7, main(50) + .95, 6.8, 2.0); S.davits(50.6, s * 3.7, main(50), s, 6.8, 3.4)
    for d in (-1.7, 1.7): S.box(50.6 + d - .1, 50.6 + d + .1, s * 3.7 - .6, s * 3.7 + .6, main(50), main(50) + 1.0, 'paint')
S.lathe((67.3, 0, 12.4), [(1.05, 0), (1.05, 1.0), (1.25, 1.05), (1.25, 1.2)], 'paint', 24); S.rangefinder('director', 67.3, 13.65, 1.9, 1.15, 1.5)
m = S.tripod(63.2, 8.0, 19.5, 26.0, (-1.9, 1.7), True, .2, .05); S.lathe((m(16.5)[0], 0, 16.4), [(.2, 0), (.66, .15), (.7, 1.0), (.64, 1.0), (.6, .2)], 'paint', 16, cap=False); S.yard(m(20.5), 2.9); S.yard(m(23.2), 1.5, .04)

# ---- funnels and the gear between them ----
S.box(54.6, 60, -2.0, 2.0, fc(57) - .1, 6.4, 'paint', .15); S.funnel(57.2, 6.3, 15.0, 1.95, 1.35, .07)
S.box(43.2, 53.4, -1.7, 1.7, main(47), 4.6, 'paint', .15); S.deck([(43, -1.9), (54.4, -1.9), (54.4, 1.9), (43, 1.9)], 4.7, 'deck', .12, 'paint'); S.funnel(47.2, 4.7, 13.7, 1.5, 1.2, .07)
for x in (51.2, 52.8, 44.4): S.cowl(x, .95, 4.7, 1.0, .33); S.cowl(x, -.95, 4.7, 1.0, .33)
S.tubes('tubes_fore', 38.6, 0, main(38) + .1, 4); S.tubes('tubes_aft', 29.0, 0, main(29) + .1, 4)
S.box(33.2, 35.4, -1.1, 1.1, main(34), 5.6, 'paint', .06); S.deck(circ(34.3, 1.9), 5.75, 'deck', .14, 'paint'); S.rail([(x, y, 5.75) for x, y in circ(34.3, 1.8, 12)], closed=True); S.light('searchlight', 34.3, 0, 5.8, .52)
# ---- after house, X and Y guns ----
H = 5.1; S.house(mirrored([(17.2, 1.9), (18.4, 2.35), (25.2, 2.1), (25.2, .001)]), main(20) - .1, H, port_x=(19, 20.6, 23.6), doors=(22.2,))
S.shield_gun('gun_aft_2', 19.4, H + .06, -1, SHIELD_127, 1.35, .095, 5.4); S.shield_gun('gun_aft', 13.4, main(13) + .1, -1, SHIELD_127, 1.35, .095, 5.4)
S.quad20(23.8, 0, H + .06, -1); a = S.tripod(25.6, main(25), 11.0, 15.0, (-1.2, 1.1), True, .13, .03); S.yard(a(12), 1.5, .04)
for s in (1, -1):
    S.thrower(9.0, s * 3.0, main(9) + .02, s); S.gun_aa(41.9, s * 3.4, main(42), 1, 1.4, 30); S.raft(45.6, s * 2.05, 5.6, tilt=s * 1.25); S.raft(24.4, s * 2.6, 4.0, tilt=s * 1.3); S.box(31.6, 32.8, s * 2.8 - .3, s * 2.8 + .3, main(32), main(32) + .9, 'paint')
S.charge_rack(1.2, 6.4, 0, main)
for s in (1, -1):
    S.aerial((m(20.5)[0], s * 2.5, 20.5), (a(12)[0], s * 1.4, 12), 1.1); S.wires((m(21), (59.8, s * 2.6, 6.4)), (m(20.6), (66.4, s * 2.2, 12.5)), (a(14), (28, s * 2.0, main(28))), (a(14), (22, s * 2.0, H)))
    for k in range(4): S.wires(((m(20.5)[0], s * (1.0 + .4 * k), 20.5), (65.4 + .3 * k, s * 1.8, 13.4)), r=.007)
S.wires((m(25.5), (97.6, 0, 7.9)), (a(14.8), (.3, 0, 4.6))); S.rod((97.6, 0, 6.8), (97.9, 0, 9.3), .035, 'paint'); S.rod((.4, 0, 2.7), (-.9, 0, 6.2), .045, 'paint')
S.men((71.0, .7, 12.42, 0, 'look'), (71.1, -.6, 12.42, .2, 'look'), (68.6, 3.0, 12.42, 1.2), (68.4, -3.1, 12.42, -1, 'look'), (79.6, 1.7, fc(80), .3), (79.4, -1.6, fc(80), 0), (74.0, 1.7, Bd, 0), (87.4, 1.3, fc(87), 2.8), (21.2, 1.4, H, 3), (21.3, -1.4, H, 2.8), (15.5, 1.7, main(15), 3), (10.4, -1.2, main(10), 2.5), (7.5, 1.4, main(7), 3.3), (32.6, 3.6, main(32), 1.4), (41, -3.2, main(41), -1.4), (35.2, 1.0, 5.75, 1))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
