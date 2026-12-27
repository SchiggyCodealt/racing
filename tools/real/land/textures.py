"""The land's texture arrays from Poly Haven's CC0 photos: assets/real/tex/land/{albedo,detail}.webp, layers below each other.
   albedo: colour with a share of the ambient occlusion in it, evened out (no light or dark side that would show as tiling).
   detail: R roughness, G normal y, B height-ish occlusion, A normal x (packs best as DXT5).
   python3 tools/real/land/textures.py      (the order is LAY in mesh.py and in world/real/land.gd)"""
import sys,os,io,json,urllib.request,numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'../../..'));TMP=os.environ.get('TMP_LAND','/tmp/land')+'/tex';os.makedirs(TMP,exist_ok=True)
# id, wanted mean colour (sRGB) or None, saturation, contrast, share of the low frequencies that stays
L=[('asphalt_04',(104,103,102),.35,1.0,.35),('concrete_pavement_02',(172,162,150),.75,.95,.6),('concrete_floor_02',(158,151,139),.55,.62,.3),
('leafy_grass',(98,104,62),.62,.9,.45),('aerial_rocks_01',(126,122,92),.85,.95,.7),('marble_cliff_06',(168,155,136),.62,.9,.75),
('old_stone_wall',(160,148,130),.7,.95,.5),('sandstone_blocks_08',(170,160,142),.6,1.15,.45),('concrete_wall_008',(166,164,158),.4,1.1,.5)]
S=1024
def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}),timeout=120).read()
def maps(i):
    out={}
    for key,n in(('Diffuse','albedo'),('nor_gl','normal'),('arm','arm')):
        p=f'{TMP}/{i}_{n}.jpg'
        if not os.path.exists(p): open(p,'wb').write(get(json.loads(get('https://api.polyhaven.com/files/'+i))[key]['1k']['jpg']['url']))
        out[n]=np.asarray(Image.open(p).convert('RGB').resize((S,S),Image.LANCZOS),np.float32)
    return out
A=[];D=[]
for i,mean,sat,con,low in L:
    m=maps(i);a=m['albedo'];g=a.mean(2,keepdims=True);a=g+(a-g)*sat
    lo=np.stack([gaussian_filter(a[...,k],90,mode='wrap') for k in range(3)],-1);a=a-lo*(1-low)+a.mean((0,1))*(1-low)
    a=(a-a.mean((0,1)))*con+(np.array(mean) if mean else a.mean((0,1)));ao=m['arm'][...,0:1]/255;a*=.55+.45*ao
    if i=='leafy_grass': g=a.mean(2,keepdims=True);a=a*[.96,1.02,.84]
    a=np.clip(a*(np.array(mean).mean()/a.mean()),0,255);n=m['normal']
    A.append(a);D.append(np.concatenate([m['arm'][...,1:2],n[...,1:2],ao*255,n[...,0:1]],-1));print(i,a.mean((0,1)).round(),'rough',m['arm'][...,1].mean().round())
d=f'{ROOT}/assets/real/tex/land';os.makedirs(d,exist_ok=True)
Image.fromarray(np.concatenate(A).astype('u1')).save(f'{d}/albedo.webp',quality=93,method=5)
Image.fromarray(np.concatenate(D).astype('u1'),'RGBA').save(f'{d}/detail.webp',lossless=False,quality=86,alpha_quality=88,method=5,exact=True)
for n in('albedo','detail'):
    open(f'{d}/{n}.webp.import','w').write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://assets/real/tex/land/{n}.webp"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=1
slices/vertical={len(L)}
''');print(n,os.path.getsize(f'{d}/{n}.webp')//1024,'KB')
# water: two octaves of waves as a tiling normal map (R, G) and a foam/height pattern (B), made here
rng=np.random.default_rng(3);N=512;kx=np.fft.fftfreq(N)*N;KX,KY=np.meshgrid(kx,kx);K=np.hypot(KX,KY);K[0,0]=1
def waves(k0,w,ang,spread): 
    th=np.arctan2(KY,KX);sp=np.exp(-((np.log(K/k0))/w)**2)*(np.abs(np.cos((th-ang)/1))**spread);f=np.fft.ifft2(sp*np.exp(2j*np.pi*rng.random((N,N)))).real;return f/f.std()
h=waves(7,.55,.5,2)+.55*waves(18,.5,1.1,1)+.32*waves(46,.5,.2,1)
gx=(np.roll(h,-1,1)-np.roll(h,1,1));gy=(np.roll(h,-1,0)-np.roll(h,1,0));s=2.2;nz=1/np.sqrt((gx*s)**2+(gy*s)**2+1)
hh=(h-h.min())/np.ptp(h);im=np.stack([(-gx*s*nz)*.5+.5,(gy*s*nz)*.5+.5,hh],-1);Image.fromarray((np.clip(im,0,1)*255).astype('u1')).save(f'{d}/water.png');print('water slope rms',np.sqrt((gx**2).mean())*s)
