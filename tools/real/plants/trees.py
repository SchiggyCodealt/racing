"""The plants' models, built from numbers: SPECIES below says how each one grows; a new track adds rows here.
   python3 tools/real/plants/trees.py [out=/tmp/plants_mesh] [id ...]     -> <out>/<id>_<variant>_<lod>.bin + meshes.json
   then godot --headless --path . --script res://tools/real/plants/pack.gd   -> assets/real/models/plants/*.res + kit.json
1 unit = 1 m, y up, the foot at 0. Two models each: 0 near (2,000-6,000 triangles for a tree), 1 middle (300-900); farther away
plants.gd draws pictures of them (tools/real/plants/far.gd).
Vertex: position, normal (leaves: turned towards the outside of the crown, so that a crown is lit like one round thing),
UV (bark: metres / tile; leaves: their layer), UV2.x the layer (leaves.py LAYERS), colour: r shade inside the crown,
g the branch's own beat in the wind, b how far it swings (0 trunk .. 1 leaf tips), a 1 leaf / 0 bark."""
import sys,os,math,json
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from leaves import LAYERS
LA={n:i for i,n in enumerate(LAYERS)}
def nz(v): v=np.asarray(v,float); return v/max(np.linalg.norm(v),1e-9)
def frame(d):
    d=nz(d); a=np.array([0,0,1.]) if abs(d[1])>.9 else np.array([0,1.,0]); r=nz(np.cross(a,d)); return r,np.cross(d,r)
def rot(v,ax,a): ax=nz(ax); v=np.asarray(v,float); return v*math.cos(a)+np.cross(ax,v)*math.sin(a)+ax*(ax@v)*(1-math.cos(a))
class Mesh:
    def __init__(s): s.P=[];s.N=[];s.U=[];s.L=[];s.C=[];s.I=[]
    def add(s,p,n,u,layer,c,idx):
        o=len(s.P); s.P+=[tuple(x) for x in p]; s.N+=[tuple(nz(x)) for x in n]; s.U+=[tuple(x) for x in u]; s.L+=[layer]*len(p); s.C+=[tuple(np.clip(x,0,1)) for x in c]; s.I+=[o+i for i in idx]
    def tris(s): return len(s.I)//3
    def tube(s,pts,rad,sides,layer,tile=1.0,ao=1.0,flex=(0,0),phase=0.0,around=None,cap=False):
        """Bark round a line of points; around: whole tiles round it (default from the thickness)."""
        pts=np.asarray(pts,float); n=len(pts); T=np.gradient(pts,axis=0); r,_=frame(T[0]); P=[];N=[];U=[];C=[]; v=0
        k=around or max(1,round(2*math.pi*max(rad)/tile))
        for i in range(n):
            t=nz(T[i]); r=nz(r-t*(r@t)); b=np.cross(t,r); v+=0 if i==0 else np.linalg.norm(pts[i]-pts[i-1])/tile; f=i/(n-1)
            for j in range(sides+1):
                a=2*math.pi*j/sides; d=r*math.cos(a)+b*math.sin(a); P.append(pts[i]+d*rad[i]); N.append(d); U.append((j/sides*k,-v)); q=ao if np.isscalar(ao) else ao[i]; C.append((q,phase,flex[0]+(flex[1]-flex[0])*f,0))
        I=[]
        for i in range(n-1):
            for j in range(sides): a=i*(sides+1)+j; b2=a+sides+1; I+=[a,a+1,b2,a+1,b2+1,b2]
        s.add(P,N,U,layer,C,I)
    def card(s,base,up,side,w,h,layer,uv=(0,0,1,1),centre=None,round_=.75,ao=(1,1),flex=(.6,1),phase=0.,bend=.0,seg=1):
        """A leaf card standing on `base`; its normals lean towards the outside of the crown round `centre`."""
        up=nz(up); side=nz(side-up*(side@up)); n=np.cross(side,up); P=[];N=[];U=[];C=[]
        for i in range(seg+1):
            f=i/seg; b=np.asarray(base)+up*h*f*(1-bend*bend*f*.5)-n*bend*h*f*f*.6; nn=nz(n+up*bend*f*1.2)
            for x in (-.5,.5):
                p=b+side*w*x; P.append(p); q=nn if nn[1]>=-.2 else -nn
                o=nz(p-centre) if centre is not None else q
                N.append(nz(q*(1-round_)*(1 if q@o>0 else -1)+o*round_)); U.append((uv[0]+(uv[2]-uv[0])*(x+.5),uv[3]+(uv[1]-uv[3])*f)); C.append((ao[0]+(ao[1]-ao[0])*f,phase,flex[0]+(flex[1]-flex[0])*f,1))
        I=[]
        for i in range(seg): a=2*i; I+=[a,a+2,a+1,a+1,a+2,a+3]
        s.add(P,N,U,layer,C,I)
    def save(s,path):
        with open(path,'wb') as f:
            np.array([len(s.P),len(s.I)],np.int32).tofile(f)
            for a,t in((s.P,np.float32),(s.N,np.float32),(s.U,np.float32),(s.L,np.float32),(s.C,np.float32),(s.I,np.int32)): np.asarray(a,t).tofile(f)

# ---- trees with branches ------------------------------------------------------------
def grow(r,sp,tips):
    """A skeleton from the foot to every tip: tips join the nearest branch that leads their way. -> nodes, parents."""
    P=[np.array([0.,0,0])]; par=[-1]; lean=np.array([r.normal(0,1),0,r.normal(0,1)])*sp.get('lean',.04); ht=sp['trunk']; k=max(3,int(ht/.8))
    for i in range(1,k+1): f=i/k; P.append(np.array([0,ht*f,0])+lean*ht*f*f+np.array([r.normal(0,1),0,r.normal(0,1)])*sp.get('crook',.02)*ht*f*.5); par.append(len(P)-2)
    top=len(P)-1; c0=P[top]; limbs=sp.get('limbs',5); cy=sp['trunk']+(sp['h']-sp['trunk'])*sp.get('limb_to',.45)
    a0=r.random()*6.28
    for l in range(limbs):
        a=a0+l*2.399+r.normal(0,.25); R=sp['r']*sp.get('limb_r',.5)*(.8+.4*r.random()); e=np.array([math.cos(a)*R,cy+r.normal(0,.12)*(sp['h']-ht),math.sin(a)*R])+[c0[0],0,c0[2]]
        s0=top if r.random()<.6 or top<2 else top-1; p0=P[s0]; m=max(3,int(np.linalg.norm(e-p0)/.7)); last=s0
        for i in range(1,m+1): f=i/m; q=p0+(e-p0)*f; q[1]=p0[1]+(e[1]-p0[1])*f**sp.get('limb_curve',.75); q+=r.normal(0,.05,3)*sp['r']*.4*math.sin(f*3.14); P.append(q); par.append(last); last=len(P)-1
    order=np.argsort([np.linalg.norm(t-c0) for t in tips]); ends=[]
    for i in order:
        t=tips[i]; A=np.array(P); d=np.linalg.norm(A-t,axis=1); s=np.arange(len(P)); d=d+np.where(A[:,1]>t[1]+.3,1.5,0)+np.where(s<top,3.0,0)+.12*np.linalg.norm(A-c0,axis=1); j=int(np.argmin(d)); L=np.linalg.norm(t-P[j])
        m=max(1,int(L/.8)); last=j; p0=P[j].copy()
        for q in range(1,m+1): f=q/m; x=p0+(t-p0)*f; x[1]-=sp.get('sag',.05)*L*math.sin(f*3.14); P.append(x+r.normal(0,.03,3)*L*(f<1)); par.append(last); last=len(P)-1
        ends.append(last)
    return np.array(P),np.array(par),ends,top
def shape_points(r,sp,n):
    """Points under the crown's surface: an ellipsoid between the top of the trunk and the height, or flat (umbrella) or a cone."""
    y0=sp.get('low',sp['trunk']*.9); y1=sp['h']; out=[]; k=0; form=sp.get('form','round'); lumps=[(nz(r.normal(0,1,3)*[1,.6,1]),r.uniform(.72,1.12)) for _ in range(9)]
    while len(out)<n and k<n*60:
        k+=1; d=nz(r.normal(0,1,3)); f=r.uniform(sp.get('inner',.55),1)**.6
        if form=='umbrella': d[1]=abs(d[1])*(1 if r.random()<.88 else -.35)
        q=max(lumps,key=lambda l:l[0]@d)[1]*f; ry=(y1-y0)/2
        if form=='umbrella': p=np.array([d[0]*sp['r']*q,y0+(y1-y0)*(.25+.75*max(d[1],-.3)*q),d[2]*sp['r']*q])
        elif form=='cone': h=r.random()**1.3; R=sp['r']*(1-h)**.8*q; p=np.array([d[0]*R,y0+(y1-y0)*h,d[2]*R])
        else: p=np.array([d[0]*sp['r']*q,y0+ry+d[1]*ry*q,d[2]*sp['r']*q])
        if p[1]<sp.get('clear',.3): continue
        if all(np.linalg.norm(p-o)>sp.get('gap',.7) for o in out): out.append(p)
    return out
def tree(sp,seed,lod):
    r=np.random.default_rng(seed); m=Mesh(); tips=shape_points(r,sp,sp['tips']); P,par,ends,top=grow(r,sp,tips); n=len(P)
    kids=[[] for _ in range(n)]
    for i in range(1,n): kids[par[i]].append(i)
    w=np.zeros(n)
    for i in range(n-1,-1,-1): w[i]=max(1.0,sum(w[k] for k in kids[i]))
    # (indices grow outwards, so every child comes after its parent)
    rad=np.maximum(sp['girth']*(w/w[0])**.5,.012); rad[0]*=1.35
    bark=LA[sp['bark']]; done=set(); y0=sp['trunk']; H=sp['h']
    flexof=lambda i: min(1,max(0,(np.linalg.norm(P[i]-P[top]) if P[i][1]>y0*.8 else 0)/(sp['r']*1.6)))*.55
    for i in range(n):
        for k in kids[i]:
            if k in done or (i>0 and k==max(kids[i],key=lambda q:w[q])): continue
            chain=[i,k]; done.add(k)
            while kids[chain[-1]]: j=max(kids[chain[-1]],key=lambda q:w[q]); chain.append(j); done.add(j)
            R=rad[chain]; R[0]=min(R[0],R[1]*1.15); big=R[1]
            if big<(.016 if lod==0 else .06): continue
            if lod==1 and len(chain)>4: q=list(range(0,len(chain),2)); q=q if q[-1]==len(chain)-1 else q+[len(chain)-1]; chain=[chain[x] for x in q]; R=R[q]
            sides=(9 if big>.16 else 6 if big>.07 else 4 if big>.03 else 3) if lod==0 else (6 if big>.16 else 3)
            m.tube(P[chain],R,sides,bark,sp.get('bark_tile',1.0),ao=[.55+.45*min(1,x[1]/max(y0,.1)) if x[1]<y0 else .62 for x in P[chain]],flex=(flexof(chain[0]),flexof(chain[-1])),phase=(chain[-1]*.137)%1)
    c=np.array([P[top][0],y0+(H-y0)*.40,P[top][2]]); leaf=LA[sp['leaf']]; S=sp['card']; per=sp['per']; E=ends
    if lod==1: E=ends[::sp.get('skip',3)]; S=S*sp.get('grow',1.62); per=max(1,per-1)
    half=np.array([sp['r'],(H-sp.get('low',y0*.9))/2,sp['r']]); mid=np.array([P[top][0],sp.get('low',y0*.9)+half[1],P[top][2]])
    for e in E:
        t=P[e]; out=nz(t-c); go=nz(t-P[par[e]]); ph=(e*.317)%1
        for q in range(per):
            d=nz(go*.5+out*.8+r.normal(0,.55,3)+np.array([0,sp.get('up',.25),0])); sd=nz(np.cross(d,r.normal(0,1,3))); s=S*(.8+.4*r.random()); b=t-d*s*(.35+.25*r.random())
            depth=np.linalg.norm((b+d*s*.6-mid)/half); a1=np.clip(.30+.75*depth**1.5,0,1)*(.80+.20*np.clip(.5+(t[1]-c[1])/max(H-c[1],.1),0,1)); a0=a1*.62
            m.card(b,d,sd,s*sp.get('aspect',1.0),s,leaf,centre=c-np.array([0,(H-y0)*.15,0]),round_=sp.get('round',.72),ao=(a0,a1),flex=(.55,.95),phase=ph,bend=.25,seg=2 if lod==0 else 1)
        if sp.get('flower') and r.random()<sp.get('flowers',.5)*(1 if lod==0 else 1.5):
            d=nz(out+r.normal(0,.35,3)+[0,.3,0]); s=S*.8; m.card(t-d*s*.25+out*.12,d,nz(np.cross(d,r.normal(0,1,3))),s,s,LA[sp['flower']],centre=c,round_=.6,ao=(.7,1),flex=(.6,1),phase=ph,bend=.25,seg=1)
    return m
# ---- palms --------------------------------------------------------------------------
def palm(sp,seed,lod):
    r=np.random.default_rng(seed); m=Mesh(); H=sp['trunk']; lean=np.array([r.normal(0,1),0,r.normal(0,1)])*sp.get('lean',.03); k=9 if lod==0 else 4; g=sp['girth']
    at=lambda f: np.array([0,H*f,0])+lean*H*f*f; F=np.linspace(0,1,k+1); fat=sp.get('fat',0)
    R=[g*(1+.55*max(0,1-f*9)+fat*np.exp(-((f-.97)/.09)**2)+.02*math.sin(i*2.1)) for i,f in enumerate(F)]
    m.tube([at(f) for f in F],R,12 if lod==0 else 7,LA[sp['bark']],sp.get('bark_tile',.9),ao=[.6+.4*min(1,f*4)-.35*max(0,f-.9)*10*.6 for f in F],flex=(0,.12),phase=0)
    top=at(1); n=sp['fronds'] if lod==0 else sp['fronds']//2; leaf=LA[sp['leaf']]; fan=sp['leaf']=='fan'
    if sp.get('skirt') and lod<2: # the dead fronds hanging under the crown
        for i in range(sp['skirt'] if lod==0 else sp['skirt']//2):
            a=i*2.399; o=np.array([math.cos(a),0,math.sin(a)]); s=sp['long']*.75; m.card(top+o*g*.6-[0,.1+.9*r.random(),0],nz(o*.42+[0,-1,0]),np.cross(o,[0,1,0]),s*.8,s,leaf,centre=top-[0,2,0],round_=.6,ao=(.35,.5),flex=(.1,.3),phase=.1*i%1,bend=.1)
    for i in range(n):
        f=(i+.5)/n; a=i*2.399963+r.normal(0,.08); el=sp.get('el0',1.35)-(sp.get('el0',1.35)+sp.get('el1',.55))*f**sp.get('elp',.85)+r.normal(0,.05); o=np.array([math.cos(a),0,math.sin(a)]); d=o*math.cos(el)+np.array([0,math.sin(el),0]); ph=(i*.618)%1; L=sp['long']*(.82+.25*r.random())*(1 if f>.12 else .8); shade=.45+.55*np.clip(1.15-f*.9,0,1)
        base=top+np.array([0,.25*(1-f)*g*2,0])+o*g*.55
        if fan:
            stem=L*sp.get('stem',.55); e=base+d*stem-np.array([0,stem*.12,0]); m.tube([base,(base+e)/2+[0,stem*.05,0],e],[.03,.022,.016],3,LA['blade'],1.0,ao=.6,flex=(.15,.5),phase=ph,around=1)
            s=L*1.15; up=nz(d*.75-np.array([0,.55+.5*f,0])); sd=nz(np.cross([0,1,0],o)); nn=np.cross(sd,up)
            for h in (-1,1): # two halves, folded along the middle
                P=[];N=[];U=[];C=[]; q=nz(sd*h+nn*.35); lens=[0,.55,1.02]
                for vv in lens:
                    for uu in (0,.5): P.append(e+up*s*(vv-.36)*.98+q*s*uu*1.0-np.array([0,.22*s*(max(vv-.3,0)**2+uu*uu),0])); U.append((.5+h*uu,1-vv*.98)); N.append(nz(nn*(1 if nn[1]>0 else -1)*.8+nz(P[-1]-top+[0,.6,0])*.8)); C.append((shade*(.7+.3*vv),ph,.45+.55*vv,1))
                I=[]
                for z in range(2): b=2*z; I+=[b,b+1,b+2,b+1,b+3,b+2] if h>0 else [b,b+2,b+1,b+1,b+2,b+3]
                m.add(P,N,U,leaf,C,I)
        else:
            seg=7 if lod==0 else 3; w=L*sp.get('wide',.235); dd=d.copy(); p=base.copy(); pts=[p.copy()]; dirs=[dd.copy()]
            for z in range(seg): dd=nz(dd+np.array([0,-sp.get('droop',.23)*7/seg*(.55+.9*z/seg),0])*max(math.cos(math.asin(np.clip(dd[1],-1,1))),.15)); p=p+dd*L/seg; pts.append(p.copy()); dirs.append(dd.copy())
            u0=0 if r.random()<(.78 if f<.75 else .35) else .5; twist=r.normal(0,.35)
            for h in (-1,1):
                P=[];N=[];U=[];C=[]
                for z in range(seg+1):
                    v=z/seg; sd=nz(np.cross([0,1,0],dirs[z]*[1,.2,1]+o*.2)); nn=nz(np.cross(dirs[z],sd)); sd=rot(sd,dirs[z],twist*v); nn=rot(nn,dirs[z],twist*v); q=nz(sd*h+nn*(.62-.75*v))
                    for uu in (0,1): x=pts[z]+q*w*uu; P.append(x); U.append((u0+.25+h*.247*uu,1-v*.985)); N.append(nz(nn*.75+nz(x-top+[0,.9,0])*.7)); C.append((shade*(.45+.55*v**.6)*(1 if uu else .85),ph,.12+.88*v**1.3,1))
                I=[]
                for z in range(seg): b=2*z; I+=[b,b+1,b+2,b+1,b+3,b+2] if h>0 else [b,b+2,b+1,b+1,b+2,b+3]
                m.add(P,N,U,leaf,C,I)
    if sp.get('fruit') and lod==0:
        for i in range(sp['fruit']):
            a=i*2.1+.6; o=np.array([math.cos(a),0,math.sin(a)]); m.tube([top+o*g*.5,top+o*.7+[0,.05,0],top+o*1.05-[0,.55,0]],[.03,.09,.05],5,LA['bark_pine'],.4,ao=.75,flex=(.1,.4),phase=.3)
    return m
# ---- the rest -----------------------------------------------------------------------
def column(sp,seed,lod):
    """A cypress: overlapping sprays on a slender spindle round a dark core."""
    r=np.random.default_rng(seed); m=Mesh(); H=sp['h']; R=sp['r']; prof=lambda f: R*np.clip(f/.10,0,1)**.5*(1-np.clip((f-.25)/.75,0,1)**1.7)**.9; y0=sp['trunk']
    m.tube([[0,0,0],[0,y0+.4,0]],[.17,.13],7 if lod==0 else 4,LA['bark_olive'],1.0,ao=.7); F=np.linspace(0,1,7 if lod==0 else 5)
    m.tube([[0,y0+(H-y0)*f*.97,0] for f in F],[max(prof(f)*.74,.01) for f in F],8 if lod==0 else 6,LA['hedge'],1.6,ao=.30,flex=(0,.35),phase=.2)
    n=sp['cards'] if lod==0 else sp['cards']//4; S=sp['card']*(1 if lod==0 else 1.75); c=np.array([0,H*.4,0])
    for i in range(n):
        f=((i+.5)/n)**.92; a=i*2.399963; o=np.array([math.cos(a),0,math.sin(a)]); y=y0+(H-y0)*f*.97; q=prof(f); s=S*(.75+.4*r.random())*(1-.35*f); d=nz(o*(.30+.10*r.random())*(1-f*.6)+[0,1,0]+r.normal(0,.09,3)); b=np.array([0,y-s*.45,0])+o*max(q-s*.12,.02)
        lump=.72+.28*math.sin(a*3+y*2.2); m.card(b,d,np.cross(o,[0,1,0])+r.normal(0,.25,3),s*.8,s,LA[sp['leaf']],centre=np.array([0,y-.6,0]),round_=.82,ao=(.55*lump,lump),flex=(.1+.4*f,.2+.6*f),phase=(i*.13)%1,seg=1)
    return m
def hedge(sp,seed,lod):
    """Two metres of clipped hedge along x; plants.gd puts them end to end."""
    r=np.random.default_rng(seed); m=Mesh(); L,H,D=sp['long']/2,sp['h'],sp['deep']/2; t=1.1; la=LA['hedge']; box=sp.get('box',0)
    def block(x,z,y0,y1,shade):
        # (UV.x -1 in the layer 'blade': the shader paints it as pale stone)
        for n,u,w,c in(((0,0,1),(1,0,0),x,(0,0,z)),((0,0,-1),(-1,0,0),x,(0,0,-z)),((1,0,0),(0,0,-1),z,(x,0,0)),((-1,0,0),(0,0,1),z,(-x,0,0))):
            n,u,c=map(lambda q:np.array(q,float),(n,u,c)); m.add([c+u*w*a+np.array([0,b,0]) for b in(y0,y1) for a in(-1,1)],[n]*4,[(-1.,y) for y in(y0,y0,y1,y1)],LA['blade'],[(shade*(.6+.4*b),.1,0,0) for b in(0,0,1,1)],[0,2,1,1,2,3])
        m.add([(-x,y1,z),(x,y1,z),(-x,y1,-z),(x,y1,-z)],[(0,1,0)]*4,[(-1.,y1)]*4,LA['blade'],[(shade,.1,0,0)]*4,[0,2,1,1,2,3])
    if box: block(L,D,-.3,box-.07,.9); block(L+.03,D+.03,box-.07,box,1.0); L-=.09; D-=.07
    for n,u,w,h,c in(((0,0,1),(1,0,0),L,H,(0,0,D)),((0,0,-1),(-1,0,0),L,H,(0,0,-D)),((1,0,0),(0,0,-1),D,H,(L,0,0)),((-1,0,0),(0,0,1),D,H,(-L,0,0))):
        n,u,c=map(lambda x:np.array(x,float),(n,u,c)); P=[c+u*w*a+np.array([0,box+(H-box)*b,0]) for b in(0,1) for a in(-1,1)]; m.add(P,[nz(n+[0,.25*b,0]) for b in(0,0,1,1)],[((a*w)/t,-H*b/t) for b in(0,1) for a in(-1,1)],la,[(.30+.35*b,.1,0,0) for b in(0,0,1,1)],[0,2,1,1,2,3])
    m.add([(-L,H,D),(L,H,D),(-L,H,-D),(L,H,-D)],[(0,1,.2),(0,1,.2),(0,1,-.2),(0,1,-.2)],[(-L/t,D/t),(L/t,D/t),(-L/t,-D/t),(L/t,-D/t)],la,[(.62,.1,0,0)]*4,[0,2,1,1,2,3])
    if True:
        for i in range(sp['cards'] if lod==0 else sp['cards']//5):
            top=r.random()<.45; x=r.uniform(-L,L); s=(.34+.2*r.random())*(1 if lod==0 else 1.7)
            if top: p=np.array([x,H-.05,r.uniform(-D,D)]); d=nz(np.array([r.normal(0,.5),1,r.normal(0,.5)])); n=np.array([0,1.,0])
            else: z=1 if r.random()<.5 else -1; p=np.array([x,r.uniform(box+.1,H-.05),z*(D-.04)]); n=np.array([0,0,float(z)]); d=nz(n+[r.normal(0,.6),r.normal(.2,.6),0])
            m.card(p-d*s*.45,d,np.cross(d,r.normal(0,1,3)),s,s,LA[sp['leaf']],centre=p-n,round_=.8,ao=(.6,.75+.25*p[1]/H),flex=(.05,.25),phase=r.random(),seg=1)
    return m
def rosette(sp,seed,lod):
    """An agave: stiff blades, folded along the middle, the inner ones upright."""
    r=np.random.default_rng(seed); m=Mesh(); n=sp['blades'] if lod==0 else sp['blades']//2
    for i in range(n):
        f=(i+.5)/n; a=i*2.399963; o=np.array([math.cos(a),0,math.sin(a)]); el=1.45-1.25*f+r.normal(0,.05); L=sp['long']*(.62+.38*math.sin(min(f*2.2,1.57)))*(.9+.2*r.random()); w=L*.115*(1.0 if lod==0 else 1.3); seg=4 if lod==0 else 2; d=o*math.cos(el)+np.array([0,math.sin(el),0]); p=np.array([0,.06,0])+o*.05; sd=np.cross([0,1,0],o); pts=[p.copy()]; ds=[d.copy()]
        for z in range(seg): d=nz(d+np.array([0,-.10*(4/seg)*math.cos(el),0])+o*.02); p=p+d*L/seg; pts.append(p.copy()); ds.append(d.copy())
        for h in(-1,1):
            P=[];N=[];U=[];C=[]
            for z in range(seg+1):
                v=z/seg; ww=w*(.75+.9*v-1.65*v*v*v)*(1 if z<seg else 0)+.002; nn=nz(np.cross(ds[z],sd)); q=nz(sd*h+nn*.55)
                for uu in(0,1): P.append(pts[z]+q*ww*uu); U.append((.5+h*.5*uu,1-v)); N.append(nz(nn-sd*h*.45)); C.append(((.30+.70*v)*(1-.25*(1-f)),0,0,0))
            I=[]
            for z in range(seg): b=2*z; I+=[b,b+1,b+2,b+1,b+3,b+2] if h>0 else [b,b+2,b+1,b+1,b+2,b+3]
            m.add(P,N,U,LA['blade'],C,I)
    return m
def patch(sp,seed,lod):
    """A square of standing cards (grass, flowers): sp.size m wide, sp.cards of them, the picture's part sp.uv."""
    r=np.random.default_rng(seed); m=Mesh(); S=sp['size']/2; n=sp['cards'] if lod==0 else max(3,sp['cards']//3); g=1 if lod==0 else 1.5
    for i in range(n):
        a=i*2.399+r.normal(0,.3); q=math.sqrt((i+.5)/n)*S*.92; b2=r.random()*3.14; x=np.array([math.cos(b2),0,math.sin(b2)]); t=np.array([r.normal(0,.18),1,r.normal(0,.18)]); h=sp['h']*(.8+.4*r.random()); w=sp['w']*g*(.85+.3*r.random())
        m.card([math.cos(a)*q,-.03,math.sin(a)*q],t,x,w,h,LA[sp['leaf']],uv=sp['uv'],centre=np.array([0,-3.,0]),round_=.94,ao=(.45,1),flex=(0,1),phase=r.random(),bend=.18,seg=1)
    if sp.get('lie'): # leaves lying flat between them, so that the bed looks closed from above
        for i in range(sp['lie']): a=r.random()*6.28; q=S*math.sqrt(r.random())*.85; w=sp['w']*.9; o=np.array([math.cos(a),0,math.sin(a)]); m.card(np.array([math.cos(a*3)*q,.10+.08*r.random(),math.sin(a*3)*q])-o*w*.5,o+[0,.22,0],np.cross(o,[0,1,0]),w,w,LA[sp['under']],centre=np.array([0,-2.,0]),round_=.9,ao=(.6,.8),flex=(.1,.2),phase=r.random())
    return m

# How each species grows. kind: tree | palm | column | hedge | rosette | patch; n: variants. Lengths in metres.
# place (for plants.gd and the bake of positions): r = its crown's radius, clear = height under the crown.
SPECIES={
 'date_palm':   dict(kind='palm',n=2,trunk=7.2,girth=.36,fronds=74,long=3.9,leaf='frond_date',bark='bark_palm',fat=.42,el0=1.40,el1=.62,elp=.8,droop=.23,wide=.24,fruit=5,lean=.012),
 'palm_slim':   dict(kind='palm',n=2,trunk=10.5,girth=.19,fronds=40,long=2.9,leaf='frond_date',bark='bark_palm',fat=.25,el0=1.35,el1=.35,droop=.30,wide=.25,lean=.05),
 'fan_palm':    dict(kind='palm',n=2,trunk=11.5,girth=.21,fronds=38,long=1.25,leaf='fan',bark='bark_palm',fat=.35,el0=1.40,el1=.80,elp=.9,stem=1.15,skirt=16,lean=.035),
 'dwarf_palm':  dict(kind='palm',n=1,trunk=.7,girth=.13,fronds=26,long=.75,leaf='fan',bark='bark_palm',fat=.2,el0=1.5,el1=.25,stem=.8,lean=.1),
 'umbrella_pine':dict(kind='tree',n=2,form='umbrella',h=11.5,trunk=7.0,low=7.4,r=5.2,girth=.30,tips=165,gap=.62,limbs=7,limb_r=.62,limb_to=.42,limb_curve=.6,inner=.74,card=1.0,per=6,leaf='pine',bark='bark_pine',bark_tile=1.5,lean=.05,crook=.04,sag=-.05,up=.55,round=.66,skip=3),
 'pine':        dict(kind='tree',n=2,h=12.5,trunk=5.2,low=4.4,r=3.7,girth=.26,tips=150,gap=.62,limbs=9,limb_r=.6,limb_to=.4,inner=.5,card=1.05,per=6,leaf='pine',bark='bark_pine',bark_tile=1.5,lean=.09,crook=.06,up=.3,round=.62,skip=3),
 'plane':       dict(kind='tree',n=2,h=13.0,trunk=4.0,low=3.8,r=4.9,girth=.33,tips=150,gap=.85,limbs=6,limb_r=.52,limb_to=.4,limb_curve=.55,inner=.55,card=1.4,per=5,leaf='plane',bark='bark_plane',bark_tile=1.5,crook=.03,up=.2,round=.72,skip=3),
 'evergreen':   dict(kind='tree',n=2,h=8.6,trunk=2.7,low=2.4,r=3.5,girth=.24,tips=130,gap=.62,limbs=6,limb_r=.5,limb_to=.42,inner=.6,card=1.05,per=6,leaf='dark',bark='bark_olive',up=.2,round=.76,skip=3),
 'feather':     dict(kind='tree',n=1,h=9.0,trunk=3.0,low=3.2,r=4.2,girth=.22,tips=95,gap=.8,limbs=6,limb_r=.6,limb_to=.45,inner=.5,card=1.5,per=5,leaf='feather',bark='bark_olive',up=.1,round=.66,skip=3),
 'olive':       dict(kind='tree',n=2,h=5.0,trunk=1.35,low=1.5,r=2.4,girth=.25,tips=95,gap=.5,limbs=5,limb_r=.55,limb_to=.45,inner=.5,card=.92,per=6,leaf='olive',bark='bark_olive',crook=.18,lean=.12,up=.25,round=.68,skip=3),
 'cypress':     dict(kind='column',n=2,h=10.0,trunk=.7,r=.85,cards=420,card=1.0,leaf='cypress'),
 'oleander':    dict(kind='tree',n=2,h=2.5,trunk=.25,low=.35,r=1.25,girth=.07,tips=46,gap=.42,limbs=8,limb_r=.5,limb_to=.5,inner=.45,card=.82,per=5,leaf='oleander',bark='bark_olive',up=.4,round=.7,skip=2,clear=.35),
 'bougainvillea':dict(kind='tree',n=1,h=2.2,trunk=.2,low=.25,r=1.5,girth=.06,tips=46,gap=.45,limbs=8,limb_r=.5,limb_to=.5,inner=.5,card=.80,per=4,leaf='light',flower='bougain',flowers=1.0,bark='bark_olive',up=.2,round=.75,skip=2,clear=.3),
 'scrub':       dict(kind='tree',n=2,h=1.7,trunk=.12,low=.1,r=1.25,girth=.05,tips=36,gap=.42,limbs=7,limb_r=.55,limb_to=.4,inner=.5,card=.78,per=5,leaf='scrub',bark='bark_olive',up=.3,round=.72,skip=2,clear=.2),
 'bush':        dict(kind='tree',n=1,h=1.9,trunk=.15,low=.12,r=1.15,girth=.05,tips=38,gap=.42,limbs=7,limb_r=.55,limb_to=.4,inner=.55,card=.76,per=5,leaf='dark',bark='bark_olive',up=.25,round=.78,skip=2,clear=.2),
 'hedge':       dict(kind='hedge',n=1,long=2.0,h=1.05,deep=.75,cards=120,leaf='dark'),
 'planter':     dict(kind='hedge',n=1,long=2.4,h=1.25,deep=.80,box=.62,cards=110,leaf='dark'),
 'agave':       dict(kind='rosette',n=1,blades=30,long=1.15),
 'flowers_orange':dict(kind='patch',n=1,size=1.3,cards=15,h=.42,w=.62,leaf='flowers',uv=(.01,.03,.49,.485),lie=5,under='light'),
 'flowers_pink':dict(kind='patch',n=1,size=1.3,cards=15,h=.42,w=.62,leaf='flowers',uv=(.51,.03,.99,.485),lie=5,under='light'),
 'flowers_red': dict(kind='patch',n=1,size=1.3,cards=15,h=.42,w=.62,leaf='flowers',uv=(.01,.53,.49,.985),lie=5,under='light'),
 'flowers_white':dict(kind='patch',n=1,size=1.3,cards=15,h=.42,w=.62,leaf='flowers',uv=(.51,.53,.99,.985),lie=5,under='light'),
 'lawn':        dict(kind='patch',n=1,size=.8,cards=9,h=.17,w=.36,leaf='grass',uv=(.02,.02,.5,.49)),
 'wild_grass':  dict(kind='patch',n=1,size=1.6,cards=12,h=.52,w=1.0,leaf='grass',uv=(0,.53,1,.995)),
}
KIND={'tree':tree,'palm':palm,'column':column,'hedge':hedge,'rosette':rosette,'patch':patch}
if __name__=='__main__':
    out=sys.argv[1] if len(sys.argv)>1 else '/tmp/plants_mesh'; only=sys.argv[2:]; os.makedirs(out,exist_ok=True); info={}
    if only and os.path.exists(out+'/meshes.json'): info=json.load(open(out+'/meshes.json'))
    for k,sp in SPECIES.items():
        if only and k not in only: continue
        info[k]=[]
        for v in range(sp['n']):
            q=dict(sp)
            if v and 'h' in q and q['kind']=='tree': s=1.0-.14*v; q.update(trunk=q['trunk']*(1-.2*v)) # the second one a little lower and broader
            if v and q['kind']=='palm': q.update(trunk=q['trunk']*.72,el1=q['el1']+.12)
            e=[]
            for lod in(0,1): m=KIND[q['kind']](q,sum(map(ord,k))+v*17,lod); m.save(f'{out}/{k}_{v}_{lod}.bin'); e.append(m.tris()); P=np.array(m.P)
            info[k].append({'tris':e,'h':round(float(P[:,1].max()),2),'r':round(float(np.percentile(np.hypot(P[:,0],P[:,2]),97)),2)})
        info[k][0]['kind']=sp['kind']; print(k,info[k],flush=True)
    json.dump(info,open(out+'/meshes.json','w'),indent=1)
