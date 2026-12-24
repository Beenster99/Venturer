"""German minesweeper type 1935 as a convoy escort in 1942, from published side views: 68.1 m overall, 8.70 m beam, two single 105 mm guns."""
from warship import *
S = Warship('m35', 68.1); L = 68.1; BREAK = 45.0
main = curve([0, 12, 30, 45, 68], [2.95, 2.5, 2.3, 2.45, 2.9]); fc = curve([40, 52, 60, 68.1], [4.55, 4.7, 5.0, 5.55])
S.lines(8.7, curve([0, 2, 7, 13, 46, 62, 65, 68.1], [-.3, -.6, -1.5, -2.4, -2.6, -2.55, -2.2, -.9]), curve([-2.6, -2, 0, 3, 5.6], [64.2, 65.2, 66.5, 67.3, 68.1]), curve([-2.6, -.5, 0, 2.9], [7.5, 1.6, 1.0, -.15]), 33, (1.85, .56), 1.3)
aft, fwd = S.stations(None, BREAK), S.stations(BREAK, None)
S.sides(aft, main); S.sides(fwd, fc); S.weather_deck(aft, main); S.weather_deck(fwd, fc); S.deck_break(BREAK, main, fc, 4.2)
S.strake(3, 56, 1.75, .07); S.strake(46, 64, 2.75); S.scuttles(np.arange(47, 61, 1.8), 3.7); S.scuttles(np.arange(47.5, 63.5, 1.8), 1.6); S.scuttles(np.arange(7.5, 22, 1.25), 1.2)
S.anchors(65.3, 4.35, 60.8, fc, .8); S.screws(4.2, (1.7, -1.7), -2.1, .95); S.box(1.6, 3.1, -.1, .1, -2.4, -.4, 'hull')
S.deck_gear(fc, (48.4, 58.8, 64.2), ((58.2, 0),), ((59.4, .9), (59.4, -.9))); S.deck_gear(main, (3.0, 9, 23.5, 37), ((9.4, 1.2), (9.4, -1.2)), ())
S.deck_rail((45.4, 49, 53, 57, 61, 64, 66.4, 67.6), fc); S.deck_rail((1.6, 4, 8, 12, 17, 22, 27, 32, 37, 40.4), main)
# ---- guns ----
S.shield_gun('gun_fore', 55.7, fc(56) + .1, 1, SHIELD_105, 1.1, .08, 4.4); S.lathe((13.6, 0, main(13)), [(1.7, 0), (1.7, .85)], 'paint', 24); S.shield_gun('gun_aft', 13.6, main(13) + .85, -1, SHIELD_105, 1.1, .08, 4.4)
# ---- bridge: a broad box over a narrower house, open platform above ----
low = mirrored([(44.6, 1.7), (50.8, 2.0), (51.9, 1.1), (52.1, .001)]); S.prism(low, fc(48) - .1, 7.1, 'paint', top='deck')
mid = mirrored([(44.4, 2.7), (51.2, 2.9), (52.5, 1.7), (52.8, .001)]); S.deck([(x + (.2 if x > 48 else -.2), y * 1.06) for x, y in mid], 7.2, 'deck', .12, 'paint'); S.prism(mid, 7.2, 9.35, 'paint', top='deck'); S.windows(mid, 8.25, 8.9, 1, 5, 48)
up = mirrored([(45.6, 2.6), (48.6, 2.9), (48.8, 4.1), (50.4, 4.1), (50.9, 2.9), (52.6, 1.8), (53.0, .001)]); S.deck(up, 9.47, 'deck', .12, 'paint'); S.bulwark(up, 9.45, 1.05)
S.lathe((49.8, 0, 9.5), [(.7, 0), (.6, .3), (.5, 1.2)], 'paint', 18); S.rangefinder('director', 49.8, 10.75, 1.5, .75, .9)
for s in (1, -1):
    S.gun_aa(49.6, s * 3.45, 9.47, 1, 1.4, 35); S.rod((49.6, s * 3.95, 9.35), (49.6, s * 2.9, 7.6), .06, 'paint'); S.door(46.4, s * 2.79, 7.2, s); S.porthole(45.4, s * 1.75, 6.1, s); S.porthole(48.4, s * 1.89, 6.1, s); S.door(50, s * 1.96, fc(50) - .05, s)
    S.box(48.0, 48.4, s * 2.95 - .1, s * 2.95 + .1, 8.4, 8.8, 'red' if s < 0 else 'green'); S.raft(47.2, s * 3.05, 8.3, 2.2, 1.3, tilt=s * 1.35); S.ladder((44.8, s * 2.0, fc(45)), (44.4, s * 2.4, 7.2)); S.box(50.8, 51.6, s * 2.3 - .15, s * 2.3 + .15, 9.47, 10.3, 'wood')
m = S.tripod(45.4, 7.2, 17.8, 22.5, (-1.0, 1.0), True, .17, .015); S.yard(m(16.6), 2.6); S.lathe((45.9, 0, 12.2), [(.15, 0), (.55, .12), (.58, .95), (.53, .95), (.5, .2)], 'paint', 16, cap=False); S.lathe((45.75, 0, 17.6), [(.2, 0), (.24, .2), (.16, .5)], 'lamp', 10)
# ---- funnel, engine house, sweep boats and their frame ----
S.house(mirrored([(25.4, 1.5), (43.6, 1.8), (43.6, .001)]), main(35) - .1, 4.55, port_x=(26.6, 28.4, 31.4, 33.2, 36.6), doors=(30, 35, 42), rail=False); S.box(37.8, 42.8, -1.55, 1.55, 4.6, 5.5, 'paint', .15)
S.funnel(40.4, 5.4, 10.9, 1.6, 1.15, .03, .95, .17)
for x, y in ((43.2, 1.0), (43.2, -1.0), (37.2, 1.0), (37.2, -1.0), (26.4, 0)): S.cowl(x, y, 4.6, 1.0, .3)
for s in (1, -1):
    S.boat(33.0, s * 2.9, 4.0, 7.6, 2.2); S.davits(33.0, s * 2.7, 2.35, s, 7.6, 3.6)
    for d in (-2, 2): S.rod((33 + d, s * 1.6, 4.4), (33 + d, s * 3.4, 4.0), .07, 'paint'); S.rod((33 + d, s * 3.4, 4.0), (33 + d, s * 3.4, main(33)), .06, 'paint')
    for x in (30.4, 35.2): S.rod((x, s * 1.3, 4.6), (x, s * 1.3, 8.8), .09, 'paint', seg=8)
    S.rod((30.4, s * 1.3, 8.7), (35.2, s * 1.3, 8.7), .06, 'paint'); S.rod((30.4, s * 1.3, 4.7), (35.2, s * 1.3, 8.6), .03, 'paint', seg=5); S.rod((35.2, s * 1.3, 4.7), (30.4, s * 1.3, 8.6), .03, 'paint', seg=5)
for x in (30.4, 35.2): S.rod((x, -1.3, 8.7), (x, 1.3, 8.7), .07, 'paint')
# ---- after house with the light guns, stern gear ----
S.house(mirrored([(17.6, 1.5), (18.2, 1.9), (22.6, 1.9), (22.6, .001)]), main(20) - .1, 4.75, port_x=(19, 20.4), doors=(21.7,)); S.part('gun_aa', (19.6, 0, 4.8)); S.gun_aa(19.6, 0, 4.81, 2, 2.4, 30, -1); S.part('body')
a = S.tripod(24.6, main(24), 9.5, 12.6, (1.1, .9), True, .12, 0); S.rod(a(8.4), (22.4, 0, 10.4), .06, 'paint', seg=6)
S.lathe((23.9, 0, main(23)), [(.6, 0), (.6, .1)], 'metal', 14); S.rod((23.9, -1.0, main(23) + .55), (23.9, 1.0, main(23) + .55), .42, 'metal', seg=18)      # sweep winch
for y in (-1.02, 1.02): S.lathe((23.9, y - .04, main(23) + .55), [(.62, 0), (.62, .08)], 'metal', 18, (0, 1, 0))
for s in (1, -1):
    S.thrower(10.4, s * 2.7, main(10), s); S.charge_rack(1.4, 5.2, s * 1.5, main); S.pipe([(1.6, s * 2.5, main(1)), (.9, s * 2.55, main(1) + 1.5), (-.3, s * 2.55, main(1) + 2.0)], .08, 'metal', 6); S.rod((6.4, s * 2.55, main(6) + .3), (8.8, s * 2.7, main(8) + .3), .28, 'charge', r1=.12, seg=12)
    S.aerial((m(16.6)[0], s * 2.2, 16.6), (24.6, s * .8, 11.6), .8); S.wires((m(17), (42, s * 2.6, 4.6)), (m(17), (50, s * 2.4, 9.6)), (a(11), (21, s * 1.7, 4.8)))
    for k in range(3): S.wires(((m(16.6)[0], s * (1 + .4 * k), 16.6), (46.2 + .3 * k, s * 2.4, 10.4)), r=.007)
S.wires((m(22), (67.3, 0, 6.6)), (a(12.4), (.4, 0, 5))); S.rod((67.3, 0, 5.5), (67.5, 0, 7.8), .035, 'paint'); S.rod((.4, 0, 3), (-.6, 0, 5.8), .045, 'paint')
S.men((52.2, .6, 9.47, 0, 'look'), (52.0, -.8, 9.47, .3, 'look'), (49.0, 3.0, 9.47, 1.3), (48.9, -3.0, 9.47, -1.2, 'look'), (54.2, 1.3, fc(54), 0), (54.0, -1.2, fc(54), .2), (60, 1.6, fc(60), 2.7), (15.4, 1.2, main(15), 3), (20.9, .9, 4.8, 3.1), (8.0, -.6, main(8), 2.6), (6.6, .8, main(6), 3.2), (28, 3.3, main(28), 1.5), (38.4, -3.2, main(38), -1.5))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
