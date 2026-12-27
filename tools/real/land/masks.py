"""What lies where on the ground, as distances (edges stay sharp at 1 m a pixel):
   land_mask.png  R asphalt, G paving, B lawn and beds, A buildings; 128 + 16 a metre inside; the ground grid's area, 1 m a pixel
   land_shore.png the distance to the shore for the sea (128 + 1 a metre into the sea), 4 m a pixel, x -1100..1200, z -1300..1400
   python3 tools/real/land/masks.py"""
from common import *
from scipy.ndimage import distance_transform_edt,gaussian_filter,map_coordinates
WID={'motorway':9,'primary':9.,'secondary':8.,'tertiary':7.,'residential':6.,'living_street':5.5,'unclassified':5.5,'service':4.2,'track':3}
PAVE={'pedestrian':5.,'footway':2.2,'steps':2.4,'path':1.6}
GREEN=('grass','garden','park','flowerbed','meadow','orchard','forest','wood','cemetery','dog_park','scrub','shrubbery','heath','allotments')
def open_parts(f,l):
    g=LineString(l);cut=[]
    for r in f['properties'].get('road_flags') or []:
        if set(r['values'])&{'is_tunnel','is_indoor','is_covered'}: cut.append(r.get('between') or [0,1])
    for r in f['properties'].get('level_rules') or []:
        if r['value']<0: cut.append(r.get('between') or [0,1])
    if not cut: return [g]
    from shapely.ops import substring
    p=0;out=[]
    for a,b in sorted(cut):
        if a>p+.01: out.append(substring(g,p,a,True))
        p=max(p,b)
    if p<.99: out.append(substring(g,p,1,True))
    return [q for q in out if q.geom_type=='LineString']
def street_area(near):
    """The asphalt of the streets and car parks inside `near`, corners rounded, gaps to the lap closed by the caller."""
    A=unary_union([p.buffer(WID[cls(f)]/2) for f in layer('segment') if cls(f) in WID for l in lines(f) if LineString(l).intersects(near) for p in open_parts(f,l) if not p.is_empty]+[q for f in layer('infrastructure') if cls(f) in('parking','parking_space') for q in polys(f)]).buffer(0).intersection(near)
    return A.buffer(1.6).buffer(-3.2).buffer(1.6).union(A.buffer(-.4).buffer(.4)).buffer(0)
_w=None
def wild_share(x,z):
    """0..1: natural hillside (scrub, wood, rock) rather than town."""
    global _w
    if _w is None:
        s=4.;nx,nz=int((X1-X0)/s)+1,int((Z1-Z0)/s)+1;kw=dict(step=s,nx=nx,nz=nz)
        nat=raster([q for f in layer('land') if cls(f) in('wood','forest','scrub','bare_rock','heath') for q in polys(f)],**kw)
        built=raster([q.buffer(9) for f in layer('building') for q in polys(f)],**kw)
        road=raster([LineString(l).buffer(7) for f in layer('segment') if cls(f) in WID for l in lines(f)],**kw)
        h=np.load(f'{TMP}/h.npy');h=h[::2,::2][:nz,:nx];far=distance_transform_edt(~built)*s>18
        w=(nat&~built)|(far&~road&(h>75));w[:int((-990-Z0)/s)]|=(~built&~road)[:int((-990-Z0)/s)]
        _w=(gaussian_filter(w.astype(float),1.2),s)
    return map_coordinates(_w[0],[(np.asarray(z)-Z0)/_w[1],(np.asarray(x)-X0)/_w[1]],order=1,mode='nearest')
if __name__=='__main__':
    import shapely
    from scipy.spatial import cKDTree
    s=1.;nx,nz=int((X1-X0)/s),int((Z1-Z0)/s);xx,zz=np.meshgrid(X0+s/2+s*np.arange(nx),Z0+s/2+s*np.arange(nz));kw=dict(x0=X0+s/2,z0=Z0+s/2,step=s,nx=nx,nz=nz)
    U=lambda l:unary_union([q for q in l if not q.is_empty]).buffer(0);near=box(X0,Z0,X1,Z1).buffer(20)
    tr=Track();lap=U([Polygon([tr.pt(k,tr.hw[k]+.7),tr.pt(k+1,tr.hw[(k+1)%tr.n]+.7),tr.pt(k+1,-tr.hw[(k+1)%tr.n]-.7),tr.pt(k,-tr.hw[k]-.7)]).buffer(.01) for k in range(tr.n) if not TUNNEL[0]<tr.s[k]<TUNNEL[1]])
    seg=layer('segment')
    A=street_area(near)
    P=U([p.buffer(PAVE[cls(f)]/2) for f in seg if cls(f) in PAVE for l in lines(f) for p in open_parts(f,l)]+[q for f in layer('land_use') if cls(f) in('pedestrian','plaza') for q in polys(f)]).intersection(near).difference(A)
    B=U([q for f in layer('building') for q in polys(f)]).intersection(near)
    Gn=U([q for n in('land_use','land') for f in layer(n) if cls(f) in GREEN for q in polys(f)]).intersection(near).difference(U([A,P,B]).buffer(.05))
    def sd(g):
        """Metres into the shape at every pixel, exact near its edge."""
        m=raster([g],**kw);d=(distance_transform_edt(m)-distance_transform_edt(~m))*s;q=abs(d)<9;x,z=xx[q],zz[q]
        r=[x_ for p in flat(g) for x_ in[p.exterior]+list(p.interiors)];e=np.concatenate([shapely.get_coordinates(shapely.segmentize(x_,.2)) for x_ in r]);shapely.prepare(g)
        d[q]=cKDTree(e).query(np.c_[x,z],workers=4)[0]*np.where(shapely.contains_xy(g,x,z),1,-1);return d
    im=np.stack([np.clip(128+16*sd(m),0,255) for m in(A.union(lap).buffer(1.3).buffer(-1.3),P,Gn,B)],-1).round().astype('u1')
    p=f'{ROOT}/data/sites/monaco/land_mask.png';Image.fromarray(im).save(p,optimize=True);print(im.shape,os.path.getsize(p)//1024,'KB')
    S=raster([sea()],x0=-1100,z0=-1300,step=4.,nx=576,nz=676);d=(distance_transform_edt(S)-distance_transform_edt(~S))*4
    q=f'{ROOT}/data/sites/monaco/land_shore.png';
    # G: how open the water is (0 in the harbour, 1 at sea)
    big=raster([sea()],x0=-3000,z0=-3000,step=20.,nx=300,nz=300).astype(float);op=gaussian_filter(big,150/20);xx,zz=np.meshgrid(-1100+4.*np.arange(576),-1300+4.*np.arange(676))
    op=map_coordinates(op,[(zz+3000)/20,(xx+3000)/20],order=1);op=np.clip((op-.62)/.33,0,1)
    Image.fromarray(np.stack([np.clip(128+d,0,255),op*255,0*d],-1).astype('u1')).save(q,optimize=True);print(S.shape,os.path.getsize(q)//1024,'KB')
