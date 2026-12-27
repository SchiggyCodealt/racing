"""What the land scripts share: the map data in the site's frame (x east, z south), the built track, the ground grid.
   Paths: GEO = the raw map data (not in the repo), OUT = data/sites/monaco, TMP = the track dump and work files."""
import json,os,numpy as np
from shapely.geometry import shape,Polygon,MultiPolygon,LineString,Point,box
from shapely.ops import unary_union
from shapely import affinity
from PIL import Image,ImageDraw
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'../../..'))
GEO=os.environ.get('GEO','/home/user/geo/monaco')
TMP=os.environ.get('TMP_LAND','/tmp/land')
OUT=f'{ROOT}/data/sites/monaco'
O=json.load(open(f'{OUT}/road.json'))['origin']
X0,Z0,STEP,NX,NZ=-900.,-1120.,2.,951,1151         # the ground grid (ground.bin)
X1,Z1=X0+(NX-1)*STEP,Z0+(NZ-1)*STEP
def T(c): return [((p[0]-O['lon'])*O['kx'],-(p[1]-O['lat'])*O['ky']) for p in c]
_L={}
def layer(n):
    if n not in _L: _L[n]=json.load(open(f'{GEO}/{n}.geojson'))['features']
    return _L[n]
def polys(f):
    """The feature's areas as shapely polygons in the site's frame."""
    g=f['geometry'];P=[g['coordinates']] if g['type']=='Polygon' else g['coordinates'] if g['type']=='MultiPolygon' else []
    return [q for q in (Polygon(T(p[0]),[T(h) for h in p[1:]]).buffer(0) for p in P) if not q.is_empty]
def lines(f):
    g=f['geometry'];L=[g['coordinates']] if g['type']=='LineString' else g['coordinates'] if g['type']=='MultiLineString' else []
    return [T(l) for l in L if len(l)>1]
def cls(f): return f['properties'].get('class')
def name(f): return (f['properties'].get('names') or {}).get('primary')
def flat(g):
    """A geometry's plain polygons."""
    return [g] if g.geom_type=='Polygon' else [p for p in getattr(g,'geoms',[]) if p.geom_type=='Polygon']
def raster(shapes,x0=X0,z0=Z0,step=STEP,nx=NX,nz=NZ,ss=1):
    """Mask of the polygons at the grid's nodes."""
    im=Image.new('L',(nx,nz),0);d=ImageDraw.Draw(im)
    for q in shapes:
        for p in flat(q):
            d.polygon([((x-x0)/step,(z-z0)/step) for x,z in p.exterior.coords],fill=1)
            for h in p.interiors: d.polygon([((x-x0)/step,(z-z0)/step) for x,z in h.coords],fill=0)
    return np.array(im)>0
def inside(g,X,Z):
    """Exactly which of the grid's nodes lie in the shape."""
    import shapely
    m=np.zeros(X.shape,bool);x0,z0,x1,z1=g.bounds;b=(X>=x0)&(X<=x1)&(Z>=z0)&(Z<=z1);shapely.prepare(g);m[b]=shapely.contains_xy(g,X[b],Z[b]);return m
class Track:
    def __init__(s):
        t=json.load(open(f'{TMP}/track.json'));s.n=t['count'];s.seg=t['seg_len'];s.s=np.arange(s.n)*s.seg;s.L=s.n*s.seg
        for k in('x','y','z','nx','nz','tx','tz','hw','tan_b'): setattr(s,k,np.array(t[k]))
    def i(s,m): return int(round(m/s.seg))%s.n
    def pt(s,i,lat): i=i%s.n;return (float(s.x[i]+s.nx[i]*lat),float(s.z[i]+s.nz[i]*lat))
    def edge_y(s,i,side): i=i%s.n;return float(s.y[i]-side*s.hw[i]*s.tan_b[i])
_sea=None
def sea():
    """The sea around the site (one shapely geometry): the map's ocean, cut to the site."""
    global _sea
    if _sea is None:
        b=box(-2600,-2800,2700,2900)
        _sea=unary_union([q.intersection(b) for f in layer('water') if cls(f)=='ocean' for q in polys(f)]).buffer(0)
    return _sea
# ---- what the map does not say ---------------------------------------------------------------------------------
TUNNEL=(1482.,1840.)                                # m from the line: the roofed part
DECK=8.4                                            # the ground over the tunnel, above the road
MARGIN=1.6                                          # the strip at road height beyond the road's edge
def deck_margin(): return 3.4
