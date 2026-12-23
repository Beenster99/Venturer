# Run from the project folder. Makes the sprites, foam, stars and cloud noise used by the sea.
# Smoke and water sprites with baked light from six directions: 4x4 puffs.
import numpy as np
from PIL import Image
exec(open('world/tools/make_noise.py').read().split("sh=(64")[0].replace("rng=np.random.default_rng(7)","rng=np.random.default_rng(21)"))
N=96
base=[sum(perlin((N,)*3,(3*2**o,)*3)*.55**o for o in range(4)) for _ in range(4)]
z,y,x=np.meshgrid(*[np.linspace(-1,1,N)]*3,indexing='ij')
out1=np.zeros((4*256,4*256,4),np.uint8);out2=out1.copy()
def up(a):return np.asarray(Image.fromarray((np.clip(a,0,1)*255).astype('u1')).resize((256,256),Image.BICUBIC))
for i in range(16):
    n=np.roll(np.transpose(base[i%4],[(0,1,2),(2,0,1),(1,2,0),(0,2,1)][i//4]),(i*11)%N,axis=i%3)
    r=np.sqrt(x*x+(y*1.05)**2+z*z)
    bump=1-worley((N,)*3,(4,)*3) if i%4==0 else bump
    d=np.clip((.80-r+n*.75-bump*.18)*4.2,0,1)*np.clip((1-r)*6,0,1)
    k=9.0/N
    def T(ax,flip):
        a=np.flip(d,ax) if flip else d
        c=np.cumsum(a,ax)-a; c=np.flip(c,ax) if flip else c
        t=np.exp(-c*k*1.0); return t*.75+np.exp(-c*k*.22)*.25
    a=np.exp(-(np.cumsum(d,0)-d)*k); w=a*(1-np.exp(-d*k)); al=w.sum(0); s=lambda t:(w*t).sum(0)/np.maximum(al,1e-3)
    ry,rx=(i//4)*256,(i%4)*256
    # image rows run downwards, so top light travels along +y of the array
    out1[ry:ry+256,rx:rx+256]=np.dstack([up(s(T(2,True))),up(s(T(1,False))),up(s(T(0,False))),up(al)])
    out2[ry:ry+256,rx:rx+256]=np.dstack([up(s(T(2,False))),up(s(T(1,True))),up(s(T(0,True))),up(al)])
Image.fromarray(out1).save('world/fx/puff_a.png');Image.fromarray(out2).save('world/fx/puff_b.png')
# spray: clusters of drops drawn out along their flight, 4x4
sp=np.zeros((1024,1024),np.float32)
for i in range(16):
    c=np.zeros((256,256),np.float32);m=1500
    px=128+rng.normal(size=m)*rng.uniform(22,34);py=128+rng.normal(size=m)*rng.uniform(34,46)
    for X,Y,S,A,Ln in zip(px,py,rng.uniform(.5,2.0,m)**1.3,rng.uniform(.15,.9,m),rng.uniform(2,14,m)):
        for t in np.linspace(0,1,5):
            yy=int(Y+Ln*t);xx=int(X)
            if 5<xx<250 and 5<yy<250:
                q=int(np.ceil(S));c[yy-q:yy+q+1,xx-q:xx+q+1]+=A*.35*np.exp(-(np.arange(-q,q+1)[:,None]**2+np.arange(-q,q+1)[None]**2)/(S*S))
    g=np.exp(-(((np.arange(256)-128)/44)**2)[:,None]-(((np.arange(256)-128)/32)**2)[None])
    nn=up((sum(perlin((1,256,256),(1,6*2**o,6*2**o))[0]*.55**o for o in range(4))+.6)/1.2)/255
    c=1-np.exp(-(c*.9+g*nn**2*1.3))
    e=np.clip(np.minimum.reduce([np.arange(256),255-np.arange(256)])/20,0,1);sp[(i//4)*256:(i//4)*256+256,(i%4)*256:(i%4)*256+256]=c*e[:,None]*e[None]
Image.fromarray((np.clip(sp,0,1)*255).astype('u1')).save('world/fx/spray.png')
