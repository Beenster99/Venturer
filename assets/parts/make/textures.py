"""Tiling noise and cork textures for assets/parts/surface.gdshader, plus CC0 leather, lino, wood and cloth from Poly Haven."""
import os, sys
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures"); N = 1024; r = np.random.default_rng(76)
fx = np.fft.fftfreq(N)[:, None]*N; fy = np.fft.rfftfreq(N)[None]*N; k = np.hypot(fx, fy)


def field(lo, hi, p=0.0, ax=1.0):
    q = np.hypot(fx*ax, fy/ax); s = np.fft.rfft2(r.normal(size=(N, N)))*((q >= lo) & (q <= hi))*np.maximum(q, 1)**p
    v = np.fft.irfft2(s, s=(N, N)); v = (v-v.mean())/v.std(); return np.clip(v*.2+.5, 0, 1).astype(np.float32)


def normal(h, st):
    gx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*st; gy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*st; n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return (n*127.5+127.5).round().astype(np.uint8)


# R broad grime, G fine scratches, B paint-chip breakup, A micro roughness
g = field(1, 60, -1.3); sc = np.zeros((N, N), np.float32)
from PIL import ImageDraw
im = Image.new("L", (N, N)); d = ImageDraw.Draw(im)
for _ in range(1500):
    x, y, a, L = r.random()*N, r.random()*N, r.normal(.4, .9), 10+r.random()**3*160
    for ox in (-N, 0, N):
        for oy in (-N, 0, N): d.line((x+ox, y+oy, x+ox+L*np.cos(a), y+oy+L*np.sin(a)), fill=int(60+r.random()*195))
sc = np.asarray(im)/255.; chip = np.clip(field(6, 220, -1.0), 0, 1); mic = field(30, 500, -.6)
Image.fromarray((np.stack([g, sc, chip, mic], -1)*255).astype(np.uint8), "RGBA").save(f"{OUT}/noise.png")
# Granulated cork under thick paint: worley cells
from scipy.spatial import cKDTree
p = r.random((9000, 2))*N; pp = np.concatenate([p+[i*N, j*N] for i in (-1, 0, 1) for j in (-1, 0, 1)]); yy, xx = np.mgrid[:N, :N]
dd, ii = cKDTree(pp).query(np.stack([xx.ravel(), yy.ravel()], 1), k=2, workers=-1)
h = np.clip((dd[:, 1]-dd[:, 0]).reshape(N, N)/7, 0, 1)**.55*(0.55+.45*r.random(9000)[ii[:, 0] % 9000].reshape(N, N)); h = h*.8+field(40, 300, -.5)*.35
Image.fromarray(normal(h.astype(np.float32), 2.6)).save(f"{OUT}/cork_n.png")
b = field(3, 260, -.9, 2.6)*.7+field(4, 40, -1)*.9; Image.fromarray(normal(b, 5.0)).save(f"{OUT}/paint_n.png")
# Chequer plate: raised lozenges, turned alternately. Eight to a side
v, u = np.mgrid[:N, :N]/N*8; cell = (np.floor(u)+np.floor(v)) % 2; a = u % 1-.5; c = v % 1-.5; q = np.where(cell > 0, 1, -1)*np.pi/4
lo, ac = a*np.cos(q)+c*np.sin(q), -a*np.sin(q)+c*np.cos(q); h = np.clip((1-(lo/.46)**2-(ac/.12)**2)*2.2, 0, 1); Image.fromarray(normal((h*.75+field(20, 400, -.6)*.10).astype(np.float32), 4.0)).save(f"{OUT}/chequer_n.png")
if len(sys.argv) < 2: sys.exit()      # without the folder of photographs, stop here
src = sys.argv[1]
for name, s in dict(leather="fabric_leather_02", lino="linoleum_brown", wood="sapele_veneer", cloth="poly_wool_herringbone").items():
    c = Image.open(f"{src}/{s}_Diffuse.jpg").convert("L"); a = np.asarray(c).astype(np.float32); a = a/a.mean()*128
    ro = np.asarray(Image.open(f"{src}/{s}_Rough.jpg").convert("L")) if os.path.exists(f"{src}/{s}_Rough.jpg") else np.full(a.shape, 150)
    Image.fromarray(np.stack([np.clip(a, 0, 255).astype(np.uint8), ro.astype(np.uint8), ro.astype(np.uint8)], -1)).save(f"{OUT}/{name}_d.jpg", quality=93)
    Image.open(f"{src}/{s}_nor_gl.jpg").convert("RGB").save(f"{OUT}/{name}_n.jpg", quality=93)
