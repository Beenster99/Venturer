# Run from the project folder. Makes the sprites, foam, stars and cloud noise used by the sea.
import numpy as np
from PIL import Image
rng=np.random.default_rng(7)
def worley(shape,cells):
    # tileable F1 distance, numpy loop over 27 neighbours
    cz,cy,cx=cells; pts=rng.random((cz,cy,cx,3),dtype=np.float32)
    nz,ny,nx=shape
    z,y,x=np.meshgrid(*(np.arange(n,dtype=np.float32)/n*c for n,c in zip(shape,cells)),indexing='ij')
    iz,iy,ix=z.astype(int),y.astype(int),x.astype(int); best=np.full(shape,9,np.float32)
    for a in(-1,0,1):
        for b in(-1,0,1):
            for c in(-1,0,1):
                jz,jy,jx=iz+a,iy+b,ix+c; p=pts[jz%cz,jy%cy,jx%cx]
                d=(jz+p[...,0]-z)**2+(jy+p[...,1]-y)**2+(jx+p[...,2]-x)**2
                np.minimum(best,d,out=best)
    return 1-np.clip(np.sqrt(best),0,1)
def perlin(shape,cells):
    g=rng.normal(size=(*cells,3)).astype(np.float32); g/=np.linalg.norm(g,axis=-1,keepdims=True)
    ax=[np.arange(n,dtype=np.float32)/n*c for n,c in zip(shape,cells)]
    z,y,x=np.meshgrid(*ax,indexing='ij'); i=[v.astype(int) for v in(z,y,x)]; f=[v-w for v,w in zip((z,y,x),i)]
    s=[t*t*t*(t*(t*6-15)+10) for t in f]; out=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1):
                gg=g[(i[0]+a)%cells[0],(i[1]+b)%cells[1],(i[2]+c)%cells[2]]
                d=gg[...,0]*(f[0]-a)+gg[...,1]*(f[1]-b)+gg[...,2]*(f[2]-c)
                out=out+d*(s[0] if a else 1-s[0])*(s[1] if b else 1-s[1])*(s[2] if c else 1-s[2])
    return out
sh=(64,128,128)
P=sum(perlin(sh,(2*2**o,4*2**o,4*2**o))*.5**o for o in range(4)); P=(P-P.min())/(P.max()-P.min())
W=worley(sh,(2,4,4))*.6+worley(sh,(4,8,8))*.27+worley(sh,(8,16,16))*.13; W=(W-W.min())/(W.max()-W.min())
S=(P*.55+W*.6); lo,hi=np.percentile(S,[.5,99.8]); S=np.clip((S-lo)/(hi-lo),0,1)
# even histogram so "cover" maps to real cloud amounts
r=np.argsort(np.argsort(S.ravel())).reshape(sh)/S.size; S=.5*S+.5*r
D=worley((32,)*3,(4,)*3)*.6+worley((32,)*3,(8,)*3)*.4; D=(D-D.min())/(D.max()-D.min())
Image.fromarray((S.reshape(64*128,128)*255).astype('u1')).save('/tmp/shape.png')
Image.fromarray((D.reshape(32*32,32)*255).astype('u1')).save('/tmp/detail.png')
# foam: tileable lacy pattern, R = threshold height, G = bubbles
def w2(n,c):return worley((1,n,n),(1,c,c))[0]
n=1024
warp=perlin((1,n,n),(1,8,8))[0]
a=w2(n,14);b=w2(n,37);c=w2(n,90)
def shift(m,w,k):
    y,x=np.indices(m.shape);return m[(y+(w*k)).astype(int)%n,(x+(np.roll(w,311,0)*k)).astype(int)%n]
lace=1-(shift(a,warp,70)*.5+shift(b,warp,40)*.32+c*.18)
r=np.argsort(np.argsort(lace.ravel())).reshape(n,n)/n/n
low=sum(perlin((1,n,n),(1,4*2**o,4*2**o))[0]*.55**o for o in range(4));low=(low-low.min())/(low.max()-low.min())
Image.fromarray((np.dstack([r,c,low])*255).astype('u1')).save('world/ocean/foam.png')
# stars: equirect, magnitudes follow a real-looking distribution, plus a faint Milky Way
H,Wd=1024,2048
st=np.zeros((H,Wd,3),np.float32);k=9000
v=rng.normal(size=(k,3));v/=np.linalg.norm(v,axis=1,keepdims=True)
m=np.minimum(.02*rng.pareto(1.25,k)+.03,1.6)
u=((np.arctan2(v[:,2],v[:,0])/(2*np.pi)%1)*Wd).astype(int);t=(np.arccos(v[:,1])/np.pi*H).astype(int).clip(0,H-1)
tint=np.array([[1,.86,.72],[1,1,1],[.8,.88,1]])[rng.integers(0,3,k)]
np.add.at(st,(t,u),m[:,None]*tint)
yy,xx=np.meshgrid((np.arange(H)+.5)/H*np.pi,(np.arange(Wd)+.5)/Wd*2*np.pi,indexing='ij')
lat=np.arcsin(np.clip(np.sin(yy)*np.cos(xx)*.6+np.cos(yy)*.8,-1,1))
band=np.exp(-(lat/.16)**2)*.0022
nn=sum(perlin((1,H,Wd),(1,4*2**o,8*2**o))[0]*.6**o for o in range(6))
st+=(band*np.clip(.6+nn*1.4,0,2))[...,None]*[.9,.95,1.05]
Image.fromarray((np.clip(st,0,1)**(1/2.2)*255).astype('u1')).save('world/sky/stars.png')
