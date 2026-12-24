"""A few stone huts and a small mole on an open shore, for an anchorage nobody has photographed. Invented, not a real place.
Each building is a part of its own, so that Coast can stand it on the ground. x along the shore, y inland, z up; z = 0 is the ground, or the water for the mole."""
from town import *
S = Town('hamlet', 11); r = S.r
def hut(i, x, y, w, d, e, g, mat, along, ch, roof='roof'):
    S.part('hut_%d' % i, (x, y, 0)); S.box(x - w / 2 - .15, x + w / 2 + .15, y - d / 2 - .15, y + d / 2 + .15, -7, .25, 'stone'); S.gable_house(x - w / 2, x + w / 2, y - d / 2, y + d / 2, .2, e, g, mat, along, ch, 1, roof); S.doorway(x + w * .18, y - d / 2, .2)
hut(0, -34, 46, 9, 6, 2.7, 1.9, 'wall', 'x', 1); hut(1, -19, 58, 7, 5.5, 2.5, 1.8, 'wall3', 'x', 1); hut(2, 14, 44, 6, 9, 2.8, 2.4, 'wall2', 'y', 1); hut(3, 33, 62, 10, 6, 2.6, 1.9, 'wall', 'x', 2); hut(4, 2, 78, 8, 5.5, 2.5, 1.8, 'wall3', 'x', 1)
S.part('mole', (0, 0, 0)); T = 1.7; W = 2.6; n = 26
for i in range(n):       # rough courses, a little out of line, running out from the beach
    y = 14 - i * 2.4; k = r.uniform(-.12, .12)
    for s in (-1, 1): S.box(k + s * W - .7, k + s * W + .7, y - 2.36, y, -5, T + r.uniform(-.12, .10), 'stone')
    S.box(k - W, k + W, y - 2.4, y, -5, T - .12 + r.uniform(-.03, .03), 'setts')
E = 14 - n * 2.4
for j in range(40):     # boulders thrown down against the sea
    a = r.uniform(0, 1); s = r.choice((-1, 1)); q = r.uniform(.5, 1.2); c = (s * r.uniform(3.4, 5.2), 10 - a * 58, r.uniform(-1.1, .3)); S.lathe((c[0], c[1], c[2] - q * .6), [(q * .5, 0), (q, q * .4), (q * .85, q * .95), (q * .3, q * 1.3)], 'stone', 7)
for y in (E + 2, E + 16, E + 32): S.lathe((W - .3, y, T - .05), [(.2, 0), (.15, .12), (.14, .45), (.2, .52), (.05, .62)], 'metal', 10)
S.lathe((0, E + 1.2, T - .1), [(.55, 0), (.5, .8), (.1, .9)], 'stone', 10); S.rod((0, E + 1.2, T + .6), (0, E + 1.2, T + 4.6), .07, 'wood', seg=8)
S.T = T; S.stores(-1.6, -12, 5); S.drums(-.2, -27, 5); S.Q = -W; S.rowing_boat(4.6, -20, -.2, 5.0, 'boat'); S.rowing_boat(5.0, -31, -.2, 4.4, 'boat2')
if __name__ == '__main__': S.save(1024)
