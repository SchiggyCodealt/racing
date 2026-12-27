"""The world beyond the ground grid: coast, hills and mountains out to 25 km (Tete de Chien, Mont Agel, Cap Martin, Italy) and the
towns on them as plain houses -> TMP/far_meshes.bin/json (baked together with the land by bake.gd).
   python3 tools/real/land/far.py        (needs TMP/cop.npy, TMP/h.npy and, for the houses, TMP/wide/buildings.json from far_houses.py)
Beyond 2.5 km the distance is squeezed (heights with it), so everything stays inside the camera's 6 km and still stands
at its true angle and size seen from the track."""
from common import *
import sys,struct;sys.path.append('/opt/bpyenv/lib/python3.13/site-packages')
import bpy,shapely
from mathutils.geometry import delaunay_2d_cdt
from mathutils import Vector
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt
from scipy.spatial import cKDTree
rng=np.random.default_rng(5);H=np.load(f'{TMP}/h.npy').astype(float);cop=np.load(f'{TMP}/cop.npy').astype(float)
CX,CZ=150.,0.;R0,SQ,RM=2500.,1100.,24000.          # middle of the squeeze
DOM=box(X0+2,Z0+2,X1-2,Z1-2)
def ground(p): return map_coordinates(H,[(p[:,1]-Z0)/STEP,(p[:,0]-X0)/STEP],order=1,mode='nearest')
LV=[cop]+[gaussian_filter(cop,s) for s in(1.,2.5)]
def dem(p,l=0):
    lon=O['lon']+p[:,0]/O['kx'];lat=O['lat']-p[:,1]/O['ky'];return map_coordinates(LV[l],[(44-lat)*3600,(lon-7)*3600],order=1,mode='nearest')
def squeeze(p,y):
    d=p-[CX,CZ];r=np.maximum(np.hypot(d[:,0],d[:,1]),1e-6);q=np.where(r>R0,R0+SQ*np.log1p(np.maximum(r-R0,0)/SQ),r);k=q/r
    return np.c_[CX+d[:,0]*k,y*k,CZ+d[:,1]*k],k
# the sea, simpler the further away
b=box(CX-RM,CZ-RM,CX+RM,CZ+RM);raw=unary_union([q for f in layer('water') if cls(f)=='ocean' for q in polys(f)]).buffer(0)
rg=[(0,1800,4),(1800,4000,14),(4000,9000,45),(9000,RM*1.5,160)];S=[]
for a,c,t in rg:
    ring=Point(CX,CZ).buffer(c).difference(Point(CX,CZ).buffer(a)) if a else Point(CX,CZ).buffer(c)
    S.append(raw.intersection(ring).intersection(b).simplify(t).buffer(0))
SEA=unary_union([s.buffer(.5) for s in S]).buffer(-.5).buffer(0);DISK=Point(CX,CZ).buffer(RM,64)
AREA=DISK.difference(DOM).difference(SEA);AREA=unary_union([q for q in flat(AREA) if q.area>4000]);print('land',round(AREA.area/1e6),'km2',AREA.geom_type)
SEG=[];TAG=[]
def dens(l,f):
    out=[]
    for a,c in zip(l[:-1],l[1:]):
        L=np.hypot(c[0]-a[0],c[1]-a[1]);k=max(1,int(np.ceil(L/f(a))));out+=[(a[0]+(c[0]-a[0])*t/k,a[1]+(c[1]-a[1])*t/k) for t in range(k)]
    return out+[l[-1]]
rad=lambda p:np.hypot(p[0]-CX,p[1]-CZ);edge=dens(list(DOM.exterior.coords),lambda p:40.)
for q in flat(AREA):
    for r in[q.exterior]+list(q.interiors):
        l=list(r.coords)
        if r.length<60: continue
        l=dens(l,lambda p:max(30,rad(p)*.04) if not DOM.buffer(1).contains(Point(p)) else 40.)
        for a,c in zip(l[:-1],l[1:]): SEG.append((a,c))
P=[]
r=900.
while r<RM*.985:
    s=r*.021 if r<5000 else r*.030;n=int(2*np.pi*r/s);t=(np.arange(n)+rng.random())*2*np.pi/n+rng.uniform(-.25,.25,n)*2*np.pi/n;q=r+rng.uniform(-.3,.3,n)*s;P.append(np.c_[CX+q*np.cos(t),CZ+q*np.sin(t)]);r+=s*.9
gx,gz=np.meshgrid(np.arange(X0-400,X1+400,30.),np.arange(Z0-400,Z1+400,30.));P.append(np.c_[gx.ravel(),gz.ravel()]+rng.uniform(-8,8,(gx.size,2)))
P=np.concatenate(P);P=P[shapely.contains_xy(AREA.buffer(-3),P[:,0],P[:,1])];sg=shapely.union_all([LineString(s) for s in SEG]);P=P[shapely.distance(sg,shapely.points(P))>np.hypot(P[:,0]-CX,P[:,1]-CZ)*.007]
V=[Vector(map(float,p)) for p in P];key={};E=[]
def vid(p):
    k=(round(p[0],2),round(p[1],2))
    if k not in key: key[k]=len(V);V.append(Vector(k))
    return key[k]
for a,c in SEG:
    i,j=vid(a),vid(c)
    if i!=j: E.append((i,j))
ov,oe,of,*_=delaunay_2d_cdt(V,E,[],0,.01,False);Q=np.array([tuple(v) for v in ov]);F=np.array([f for f in of if len(f)==3]);c=Q[F].mean(1)
F=F[shapely.contains_xy(AREA,c[:,0],c[:,1])];print('tris',len(F),'verts',len(Q))
# heights: the model, joined to the ground grid at its edge
r=np.hypot(Q[:,0]-CX,Q[:,1]-CZ);y=np.where(r<4000,dem(Q),np.where(r<9000,dem(Q,1),dem(Q,2)))
eg=np.array(edge);dl=ground(eg)-dem(eg);dd,j=cKDTree(eg).query(Q);y+=dl[j]*np.exp(-dd/220.);on=dd<.05;y[on]=ground(eg)[j[on]]
ds=shapely.distance(SEA,shapely.points(Q));y=np.maximum(y,1.5);sh=ds<.6;y[sh]=np.minimum(y[sh],3.5)
# normals from the model itself (finer than the triangles)
e=np.clip(r*.01,20,60);z0=np.zeros(len(Q));f=lambda dx,dz:dem(Q+np.c_[dx,dz],1);gx=(f(e,z0)-f(-e,z0))/(2*e);gz=(f(z0,e)-f(z0,-e))/(2*e);nr=np.c_[-gx,np.ones(len(Q)),-gz];nr/=np.linalg.norm(nr,axis=1)[:,None]
W=json.load(open(f'{TMP}/wide/buildings.json')) if os.path.exists(f'{TMP}/wide/buildings.json') else []
bc=np.array([np.mean(T(w[:4]),0) for w in W]) if W else np.zeros((1,2));tb=cKDTree(bc);cnt=np.array([len(x) for x in tb.query_ball_point(Q,120.)]);urb=np.clip(cnt/14.,0,1)
pos,k=squeeze(Q,y);col=np.c_[urb*255,np.clip(nr[:,1],0,1)*255,np.clip(y/1200,0,1)*255,np.zeros(len(Q))]
fn=np.cross(pos[F[:,1]]-pos[F[:,0]],pos[F[:,2]]-pos[F[:,0]]);F[fn[:,1]>0]=F[fn[:,1]>0][:,::-1]      # (Godot: clockwise)
# the shore's foot, so no gap shows at the water
ed={}
for f_ in F:
    for a,c_ in((f_[0],f_[1]),(f_[1],f_[2]),(f_[2],f_[0])): ed[(a,c_)]=1
sk=[(a,c_) for a,c_ in ed if (c_,a) not in ed and sh[a] and sh[c_]];n=len(pos);low=pos[[a for a,_ in sk]+[c_ for _,c_ in sk]].copy();low[:,1]=-2
m=len(sk);G2=[]
for q,(a,c_) in enumerate(sk): G2+=[(a,n+m+q,c_),(a,n+q,n+m+q)]
ix=[a for a,_ in sk]+[c_ for _,c_ in sk];pos=np.r_[pos,low];nr=np.r_[nr,nr[ix]];col=np.r_[col,col[ix]*[.3,.5,1,1]];uv=np.r_[Q,Q[ix]];F=np.r_[F,np.array(G2,int).reshape(-1,3)]
blob=b'';out=[];ce=pos[F].mean(1);an=np.floor((np.arctan2(ce[:,2]-CZ,ce[:,0]-CX)+np.pi)/(2*np.pi/6)).astype(int)
for s in range(6):
    t=F[an==s]
    if not len(t): continue
    us,inv=np.unique(t,return_inverse=True);t=inv.reshape(-1,3);out.append({'name':f'far_{s}','mat':'far','verts':len(us),'tris':len(t),'at':len(blob)})
    blob+=pos[us].astype('<f4').tobytes()+nr[us].astype('<f4').tobytes()+uv[us].astype('<f4').tobytes()+np.clip(col[us],0,255).astype('u1').tobytes()+t.astype('<i4').tobytes()
# ---- the houses ---------------------------------------------------------------------------------------------------
tr=Track();road=cKDTree(np.c_[tr.x,tr.z]);N=[]
if W:
    d,_=road.query(bc);A=[];
    for w,c_,dq in zip(W,bc,d):
        if dq<655 or SEA.contains(Point(c_)): continue
        q=np.array(T(w[:4]));a,b_=q[1]-q[0],q[2]-q[1];l,m=np.hypot(*a),np.hypot(*b_);ar=l*m*w[6];rr=np.hypot(c_[0]-CX,c_[1]-CZ)
        if min(l,m)<5 or ar<90: continue
        h=w[4] or (w[5] or 0)*3.1 or min(6+ar**.5*.45,24);A.append((c_[0],c_[1],np.arctan2(a[1],a[0]),l*.96,m*.96,h,rr,ar))
    A=np.array(A);g=np.where((A[:,0]>X0)&(A[:,0]<X1)&(A[:,1]>Z0)&(A[:,1]<Z1),ground(A[:,:2]),0);o=g==0;eg_d,j=cKDTree(eg).query(A[:,:2]);g[o]=(dem(A[:,:2],1)+dl[j]*np.exp(-eg_d/220.))[o]
    # seen from the lap or from over the harbour? march over the model
    eyes=[(120,380,45),(-150,250,8),(280,-240,50),(500,-440,18),(60,0,8),(110,-60,40),(150,420,300)];vis=np.zeros(len(A),bool);top=g+A[:,5]
    for ex,ez,ey in eyes:
        s=np.linspace(.04,.985,90);px=ex+(A[:,0]-ex)[:,None]*s;pz=ez+(A[:,1]-ez)[:,None]*s;t=dem(np.c_[px.ravel(),pz.ravel()],1).reshape(px.shape)-7;line=ey+(top-ey)[:,None]*s;vis|=(line>t).all(1)
    A=A[vis];g=g[vis];sz=np.sqrt(A[:,7])*A[:,5]**.5/A[:,6];keep=np.argsort(-sz)[:8000];A=A[keep];g=g[keep];p,k=squeeze(A[:,:2],np.maximum(g,2.)-2);print('houses',len(A))
    for i in range(len(A)): N.append((p[i,0],p[i,1],p[i,2],A[i,2],A[i,3]*k[i],(A[i,5]+2)*k[i],A[i,4]*k[i],rng.random()))
N=np.array(N,'<f4').reshape(-1,8);an=np.floor((np.arctan2(N[:,2]-CZ,N[:,0]-CX)+np.pi)/(2*np.pi/6)).astype(int) if len(N) else np.zeros(0)
for s in range(6):
    t=N[an==s]
    if len(t): out.append({'name':f'houses_{s}','mat':'houses','inst':len(t),'at':len(blob)});blob+=t.tobytes()
open(f'{TMP}/far_meshes.bin','wb').write(blob);json.dump(out,open(f'{TMP}/far_meshes.json','w'));print([(o_['name'],o_.get('tris') or o_.get('inst')) for o_ in out],len(blob)//1024,'KB')
