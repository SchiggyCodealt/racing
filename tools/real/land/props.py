"""Small things of the land: worn paint on the streets, kerb stones, bollards and fenders along the quays, boulders on the shore
   -> TMP/props_meshes.bin/json        python3 tools/real/land/props.py   (after mesh.py)"""
from common import *
import shapely
from masks import WID,open_parts
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
rng=np.random.default_rng(11);tr=Track();H=np.load(f'{TMP}/h.npy').astype(float);lap=cKDTree(np.c_[tr.x,tr.z])
faults=json.load(open(f'{TMP}/faults.json'));FL=unary_union([LineString(l) for _,l in faults if len(l)>1]);shapely.prepare(FL)
_g=np.load(f'{TMP}/ground_tris.npz');_V=_g['pos'][_g['tri']];_T=shapely.STRtree(shapely.polygons(_V[:,:,[0,2]]))
def hat(p):
    """The height of the baked ground mesh itself (the grid's where there is none)."""
    p=np.atleast_2d(np.asarray(p,float));h=map_coordinates(H,[(p[:,1]-Z0)/STEP,(p[:,0]-X0)/STEP],order=1,mode='nearest')
    i,t=_T.query(shapely.points(p),predicate='intersects');a,b,c=_V[t,0],_V[t,1],_V[t,2];q=p[i]
    d=(b[:,0]-a[:,0])*(c[:,2]-a[:,2])-(c[:,0]-a[:,0])*(b[:,2]-a[:,2]);u=((q[:,0]-a[:,0])*(c[:,2]-a[:,2])-(c[:,0]-a[:,0])*(q[:,1]-a[:,2]))/d;v=((b[:,0]-a[:,0])*(q[:,1]-a[:,2])-(q[:,0]-a[:,0])*(b[:,2]-a[:,2]))/d
    h[i]=a[:,1]+u*(b[:,1]-a[:,1])+v*(c[:,1]-a[:,1]);return h
off=lambda p:lap.query(p)[0]
LAPP=unary_union([Polygon([tr.pt(k,tr.hw[k]+2.),tr.pt(k+1,tr.hw[(k+1)%tr.n]+2.),tr.pt(k+1,-tr.hw[(k+1)%tr.n]-2.),tr.pt(k,-tr.hw[k]-2.)]).buffer(.05) for k in range(tr.n)]);shapely.prepare(LAPP)
SEA=sea();out=[];blob=b''
class M:
    def __init__(s): s.p=[];s.n=[];s.u=[];s.c=[];s.i=[]
    def quad(s,q,n,uv,c):
        k=len(s.p);s.p+=q;s.n+=[n]*4;s.u+=uv;s.c+=[c]*4;f=np.cross(np.subtract(q[1],q[0]),np.subtract(q[2],q[0]));s.i+=[(k,k+1,k+2),(k,k+2,k+3)] if f@np.asarray(n)<0 else [(k,k+2,k+1),(k,k+3,k+2)]
PA=M();KB=M()
def flatq(pts,kind,uv,lift=.03):
    """A quad lying on the ground."""
    pts=np.array(pts);y=hat(pts)+lift
    if np.ptp(y)>1.6 or LAPP.intersects(Polygon(pts).buffer(.05)): return
    PA.quad([(a,h,b) for (a,b),h in zip(pts,y)],(0,1,0),uv,(kind,0,0,0))
# ---- lines --------------------------------------------------------------------------------------------------------
REACH=190.;seg=layer('segment');SP=[];st=[]
for f in seg:
    c=cls(f)
    if c not in WID: continue
    oneway=any(r.get('access_type')=='denied' and (r.get('when') or {}).get('heading') for r in f['properties'].get('access_restrictions') or [])
    for l in lines(f):
        for g in open_parts(f,l):
            if off(np.array(g.interpolate(.5,normalized=True).coords))[0]<900: SP.append(g);st.append((c,oneway))
tree=shapely.STRtree(SP);nl=0
for g,(c,ow) in zip(SP,st):
    if c not in('primary','secondary','tertiary') or g.length<14: continue
    n=int(g.length/4.5)
    for k in range(1,n):                            # a dashed middle line (3 m, 1.5 m gap in town); one-way streets have lane lines
        p,q=np.array(g.interpolate(k*4.5-1.5).coords[0]),np.array(g.interpolate(k*4.5+1.5).coords[0])
        if off(p[None])[0]>REACH or k*4.5<7 or g.length-k*4.5<7: continue
        d=q-p;L=np.hypot(*d)
        if L<2.5: continue
        t=d/L;nn=np.array([-t[1],t[0]])*.065;flatq([p-nn,q-nn,q+nn,p+nn],0,[(0,0),(L,0),(L,.13),(0,.13)]);nl+=1
zs=[]
for f in layer('infrastructure'):
    if cls(f)!='crossing': continue
    p=np.array(T([f['geometry']['coordinates']])[0])
    if off(p[None])[0]>REACH+60: continue
    q=Point(p);i=tree.nearest(q)
    if SP[i].distance(q)>4 or any(np.hypot(*(p-z))<5 for z in zs): continue
    g=SP[i];s=g.project(q);a,b=np.array(g.interpolate(max(s-2,0)).coords[0]),np.array(g.interpolate(min(s+2,g.length)).coords[0]);t=b-a;L=np.hypot(*t)
    if L<.5: continue
    zs.append(p);t/=L;nn=np.array([-t[1],t[0]]);w=WID[st[i][0]]/2-.45;k=-w
    while k<w-.4: c0=p+nn*(k+.02);c1=p+nn*(k+.52);flatq([c0-t*1.6,c0+t*1.6,c1+t*1.6,c1-t*1.6],0,[(0,k),(3.2,k),(3.2,k+.5),(0,k+.5)]);k+=1.0
print('dashes',nl,'crossings',len(zs))
# ---- kerb stones: along the edge of the asphalt, 13 cm high ----------------------------------------------------------
near=LineString(np.c_[tr.x,tr.z]).buffer(85);A=unary_union([g.buffer(WID[c]/2,quad_segs=5) for g,(c,_) in zip(SP,st) if g.intersects(near)]).buffer(1.6).buffer(-3.2).buffer(1.6)
drive=unary_union([g.buffer(2.6) for g,(c,_) in zip(SP,st) if c=='service']);bld=unary_union([q for f in layer('building') for q in polys(f) if q.intersects(near)])
E=A.boundary.intersection(near).difference(LAPP.buffer(.3)).difference(SEA.buffer(2.5)).difference(bld.buffer(.1));kl=0
for g in getattr(E,'geoms',[E]):
    if g.geom_type!='LineString' or g.length<1.5: continue
    L=g.length;n=max(1,int(round(L/2.6)));pt=[np.array(g.interpolate(L*k/n).coords[0]) for k in range(n+1)];tg=[pt[min(k+1,n)]-pt[max(k-1,0)] for k in range(n+1)]
    nn=[np.array([-t[1],t[0]])/max(np.hypot(*t),1e-6) for t in tg];m=pt[n//2]+nn[n//2]*.4
    if A.contains(Point(m)): nn=[-v for v in nn]     # nn points off the street
    y=hat(np.array(pt));kl+=L
    if max(abs(np.diff(y)),default=0)>1.: continue
    for k in range(n):
        a,b=pt[k],pt[k+1];ya,yb=y[k],y[k+1];na,nb=nn[k],nn[k+1];h=.12;W=.26;v=lambda p,o,yy:(p[0]+o[0],yy,p[1]+o[1]);s0,s1=L*k/n,L*(k+1)/n;c=(7*16,150,60,22)
        KB.quad([v(a,na*0,ya-.1),v(b,nb*0,yb-.1),v(b,nb*.03,yb+h),v(a,na*.03,ya+h)],(-na[0],0.2,-na[1]),[(s0,.22),(s1,.22),(s1,0),(s0,0)],c)
        KB.quad([v(a,na*.03,ya+h),v(b,nb*.03,yb+h),v(b,nb*W,yb+h),v(a,na*W,ya+h)],(0,1,0),[(s0,0),(s1,0),(s1,.25),(s0,.25)],c)
        KB.quad([v(a,na*W,ya+h),v(b,nb*W,yb+h),v(b,nb*(W+.5),yb+.015),v(a,na*(W+.5),ya+.015)],(0,1,0),[(s0,0),(s1,0),(s1,.6),(s0,.6)],(1*16,132,40,24))
print('kerbs',round(kl),'m')
def put(mesh,mat,nm,size):
    global blob
    p,n,u,c,i=[np.array(x) for x in(mesh.p,mesh.n,mesh.u,mesh.c,mesh.i)];ce=np.floor(p[i].mean(1)[:,[0,2]]/size).astype(int)
    for k in sorted(set(map(tuple,ce))):
        t=i[(ce==k).all(1)];us,inv=np.unique(t,return_inverse=True);out.append({'name':f'{nm}_{k[0]}_{k[1]}','mat':mat,'verts':len(us),'tris':len(t),'at':len(blob)})
        blob+=p[us].astype('<f4').tobytes()+n[us].astype('<f4').tobytes()+u[us].astype('<f4').tobytes()+np.clip(c[us],0,255).astype('u1').tobytes()+inv.reshape(-1,3).astype('<i4').tobytes()
    print(nm,len(i),'tris')
put(PA,'paint','paint',600.);put(KB,'kerbs','kerbs',360.)
# ---- quays and shore ----------------------------------------------------------------------------------------------
sh=json.load(open(f'{TMP}/shore.json'));BO=[];FE=[];RO=[]
def walk(L,step,start=0.):
    """Points every `step` m along the connected edges: (x, z, out x, out z, height)."""
    nxt={(round(e[0],2),round(e[1],2)):e for e in L};used=set();ends={(round(e[2],2),round(e[3],2)) for e in L};R=[]
    for k0 in [k for k in nxt if k not in ends]+list(nxt):
        d=start;k=k0
        while k in nxt and k not in used:
            used.add(k);e=nxt[k];l=np.hypot(e[2]-e[0],e[3]-e[1])
            while d<l: f=d/l;R.append((e[0]+(e[2]-e[0])*f,e[1]+(e[3]-e[1])*f,e[6],e[7],e[4]+(e[5]-e[4])*f));d+=step
            d-=l;k=(round(e[2],2),round(e[3],2))
    return R
for x,z,ox,oz,h in walk(sh['quay'],13.,5.): BO.append((x-ox*.42,h+.1,z-oz*.42,rng.random()*6,1,1,1,rng.random()))
for x,z,ox,oz,h in walk(sh['quay'],6.5,2.): FE.append((x+ox*.16,h-1.35,z+oz*.16,np.arctan2(-ox,oz),1,1,1,rng.random()))
for row,(o,y,s) in enumerate(((-.4,.9,1.25),(1.2,.35,1.7),(2.9,-.35,2.0))):
    for x,z,ox,oz,h in walk(sh['rocks'],1.75,row*.6):
        if rng.random()<.1: continue
        r=s*rng.uniform(.65,1.35);j=rng.normal(0,.45,3);RO.append((x+ox*(o+j[0]),min(y+j[1]*.6,h-.2),z+oz*(o+j[0])+j[2]*.3,rng.random()*6.28,r*rng.uniform(.8,1.3),r*rng.uniform(.6,1.),r*rng.uniform(.8,1.3),rng.random()))
def inst(L,mat,nm,mesh,size):
    global blob
    a=np.array(L,'<f4').reshape(-1,8);k=np.floor(a[:,[0,2]]/size).astype(int)
    for q in sorted(set(map(tuple,k))): t=a[(k==q).all(1)];out.append({'name':f'{nm}_{q[0]}_{q[1]}','mat':mat,'mesh':mesh,'inst':len(t),'at':len(blob)});blob+=t.tobytes()
    print(nm,len(a),'in',len(set(map(tuple,k))))
inst(BO,'iron','bollards','bollard',700.);inst(FE,'iron','fenders','fender',700.);inst(RO,'walls','boulders','boulder',420.)
open(f'{TMP}/props_meshes.bin','wb').write(blob);json.dump(out,open(f'{TMP}/props_meshes.json','w'));print(len(out),'meshes',len(blob)//1024,'KB')
