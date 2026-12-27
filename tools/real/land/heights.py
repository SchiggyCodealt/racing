"""ground.bin: the site's ground every 2 m, with sheer steps where the real place has walls and cliffs.
   python3 tools/real/land/heights.py      (needs TMP/track.json from dump_track.gd and TMP/cop.npy, see dem30.py)
The 30 m height model (Copernicus GLO-30, less a share of the buildings on it) gives the shape of the land; the lap, the
quays and the hand-set terraces below are exact; the streets get smooth profiles. Between them the ground is the smoothest
surface that keeps the model's slopes; faults (walls and cliffs) cut it, so both sides stay flat up to the step."""
import sys,os,time;sys.path.insert(0,'/tmp/land/py')
from common import *
import shapely
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt,binary_dilation,grey_opening
from scipy.sparse import coo_matrix,diags
from scipy.sparse.linalg import spsolve,cg
from scipy.spatial import cKDTree
tr=Track();X,Z=np.meshgrid(X0+STEP*np.arange(NX),Z0+STEP*np.arange(NZ))
# ---- the prior: GLO-30 without (most of) the roofs --------------------------------------------------------------
cop=np.load(f'{TMP}/cop.npy');lon=O['lon']+X/O['kx'];lat=O['lat']-Z/O['ky']
D=map_coordinates(cop,[(44-lat)*3600,(lon-7)*3600],order=1).astype(float)
im=Image.new('F',(NX,NZ),0);dr=ImageDraw.Draw(im)
for f in layer('building'):
    p=f['properties'];h=p.get('height') or (p.get('num_floors') or 0)*3.2 or 15
    for q in polys(f): dr.polygon([((a-X0)/STEP,(b-Z0)/STEP) for a,b in q.exterior.coords],fill=float(min(h,45)))
D-=np.minimum(.5*gaussian_filter(np.array(im,float),18/STEP),8);D=gaussian_filter(np.minimum(D,grey_opening(D,(43,43))+1.),9/STEP)
SEA=inside(sea(),X,Z)
# ---- faults: lines the ground may jump at -----------------------------------------------------------------------
faults=[]                                           # [name, [(x, z)...]]
def lap_line(a,b,side,m=MARGIN):
    i,j=tr.i(a),tr.i(b);return [tr.pt(k,side*(tr.hw[k]+m)) for k in range(i,j+1)]
faults+=[('ostende',lap_line(206,716,-1)),('louis',lap_line(1840,2080,-1)),('chicane',lap_line(1840,2086,1)),('portier',lap_line(1424,1480,1))]
faults+=[('devote',lap_line(236,404,1)),('mirabeau',lap_line(1126,1246,1)),('mirabeau2',lap_line(1262,1372,1))]
# the pit straight's level over the quay (the map's retaining walls, joined up behind the pits)
F1=[(-158,30),(-172,42),(-175,55),(-184,82),(-188,110),(-191,145),(-190,180),(-184,192),(-182,224),(-177,262),(-170,316),(-163,330),(-150,365),(-128,415),(-104,452),(-85,478),(-90,492)]
faults.append(('pits',F1))
# the Casino's terrace over the hotel's roof, from Massenet's outside to the tunnel's mouth
PE=[tr.pt(tr.i(716),-(tr.hw[tr.i(716)]+MARGIN)),(306,-110),(326,-113),(350,-132),(372,-152),(395,-176),(416,-200),(430,-226),(437,-252),(434,-280),(431,-305),(436,-328),(456,-343),(478,-352),(492,-366),tr.pt(tr.i(1484),-(tr.hw[tr.i(1484)]+3.4))]
faults.append(('terrace',PE))
dk=[tr.pt(k,-(tr.hw[k]+3.4)) for k in range(tr.i(TUNNEL[0]),tr.i(TUNNEL[1])+1)],[tr.pt(k,tr.hw[k]+3.4) for k in range(tr.i(TUNNEL[0]),tr.i(TUNNEL[1])+1)]
deck=Polygon(dk[0]+dk[1][::-1]).buffer(0);faults.append(('deck',list(deck.exterior.coords)))
# the terraces under Beau Rivage: a street-side one over the port road, a higher one below the climb
lo_=np.array(lap_line(1872,2076,-1));up_=np.array(lap_line(500,712,-1));_t=cKDTree(up_);TM=[tuple(p+(up_[_t.query(p)[1]]-p)*.47) for p in lo_[::-1]]
TM=[tuple(q) for q in np.stack([gaussian_filter(np.array(TM)[:,k],6,mode='nearest') for k in(0,1)],1)];TM=[(TM[0][0]-14,TM[0][1]-1)]+TM[::3]+[(TM[-1][0]+10,TM[-1][1]-6)]
faults.append(('beau_rivage',TM));faults.append(('kennedy',[tr.pt(tr.i(500),-(tr.hw[tr.i(500)]+MARGIN)),(88,-34),(92,-26),(112,-24)]))
# the Rock: its north face behind the quay (longer than the map's line) and the map's cliffs
RN=[(-214,556),(-170,552),(-126,543),(-88,536),(-48,531),(0,530),(45,523),(95,515),(150,503),(205,489),(255,474),(300,458),(330,446)]
# (not a ruler's line: buttresses and gullies up to 8 m deep, the top up and down with them)
_w=lambda x:.5+.5*np.sin(x*.071+.6)*np.sin(x*.029+2.)+.22*np.sin(x*.19)
_g=LineString(RN);_q=[_g.interpolate(d) for d in np.arange(0,_g.length,7.)]+[Point(RN[-1])];RN=[(p.x+1.5*np.sin(k*2.1),p.y+7.5*float(np.clip(_w(p.x),0,1))*min(1,k/6,(len(_q)-1-k)/6)) for k,p in enumerate(_q)]
cliffs=[('rock_n',RN)]
for f in layer('land'):
    if cls(f)=='cliff':
        for l in lines(f):
            m=np.mean(l,0)
            if X0<m[0]<X1 and Z0<m[1]<Z1 and not(-140<m[0]<60 and 515<m[1]<550): cliffs.append(('cliff',l))
# (the model smooths the Rock's north edge away: it stands this high right behind its face)
_l=LineString(RN);_b=Polygon(RN+[(330,520),(150,590),(-60,610),(-214,620)]);_m=inside(_b,X,Z);_d=shapely.distance(_l,shapely.points(X[_m],Z[_m]))
D[_m]=np.maximum(D[_m],np.where(_d<45,np.interp(X[_m],[-214,-190,-160,-120,-40,60,200,290,330],[15,22,31,39,43,45,44,38,24])*(1+.12*np.sin(X[_m]*.047+1)*np.sin(X[_m]*.103))-3.5*_w(X[_m])+_d*.16,0))
# sheer cliffs: beside a cliff line the model is read further away from it, on both sides
def dist_side(l):
    P=[];N=[];l=np.array(l,float)
    for a,b in zip(l[:-1],l[1:]):
        n=max(1,int(np.hypot(*(b-a))/1.));t=(b-a)/max(np.hypot(*(b-a)),1e-6)
        for q in range(n): P.append(a+(b-a)*(q+.5)/n);N.append((-t[1],t[0]))
    return np.array(P),np.array(N)
R=26.
for nm,l in cliffs:
    P,N=dist_side(l);x0,z0=P.min(0)-R;x1,z1=P.max(0)+R
    k0,k1,i0,i1=[int(np.clip(v,0,m)) for v,m in(((z0-Z0)/STEP,NZ),((z1-Z0)/STEP+1,NZ),((x0-X0)/STEP,NX),((x1-X0)/STEP+1,NX))]
    if k1<=k0 or i1<=i0: continue
    q=np.c_[X[k0:k1,i0:i1].ravel(),Z[k0:k1,i0:i1].ravel()];d,j=cKDTree(P).query(q);sd=np.sign(((q-P[j])*N[j]).sum(1));sd[sd==0]=1
    u=np.minimum(d,R);r=u+(R-u)*(1-u/R)*.95         # 0 -> R, R -> R: read further out
    w=q+N[j]*(sd*(r-u))[:,None];v=map_coordinates(D,[(w[:,1]-Z0)/STEP,(w[:,0]-X0)/STEP],order=1,mode='nearest')
    sub=D[k0:k1,i0:i1].ravel();sub[d<R]=v[d<R];D[k0:k1,i0:i1]=sub.reshape(k1-k0,i1-i0);faults.append((nm,list(map(tuple,l))))
# ---- what is known exactly --------------------------------------------------------------------------------------
known=np.full(D.shape,np.nan)
def region(poly,h,keep=False):
    m=inside(Polygon(poly).buffer(0) if isinstance(poly,list) else poly,X,Z)&~SEA
    known[m]=h(X[m],Z[m]) if callable(h) and m.any() else h if not callable(h) else 0
ken=lambda x,z:np.interp(x,[-205,-170,-130,-80,-40,0],[7.2,5.4,4.0,2.9,2.4,2.2])
region([(-150,18),(-60,0),(80,-22),(262,-50),(262,60),(-150,60)],2.1)
region(lap_line(206,500,-1)+[(88,-34),(92,-26),(100,-14),(60,-2),(-60,14),(-126,24),(-150,30),(-172,42),(-196,30)],ken)
region(F1+[(-60,500),(-20,505),(-20,300),(-60,60),(-150,30)],2.1)
PIT=lap_line(3010,3306,-1)+lap_line(0,190,-1);_p=cKDTree(PIT);_y=np.r_[tr.y[tr.i(3010):tr.i(3306)+1],tr.y[0:tr.i(190)+1]]
region(PIT+F1,lambda x,z:_y[_p.query(np.c_[x,z])[1]])
region([(330,-120),(352,-138),(378,-164),(402,-190),(415,-222),(420,-250),(398,-262),(330,-196),(318,-160)],lambda x,z:np.interp(z,[-260,-200,-130],[39.5,42.3,41.8]))
region([(470,300),(655,45),(690,80),(500,350),(440,370)],4.3)
region([(-520,700),(-440,760),(-440,1180),(-900,1180),(-900,1000),(-700,840),(-580,740)],4.)
region([(-60,500)]+[p for p in RN if p[0]>-50]+[(345,440),(340,220),(-20,430)],2.6)
region([tr.pt(k,tr.hw[k]+MARGIN) for k in range(tr.i(1846),tr.i(2086))]+[(118,-6),(118,40),(480,40),(480,-90),(437,-83),(400,-73)],lambda x,z:np.interp(x,[110,235,300,420],[2.1,2.2,2.8,3.0]))
region(dk[1]+[(330,-70),(480,-70),(545,-150),(545,-250),(560,-385),(516,-385)],3.2)
region(PE+dk[0][::1],lambda x,z:np.interp(z,[-360,-200,-100],[17.2,16.4,15.7]))
region(deck,lambda x,z:tr.y[cKDTree(np.c_[tr.x,tr.z][741:921]).query(np.c_[x,z])[1]+741]+DECK)
region([(515,-383),(560,-385),(560,-430),(530,-450),(tr.pt(tr.i(1424),8))]+lap_line(1424,1480,1),lambda x,z:np.interp(z,[-440,-384],[8.4,4.2]))
region([(214,-1010),(790,-1010),(1010,-560),(560,-380),(530,-640),(610,-900)] if False else [(560,-385),(525,-500),(560,-700),(600,-860),(640,-1000),(1100,-1000),(1100,-385)],lambda x,z:np.clip(3+(z+900)*.004,2.6,5.0))
region(TM+[(306,-104)]+[tuple(p) for p in up_[::-1]],lambda x,z:np.interp(x,[90,140,200,290],[19,22,24.5,27]))
region(lap_line(1841,1880,-1)+[(312,-98),(330,-112)],15.2)
region(TM+[tuple(p) for p in lo_]+[],lambda x,z:np.interp(x,[90,160,240,310],[8.5,10,12,14.5]))
# ---- the lap ----------------------------------------------------------------------------------------------------
S=[];W=[];Q=[]
for i in range(tr.n):
    for t in(0,.5):
        j=(i+1)%tr.n;S.append((tr.x[i]*(1-t)+tr.x[j]*t,tr.z[i]*(1-t)+tr.z[j]*t));Q.append(tr.y[i]*(1-t)+tr.y[j]*t);W.append(tr.hw[i]*(1-t)+tr.hw[j]*t)
S=np.array(S);Q=np.array(Q);W=np.array(W);sm=np.arange(len(S))*tr.seg/2
q=np.c_[X.ravel(),Z.ravel()];d,j=cKDTree(S).query(q,k=12,distance_upper_bound=14.);j=np.minimum(j,len(S)-1)
e=d-W[j];b=np.argmin(e,1);e=e[np.arange(len(e)),b];j=j[np.arange(len(j)),b]
road=(e<MARGIN+.02)&~((sm[j]>TUNNEL[0])&(sm[j]<TUNNEL[1]));m=road.reshape(D.shape);SEAR=SEA&~m
known[m]=(Q[j]-np.where(e<-.4,.12,0.)).reshape(D.shape)[m]
# ---- the coast --------------------------------------------------------------------------------------------------
land=~SEAR;edge=land&binary_dilation(SEAR,iterations=1);f=edge&np.isnan(known);known[f]=np.clip(D[f]*.4,1.6,2.6)
# ---- solve ------------------------------------------------------------------------------------------------------
def cuts():
    H=np.ones((NZ,NX-1),bool);V=np.ones((NZ-1,NX),bool)
    for nm,l in faults:
        for (ax,az),(bx,bz) in zip(l[:-1],l[1:]):
            for k in range(int(np.ceil((min(az,bz)-Z0)/STEP)),int(np.floor((max(az,bz)-Z0)/STEP))+1):
                if az!=bz and 0<=k<NZ:
                    i=int(np.floor((ax+(bx-ax)*(Z0+k*STEP-az)/(bz-az)-X0)/STEP))
                    if 0<=i<NX-1: H[k,i]=False
            for i in range(int(np.ceil((min(ax,bx)-X0)/STEP)),int(np.floor((max(ax,bx)-X0)/STEP))+1):
                if ax!=bx and 0<=i<NX:
                    k=int(np.floor((az+(bz-az)*(X0+i*STEP-ax)/(bx-ax)-Z0)/STEP))
                    if 0<=k<NZ-1: V[k,i]=False
    return H,V
CH,CV=cuts()
def solve(known,D,lam,soft=None,sw=None,x0=None):
    """The surface with D's slopes and the known heights; lam pulls to D itself, soft/sw to given heights."""
    U=land&np.isnan(known);idx=-np.ones(D.shape,int);idx[U]=np.arange(U.sum());n=U.sum();B=np.zeros(n);dg=np.full(n,lam);I=[];J=[]
    B+=lam*D[U]
    if soft is not None: w=sw[U];dg+=w;B+=w*np.where(w>0,soft[U],0)
    kz=np.where(np.isnan(known),0,known)
    for a,b,ok in((np.s_[:,:-1],np.s_[:,1:],CH),(np.s_[:-1,:],np.s_[1:,:],CV)):
        ok=ok&land[a]&land[b];dd=D[b]-D[a]
        for p,r,sg in((a,b,-1.),(b,a,1.)):
            u=ok&U[p];np.add.at(dg,idx[p][u],1.);np.add.at(B,idx[p][u],sg*dd[u])
            v=u&U[r];I.append(idx[p][v]);J.append(idx[r][v]);v=u&~U[r];np.add.at(B,idx[p][v],kz[r][v])
    A=(diags(dg)+coo_matrix((-np.ones(sum(map(len,I))),(np.concatenate(I),np.concatenate(J))),shape=(n,n))).tocsr()
    import pyamg
    ml=pyamg.ruge_stuben_solver(A,max_coarse=500);x=ml.solve(B,x0=D[U] if x0 is None else x0[U],tol=1e-7,accel='cg',maxiter=60)
    h=known.copy();h[U]=x;return h
t0=time.time();h=solve(known,D,(STEP/70)**2);print('pass 1',round(time.time()-t0,1),'s')
# ---- streets: smooth profiles along the network -----------------------------------------------------------------
WID={'motorway':9,'primary':9.5,'secondary':8.5,'tertiary':7.5,'residential':6.5,'living_street':6,'unclassified':6,'service':4.5,'pedestrian':5,'footway':2.5,'steps':2.5,'path':2,'track':3,'unknown':4}
at=lambda F,p:map_coordinates(F,[(p[:,1]-Z0)/STEP,(p[:,0]-X0)/STEP],order=1,mode='nearest')
node={};PT=[];tri=[];pairs=[];wd=[]
def nid(p):
    k=(round(p[0],1),round(p[1],1))
    if k not in node: node[k]=len(PT);PT.append(p);wd.append(0)
    return node[k]
def under(f):
    """The parts of a street that run in the open: [(from, to)] shares of its length."""
    out=[]
    for r in f['properties'].get('road_flags') or []:
        if set(r['values'])&{'is_tunnel','is_bridge','is_indoor','is_covered'}: out.append(r.get('between') or [0,1])
    for r in f['properties'].get('level_rules') or []:
        if r['value']<0: out.append(r.get('between') or [0,1])
    return out
hn=np.where(np.isnan(h),0,h);ST=[]
for f in layer('segment'):
    c=cls(f)
    if f['properties'].get('subtype')!='road' or c not in WID: continue
    un=under(f)
    for l in lines(f):
        g=LineString(l);L=g.length
        if L<4 or not(X0<l[0][0]<X1 and Z0<l[0][1]<Z1): continue
        s=np.unique(np.r_[np.linspace(0,L,max(2,int(L/5))+1),[g.project(Point(p)) for p in l]]);keep=[s[0]]
        for v in s[1:]:
            if v-keep[-1]>1.2 or v==s[-1]: keep.append(v)
        prev=None;run=[]
        for v in keep:
            if any(a*L-.1<=v<=b*L+.1 for a,b in un): run=[];continue
            p=g.interpolate(v);run.append(nid((p.x,p.y)));wd[run[-1]]=max(wd[run[-1]],WID[c])
            if len(run)>1: pairs.append((run[-2],run[-1],c))
            if len(run)>2: tri.append((run[-3],run[-2],run[-1],c))
PT=np.array(PT);wd=np.array(wd);n=len(PT);t1=at(hn,PT);base=t1.copy()
print('street nodes',n)
def stiff(c): return {'steps':3.,'footway':8.,'path':4.}.get(c,60.)
ia=np.array([a for a in tri if True],dtype=object);I=[];J=[];V=[];row=0
for a,b,c,k in tri:
    la=np.hypot(*(PT[b]-PT[a]))+.01;lb=np.hypot(*(PT[c]-PT[b]))+.01;w=stiff(k)
    I+=[row]*3;J+=[a,b,c];V+=[w/la,-w/la-w/lb,w/lb];row+=1
A=coo_matrix((V,(I,J)),shape=(row,n)).tocsr()
kn=np.where(np.isnan(known),0,1.);fixed=(at(kn,PT)>.6);hard=np.where(fixed,50.,1.)
v=spsolve((A.T@A+diags(hard)).tocsc(),hard*t1)
soft=np.zeros(D.shape);sw=np.zeros(D.shape);acc=np.zeros(D.shape);wt=np.zeros(D.shape)
for a,b,c in pairs:
    if c in('footway','steps','path'): continue
    pa,pb=PT[a],PT[b];w=max(WID[c]/2+(1.5 if c not in('steps','footway','path') else .4),1.5);l=np.hypot(*(pb-pa))
    x0,x1=min(pa[0],pb[0])-w,max(pa[0],pb[0])+w;z0,z1=min(pa[1],pb[1])-w,max(pa[1],pb[1])+w
    i0,i1,k0,k1=int(np.ceil((x0-X0)/STEP)),int((x1-X0)/STEP)+1,int(np.ceil((z0-Z0)/STEP)),int((z1-Z0)/STEP)+1
    if i0<0 or k0<0 or i1>NX or k1>NZ: continue
    xx=X[k0:k1,i0:i1]-pa[0];zz=Z[k0:k1,i0:i1]-pa[1];t=np.clip((xx*(pb[0]-pa[0])+zz*(pb[1]-pa[1]))/max(l*l,1e-6),0,1)
    dd=np.hypot(xx-t*(pb[0]-pa[0]),zz-t*(pb[1]-pa[1]));u=np.where(dd<=w,(1.05-dd/w)**2*(WID[c]**2),0)
    wt[k0:k1,i0:i1]+=u;acc[k0:k1,i0:i1]+=u*(v[a]+(v[b]-v[a])*t)
m=wt>0;soft[m]=acc[m]/wt[m];sw[m]=np.minimum(wt[m]/20.,1.)*3.
near=(e.reshape(D.shape)<6);sw[near]*=.15;q=np.zeros(D.shape,bool);q[_m]=_d<26;sw[q]=0       # (no street climbs the Rock's face)
t0=time.time();h=solve(known,D,(STEP/70)**2,soft,sw,hn);print('pass 2',round(time.time()-t0,1),'s')
h[land]=np.maximum(h[land],1.5)
d,(k,i)=distance_transform_edt(~land,return_indices=True);full=h[k,i];np.save(f'{TMP}/h.npy',full)       # (for the mesh: land heights run on under the sea)
h=np.where(land|(d<1.5),full,-6.)                      # one more cell of land at the quays, so heights hold up to their edge
json.dump([[n,[list(map(float,p)) for p in l]] for n,l in faults],open(f'{TMP}/faults.json','w'))
h.astype('<f4').tofile(f'{OUT}/ground.bin');json.dump({'x0':X0,'z0':Z0,'step':STEP,'nx':NX,'nz':NZ},open(f'{OUT}/ground.json','w'))
print('ground',h.min(),h.max(),os.path.getsize(f'{OUT}/ground.bin')//1024,'KB')
