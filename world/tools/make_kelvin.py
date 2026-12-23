# Run from the project folder. Makes the sprites, foam, stars and cloud noise used by the sea.
# Kelvin wake of a moving hull, as height and foam in ship lengths. x: 0..1.6 L abeam, y: -0.75 L ahead .. 4 L astern
import numpy as np
from PIL import Image
W,H=384,1024
x=(np.arange(W)+.5)/W*1.6; y=(np.arange(H)+.5)/H*4.75-.75
X,Y=np.meshgrid(x,y)
Fn=.30; k0=1/Fn**2                      # in ship lengths
def src(yo,strength,sig):
    z=np.zeros_like(X); 
    th=np.linspace(-np.pi/2*.93,np.pi/2*.93,360)
    for t in th:
        k=k0/np.cos(t)**2
        if k>170: continue
        a=np.cos(t)**-1.5*np.exp(-(k*sig)**2/2)
        for sgn in (1,):
            z+=a*np.sin(k*((Y-yo)*np.cos(t)+X*np.sin(t)))*(1)
    ahead=1/(1+np.exp(-(Y-yo)*40))
    return strength*z*ahead/len(th)
z=src(-.5,1,.022)-src(.45,.8,.026)
r=np.sqrt(X**2+(Y+.5).clip(0)**2)
z*=1/(1+.35*(Y+.5).clip(0))
half=.5*.115*np.sqrt(np.clip(1-(np.abs(Y)/.5)**2.6,0,1))
# envelope: Kelvin wedge
wedge=np.tan(np.radians(21))*(Y+.53).clip(0)+.02
z*=1/(1+np.exp((X-wedge)*60))
z/=np.percentile(np.abs(z),99.7)
# bow wave crest foam peeling away, hull-side wash, stern churn
d_bow=X-(.012+.36*(Y+.5).clip(0)**.82)
bow=np.exp(-(d_bow/.018)**2)*np.exp(-((Y+.5)/.42).clip(0)**1.3*1.2)*(Y>-.52)
side=np.exp(-((X-half).clip(0)/.018)**1.2)*(np.abs(Y)<.52)*.55*np.exp(-(Y+.5).clip(0)*.6)
w=.05+.028*(Y-.42).clip(0)**.7
st=np.exp(-(X/w)**4)*(1/(1+np.exp(-(Y-.44)*70)))*(.95*np.exp(-(Y-.45).clip(0)/1.5)+.12)
edge=np.exp(-((X-w)/.012)**2)*(Y>.45)*.35*np.exp(-(Y-.45).clip(0)/2.5)
f=np.clip(np.maximum.reduce([bow,side,st,edge]),0,1)
fade=np.clip((4.0-Y)/.8,0,1)*np.clip((1.6-X)/.2,0,1)
z*=fade; f*=fade
Image.fromarray(np.dstack([(np.clip(z*.5+.5,0,1)*255),f*255,0*f]).astype('u1')).save('world/ocean/kelvin.png')
