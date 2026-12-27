"""The land's meshes: a constrained triangulation of the ground (coast, walls, cliffs and the lap's edge are exact lines),
the walls and cliff faces between its steps, quays, pontoons and the strip along the lap -> TMP/land_meshes.bin,
which tools/real/land/bake.gd turns into data/sites/monaco/land.scn.
   python3 tools/real/land/mesh.py          (after heights.py)"""
import sys,time;sys.path.append('/opt/bpyenv/lib/python3.13/site-packages')
from common import *
import bpy
from mathutils.geometry import delaunay_2d_cdt
from mathutils import Vector
from scipy.ndimage import map_coordinates,gaussian_filter
from scipy.spatial import cKDTree
import shapely
from shapely.prepared import prep
rng=np.random.default_rng(7);tr=Track();sm=tr.s
H=np.load(f'{TMP}/h.npy').astype(float)
faults=json.load(open(f'{TMP}/faults.json'))
SEA=sea();DOM=box(X0+2,Z0+2,X1-2,Z1-2)
def hat(p): p=np.atleast_2d(p);return map_coordinates(H,[(p[:,1]-Z0)/STEP,(p[:,0]-X0)/STEP],order=1,mode='nearest')
# the wall shader's texture layers (tools/real/land/textures.py keeps the same order)
LAY=dict(asphalt=0,paving=1,concrete=2,grass=3,scrub=4,rock=5,rubble=6,blocks=7,lining=8)
# ---- a growing mesh ---------------------------------------------------------------------------------------------
class M:
    """pos, normal, uv (m), colour (4 x 0..255), triangles."""
    def __init__(s): s.p=[];s.n=[];s.u=[];s.c=[];s.i=[];s.k=0
    def add(s,p,n,u,c,i):
        p=np.asarray(p,float);s.p.append(p);s.n.append(np.broadcast_to(np.asarray(n,float),p.shape));s.u.append(np.asarray(u,float))
        s.c.append(np.broadcast_to(np.asarray(c,float),(len(p),4)));s.i.append(np.asarray(i,int).reshape(-1,3)+s.k);s.k+=len(p)
    def quad(s,a,b,c,d,uv,col):
        """a b c d counter-clockwise seen from the front."""
        a,b,c,d=[np.asarray(v,float) for v in(a,b,c,d)];n=np.cross(b-a,d-a);l=np.linalg.norm(n)
        if l<1e-9: n=np.cross(c-b,d-b);l=np.linalg.norm(n)
        if l<1e-9: return
        s.add([a,b,c,d],n/l,uv,col,[[0,1,2],[0,2,3]])
    def arrays(s): return [np.concatenate(v) if v else np.zeros((0,3)) for v in(s.p,s.n,s.u,s.c,s.i)]
G=M();WL=M()                                        # ground, walls (and everything built of stone and concrete)
# wall colours: R = texture layer * 16, G = tint (128 = as it is), B = dirt (0..255, streaks from the top), A = tile size in dm
def wc(layer,tint=128,dirt=90,tile=30): return (LAY[layer]*16,tint,dirt,tile)
# ---- the lap's corridor -----------------------------------------------------------------------------------------
n=tr.n;a_t,b_t=tr.i(TUNNEL[0]),tr.i(TUNNEL[1])
def openroad(k): return not(a_t<k%n<b_t)
C=np.c_[tr.x,tr.z];tree=cKDTree(C);mg=np.full((n,2),MARGIN)
for sd,col in((1,0),(-1,1)):                        # the strip is narrower where another part of the lap runs beside it
    for k in range(n):
        e=np.array(tr.pt(k,sd*tr.hw[k]));near=[j for j in tree.query_ball_point(e,14.) if min(abs(j-k),n-abs(j-k))>25]
        if near:
            g=min(np.hypot(*(C[j]-e))-tr.hw[j] for j in near);mg[k,col]=min(MARGIN,max(.35,g/2+.03))
quads=[]
for k in range(n):
    j=(k+1)%n
    if not(openroad(k) or openroad(j)) or (k>=a_t and k<b_t): continue
    q=Polygon([tr.pt(k,tr.hw[k]+mg[k,0]),tr.pt(j,tr.hw[j]+mg[j,0]),tr.pt(j,-tr.hw[j]-mg[j,1]),tr.pt(k,-tr.hw[k]-mg[k,1])])
    quads.append(q if q.is_valid else q.buffer(0))
for k,sg in((a_t,1),(b_t,-1)):                      # the mouths of the tunnel: the hole runs 0.7 m in behind the portals
    f=[np.array(tr.pt(k,sd*(tr.hw[k]+MARGIN))) for sd in(1,-1)];d=np.array([tr.tx[k],tr.tz[k]])*sg;quads.append(Polygon([f[0]-d*.05,f[1]-d*.05,f[1]+d*.7,f[0]+d*.7]))
HOLE=shapely.set_precision(unary_union([q.buffer(.004,join_style=2) for q in quads]),.02)
HOLE=unary_union([Polygon(q.exterior,[h for h in q.interiors if Polygon(h).area>4]) for q in flat(HOLE)]).simplify(.04)
print('corridor',HOLE.geom_type,round(HOLE.area))
LANDP=DOM.difference(SEA)
# ---- lines ------------------------------------------------------------------------------------------------------
def dens(l,mx):
    out=[]
    for a,b in zip(l[:-1],l[1:]):
        k=max(1,int(np.ceil(np.hypot(b[0]-a[0],b[1]-a[1])/mx)));out+=[(a[0]+(b[0]-a[0])*t/k,a[1]+(b[1]-a[1])*t/k) for t in range(k)]
    return out+[l[-1]]
SEG=[];TAG=[]
def line(l,tag,mx=6.):
    for a,b in zip(*(lambda q:(q[:-1],q[1:]))(dens(l,mx))): SEG.append((a,b));TAG.append(tag)
coast=SEA.boundary.intersection(DOM)
for g in getattr(coast,'geoms',[coast]):
    if g.geom_type=='LineString' and g.length>1: line(list(g.simplify(.25).coords),'coast',8.)
for g in flat(HOLE):
    for r in[g.exterior]+list(g.interiors): line(list(r.coords),'hole',6.)
HB=HOLE.boundary
for nm,l in faults:
    if nm in('ostende','louis','chicane','portier','devote','mirabeau','mirabeau2'): continue      # (these lie on the corridor's edge)
    g=LineString(l).difference(HOLE).difference(SEA).intersection(DOM)
    for q in getattr(g,'geoms',[g]):
        if q.geom_type=='LineString' and q.length>(.1 if nm=='deck' else 1): line(list(q.simplify(.12).coords),'fault:'+nm,3.)
# the streets' edges near the lap, so that the banks beside them start in a clean line
from masks import wild_share,street_area
_n=LineString(np.c_[tr.x,tr.z]).buffer(95);_f=unary_union([LineString(s_) for s_,t in zip(SEG,TAG) if t.startswith('fault')])
_e=street_area(_n).boundary.intersection(_n.buffer(-.5)).difference(HOLE.buffer(1.1)).difference(SEA.buffer(1.5)).difference(_f.buffer(1.2))
for q in getattr(_e,'geoms',[_e]):
    if q.geom_type=='LineString' and q.length>3: line(list(q.simplify(.08).coords),'street',4.)
line(list(DOM.exterior.coords),'edge',40.)
# ---- points -----------------------------------------------------------------------------------------------------
FT=shapely.union_all([LineString([a,b]) for (a,b),t in zip(SEG,TAG)])
pts=[];last=None
rings=[(0,26,3.6),(26,90,6.),(90,300,10.),(300,620,16.),(620,9999,27.)]
for r0,r1,sp in rings:
    gx,gz=np.meshgrid(np.arange(X0+sp/2,X1,sp),np.arange(Z0+sp/2,Z1,sp*.866));gx[1::2]+=sp/2
    q=np.c_[gx.ravel(),gz.ravel()]+rng.uniform(-.22,.22,(gx.size,2))*sp;d,_=tree.query(q)
    q=q[(d>=r0+6)&(d<r1+6)]
    q=q[shapely.contains_xy(LANDP,q[:,0],q[:,1])];q=q[~shapely.contains_xy(HOLE,q[:,0],q[:,1])]
    q=q[shapely.distance(FT,shapely.points(q))>min(sp*.42,3.2)];pts.append(q);print('ring',r0,len(q))
pts=np.concatenate(pts)
V=[Vector((float(a),float(b))) for a,b in pts];E=[];key={}
def vid(p):
    k=(round(p[0],3),round(p[1],3))
    if k not in key: key[k]=len(V);V.append(Vector(k))
    return key[k]
TG=[]
for (a,b),t in zip(SEG,TAG):
    i,j=vid(a),vid(b)
    if i!=j: E.append((i,j));TG.append(t)
t0=time.time();ov,oe,of,_,oeo,_=delaunay_2d_cdt(V,E,[],0,.002,True);print('cdt',len(ov),len(of),round(time.time()-t0,1),'s')
P=np.array([(v[0],v[1]) for v in ov]);F=np.array([f for f in of if len(f)==3])
c=P[F].mean(1);ok=shapely.contains_xy(LANDP,c[:,0],c[:,1])&~shapely.contains_xy(HOLE.buffer(-.001),c[:,0],c[:,1])
ar=np.cross(np.r_['1',P[F[:,1]]-P[F[:,0]],np.zeros((len(F),1))],np.r_['1',P[F[:,2]]-P[F[:,0]],np.zeros((len(F),1))])[:,2]
F=F[ok&(abs(ar)>1e-4)];ar=ar[ok&(abs(ar)>1e-4)];F[ar<0]=F[ar<0][:,::-1]          # now all turn the same way
etag={}
for (a,b),src in zip(oe,oeo):
    t=[TG[s] for s in src]
    if t: etag[(min(a,b),max(a,b))]=next((x for x in('coast','hole') if x in t),t[0])
# ---- corners that share a height: joined over every edge that is not a fault ------------------------------------
par=np.arange(F.size)
def find(i):
    while par[i]!=i: par[i]=par[par[i]];i=par[i]
    return i
ed={}
for f,(a,b,c) in enumerate(F):
    for u,v,x,y in((a,b,0,1),(b,c,1,2),(c,a,2,0)): ed.setdefault((min(u,v),max(u,v)),[]).append((f,f*3+(x if u<v else y),f*3+(y if u<v else x)))
for e,t in list(etag.items()):                       # (slivers leave edges of their own at the border: name the edges that are really there)
    if t in('hole','coast') and len(ed.get(e,[]))!=1: del etag[e]
_b=[e for e,l in ed.items() if len(l)==1 and e not in etag];_m=shapely.points([(P[a]+P[b])/2 for a,b in _b])
for e,x,y,z in zip(_b,shapely.distance(HB,_m),shapely.distance(coast,_m),shapely.distance(DOM.exterior,_m)):
    k_=int(np.argmin([x,y,z]));
    if min(x,y,z)<.3: etag[e]=('hole','coast','edge')[k_]
isf=lambda e:etag.get(e,'').startswith('fault')
for e,l in ed.items():
    if len(l)==2 and not isf(e):
        for q in(1,2):
            a,b=find(l[0][q]),find(l[1][q])
            if a!=b: par[a]=b
root=np.array([find(i) for i in range(F.size)]);u,grp=np.unique(root,return_inverse=True)
gv=np.zeros(len(u),int);gv[grp]=F.ravel();cen=np.repeat(P[F].mean(1),3,0)
gc=np.zeros((len(u),2));np.add.at(gc,grp,cen);gc/=np.bincount(grp)[:,None];gp=P[gv]
sharp=np.zeros(len(P),bool);onhole=np.zeros(len(P),bool)
for e,t in etag.items():
    if t.startswith('fault'): sharp[list(e)]=True
    if t=='hole': onhole[list(e)]=True
# faults on the corridor's edge: by lap distance and side
_dk=Polygon(dict(faults)['deck']).buffer(.05)
LF={'ostende':(206,716,-1),'louis':(1840,2080,-1),'chicane':(1840,2086,1),'portier':(1424,1482,1),'devote':(236,404,1),'mirabeau':(1126,1246,1),'mirabeau2':(1262,1372,1)}
hv=np.zeros(len(P));hf=np.zeros(len(P),bool);hk=np.full(len(P),-1);hs=np.zeros(len(P))
idx=np.where(onhole)[0];dd,jj=tree.query(P[idx],k=6)
for q,v in enumerate(idx):
    best=None
    for j in jj[q]:                                 # the part of the lap whose edge this point stands on
        t=(P[v]-C[j])@np.array([tr.tx[j],tr.tz[j]]);lt=(P[v]-C[j])@np.array([tr.nx[j],tr.nz[j]]);m=mg[j,0 if lt>0 else 1]
        er=abs(abs(lt)-tr.hw[j]-m)+max(0,abs(t)-1.1)*2
        if best is None or er<best[0]: best=(er,j,t,lt)
    _,j,t,lt=best;j2=(j+(1 if t>0 else -1))%n;f=min(abs(t)/tr.seg,1);sd=1 if lt>0 else -1
    hv[v]=tr.edge_y(j,sd)*(1-f)+tr.edge_y(j2,sd)*f;hk[v]=j;hs[v]=sd
    s=tr.s[j]
    hf[v]=any(a<=s<=b and sd==w for a,b,w in LF.values()) or _dk.contains(Point(P[v]))
dirv=gc-gp;dirv/=np.maximum(np.linalg.norm(dirv,axis=1),1e-6)[:,None]
inc={}                                              # square to the step, not towards the middle of the triangles
for (a,b),t in etag.items():
    if t.startswith('fault') or t=='hole' and hf[a] and hf[b]: inc.setdefault(a,[]).append(b);inc.setdefault(b,[]).append(a)
for g,v in enumerate(gv):
    q=inc.get(v)
    if not q or len(q)>2: continue
    t=P[q[1]]-P[q[0]] if len(q)==2 else P[q[0]]-P[v];l=np.hypot(*t)
    if l<1e-6: continue
    t=np.array([-t[1],t[0]])/l;w=t@(gc[g]-gp[g])
    if abs(w)>.02: dirv[g]=t*np.sign(w)
fl=sharp[gv]|hf[gv];gh=hat(gp);gh[fl]=np.where(True,hat(gp[fl]+dirv[fl]*3.1),0)
plain=onhole[gv]&~hf[gv];gh[plain]=hv[gv[plain]]
near=~fl&~plain;dn=shapely.distance(shapely.union_all([LineString([a,b]) for (a,b),t in zip(SEG,TAG) if t.startswith('fault') or t=='hole']),shapely.points(gp))
FA=np.concatenate([np.array(dens([a,b],.5)) for (a,b),t in zip(SEG,TAG) if t.startswith('fault')]+[np.array([P[v]]) for v in np.where(hf)[0]])
q=near&~plain;d_,j_=cKDTree(FA).query(gp[q]);aw=gp[q]-FA[j_];aw/=np.maximum(np.linalg.norm(aw,axis=1),1e-6)[:,None];k_=d_<2.9
gh[np.where(q)[0][k_]]=hat(gp[q][k_]+aw[k_]*(3.1-d_[k_])[:,None])
print('groups',len(u),'verts',len(P),'tris',len(F),'near a step',int((near&(dn<2)).sum()))
# the ground over the tunnel is exact
q=shapely.contains_xy(_dk.buffer(-.02),gp[:,0]+dirv[:,0]*.4,gp[:,1]+dirv[:,1]*.4)&shapely.contains_xy(_dk.buffer(.1),gp[:,0],gp[:,1]);jd=cKDTree(C[a_t:b_t+1]).query(gp[q])[1]+a_t;gh[q]=tr.y[jd]+DECK
# small steps close: both sides meet
byv={}
for g,v in enumerate(gv): byv.setdefault(v,[]).append(g)
for v,l in byv.items():
    if onhole[v] and hf[v]:
        for g in l:
            if abs(gh[g]-hv[v])<.3: gh[g]=hv[v]
    elif sharp[v] and len(l)>1 and np.ptp(gh[l])<.35: gh[l]=gh[l].mean()
# ---- the ground -------------------------------------------------------------------------------------------------
pos=np.c_[gp[:,0],gh,gp[:,1]];tri=grp.reshape(-1,3);fn=np.cross(pos[tri[:,1]]-pos[tri[:,0]],pos[tri[:,2]]-pos[tri[:,0]])
if fn[:,1].mean()<0: tri=tri[:,::-1];fn=-fn
np.savez(f'{TMP}/ground_tris.npz',pos=pos,tri=tri)       # (props.py stands its things on exactly this)
nr=np.zeros_like(pos)
for q in range(3): np.add.at(nr,tri[:,q],fn)
nr/=np.maximum(np.linalg.norm(nr,axis=1),1e-9)[:,None]
# colours: R = pavement slabs for sure, G = natural ground (scrub, rock), B = beach, A = quay concrete
def inmask(cl,types=('land',),buf=0):
    g=unary_union([q for t in types for f in layer(t) if cls(f) in cl for q in polys(f)]);return g.buffer(buf) if buf else g
from masks import wild_share
col=np.zeros((len(pos),4));col[:,1]=wild_share(gp[:,0],gp[:,1])*255
bch=inmask(('beach',));col[:,2]=shapely.contains_xy(bch,gp[:,0],gp[:,1])*255
dsea=shapely.distance(SEA,shapely.points(gp));col[:,3]=np.where((gh<5.5)&(col[:,1]<128),np.interp(dsea,[14,26],[255,0]),0)
G.add(pos,nr,gp,col,tri)
# ---- the strip along the lap: pavement at road height from under the road's edge to the corridor's edge ---------
for sd,cl in((1,0),(-1,1)):
    run=[k for k in range(n+1) if openroad(k) or k in(a_t,b_t)];ks=np.array(run)
    L=[(-.35,-.03),(.02,-.012),(MARGIN,0.)];rows=[]
    for k in ks:
        k=k%n;y=tr.edge_y(k,sd);rows.append([(*tr.pt(k,sd*(tr.hw[k]+(o if o<1 else mg[k,cl]))),y+dy) for o,dy in L])
    R_=np.array(rows);p=np.c_[R_[...,0].ravel(),R_[...,2].ravel(),R_[...,1].ravel()];w=len(L);I=[]
    for q in range(len(ks)-1):
        if ks[q+1]-ks[q]!=1: continue
        for z in range(w-1):
            a,b,c_,d_=q*w+z,q*w+z+1,(q+1)*w+z+1,(q+1)*w+z;I+=[[a,b,c_],[a,c_,d_]] if sd<0 else [[a,c_,b],[a,d_,c_]]
    f=np.cross(p[np.array(I)[:,1]]-p[np.array(I)[:,0]],p[np.array(I)[:,2]]-p[np.array(I)[:,0]])[:,1].mean()
    if f<0: I=[i[::-1] for i in I]
    G.add(p,(0,1,0),p[:,[0,2]],(255,0,0,0),I)
# ---- walls and cliffs -------------------------------------------------------------------------------------------
ROCKY=('rock_n','cliff')
from collections import defaultdict
TALL=[];last_p={}
def tall(a,b,ya,yb,out,la,lb):
    m=(np.asarray(a)+np.asarray(b))/2
    if min(ya-la,yb-lb)>6 and all(np.hypot(*(m-q[0]))>8.5 for q in TALL_AT): TALL_AT.append((m,));TALL.append((a,b,ya,yb,out,la,lb))
TALL_AT=[]
wall_top=[]                                         # [(a, b, ya, yb, kind)] for the parapets
def face(a,b,la,lb,ta,tb,out,kind,u0):
    """A wall from the low heights to the top ones over the line a-b; out = the side it is seen from."""
    A,B=np.array(a),np.array(b);l=np.hypot(*(B-A));t=(B-A)/max(l,1e-6);nn=np.array([-t[1],t[0]])
    if nn@np.asarray(out)<0: A,B,la,lb,ta,tb=B,A,lb,la,tb,ta;u0=-u0-l
    hgt=max(ta-la,tb-lb)
    if hgt<.05: return
    if kind=='rock': CL.append((A,B,la,lb,ta,tb,u0));return
    lay,tint,dirt,tile={'stone':('rubble',128,110,26),'blocks':('blocks',120,120,30),'concrete':('concrete',140,130,40),'quay':('blocks',112,150,28)}[kind]
    WL.quad((A[0],la-.3,A[1]),(B[0],lb-.3,B[1]),(B[0],tb,B[1]),(A[0],ta,A[1]),[(u0,-la+.3),(u0+l,-lb+.3),(u0+l,-tb),(u0,-ta)],wc(lay,tint,dirt,tile))
CL=[];wild=lambda p:float(wild_share(np.array([p[0]]),np.array([p[1]]))[0])
cu=defaultdict(float);tot=0
for e,l in ed.items():
    t=etag.get(e,'');a,b=P[e[0]],P[e[1]]
    if len(l)==2 and isf(e):
        g=[(find(q[1]),find(q[2])) for q in l];h=[(gh[np.searchsorted(u,x)],gh[np.searchsorted(u,y)]) for x,y in g]
        hi=0 if sum(h[0])>=sum(h[1]) else 1;lo=1-hi
        if max(h[hi][0]-h[lo][0],h[hi][1]-h[lo][1])<.06: continue
        out=P[F[l[lo][0]]].mean(0)-(a+b)/2;nm=t[6:];hgt=np.mean(h[hi])-np.mean(h[lo])
        kd='rock' if nm in ROCKY and hgt>2 else 'blocks' if nm in('deck','pits') else 'concrete' if nm=='deck' else 'stone'
        s=(a[0]+a[1]*.7);face(a,b,h[lo][0],h[lo][1],h[hi][0],h[hi][1],out,kd,s);tot+=1
        if kd!='rock' and nm!='deck': tall(a,b,h[hi][0],h[hi][1],out,h[lo][0],h[lo][1])
        if kd!='rock' and hgt>.8 and nm!='deck': wall_top.append((a,b,h[hi][0],h[hi][1],out))
    elif t=='hole' and len(l)==1:
        ga,gb=[np.searchsorted(u,find(l[0][q])) for q in(1,2)];ha,hb=gh[ga],gh[gb];ra,rb=hv[e[0]],hv[e[1]]
        if max(abs(ha-ra),abs(hb-rb))<.03: continue
        k=hk[e[0]]
        if _dk.contains(Point((a+b)/2)): continue
        if a_t-2<=k<=b_t+2 and (min(abs(tr.s[k]-TUNNEL[0]),abs(tr.s[k]-TUNNEL[1]))<3) and abs(ha-ra)>4 and abs((P[e[0]]-P[e[1]])@np.array([tr.nx[k],tr.nz[k]]))>.5: continue
        inn=P[F[l[0][0]]].mean(0)-(a+b)/2;up=(ha+hb)>(ra+rb)
        face(a,b,ra if up else ha,rb if up else hb,ha if up else ra,hb if up else rb,-inn if up else inn,'stone',tr.s[k]);tot+=1
        tall(a,b,ha if up else ra,hb if up else rb,-inn if up else inn,ra if up else ha,rb if up else hb)
        if up and ha+hb-ra-rb>1.6: wall_top.append((a,b,ha,hb,-inn))
print('wall edges',tot,'rock edges',len(CL))
# between two parts of the lap with hardly any room (the hairpin's legs): a wall in the middle
for k in range(tr.i(1100),tr.i(1262)):
    for sd,cl in((1,0),):
        if mg[k,cl]<MARGIN-.05 and mg[(k+1)%n,cl]<MARGIN-.05:
            a,b=tr.pt(k,sd*(tr.hw[k]+mg[k,cl]-.05)),tr.pt(k+1,sd*(tr.hw[k+1]+mg[k+1,cl]-.05));ta,tb=tr.edge_y(k,sd),tr.edge_y(k+1,sd)
            o=np.array([tr.nx[k],tr.nz[k]])*sd;j=min((j for j in tree.query_ball_point(np.array(a),16.) if abs(j-k)>25),key=lambda j:np.hypot(*(C[j]-np.array(a))),default=None)
            if j is None: continue
            lo=tr.y[j]
            if ta-lo>.3: face(a,b,lo-.3,lo-.3,ta,tb,o,'stone',tr.s[k])
# ---- coping on the walls: a stone cap, 35 cm high, 40 cm deep ---------------------------------------------------
for a,b,ya,yb,out in wall_top:
    A,B=np.array(a),np.array(b);l=np.hypot(*(B-A))
    if l<.05 or abs(ya-yb)>.7*l+.1: continue
    t=(B-A)/l;o=np.array([-t[1],t[0]])
    if o@np.asarray(out)<0: A,B=B,A;ya,yb=yb,ya;t=-t;o=-o
    c_=wc('blocks',138,60,24);h_=.55;f0=o*.08;f1=-o*.34
    v=lambda p,o_,y:(p[0]+o_[0],y,p[1]+o_[1]);w=[(0,0),(l,0)]
    WL.quad(v(A,f0,ya-.12),v(B,f0,yb-.12),v(B,f0,yb+h_),v(A,f0,ya+h_),[(0,.6),(l,.6),(l,0),(0,0)],c_)
    WL.quad(v(A,f0,ya+h_),v(B,f0,yb+h_),v(B,f1,yb+h_),v(A,f1,ya+h_),[(0,0),(l,0),(l,.42),(0,.42)],c_)
    WL.quad(v(B,f1,yb-.12),v(A,f1,ya-.12),v(A,f1,ya+h_),v(B,f1,yb+h_),[(0,.6),(l,.6),(l,0),(0,0)],c_)
# ---- pilasters on the high walls ------------------------------------------------------------------------------------
for a,b,ya,yb,out,la,lb in TALL:
    A,B=np.array(a),np.array(b);l=np.hypot(*(B-A));t=(B-A)/max(l,1e-6);o=np.array([-t[1],t[0]])
    if o@np.asarray(out)<0: A,B=B,A;ya,yb,la,lb=yb,ya,lb,la;t=-t;o=-o
    m0=(A+B)/2;y1=(ya+yb)/2-.1;y0=min(la,lb)-.3;c_=wc('blocks',122,120,26);w_=.55;d_=.42;v=lambda k,e_,y:(m0[0]+t[0]*k+o[0]*e_,y,m0[1]+t[1]*k+o[1]*e_)
    WL.quad(v(-w_,d_*1.6,y0),v(w_,d_*1.6,y0),v(w_,d_,y1),v(-w_,d_,y1),[(0,-y0),(2*w_,-y0),(2*w_,-y1),(0,-y1)],c_)
    WL.quad(v(-w_,0,y0),v(-w_,d_*1.6,y0),v(-w_,d_,y1),v(-w_,0,y1),[(0,-y0),(d_,-y0),(d_,-y1),(0,-y1)],c_)
    WL.quad(v(w_,d_*1.6,y0),v(w_,0,y0),v(w_,0,y1),v(w_,d_,y1),[(0,-y0),(d_,-y0),(d_,-y1),(0,-y1)],c_)
print('pilasters',len(TALL))
# ---- rock faces: rows of cells between top and foot, pushed in and out --------------------------------------------
def vnoise(p,s):
    """Smooth 3D value noise, -1..1."""
    q=p/s;i=np.floor(q).astype(int);f=q-i;f=f*f*(3-2*f);r=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1):
                j=(i+[a,b,c])@np.array([127,311,74747]);h_=np.modf(np.sin(j*12.9898)*43758.5453)[0]
                r=r+h_*(f[:,0] if a else 1-f[:,0])*(f[:,1] if b else 1-f[:,1])*(f[:,2] if c else 1-f[:,2])
    return np.clip(r,-1,1)
adj=defaultdict(list)
pk=lambda p:(round(p[0],2),round(p[1],2))
RK=M()
nrm=defaultdict(lambda:np.zeros(2))
for A,B,*_ in CL:
    t=(B-A)/max(np.hypot(*(B-A)),1e-6);o=np.array([-t[1],t[0]]);nrm[pk(A)]+=o;nrm[pk(B)]+=o
rp=[];rt=[];ru=[]
for A,B,la,lb,ta,tb,u0 in CL:
    l=np.hypot(*(B-A));hm=max(ta-la,tb-lb);nu=max(1,int(round(l/2.4)));nvv=max(2,int(round(hm/2.6)));oa,ob=[v/max(np.hypot(*v),1e-6) for v in(nrm[pk(A)],nrm[pk(B)])]
    s_,t_=np.meshgrid(np.linspace(0,1,nu+1),np.linspace(0,1,nvv+1));s_=s_.ravel();t_=t_.ravel()
    bx=A+(B-A)*s_[:,None];o=oa+(ob-oa)*s_[:,None];lo_=la+(lb-la)*s_;hi_=ta+(tb-ta)*s_;y=lo_-.4+(hi_-lo_+.4)*t_
    p3=np.c_[bx[:,0],y,bx[:,1]];amp=np.minimum(hm*.16,4.2)*np.sin(np.clip(t_,0,1)*np.pi)**.6
    dsp=(.6*vnoise(p3+[0,0,50],11.)+.45*vnoise(p3*[1,.6,1],4.6)+.25*vnoise(p3,2.3)+.35)*amp+(1-t_)*min(hm*.06,1.6)*(t_>0)
    p3[:,0]+=o[:,0]*dsp;p3[:,2]+=o[:,1]*dsp;k0=sum(map(len,rp));rp.append(p3);ru.append(np.c_[u0+l*s_,-y]);w=nu+1
    q=np.array([(j*w+i,j*w+i+1,(j+1)*w+i+1,(j+1)*w+i) for j in range(nvv) for i in range(nu)])
    rt.append(np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]])+k0)
if rp:
    rp=np.concatenate(rp);rt=np.concatenate(rt);ru=np.concatenate(ru);f=np.cross(rp[rt[:,1]]-rp[rt[:,0]],rp[rt[:,2]]-rp[rt[:,0]])
    _,wid=np.unique(np.round(rp,2),axis=0,return_inverse=True);wid=wid.ravel();nn=np.zeros((wid.max()+1,3))
    for q in range(3): np.add.at(nn,wid[rt[:,q]],f)
    nn/=np.maximum(np.linalg.norm(nn,axis=1),1e-9)[:,None];WL.add(rp,nn[wid],ru,wc('rock',128,60,80),rt);print('rock tris',len(rt))
# ---- the coast ----------------------------------------------------------------------------------------------------
def rocky_coast(p):
    """Where the shore is rocks or blocks in the water, not a quay wall."""
    x,z=p;return (z>600 and x<330 and not(x<-190 and z>690)) or (x>330 and z>330 and x<520) or (x>700 and z<-380) or (x>455 and x<700 and z>-10 and (x-470)*.9+(z-300)*1.25>30) or(x>500 and z<-150 and z>-460)
BANK=[];QUAY=[]
for e,l in ed.items():
    if etag.get(e)!='coast' or len(l)!=1: continue
    a,b=P[e[0]],P[e[1]];ga,gb=[np.searchsorted(u,find(l[0][q])) for q in(1,2)];ha,hb=gh[ga],gh[gb];inn=P[F[l[0][0]]].mean(0)-(a+b)/2;md=(a+b)/2
    A,B=np.array(a),np.array(b);ln=np.hypot(*(B-A))
    if ln<.02: continue
    if shapely.contains_xy(bch.buffer(4),md[0],md[1]) or not DOM.buffer(-3).contains(Point(md)): kind='beach'
    elif rocky_coast(md): kind='rocks'
    else: kind='quay'
    t=(B-A)/ln;o=np.array([-t[1],t[0]]);
    if o@inn>0: A,B,ha,hb=B,A,hb,ha;t=-t;o=-o
    # A -> B with the sea on the side o
    if kind=='beach':
        WL.quad((A[0]+o[0]*9,-1.2,A[1]+o[1]*9),(B[0]+o[0]*9,-1.2,B[1]+o[1]*9),(B[0],hb,B[1]),(A[0],ha,A[1]),[(0,9),(ln,9),(ln,0),(0,0)],wc('concrete',165,0,30));continue
    s0=A[0]+A[1]*.7
    face(a,b,-3.2,-3.2,ha,hb,o,'blocks' if _dk.contains(Point(md)) else 'quay' if kind=='quay' else 'rock' if min(ha,hb)>6 else 'concrete',s0)
    if kind=='quay' and max(ha,hb)<4.5: QUAY.append((A,B,ha,hb,o))
    if kind=='rocks': BANK.append((A,B,ha,hb,o))
json.dump({'quay':[[*map(float,(A[0],A[1],B[0],B[1],ha,hb,o[0],o[1]))] for A,B,ha,hb,o in QUAY],'rocks':[[*map(float,(A[0],A[1],B[0],B[1],ha,hb,o[0],o[1]))] for A,B,ha,hb,o in BANK]},open(f'{TMP}/shore.json','w'))
# quay edges: a granite kerb, 0.7 m wide, 12 cm proud
for A,B,ha,hb,o in QUAY:
    ln=np.hypot(*(B-A));c_=wc('blocks',150,50,18);v=lambda p,k,y:(p[0]+o[0]*k,y,p[1]+o[1]*k);h_=.12;s0=A[0]+A[1]*.7
    WL.quad(v(A,.07,ha-.35),v(B,.07,hb-.35),v(B,.07,hb+h_),v(A,.07,ha+h_),[(s0,.47),(s0+ln,.47),(s0+ln,0),(s0,0)],c_)
    WL.quad(v(A,.07,ha+h_),v(B,.07,hb+h_),v(B,-.62,hb+h_),v(A,-.62,ha+h_),[(s0,0),(s0+ln,0),(s0+ln,.69),(s0,.69)],c_)
    WL.quad(v(B,-.62,hb-.05),v(A,-.62,ha-.05),v(A,-.62,ha+h_),v(B,-.62,hb+h_),[(0,.17),(ln,.17),(ln,0),(0,0)],c_)
# ---- pontoons ---------------------------------------------------------------------------------------------------
PON=[]
for f in layer('infrastructure'):
    if cls(f) not in('pier','breakwater'): continue
    for q in polys(f):
        for g in flat(q.intersection(SEA).intersection(DOM)):
            if g.area<12: continue
            g=g.simplify(.15);PON.append(g);top=.85 if cls(f)=='pier' else 2.2;c_=wc('concrete',150,40,34)
            for t in shapely.constrained_delaunay_triangles(g).geoms:
                k=np.array(t.exterior.coords)[:3];p=np.c_[k[:,0],np.full(3,top),k[:,1]];i=[0,1,2]
                if np.cross(p[1]-p[0],p[2]-p[0])[1]<0: i=[0,2,1]
                WL.add(p,(0,1,0),k,c_,[i])
            for r in[g.exterior]+list(g.interiors):
                k=np.array(r.coords);ccw=r.is_ccw;s0=0
                for a,b in zip(k[:-1],k[1:]):
                    ln=np.hypot(*(b-a));o=np.array([(b-a)[1],-(b-a)[0]])/max(ln,1e-6)
                    if not ccw: o=-o
                    m_=(a+b)/2+o*.1
                    if g.contains(Point(m_)): o=-o
                    face(a,b,-1.2,-1.2,top,top,o,'concrete',s0);s0+=ln
print('pontoons',len(PON))
json.dump([list(map(list,g.exterior.coords)) for g in PON],open(f'{TMP}/pontoons.json','w'))
# ---- chunks ----------------------------------------------------------------------------------------------------
CH=360.;out=[];blob=b''
import struct
for nm,m in(('ground',G),('walls',WL)):
    p,nn,uv,cc,ii=m.arrays();ii=ii.astype(int);ce=p[ii].mean(1);k=np.floor(ce[:,[0,2]]/CH).astype(int)
    for key_ in sorted(set(map(tuple,k))):
        t=ii[(k==key_).all(1)];us,inv=np.unique(t,return_inverse=True);t=inv.reshape(-1,3)[:,::-1]     # (Godot: clockwise)
        rec={'name':f'{nm}_{key_[0]}_{key_[1]}','mat':nm,'verts':len(us),'tris':len(t),'at':len(blob)}
        blob+=p[us].astype('<f4').tobytes()+nn[us].astype('<f4').tobytes()+uv[us].astype('<f4').tobytes()+np.clip(cc[us],0,255).astype('u1').tobytes()+t.astype('<i4').tobytes();out.append(rec)
    print(nm,'tris',len(ii),'chunks',sum(r['mat']==nm for r in out))
open(f'{TMP}/land_meshes.bin','wb').write(blob);json.dump(out,open(f'{TMP}/land_meshes.json','w'));print(len(blob)//1024,'KB')
