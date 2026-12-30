"""The textures of the air (v8.2), made from noise, no pictures: python3 tools/real/sky/make_air.py   -> assets/real/sky/
  air_noise.png   256 x 256, tiles: R soft lumps (evenly spread 0..1), G finer lumps, B streaks along x (blowing sand, spindrift), A ridges (curtains)
  puffs.png       1024 x 512, 8 clouds of dust, 256 each: how much light passes to the eye when it comes from the right (R), the left (G) and
                  above (B), and how dense the cloud is (A): world/shaders/loose.gdshaderinc lights them by the sun with it"""
import os,sys
import numpy as np
from PIL import Image
rng=np.random.default_rng(82)
OUT='assets/real/sky'

def field(n,lo,hi,beta,dim=2,stretch=None):
    """Tiling noise with waves of lo..hi cycles, falling off as f^-beta; mean 0, deviation 1."""
    f=np.stack(np.meshgrid(*[np.fft.fftfreq(n)*n]*dim,indexing='ij'))
    if stretch is not None: f=f*np.array(stretch).reshape((-1,)+(1,)*dim)
    r=np.sqrt((f**2).sum(0)); a=np.where((r>=lo)&(r<=hi),np.maximum(r,1e-6)**-beta,0)
    x=np.fft.ifftn(np.fft.fftn(rng.standard_normal((n,)*dim))*a).real; return (x-x.mean())/x.std()
def even(x): o=np.empty(x.size); o[np.argsort(x,None)]=np.linspace(0,1,x.size); return o.reshape(x.shape)

def imp(name,mode=2,hq=True):
    p=f'{OUT}/{name}.import'
    if os.path.exists(p): return
    open(p,'w').write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{OUT}/{name}"

[params]

compress/mode={mode}
compress/high_quality={'true' if hq else 'false'}
compress/normal_map=2
mipmaps/generate=true
process/fix_alpha_border=false
detect_3d/compress_to=0
''')

def noise():
    n=256
    r=even(field(n,1.5,40,1.9)); g=even(field(n,6,110,1.6)); b=even(field(n,1,100,1.35,stretch=(1.0,7.0)))
    a=1-np.abs(field(n,1.5,30,2.0)); a=np.clip((a+1.2)/2.2,0,1)
    im=np.stack([r,g,b,a],-1); Image.fromarray((im*255+.5).astype(np.uint8),'RGBA').save(f'{OUT}/air_noise.png'); imp('air_noise.png',0)

def puffs():
    N=128; S=256; tiles=[]
    g=(np.arange(N)+.5)/N*2-1; z,y,x=np.meshgrid(g,-g,g,indexing='ij') # z towards the eye's back, y up, x right
    for k in range(8):
        big=field(N,1.5,6,1.2,3); mid=field(N,5,20,1.5,3); fine=field(N,14,60,1.4,3)
        # a few lobes, a bit wider than high
        den=np.zeros((N,)*3)
        for j in range(7):
            c=rng.normal(0,.26,3)*np.array([1,.8,1.1]); rad=rng.uniform(.30,.52) if j else .55
            if j==0: c*=.3
            den=np.maximum(den,1-np.sqrt((x-c[2])**2+((y-c[1])*1.08)**2+(z-c[0])**2)/rad)
        d=den*1.25+.17*big+.12*mid+.06*fine-.20
        d=np.clip(d*2.4,0,1)*np.clip((1-np.sqrt(x*x+y*y+z*z))*6,0,1); d=d**1.3
        ds=2.0/N; sig=5.2
        tau=lambda ax,rev:(np.flip(np.cumsum(np.flip(d,ax),ax),ax) if rev else np.cumsum(d,ax))*ds*sig
        view=np.cumsum(d,0)*ds*sig; T=np.exp(-(view-d*ds*sig)) # from the eye inwards
        w=T*d*ds*sig; al=1-np.exp(-d.sum(0)*ds*sig)
        ms=lambda t:.72*np.exp(-t)+.28*np.exp(-t*.28) # (scattered light reaches deeper than the first ray)
        L=[(w*ms(t)).sum(0)/np.maximum(w.sum(0),1e-4) for t in (tau(2,True),tau(2,False),tau(1,False))]
        im=np.stack(L+[al],-1); q=Image.new('RGBA',(S,S)); ch=[Image.fromarray((np.clip(im[...,c],0,1)*255).astype(np.uint8)).resize((S,S),Image.BICUBIC) for c in range(4)]
        q=np.stack([np.asarray(c) for c in ch],-1).astype(np.float32)/255
        # finer edges than the volume has
        n2=field(S,10,120,1.3); q[...,3]=np.clip(q[...,3]+(q[...,3]*(1-q[...,3]))*n2*.35,0,1)
        q[[0,-1],:,3]=0; q[:,[0,-1],3]=0; tiles.append(q)
    im=np.concatenate([np.concatenate(tiles[:4],1),np.concatenate(tiles[4:],1)],0)
    Image.fromarray((im*255+.5).astype(np.uint8),'RGBA').save(f'{OUT}/puffs.png'); imp('puffs.png')

if __name__=='__main__':
    noise(); puffs()
    for f in ('air_noise','puffs'): print(f,os.path.getsize(f'{OUT}/{f}.png')//1024,'KB')
