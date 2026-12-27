"""The tunnel: lining with openings to the sea, lamps, fans, portals -> TMP/tunnel_meshes.bin/json and data/sites/monaco/tunnel.json
   python3 tools/real/land/tunnel.py
The light inside is baked per vertex: colour R = the lamps' light, G = daylight from the mouths and the openings, B = what it
is (0 wall, 60 floor, 120 ceiling, 180 jamb, 240 steel). world/real/land_tunnel.gdshader puts the two together."""
from common import *
tr=Track();n=tr.n;A,B=tr.i(TUNNEL[0]),tr.i(TUNNEL[1]);SIDE=1            # the sea is on the left (+1)
WALL=.9                                             # the lining stands this far outside the road's edge
OPEN=(1766.,1834.);PITCH=5.5;COL=1.0;SILL,LINTEL=1.25,4.7;DEEP=.9
LAMP_S,LAMP_LAT,LAMP_Y=6.,3.1,6.12
def prof(hw):
    """The cross-section from the left foot over the ceiling to the right foot: (lat, y)."""
    w=hw+WALL;L=[(w,0.),(w,.6),(w,SILL),(w,2.1),(w,3.0),(w-.03,3.9),(w-.12,LINTEL)]
    for a in(20,40,60,78): t=np.radians(a);L.append((w-.12-1.75*(1-np.cos(t)),LINTEL+1.55*np.sin(t)))
    L+=[(w-2.6,6.33),(w/3,6.42)];return L+[(0,6.45)]+[(-a,b) for a,b in L[::-1]]
K=len(prof(6.));mid=K//2
ks=list(range(A,B+1));rows=[];S=[]
def at(m):
    """Point, left and forward direction, height and half width at m metres of the lap."""
    k=m/tr.seg;i=int(np.floor(k))%n;j=(i+1)%n;f=k-np.floor(k);g=lambda a:a[i]*(1-f)+a[j]*f
    N=np.array([g(tr.nx),g(tr.nz)]);N/=np.hypot(*N);t=np.array([g(tr.tx),g(tr.tz)]);t/=np.hypot(*t);return np.array([g(tr.x),g(tr.z)]),N,t,g(tr.y),g(tr.hw)
def P3(m,lat,y): c,N,t,h,hw=at(m);return np.array([c[0]+N[0]*lat,h+y,c[1]+N[1]*lat])
# metres: every metre, and exactly at the openings' edges
OP=[];m=OPEN[0]
while m+PITCH<=OPEN[1]+.01: OP.append((m+COL/2,m+PITCH-COL/2));m+=PITCH
ms=np.unique(np.round(np.r_[np.arange(TUNNEL[0],TUNNEL[1],1.5),TUNNEL[1],[v for o in OP for v in o]],2));ms=np.array([a for i,a in enumerate(ms) if i==0 or a-ms[i-1]>.12 or any(abs(a-v)<.01 for o in OP for v in o)])
LA=[(m,sd*LAMP_LAT) for m in np.arange(TUNNEL[0]+3,TUNNEL[1]-1,LAMP_S) for sd in(1,-1)];LP=np.array([P3(m,l,LAMP_Y) for m,l in LA])
OC=[(P3((a+b)/2,SIDE*(at((a+b)/2)[4]+WALL),(SILL+LINTEL)/2),(b-a)*(LINTEL-SILL),(a+b)/2) for a,b in OP]
def light(p,nm):
    p=np.asarray(p);d=LP-p;r2=(d**2).sum(1);q=r2<260;l=d[q]/np.sqrt(r2[q])[:,None];e=(np.clip(l@nm,0,1)*np.clip(l[:,1],0,1)**.7/r2[q]).sum()*5.4
    g=np.exp(-r2/60).sum()*.018                     # what the walls throw back
    day=0
    for m,sg in((TUNNEL[0],-1),(TUNNEL[1],1)):
        c=P3(m,0,3.2);v=c-p;r=np.linalg.norm(v)+1e-3;v=v/r;day+=(max(0,v@nm)*.9+.22)*78/(np.pi*(r*r+16))*1.5+.05*np.exp(-r/45)
    for c,ar,mm in OC:
        v=c-p;r=np.linalg.norm(v)+1e-3;v=v/r;no=at(mm)[1]*SIDE;day+=(max(0,v@nm)+.10)*max(0,v@np.array([no[0],0,no[1]])+.05)*ar/(np.pi*(r*r+2.5))*1.7
    return e+g,min(day,1.6)
V=[];NO=[];U=[];C=[];I=[]
def quad(p,nm,uv,kind,i4=((0,1,2),(0,2,3)),lit=None):
    k=len(V)
    for a,u in zip(p,uv): e,d=light(a+np.asarray(nm)*.05,np.asarray(nm)) if lit is None else lit;V.append(a);NO.append(nm);U.append(u);C.append((min(e,1.99)*127,min(d,1.99)*127,kind,0))
    f=np.cross(p[1]-p[0],p[2]-p[0])
    for t in i4: I.append(t if f@nm<0 else t[::-1]);I[-1]=[k+q for q in I[-1]]
# ---- lining: a grid of (metres, profile), without the openings ---------------------------------------------------
GV=np.zeros((len(ms),K,3));GN=np.zeros((len(ms),K,3));arc=None
for a,m in enumerate(ms):
    c,N,t,h,hw=at(m);q=np.array(prof(hw));GV[a]=np.c_[c[0]+N[0]*q[:,0],h+q[:,1],c[1]+N[1]*q[:,0]]
    e=np.gradient(q,axis=0);e/=np.linalg.norm(e,axis=1)[:,None];inn=np.c_[e[:,1],-e[:,0]];inn*=np.sign((inn*(np.array([0,3.])-q)).sum(1))[:,None]
    GN[a]=np.c_[N[0]*inn[:,0],inn[:,1],N[1]*inn[:,0]];arc=np.r_[0,np.cumsum(np.hypot(*np.diff(q,axis=0).T))]
base=len(V)
for a,m in enumerate(ms):
    for k in range(K):
        e,d=light(GV[a,k]+GN[a,k]*.05,GN[a,k]);y=prof(6.)[k][1];V.append(GV[a,k]);NO.append(GN[a,k]);U.append((m,y if y<LINTEL+.1 else LINTEL+abs(arc[k]-arc[mid]-0)*0+min(arc[k],arc[-1]-arc[k])-arc[6]));C.append((min(e,1.99)*127,min(d,1.99)*127,0 if y<LINTEL+.2 else 120,0))
isop=lambda m:any(a-.01<=m<=b+.01 for a,b in OP)
side_cols=[k for k in range(K-1) if prof(6.)[k][1]>=SILL-.01 and prof(6.)[k+1][1]<=LINTEL+.01] if SIDE>0 else [k for k in range(K-1) if prof(6.)[k][1]<=LINTEL+.01 and prof(6.)[k+1][1]>=SILL-.01 and k>mid]
for a in range(len(ms)-1):
    op=isop((ms[a]+ms[a+1])/2)
    for k in range(K-1):
        if op and k in side_cols and k<mid: continue
        p,q,r,s=[base+(a+x)*K+k+y for x,y in((0,0),(1,0),(1,1),(0,1))];f=np.cross(np.array(V[q])-V[p],np.array(V[s])-V[p]);t=[(p,q,r),(p,r,s)]
        I+= [list(x) if f@np.array(NO[p])<0 else list(x[::-1]) for x in t]
# ---- openings: jambs, sill, lintel and the view -------------------------------------------------------------------
VW=[];VU=[];VI=[]
for a,b in OP:
    for m,sg in((a,1),(b,-1)):
        c,N,t,h,hw=at(m);w=SIDE*(hw+WALL);o=SIDE*(hw+WALL+DEEP);nm=np.array([t[0]*sg,0,t[1]*sg]);p=[P3(m,w,SILL),P3(m,o,SILL),P3(m,o,LINTEL),P3(m,w-.12*SIDE,LINTEL)]
        quad(p,nm,[(0,SILL),(DEEP,SILL),(DEEP,LINTEL),(0,LINTEL)],180,lit=(.12,.95))
    cs=np.linspace(a,b,5)
    for x,z in zip(cs[:-1],cs[1:]):
        wx,wz=[SIDE*(at(v)[4]+WALL) for v in(x,z)];ox,oz=wx+SIDE*DEEP,wz+SIDE*DEEP
        quad([P3(x,wx,SILL),P3(z,wz,SILL),P3(z,oz,SILL),P3(x,ox,SILL)],np.array([0,1.,0]),[(x,0),(z,0),(z,DEEP),(x,DEEP)],180,lit=(.15,1.5))
        quad([P3(x,wx-.12*SIDE,LINTEL),P3(z,wz-.12*SIDE,LINTEL),P3(z,oz,LINTEL),P3(x,ox,LINTEL)],np.array([0,-1.,0]),[(x,0),(z,0),(z,DEEP),(x,DEEP)],180,lit=(.1,.7))
        k=len(VW);VW+=[P3(x,ox-.02*SIDE,SILL),P3(z,oz-.02*SIDE,SILL),P3(z,oz-.02*SIDE,LINTEL),P3(x,ox-.02*SIDE,LINTEL)];VU+=[(x,0),(z,0),(z,1),(x,1)];VI+=[(k,k+1,k+2),(k,k+2,k+3)]
# ---- the strip between road and wall ------------------------------------------------------------------------------
for sd in(1,-1):
    for a in range(len(ms)-1):
        x,z=ms[a],ms[a+1];hx,hz=at(x)[4],at(z)[4]
        quad([P3(x,sd*(hx-.35),-.03),P3(z,sd*(hz-.35),-.03),P3(z,sd*(hz+WALL+.02),.01),P3(x,sd*(hx+WALL+.02),.01)],np.array([0,1.,0]),[(x,0),(z,0),(z,1.3),(x,1.3)],60)
# ---- steel: lamps' housings, cable trays, fans ----------------------------------------------------------------------
EV=[];EI=[];EU=[]
def boxat(m,lat,y,L,W,H,kind,lit=None,bottom_glow=False):
    c,N,t,h,hw=at(m);o=np.array([c[0]+N[0]*lat,h+y,c[1]+N[1]*lat]);T3=np.array([t[0],0,t[1]]);N3=np.array([N[0],0,N[1]]);U3=np.array([0,1.,0])
    for d,u,v,l1,l2,l3 in((U3,T3,N3,H/2,L/2,W/2),(-U3,T3,N3,H/2,L/2,W/2),(N3,T3,U3,W/2,L/2,H/2),(-N3,T3,U3,W/2,L/2,H/2),(T3,N3,U3,L/2,W/2,H/2),(-T3,N3,U3,L/2,W/2,H/2)):
        q=[o+d*l1+u*a*l2+v*b*l3 for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]
        if bottom_glow and d is not T3 and d[1]<=0 and not(d@T3): 
            k=len(EV);EV.extend(q);EU.extend([(0,0),(1,0),(1,1),(0,1)]);f=np.cross(q[1]-q[0],q[2]-q[0]);EI.extend([(k,k+1,k+2),(k,k+2,k+3)] if f@d<0 else [(k,k+2,k+1),(k,k+3,k+2)])
        else: quad(q,d,[(0,0),(l2*2,0),(l2*2,l3*2),(0,l3*2)],kind,lit=lit)
for m,l in LA: boxat(m,l,LAMP_Y+.14,1.75,.34,.10,240,(.05,.02));boxat(m,l,LAMP_Y+.05,1.6,.24,.08,240,bottom_glow=True)
for sd in(1,-1):
    for m in np.arange(TUNNEL[0]+2,TUNNEL[1]-4,4.): boxat(m+2,sd*4.45,5.72,4.05,.34,.09,240,(.10,.0))
for m in(1535.,1600.,1665.,1730.):
    for sd in(1,-1):
        c,N,t,h,hw=at(m);T3=np.array([t[0],0,t[1]]);N3=np.array([N[0],0,N[1]]);o=np.array([c[0]+N[0]*sd*1.15,h+5.62,c[1]+N[1]*sd*1.15])
        for a in range(12):
            u0,u1=[np.radians(a*30+x) for x in(0,30)];d0,d1=[N3*np.cos(u)+np.array([0,np.sin(u),0]) for u in(u0,u1)];nm=(d0+d1)/np.linalg.norm(d0+d1)
            quad([o-T3*1.3+d0*.42,o+T3*1.3+d0*.42,o+T3*1.3+d1*.42,o-T3*1.3+d1*.42],nm,[(0,a*.2),(2.6,a*.2),(2.6,a*.2+.2),(0,a*.2+.2)],240,lit=(.16+.12*max(nm[1],0),.02))
            for sg in(1,-1): quad([o+T3*1.3*sg,o+T3*1.3*sg+d0*.42,o+T3*1.3*sg+d1*.42,o+T3*1.3*sg+(d0+d1)*.2],T3*sg,[(0,0),(.4,0),(.4,.2),(.2,.1)],240,lit=(.03,.0))
            boxat(m+(.8 if a%2 else -.8),sd*1.15,6.2,.08,.5,.5,240,(.08,0)) if a<2 else None
# ---- portals: a stone face with the profile cut out, 40 cm proud, and its parapet ---------------------------------
PV=[];PN=[];PU=[];PC=[];PI=[]
def pq(p,nm,uv,c):
    k=len(PV);PV.extend(p);PN.extend([nm]*4);PU.extend(uv);PC.extend([c]*4);f=np.cross(p[1]-p[0],p[2]-p[0]);PI.extend([(k,k+1,k+2),(k,k+2,k+3)] if f@nm<0 else [(k,k+2,k+1),(k,k+3,k+2)])
CF=(7*16,132,110,26);CT=(7*16,146,60,18)
for m,sg in((TUNNEL[0],-1.),(TUNNEL[1],1.)):
    c,N,t,h,hw=at(m);nm=np.array([t[0]*sg,0,t[1]*sg]);W=hw+3.4+.5;top=DECK+1.0;q=prof(hw);out=.45;g=lambda lat,y,d:np.array([c[0]+N[0]*lat+nm[0]*d,h+y,c[1]+N[1]*lat+nm[2]*d])
    lip=[(a*1.0,b) for a,b in q]
    for (a0,b0),(a1,b1) in zip(lip[:-1],lip[1:]):   # the face: strips from the profile straight out to the frame
        def outer(a,b):
            if abs(a)>=hw+WALL-1.2: return (np.sign(a)*W,min(b*top/6.0,top))
            return (a*W/(hw+WALL-1.2),top)
        o0,o1=outer(a0,b0),outer(a1,b1);pq([g(a0,b0,out),g(*o0,out),g(*o1,out),g(a1,b1,out)],nm,[(a0,-b0),(o0[0],-o0[1]),(o1[0],-o1[1]),(a1,-b1)],CF)
        nn=np.array([-(b1-b0),0,0]);mx=np.array([N[0]*(-(a0+a1)/2),3.-(b0+b1)/2,N[1]*(-(a0+a1)/2)]);mx/=np.linalg.norm(mx);pq([g(a0,b0,out),g(a1,b1,out),g(a1,b1,-.3),g(a0,b0,-.3)],mx,[(0,b0),(0,b1),(.75,b1),(.75,b0)],CT)
    pq([g(-W,top,out),g(W,top,out),g(W,top,-.6),g(-W,top,-.6)],np.array([0,1.,0]),[(-W,0),(W,0),(W,1),(-W,1)],CT)
    pq([g(-W,DECK-.3,-.6),g(W,DECK-.3,-.6),g(W,top,-.6),g(-W,top,-.6)],-nm,[(-W,1),(W,1),(W,0),(-W,0)],CF)
    for sd in(1,-1): pq([g(sd*W,-.5,out),g(sd*W,-.5,-.6),g(sd*W,top,-.6),g(sd*W,top,out)],np.array([N[0]*sd,0,N[1]*sd]),[(0,.5),(1,.5),(1,-top),(0,-top)],CF)
    for y0,y1,d in((6.95,7.35,.62),(top-.28,top+.02,.66)):      # two string courses
        pq([g(-W-.1,y0,d),g(W+.1,y0,d),g(W+.1,y1,d),g(-W-.1,y1,d)],nm,[(-W,.4),(W,.4),(W,0),(-W,0)],CT);pq([g(-W-.1,y1,d),g(W+.1,y1,d),g(W+.1,y1,out),g(-W-.1,y1,out)],np.array([0,1.,0]),[(-W,0),(W,0),(W,.2),(-W,.2)],CT);pq([g(-W-.1,y0,d),g(W+.1,y0,d),g(W+.1,y0,out),g(-W-.1,y0,out)],np.array([0,-1.,0]),[(-W,0),(W,0),(W,.2),(-W,.2)],CT)
out=[];blob=b''
def put(nm,mat,v,nn,uv,c,i):
    global blob
    v,nn,uv,c,i=[np.asarray(x) for x in(v,nn,uv,c,i)];out.append({'name':nm,'mat':mat,'verts':len(v),'tris':len(i),'at':len(blob)});blob+=v.astype('<f4').tobytes()+nn.astype('<f4').tobytes()+uv.astype('<f4').tobytes()+np.clip(c,0,255).astype('u1').tobytes()+i.astype('<i4').tobytes()
V=np.array(V);I=np.array(I)
# three stretches, so the far one can be left out
cm=V[I].mean(1);from scipy.spatial import cKDTree
kk=cKDTree(np.c_[tr.x,tr.z]).query(cm[:,[0,2]])[1]*tr.seg;ed_=np.linspace(*TUNNEL,4)
for s in range(3):
    t=I[(kk>=ed_[s]-(9 if s==0 else 0))&(kk<ed_[s+1]+(9 if s==2 else 0))];us,inv=np.unique(t,return_inverse=True);put(f'tunnel_{s}','tunnel',V[us],np.array(NO)[us],np.array(U)[us],np.array(C)[us],inv.reshape(-1,3))
put('tunnel_lamps','lamps',EV,np.tile([0,-1.,0],(len(EV),1)),EU,np.full((len(EV),4),255),EI)
put('tunnel_view','view',VW,np.tile([0,1.,0],(len(VW),1)),VU,np.full((len(VW),4),255),VI)
put('tunnel_portals','walls',PV,PN,PU,PC,PI)
open(f'{TMP}/tunnel_meshes.bin','wb').write(blob);json.dump(out,open(f'{TMP}/tunnel_meshes.json','w'))
lt=[[round(float(v),2) for v in P3(m,0,5.3)] for m in np.arange(TUNNEL[0]+6,TUNNEL[1]-3,12.)];dl=[[round(float(v),2) for v in P3(m,SIDE*5.4,3.0)] for m in np.arange(OPEN[0]+6,OPEN[1],13.)]
bx=[]
for a in np.arange(TUNNEL[0],TUNNEL[1]-1,(TUNNEL[1]-TUNNEL[0])/8):
    b=a+(TUNNEL[1]-TUNNEL[0])/8;p,q=P3(a,0,3.2),P3(b,0,3.2);c=(p+q)/2;pts=np.array([P3(m,s_*7.2,3.2) for m in np.linspace(a,b,9) for s_ in(1,-1)]);y=np.arctan2(q[0]-p[0],q[2]-p[2]);f=np.array([np.sin(y),np.cos(y)]);r=np.array([f[1],-f[0]]);d=pts[:,[0,2]]-c[[0,2]]
    lo,hi=[g(d@r) for g in(np.min,np.max)],None;x0,x1=(d@r).min(),(d@r).max();z0,z1=(d@f).min(),(d@f).max();cc=c[[0,2]]+r*(x0+x1)/2+f*(z0+z1)/2;e=P3((a+b)/2,0,2.6)
    bx.append({'at':[round(float(v),2) for v in(cc[0],c[1]+.2,cc[1])],'yaw':round(float(y),4),'size':[round(float(x1-x0),2),7.6,round(float(z1-z0+.5),2)],'eye':[round(float(v),2) for v in e]})
json.dump({'from':TUNNEL[0],'to':TUNNEL[1],'deck':DECK,'clear':6.1,'wall':WALL,'openings':list(OPEN),'sea_side':SIDE,'lights':lt,'daylights':dl,'boxes':bx},open(f'{OUT}/tunnel.json','w'))
print([(o['name'],o['tris']) for o in out],'lights',len(lt),len(dl))
