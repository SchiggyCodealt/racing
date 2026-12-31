"""A theme's sky picture from a Poly Haven sky HDRI (CC0), for world/shaders/sky_real.gdshader (v8.0).
   python3 tools/real/sky/make_sky.py <hdri id> <name> [res=4k] [cache folder=/tmp/hdri] [size=4096x1024] [squeeze=1] [sun=degrees]
       -> assets/real/sky/<name>.hdr + .import
   python3 tools/real/sky/make_sky.py all     the skies of the off-road places (v8.2) and of the walled tracks (v8.3) and the real circuits (v8.4): PLACES below, or those named

What it does with the HDRI:
  - keeps the upper half only (the shader hazes the horizon and draws what is below it): v 0 = zenith, 1 = horizon;
  - turns it so that the sun stands at u = 0.5 (the shader turns it to the theme's sun);
  - takes the sun out (clamps what is within a few degrees of it): the DirectionalLight and the shader's own disc are the sun,
    a second one in the reflections and the ambient light would double it;
  - (v8.2) sun=E: moves the sun, with its glow and clouds, to E degrees (the sky below it stretched, that above it pressed together);
  - (v8.2) squeeze=q below 1: the rows lie closer at the horizon, where a driver looks, than at the zenith: with t = 1 - v the elevation
    is 90 (q t + (1 - q) t^2) degrees (the shader's `squeeze`; 1 = even rows);
  - scales it so that the light of the whole sky on level ground is 1.0 (white, cosine-weighted, without the sun): the theme's
    `sky.energy` is then the brightness of a white thing in the shade, comparable between all skies.
It prints the sun's elevation (give the theme's sun the same) and the sky's mean colour."""
import sys,os,json,urllib.request
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from hdr import read_hdr,write_hdr

# name: (HDRI, size, the sun's height); rows squeezed by 0.55. Skies with sharp clouds get more pixels than misty ones.
PLACES={
    'alpine':('kloofendal_38d_partly_cloudy_puresky','3072x640',34),
    'pass':('kloppenheim_03_puresky','3072x640',36),
    'desert':('scythian_tombs_puresky','3072x640',27),
    'canyon':('evening_road_01_puresky','3072x640',17),
    'autumn':('kloofendal_28d_misty_puresky','1024x256',22),
    'arctic':('qwantani_moonrise_puresky','1536x384',30),
    'highland':('farm_field_puresky','3072x640',34),
    'pinewood':('sunflowers_puresky','3072x640',32),
    'dunes':('hilly_terrain_01_puresky','2560x512',15),
    'frozen':('snow_field_puresky','2048x512',15),
    'jungle':('overcast_soil_puresky','2560x512',45),
    # (v8.3) the walled tracks
    'farmland':('rustig_koppie_puresky','1536x384',20),
    'vineyards':('kloofendal_48d_partly_cloudy_puresky','2048x512',42),
    'speedway':('belfast_sunset_puresky','1536x384',4),
    'quarry':('qwantani_noon_puresky','1024x256',58),
    'bay':('kloppenheim_06_puresky','2048x512',7),
    'cliffs':('table_mountain_1_puresky','2048x512',22),
    'beach':('kloppenheim_05_puresky','2048x512',62),
    'city':('kloppenheim_02_puresky','1024x256',17),
    # (v8.4) the real circuits
    'parkland':('sunflowers_puresky','2048x512',46),
    'styria':('kloofendal_48d_partly_cloudy_puresky','2560x512',44),
    'sarthe':('wasteland_clouds_puresky','1536x384',11),
}
# (v8.3) A big city's lamps on the air over it: how much light, how high it reaches (sine), its colour, and where it is strongest (turns from the sun).
DOME={'city':(7.0,0.11,(1.0,.62,.36),0.45)}

def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'asset-fetch/1.0'}),timeout=300).read()

def fetch(hid,res,cache):
    os.makedirs(cache,exist_ok=True); src=f'{cache}/{hid}_{res}.hdr'
    if not os.path.exists(src):
        f=json.loads(get('https://api.polyhaven.com/files/'+hid))['hdri'][res]['hdr']; b=get(f['url']); open(src,'wb').write(b)
    return read_hdr(src)

def resample(a,W,H,squeeze,s0,s1):
    """The upper half `a` (even rows) as W x H with squeezed rows, the sun moved from s0 to s1 degrees up."""
    h,w,_=a.shape
    if (W,H)==(w,h) and squeeze==1 and s0==s1: return a
    # rows: average over what each new row covers, by the running sum along the elevation
    t=np.linspace(1,0,H+1); e=90*(squeeze*t+(1-squeeze)*t*t)
    if s0!=s1:
        from scipy.interpolate import PchipInterpolator
        e=PchipInterpolator([0,s1,90],[0,s0,90])(e)
    y=np.clip((90-e)/90*h,0,h); c=np.concatenate([np.zeros((1,)+a.shape[1:]),np.cumsum(a.astype(np.float64),0)])
    def at(y): i=np.minimum(y.astype(int),h-1); f=(y-i)[:,None,None]; return c[i]*(1-f)+c[i+1]*f
    d=np.diff(y)
    # (a row thinner than a source row: a straight line between the two nearest instead of a repeated row)
    m=(y[1:]+y[:-1])/2-.5; i=np.clip(np.floor(m).astype(int),0,h-2); f=np.clip(m-i,0,1)[:,None,None]
    r=np.where((d>=1)[:,None,None],(at(y[1:])-at(y[:-1]))/np.maximum(d,1e-9)[:,None,None],a[i]*(1-f)+a[i+1]*f)
    # columns, the same way, round the seam
    x=np.linspace(0,w,W+1); c=np.concatenate([np.zeros((H,1,3)),np.cumsum(r,1)],1); i=np.minimum(x.astype(int),w-1); f=(x-i)[None,:,None]
    s=c[:,i]*(1-f)+c[:,np.minimum(i+1,w)]*f
    return ((s[:,1:]-s[:,:-1])/(w/W)).astype(np.float32)

def dome(a,e,power,high,col,at):
    """A night sky without its stars (the shader draws sharp ones) and with the glow of a city over the horizon."""
    from scipy.ndimage import median_filter,gaussian_filter
    a=np.stack([gaussian_filter(median_filter(a[...,c],9,mode='nearest'),2.5,mode=('nearest','wrap')) for c in range(3)],-1)
    a=.3*a+.7*np.median(a,1,keepdims=True) # (little is left of the moon's pillar of light, the shader makes its own)
    H,W,_=a.shape; u=(np.arange(W)+.5)/W-.5-at; m=float(np.median(a)); h=np.sin(np.radians(e))[:,None]
    k=.62+.38*np.cos(2*np.pi*u)+.10*np.sin(6*np.pi*u+1.3)+.07*np.sin(10*np.pi*u+.4)
    g=power*m*(np.exp(-h/high)*.75+np.exp(-h/(high*3.2))*.25)*k
    return (a+g[...,None]*np.array(col)).astype(np.float32)

def make(hid,name,res='4k',cache='/tmp/hdri',size='4096x1024',squeeze=1.0,sun=None):
    a=fetch(hid,res,cache); h,w,_=a.shape; a=a[:h//2]; h2=h//2
    th=(np.arange(h2)+.5)/h*np.pi; ph=(np.arange(w)+.5)/w*2*np.pi
    L=a@np.array([.2126,.7152,.0722]); y,x=np.unravel_index(L.argmax(),L.shape); el=90-(y+.5)/h*180
    print(name,hid); print('sun: elevation %.1f, longitude %.1f'%(el,(x+.5)/w*360))
    a=np.roll(a,w//2-x,1); x=w//2
    d=np.stack([np.sin(th)[:,None]*np.sin(ph),np.repeat(np.cos(th)[:,None],w,1),np.sin(th)[:,None]*np.cos(ph)],-1)
    ang=np.degrees(np.arccos(np.clip(d@d[y,x],-1,1)))
    l2=a@np.array([.2126,.7152,.0722]); cap=np.median(l2[(ang>6)&(ang<8)])*1.6; near=np.clip((8-ang)/3,0,1)
    k=np.where(l2>cap,cap/np.maximum(l2,1e-6),1.0); a=a*(1-near*(1-k))[...,None]
    W,H=map(int,size.split('x')); a=resample(a,W,H,squeeze,el,sun if sun is not None else el)
    t=np.linspace(1,0,H+1); e=np.radians(90*(squeeze*t+(1-squeeze)*t*t)); cw=(np.sin(e[:-1])**2-np.sin(e[1:])**2)/W # (its share of the light on level ground)
    if name in DOME: a=dome(a,(np.degrees(e[:-1])+np.degrees(e[1:]))/2,*DOME[name])
    A=(a*cw[:,None,None]).sum((0,1)); m=float(A@np.array([.2126,.7152,.0722])); a=a/m
    print('mean colour of its light',(A/m).round(3),' brightest pixel',a.max().round(1))
    em=(np.degrees(e[:-1])+np.degrees(e[1:]))/2
    for q in (3,10,20,40,70): r=a[np.abs(em-q).argmin()]; print('  %2d deg up: median'%q,np.median(r,0).round(2))
    os.makedirs('assets/real/sky',exist_ok=True); p=f'assets/real/sky/{name}.hdr'; write_hdr(p,a); print(p,a.shape,os.path.getsize(p)//1024,'KB')
    if not os.path.exists(p+'.import'): open(p+'.import','w').write(f'''[remap]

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

if __name__=='__main__':
    if sys.argv[1]=='all':
        for n,(hid,size,sun) in PLACES.items():
            if len(sys.argv)<3 or n in sys.argv[2:]: make(hid,n,'4k','/tmp/hdri',size,0.55,sun)
    else:
        o=dict(q.split('=') for q in sys.argv[3:] if '=' in q); v=[q for q in sys.argv[3:] if '=' not in q]
        make(sys.argv[1],sys.argv[2],v[0] if v else o.get('res','4k'),v[1] if len(v)>1 else o.get('cache','/tmp/hdri'),
            o.get('size','4096x1024'),float(o.get('squeeze',1)),float(o['sun']) if 'sun' in o else None)
