"""Italian corvette of the Gabbiano class, late 1942, traced from published side and plan views: 64.4 m by 8.71 m."""
from warship import *
S = Warship('gabbiano', 64.4); L = 64.4; BREAK = 31.4
main = curve([0, 10, 31, 64], [2.45, 2.3, 2.3, 2.6]); fc = curve([26, 40, 52, 60, 64.4], [4.4, 4.55, 4.95, 5.35, 5.7])
S.lines(8.71, curve([0, 2, 6, 11, 44, 58, 61, 64.4], [-.3, -.6, -1.5, -2.35, -2.5, -2.45, -2.1, -.8]), curve([-2.5, -1.8, 0, 3, 5.7], [59.0, 60.4, 61.8, 63.2, 64.4]), curve([-2.5, -.5, 0, 2.5], [7, 2.4, 1.6, -.15]), 32, (1.8, .55), 1.3)
aft, fwd = S.stations(None, BREAK), S.stations(BREAK, None)
S.sides(aft, main); S.sides(fwd, fc); S.weather_deck(aft, main); S.weather_deck(fwd, fc); S.deck_break(BREAK, main, fc, 1.8)
S.strake(33, 59, 2.7); S.scuttles(np.arange(33, 60, 1.7), 3.75); S.scuttles(np.arange(43, 57, 1.9), 1.7); S.scuttles(np.arange(8.5, 24, 1.6), 1.3)
S.anchors(61.4, 4.5, 56.6, fc, .8); S.screws(4.4, (1.5, -1.5), -2.0, .85); S.box(1.8, 3.2, -.1, .1, -2.3, -.4, 'hull')
S.deck_gear(fc, (42, 54.6, 60), ((53.6, 0), (43.8, 0)), ((45.4, 1.1), (45.4, -1.1))); S.deck_gear(main, (3.4, 15, 28), ((14.6, 0),), ()); S.deck_rail((31.8, 36, 40, 45, 50, 54, 58, 61, 63.6), fc); S.deck_rail((1.8, 5, 9, 14, 19, 24, 28.6), main)
for s in (1, -1):
    p = [(52.6 - .5 * t * t, s * t * 3.1, fc(52) + .05) for t in np.linspace(0, 1, 5)]
    for a, b in zip(p[:-1], p[1:]): S.add([a, b, (b[0] + .2, b[1], b[2] + .7), (a[0] + .2, a[1], a[2] + .7)], [(0, 1, 2, 3), (3, 2, 1, 0)], 'paint', False)
S.shield_gun('gun_fore', 48.6, fc(48.6) + .1, 1, SHIELD_105, 1.15, .08, 4.6, 5)
# ---- bridge: tall and narrow, with the mast at its back ----
S.house(mirrored([(32.4, 1.7), (39.6, 2.3), (40.8, 1.4), (41.0, .001)]), fc(36) - .1, 6.7, port_x=(34, 35.6, 39), doors=(37.4,), ports=5.9)
md = mirrored([(34.4, 1.8), (38.4, 2.2), (39.8, 1.3), (40.0, .001)]); S.prism(md, 6.7, 8.9, 'paint', top='deck'); S.windows(md, 7.8, 8.45, 1, 5, 36); up = mirrored([(33.8, 1.9), (36.2, 2.1), (36.4, 3.7), (38.0, 3.7), (38.6, 2.3), (40.2, 1.4), (40.5, .001)]); S.deck(up, 9.05, 'deck', .12, 'paint'); S.bulwark(up, 9.05, 1.05)
S.lathe((37.0, 0, 9.05), [(.6, 0), (.5, .9)], 'paint', 16); S.rangefinder('director', 37.0, 9.95, 1.2, .7, .9)
for s in (1, -1):
    S.rod((37.2, s * 3.5, 8.9), (37.0, s * 2.2, 7.0), .06, 'paint'); S.gun_aa(37.2, s * 3.0, 9.05, 1, 1.4, 35); S.box(36.0, 36.35, s * 2.05 - .1, s * 2.05 + .1, 7.9, 8.3, 'red' if s < 0 else 'green'); S.gun_aa(42.2, s * 2.2, fc(42) + .05, 1, 1.4, 30); S.box(42.6, 42.65, s * 2.2 - .5, s * 2.2 + .5, fc(42) + .8, fc(42) + 1.6, 'paint')
m = S.tripod(33.7, 6.7, 15.4, 20.3, (1.2, 1.1), False, .18, .02); S.yard(m(15.8), 2.1); S.yard(m(17.6), 1.1, .04); S.lathe((34.0, 0, 12.8), [(.15, 0), (.5, .1), (.52, .8), (.48, .8), (.45, .15)], 'paint', 14, cap=False); S.light('searchlight', 34.6, 0, 9.1, .42)
# ---- funnel, after platform, boats, tubes ----
S.box(26.4, 32.2, -1.5, 1.5, main(29) - .1, 5.2, 'paint', .12); S.funnel(29.9, 5.1, 9.6, 1.6, 1.05, .03, .8, .08)
S.house(mirrored([(17.4, 1.3), (18.4, 1.7), (26.2, 1.6), (26.2, .001)]), main(21) - .1, 4.9, port_x=(19.6, 21.2, 24.2), doors=(22.8,)); S.part('gun_aa', (19.8, 0, 4.95)); S.gun_aa(19.8, 0, 4.95, 2, 1.6, 30, -1); S.part('body'); S.gun_aa(24.8, 0, 4.95, 2, 1.6, 30, -1)
for x, y in ((27.3, .9), (27.3, -.9), (32.0, 1.0), (32.0, -1.0)): S.cowl(x, y, 5.2 if x < 30 else 4.6, .8, .26)
for s in (1, -1):
    S.boat(27.4, s * 3.0, 3.4, 5.4, 1.7); S.davits(27.4, s * 2.9, main(27), s, 5.4, 2.8); [S.box(27.4 + d - .08, 27.4 + d + .08, s * 3.0 - .5, s * 3.0 + .5, main(27), 3.5, 'paint') for d in (-1.3, 1.3)]
    S.tubes('tube_' + ('s' if s > 0 else 'p'), 21.6, s * 3.0, main(21), 1, 5.7, .25); S.raft(25.0, s * 1.7, 4.3, 2.0, 1.2, tilt=s * 1.35)
    for x in (8.9, 11.6, 14.2, 16.6): S.thrower(x - .5, s * 2.7, main(x) + .02, s)
    S.charge_rack(1.0, 6.4, s * 1.1, main); S.pipe([(1.4, s * 2.0, main(1)), (.6, s * 2.05, main(1) + 1.4), (-.5, s * 2.05, main(1) + 1.8)], .07, 'metal', 6)
    S.aerial((m(15.8)[0], s * 1.8, 15.8), (28.4, s * .8, 9.4), .3, 5); S.wires((m(16.2), (30.4, s * 2.6, 4.6)), (m(16.2), (37, s * 2.0, 9.2)))
    for k in range(3): S.wires(((m(15.8)[0], s * (.8 + .35 * k), 15.8), (34.6 + .25 * k, s * 1.8, 10.0)), r=.007)
S.wires((m(20), (63.6, 0, 6.8)), (m(20), (.6, 0, 4.6))); S.rod((63.7, 0, 5.6), (63.9, 0, 7.8), .035, 'paint'); S.rod((.4, 0, 2.5), (-.7, 0, 5.4), .045, 'paint')
S.men((39.8, .6, 9.05, 0, 'look'), (39.7, -.6, 9.05, .3, 'look'), (37.6, 2.5, 9.05, 1.2), (37.0, -2.6, 9.05, -1.1, 'look'), (46.8, 1.4, fc(46), 0), (46.6, -1.3, fc(46), .1), (56, 1.4, fc(56), 2.8), (18.2, .8, 4.95, 3), (12.8, 1.2, main(12), 3), (7.2, -.2, main(7), 2.8), (15.4, -1.4, main(15), 2.6), (24, -3.4, main(24), -1.4))
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
