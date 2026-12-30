"""The colour of the haze in every direction (v8.2): python3 tools/real/sky/make_haze.py   -> data/haze.json
What stands far away fades into the sky behind it. So the haze takes its colour from the sky picture itself: a blurred, small copy of its lowest
45 degrees, {name: [w, h, [r, g, b, ...]]}, rows from the horizon up, columns as in the picture (sun in the middle), in the picture's units
(light on level ground = 1), without the theme's tint. World: world/shaders/sky_haze.gdshaderinc, made into a texture by world/real/air.gd."""
import glob,json,os
import numpy as np
from hdr import read_hdr
W,H,TOP=48,10,45.0
SQUEEZE=0.55   # themes.gd real.sky.squeeze
def blur(a,s,axis,wrap):
    n=max(1,int(s*3)); k=np.exp(-.5*(np.arange(-n,n+1)/s)**2); k/=k.sum()
    p=[(0,0)]*3; p[axis]=(n,n); a=np.pad(a,p,mode='wrap' if wrap else 'edge')
    return np.apply_along_axis(lambda v:np.convolve(v,k,'valid'),axis,a)
def rows(h,el):
    e=el/90; q=1-SQUEEZE; t=(np.sqrt(SQUEEZE**2+4*q*e)-SQUEEZE)/(2*q); return np.clip((1-t)*h-.5,0,h-1)
out={}
for p in sorted(glob.glob('assets/real/sky/*.hdr')):
    name=os.path.basename(p)[:-4]
    if name=='riviera': continue # (Monaco has its own haze)
    a=read_hdr(p).astype(float); h,w,_=a.shape
    a=a[:,:w//256*256].reshape(h,256,-1,3).mean(2)
    # rows of even degrees; the lowest 3 are often the picture's own land
    el=np.arange(0,TOP+15,.5); r=rows(h,np.maximum(el,3.5)); i=np.floor(r).astype(int); f=(r-i)[:,None,None]
    b=a[i]*(1-f)+a[np.minimum(i+1,h-1)]*f
    L=b@np.array([.2126,.7152,.0722]); cap=np.median(L)*2.2; b*=(cap/np.maximum(L,cap))[...,None] # (the sun's side stays within reason)
    b=blur(blur(b,256*8/360,1,True),4/.5,0,False)
    c=np.stack([b[np.abs(el-(k+.5)/H*TOP).argmin()] for k in range(H)])
    x=(np.arange(W)+.5)/W*256-.5; j=np.floor(x).astype(int); f=(x-j)[None,:,None]
    c=c[:,j%256]*(1-f)+c[:,(j+1)%256]*f
    out[name]=[W,H,[round(float(v),3) for v in c.ravel()]]
    print(name,'horizon',c[0].mean(0).round(2),'20 deg up',c[4].mean(0).round(2))
json.dump(out,open('data/haze.json','w'),separators=(',',':'))
print(os.path.getsize('data/haze.json')//1024,'KB')
