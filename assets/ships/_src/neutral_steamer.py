"""A neutral cargo steamer, here Swedish: the ore steamer of 118 m without guns, her flag painted large on both sides and on a hatch,
her country's name beside it, and lamps hung out at night to show them."""
from warship import *
Warship.neutral = True
from ore_steamer import S, main, isle, B0, B1, PO, FC
S.lamps = []
# The flag of Sweden, 5 to 8, with the arms 5-2-9 along and 4-2-4 down, bow to the right on the starboard side.
def flag_at(c, z, h):
    ln = h * 1.6; u = ln / 16; v = h / 10
    for s, side in ((1, 'starboard'), (-1, 'port')):
        fore = 1 if s < 0 else -1      # the hoist of a flag points forward on both sides
        x = lambda q: c + fore * (ln / 2 - q * u)
        def put(a, b, z0, z1, mat):
            a, b = sorted((x(a), x(b))); xs = [a] + [q for q in S.stations() if a + .2 < q < b - .2] + [b]; zs = np.linspace(z0, z1, max(2, int((z1 - z0) / .5) + 1))
            r = [[(S.lean(q, k), s * (S.half(S.lean(q, k), k) + .035), k) for k in zs] for q in xs]; S.loft(r if s > 0 else [t[::-1] for t in r], mat, cap=False, closed=False)
        lo, m0, m1, hi = z - h / 2, z - v, z + v, z + h / 2
        for a, b in ((0, 5), (7, 16)): put(a, b, lo, m0, 'flagblue'); put(a, b, m1, hi, 'flagblue'); put(a, b, m0, m1, 'flagyellow')
        put(5, 7, lo, hi, 'flagyellow')
fore_c = 57.5; flag_at(fore_c, 2.4, 3.6)
def name_at(text, c, z, h):
    """Painted capitals, taken from Blender's own font and laid on the hull."""
    cv = bpy.data.curves.new('name', 'FONT'); cv.body = text; cv.offset = .018; cv.space_character = 1.12; cv.resolution_u = 3
    me = bpy.data.objects.new('name', cv).to_mesh(); me.calc_loop_triangles(); p = np.array([v.co[:2] for v in me.vertices]); lo, hi = p.min(0), p.max(0); p = (p - (lo + hi) / 2) * h / (hi[1] - lo[1]); f = [tuple(t.vertices) for t in me.loop_triangles]
    for s in (1, -1): S.add([(c + s * x, s * (S.half(c + s * x, z + y) + .05), z + y) for x, y in p], f if s > 0 else [t for t in f], 'white', False)
name_at('SVERIGE', 84.5, 1.6, 2.0); name_at('SVERIGE', 30.5, 1.6, 2.0)
z = main(95.5) + 1.27      # the same flag for the sky to see, on number four hatch
S.box(92.4, 98.8, -2.0, 2.0, z - .3, z, 'flagblue'); S.box(92.4, 98.8, -.4, .4, z, z + .015, 'flagyellow'); S.box(96.0, 96.8, -2.0, 2.0, z, z + .015, 'flagyellow')
for s in (1, -1):       # lamps over the side to light the flag and the names, and along the decks
    for c in (54.5, 60.5, 30.5, 84.5):
        y = S.half(c, 3.2); top = isle(c) if B0 < c < B1 else main(c) + 1.1; S.rod((c, s * y, top), (c, s * (y + 1.6), top + .45), .035, 'metal', seg=5); S.lathe((c, s * (y + 1.6), top + .2), [(.22, 0), (.16, .18), (.05, .26)], 'metal', 10, cap=False); S.bulb(c, s * (y + 1.6), top + .22)
    for x in (4, 10, 48.5, 66, 110): S.bulb(x, s * (S.half(x, isle(x)) - .25), isle(x) + 1.3)
    S.bulb(64.65, s * 8.15, 10.15, 1 if s < 0 else 2); S.bulb(60, s * 5.4, 6.6); S.bulb(52, s * 3.8, 6.6)
S.bulb(86.8 + .4, 0, 21.0, 3); S.bulb(28.6 + .4, 0, 25.0, 3); S.bulb(.4, 0, 5.6)
S.flag(-.95, 0, 8.4, 2.9, 1.8, lambda u, v: 'flagyellow' if .31 < u < .44 or abs(v - .5) < .1 else 'flagblue')
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048))); S.write_lamps()
