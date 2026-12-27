"""A theme's sky picture from a Poly Haven sky HDRI (CC0), for world/shaders/sky_real.gdshader (v8.0).
   python3 tools/real/sky/make_sky.py <hdri id> <name> [res=4k] [cache folder=/tmp/hdri]   -> assets/real/sky/<name>.hdr + .import

What it does with the HDRI:
  - keeps the upper half only (the shader hazes the horizon and draws what is below it): v 0 = zenith, 1 = horizon;
  - turns it so that the sun stands at u = 0.5 (the shader turns it to the theme's sun);
  - takes the sun out (clamps what is within a few degrees of it): the DirectionalLight and the shader's own disc are the sun,
    a second one in the reflections and the ambient light would double it;
  - scales it so that the light of the whole sky on level ground is 1.0 (white, cosine-weighted, without the sun): the theme's
    `sky.energy` is then the brightness of a white thing in the shade, comparable between all skies.
It prints the sun's elevation (give the theme's sun the same) and the sky's mean colour."""
import sys,os,json,urllib.request
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from hdr import read_hdr,write_hdr

def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}),timeout=300).read()

if __name__=='__main__':
    hid,name=sys.argv[1],sys.argv[2]; res=sys.argv[3] if len(sys.argv)>3 else '4k'; cache=sys.argv[4] if len(sys.argv)>4 else '/tmp/hdri'
    os.makedirs(cache,exist_ok=True); src=f'{cache}/{hid}_{res}.hdr'
    if not os.path.exists(src):
        f=json.loads(get('https://api.polyhaven.com/files/'+hid))['hdri'][res]['hdr']; open(src,'wb').write(get(f['url']))
    a=read_hdr(src); h,w,_=a.shape; a=a[:h//2]; h2=h//2
    th=(np.arange(h2)+.5)/h*np.pi; ph=(np.arange(w)+.5)/w*2*np.pi
    L=a@np.array([.2126,.7152,.0722]); y,x=np.unravel_index(L.argmax(),L.shape)
    print('sun: elevation %.1f, longitude %.1f'%(90-(y+.5)/h*180,(x+.5)/w*360))
    a=np.roll(a,w//2-x,1); x=w//2
    d=np.stack([np.sin(th)[:,None]*np.sin(ph),np.repeat(np.cos(th)[:,None],w,1),np.sin(th)[:,None]*np.cos(ph)],-1)
    ang=np.degrees(np.arccos(np.clip(d@d[y,x],-1,1)))
    l2=a@np.array([.2126,.7152,.0722]); cap=np.median(l2[(ang>6)&(ang<8)])*1.6; near=np.clip((8-ang)/3,0,1)
    k=np.where(l2>cap,cap/np.maximum(l2,1e-6),1.0); a=a*(1-near*(1-k))[...,None]
    dO=np.sin(th)[:,None]*(np.pi/h)*(2*np.pi/w); A=(a*(dO*np.cos(th)[:,None])[...,None]).sum((0,1))/np.pi
    m=float(A@np.array([.2126,.7152,.0722])); a/=m
    print('mean colour of its light',(A/m).round(3),' brightest pixel',a.max().round(1))
    for e in (3,10,20,40,70): r=a[int((90-e)/90*h2)]; print('  %2d deg up: median'%e,np.median(r,0).round(2))
    os.makedirs('assets/real/sky',exist_ok=True); p=f'assets/real/sky/{name}.hdr'; write_hdr(p,a); print(p,a.shape,os.path.getsize(p)//1024,'KB')
    open(p+'.import','w').write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{p}"

[params]

compress/mode=2
compress/high_quality=true
compress/hdr_compression=2
mipmaps/generate=true
detect_3d/compress_to=0
''')
