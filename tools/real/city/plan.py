"""Plans a real place's ordinary buildings -> data/sites/<id>/city.bin (numbers) and city.json (its index).
   python3 tools/real/city/plan.py data/sites/<id> [picture.png]
From buildings.json, road.json, ground.bin, city_rules.json (this place) and ../city_kinds.json (every place). Per building:
kind, storeys, clean outline, its walls as runs of whole bays (which have balconies, shops, or stand against a neighbour),
upper volumes (set-back top floors), roof surfaces and the things on the roof. Heights are relative: the ground under each
building is looked up when the world is built (world/real/city.gd), so a better ground.bin needs no new plan.
The bin is float32 tables, row lengths in city.json "tables"; columns: see COLS here, city_plan.gd reads them."""
import json,sys,math,random,os,zlib,numpy as np
from shapely.geometry import Polygon,LineString,Point,MultiPolygon
from shapely.ops import unary_union
from shapely.strtree import STRtree
from shapely import constrained_delaunay_triangles,affinity
D=sys.argv[1].rstrip('/'); RULES=json.load(open(f'{D}/city_rules.json')); K=json.load(open(os.path.join(D,'..','city_kinds.json')))
STY=list(K['styles']); KIN=K['kinds']; LAY=K['layers']; SI={s:i for i,s in enumerate(STY)}
B0=json.load(open(f'{D}/buildings.json'))['buildings']; ROAD=json.load(open(f'{D}/road.json'))
G=json.load(open(f'{D}/ground.json')); H=np.fromfile(f'{D}/ground.bin','<f4').reshape(int(G['nz']),int(G['nx']))
P=np.array(ROAD['points'],float); RL=LineString([tuple(p[:2]) for p in P]+[tuple(P[0][:2])]); S0=ROAD.get('src_s',[0,[0]])
SEG=np.r_[0,np.cumsum(np.hypot(*(np.roll(P[:,:2],-1,0)-P[:,:2]).T))]
def ground(x,z):
    fx=min(max((x-G['x0'])/G['step'],0),G['nx']-1.001);fz=min(max((z-G['z0'])/G['step'],0),G['nz']-1.001);i,k=int(fx),int(fz);fx-=i;fz-=k
    return float((H[k,i]*(1-fx)+H[k,i+1]*fx)*(1-fz)+(H[k+1,i]*(1-fx)+H[k+1,i+1]*fx)*fz)
def srgb(h): return [((int(h[i:i+2],16)/255+.055)/1.055)**2.4 if int(h[i:i+2],16)>10 else int(h[i:i+2],16)/255/12.92 for i in(0,2,4)]
def roads():
    """Middle lines of the streets, when the raw map is there (shops stand on streets)."""
    try: F=json.load(open(f'/home/user/geo/{os.path.basename(D)}/segment.geojson'))['features']
    except OSError: return None
    o=ROAD['origin'];L=[]
    for f in F:
        c=f['properties'].get('class')
        if f['geometry']['type']!='LineString' or c in(None,'steps','footway','path','track','motorway') or f['properties'].get('subtype')!='road': continue
        L.append(LineString([((a-o['lon'])*o['kx'],-(b-o['lat'])*o['ky']) for a,b,*_ in f['geometry']['coordinates']]))
    return STRtree(L) if L else None
STREETS=roads()

# ---------------------------------------------------------------- outlines
def big(p):
    if p.is_empty: return None
    if p.geom_type!='Polygon':
        q=[g for g in getattr(p,'geoms',[]) if g.geom_type=='Polygon']
        if not q: return None
        p=max(q,key=lambda g:g.area)
    return p
def clean(p,tol=.3):
    q=big(p.buffer(0).buffer(-.45,join_style=2).buffer(.9,join_style=2).buffer(-.45,join_style=2))
    if q is None or q.area<p.area*.6: q=big(p.buffer(0))
    return big(q.simplify(tol)) if q is not None else None
def cw(c):
    """Ring clockwise in (x, z): along an edge the outside is to the left, and u runs to the right seen from outside."""
    c=[tuple(q[:2]) for q in c]
    if c[0]==c[-1]: c=c[:-1]
    a=sum(c[i][0]*c[(i+1)%len(c)][1]-c[(i+1)%len(c)][0]*c[i][1] for i in range(len(c)))
    return c[::-1] if a>0 else c
def tris(p):
    o=[]
    for t in constrained_delaunay_triangles(p).geoms:
        c=list(t.exterior.coords)[:3]; a=(c[1][0]-c[0][0])*(c[2][1]-c[0][1])-(c[2][0]-c[0][0])*(c[1][1]-c[0][1])
        if abs(a)>1e-4: o.append(c if a<0 else c[::-1])
    return o
def mitre(c,d):
    """The clockwise ring moved inwards by d (outwards when negative), corner by corner; None when it folds over."""
    n=len(c);out=[]
    for i in range(n):
        a,b,e=c[i-1],c[i],c[(i+1)%n]; u=np.subtract(b,a);v=np.subtract(e,b);u=u/(np.hypot(*u)+1e-9);v=v/(np.hypot(*v)+1e-9)
        n1=np.array([u[1],-u[0]]);n2=np.array([v[1],-v[0]]); m=n1+n2; k=m@n1
        if k<.25: m=m/(np.hypot(*m)+1e-9);k=.5
        out.append(tuple(np.array(b)+m*d/k))
    for i in range(n):
        if (out[(i+1)%n][0]-out[i][0])*(c[(i+1)%n][0]-c[i][0])+(out[(i+1)%n][1]-out[i][1])*(c[(i+1)%n][1]-c[i][1])<-1e-6: return None
    return out
def slopes(poly,slope,hmax,h0=0.,v0=0.):
    """Roof planes rising inwards from every edge (a stepped straight skeleton): vertices (x, z, h, u, v), and what is left flat."""
    T=[];todo=[(poly,h0,v0)];caps=[];k=math.sqrt(1+slope*slope);n=0
    while todo and n<60:
        p,h,v=todo.pop();n+=1
        c=cw(p.exterior.coords)
        if len(c)<3: continue
        lim=max(0,(hmax-h)/slope); lo,hi=0.,min(lim,math.sqrt(p.area))
        def ok(d):
            m=mitre(c,d); return m is not None and Polygon(m).is_valid and Polygon(m).area<p.area
        if hi>.02 and not ok(hi):
            for _ in range(16):
                mid=(lo+hi)/2
                if ok(mid): lo=mid
                else: hi=mid
        else: lo=hi
        d=lo
        m=mitre(c,d) if d>.01 else c
        if m is None: caps.append((p,h));continue
        if d>.01:
            for i in range(len(c)):
                a,b=c[i],c[(i+1)%len(c)];A,E=m[i],m[(i+1)%len(c)];e=np.subtract(b,a);l=np.hypot(*e)
                if l<1e-3: continue
                e=e/l;U=lambda q:float((q[0]-a[0])*e[0]+(q[1]-a[1])*e[1])
                q=[(*a,h,0.,v),(*b,h,l,v),(*E,h+d*slope,U(E),v+d*k),(*A,h+d*slope,U(A),v+d*k)]
                T+=[q[0],q[3],q[2]] if math.dist(A,E)>.02 else [q[0],q[2],q[1]]
                if math.dist(A,E)>.02: T+=[q[0],q[2],q[1]]
        h+=d*slope;v+=d*k; r=Polygon(m).buffer(0)
        if h>=hmax-.02: caps.append((r,h));continue
        r=r.buffer(-.02,join_style=2).simplify(.03)
        for g in ([r] if r.geom_type=='Polygon' else r.geoms):
            if g.area>.4: todo.append((g,h+.02*slope,v+.02))
    for p,h,v in todo: caps.append((p,h))
    return T,caps
def flat(T,p,h):
    for t in tris(p):
        for q in t: T.append((q[0],q[1],h,q[0],q[1]))

# ---------------------------------------------------------------- which building is what
class Rec: pass
def pick(rng,w): 
    w=[(k,v) for k,v in w if v>0]; t=rng.random()*sum(v for _,v in w)
    for k,v in w:
        t-=v
        if t<=0: return k
    return w[-1][0]
def ml(b): return isinstance(b.get('h'),float) and abs(b['h']-round(b['h'],1))>1e-6        # guessed from the air, not measured: about half of the truth
def fits(k,A,n): f=KIN[k]['fits']; return f['area'][0]<=A<=f['area'][1] and f['floors'][0]<=n<=f['floors'][1]
def decide(b,poly,rng):
    A=poly.area; c=poly.representative_point(); z=next(z for z in RULES['zones'] if Polygon(z['poly']).contains(c)); o=b['set']; nm=b.get('name','')
    f=b.get('floors',0); h=b.get('h',0.); lo,hi=z['floors']; est=0
    if f: est=f+(z['plus'] if 3<=f<=8 else 0)
    if h: est=max(est,round(h/3.15) if not ml(b) else round(h*1.45/3.15))
    if not est:
        est=rng.randint(lo,hi)
        if A<70: est=min(est,rng.randint(1,2))
        elif A<150: est=min(est,max(2,lo-1))
        elif A<260 and z['name']=='hill': est=rng.randint(2,lo+1)
        if b.get('class') in('house','villa','detached'): est=min(est,3)
    elif not f and ml(b): est=max(est,min(lo,2 if A<140 else 3 if A<260 else lo))
    if b.get('class') in('garage','shed','kiosk','toilets','service','greenhouse','terrace'): est=1
    n=int(o.get('floors',est)); kind=o.get('kind')
    if not kind: kind=next((v for k,v in RULES['names'].items() if k in nm),None)
    if not kind and b['id'][:8] in RULES['modern_ids']: kind='modern'
    if not kind and b.get('class') in('school','public','civic','government','college','library','hospital','office','train_station','church','chapel','cathedral'): kind='civic'
    if not kind and n>=15: kind='tower'
    if not kind and (n<=2 and A>420 or b.get('class') in('retail','industrial','commercial') and n<=2): kind='low'
    if not kind and nm.startswith('Villa') and n<=4 and A<420: kind=pick(rng,[('villa',3),('belle_town',2)])
    if not kind and nm.startswith('Villa') and n<=7: kind=pick(rng,[('belle_town',4),('belle_grand',1 if A>380 else 0),('riviera',1)])
    if not kind and nm.startswith(('Palais','Winter','Riviera Palace')) and n<=9 and A>380: kind=pick(rng,[('belle_grand',3),('riviera',1)])
    if not kind:
        m=[(k,v) for k,v in z['mix'].items() if fits(k,A,n)] or [(k,1) for k in('belle_town','villa','riviera','low','tower') if fits(k,A,n)] or [('low' if n<=2 else 'belle_town' if n<8 else 'riviera',1)]
        kind=pick(rng,m)
    return kind,n,z

# ---------------------------------------------------------------- walls
def runs_of(c,poly,tree,polys,me,kd,rng,n,tier,free=False):
    """The ring's edges, cut where a neighbour begins or ends, gathered into runs (edges that bend by less than 24 degrees)."""
    E=[]
    m=len(c)
    for i in range(m):
        a,b=np.array(c[i]),np.array(c[(i+1)%m]); l=np.hypot(*(b-a))
        if l<.05: continue
        d=(b-a)/l; o=np.array([-d[1],d[0]])
        if free: E.append([a,b,0]);continue
        ts=[(k+.5)/max(1,int(l/1.2)) for k in range(max(1,int(l/1.2)))]; cov=[]
        for t in ts:
            q=a+(b-a)*t+o*.9; pt=Point(q); cov.append(any(j!=me and polys[j].contains(pt) for j in tree.query(pt)))
        if l<7 or len(set(cov))==1: E.append([a,b,int(sum(cov)>=len(cov)*.55)]);continue
        k0=0
        cuts=[k for k in range(1,len(cov)) if cov[k]!=cov[k-1]]
        lens=[]; pr=0
        for k in cuts+[len(cov)]: lens.append((pr,k,cov[pr])); pr=k
        S=[]                                                     # pieces under 3 m join the one before
        for s in lens:
            if S and (s[1]-s[0])*l/len(cov)<3: S[-1]=(S[-1][0],s[1],S[-1][2])
            elif S and S[-1][2]==s[2]: S[-1]=(S[-1][0],s[1],s[2])
            else: S.append(s)
        for s in S: E.append([a+(b-a)*s[0]/len(cov),a+(b-a)*s[1]/len(cov),int(s[2])])
    if len(E)<3: return None
    ang=lambda e: math.atan2(e[1][1]-e[0][1],e[1][0]-e[0][0])
    def joint(i):                                                # does edge i go on from edge i-1?
        t=ang(E[i])-ang(E[i-1]);t=math.atan2(math.sin(t),math.cos(t)); return E[i][2]==E[i-1][2] and abs(t)<math.radians(24)
    s0=next((i for i in range(len(E)) if not joint(i)),0); E=E[s0:]+E[:s0]; R=[]
    for i,e in enumerate(E):
        if i and joint(i): R[-1][1]+=1
        else: R.append([i,1])
    return E,R
def dist_street(q,o):
    if STREETS is None: return 8.
    p=Point(q[0]+o[0]*4,q[1]+o[1]*4); j=STREETS.nearest(p); return STREETS.geometries[j].distance(p)
COLS={'b':29,'v':14,'p':2,'r':12,'t':5,'i':8}
T={k:[] for k in COLS}; IDS=[]; INFO=[]
GF={'none':0,'shop':1,'home':2,'garage':3,'arcade':4,'cafe':5,'plain':6}
def volume(rec,c,E,R,f0,f1,style,side,pats,roofT,roofk,cornice,flags,kd,rng,blank=None):
    pt0=len(T['p']); r0=len(T['r'])
    for e in E: T['p'].append([e[0][0],e[0][1]])
    lens=[sum(float(np.hypot(*(E[k][1]-E[k][0]))) for k in range(s,s+q)) for s,q in R]
    lmax=max(lens); nf=f1-f0
    for (s,q),L in zip(R,lens):
        a,b=E[s][0],E[s+q-1][1]; mid=(a+b)/2; d=(b-a)/(np.hypot(*(b-a))+1e-6); o=(-d[1],d[0]); party=E[s][2]
        near=dist_street(mid,o) if rec.tier<3 else 30; road=RL.distance(Point(mid[0]+o[0]*3,mid[1]+o[1]*3))-6.5
        mg=min(kd['margin'],L*.2); nb=max(0,int((L-2*mg)/kd['bay']+.42)); sun=o[1]*.8+(.35 if o[0]>0 else 0)       # south and east: the sea, the light
        toroad=road<45 and RL.distance(Point(mid[0]+o[0]*3,mid[1]+o[1]*3))<RL.distance(Point(*mid))
        good=toroad and road<32 and L>5.5 or L>max(6,lmax*.45) and (toroad or near<13 or sun>.1 or L>lmax*.85)
        st=style if (good or kd is KIN['belle_town'] or kd is KIN['villa'] or kd is KIN['belle_grand'] or kd is KIN['low']) else side
        if party: st=blank or ('party' if kd in(KIN['belle_town'],KIN['belle_grand'],KIN['villa'],KIN['low']) else 'party_clean'); nb=0
        elif L<2.1 or nb==0: nb=0; st2=st
        pat=0
        if not party and nb and good:
            pat=int(pick(rng,[(k,v) for k,v in pats.items()]))
            if pat in(2,3,5) and nb<3: pat=1 if nb==1 else 0
        bw=(L-2*mg)/nb if nb else L
        if nb and bw>kd['bay']*1.22: mg+=(bw-kd['bay']*1.22)*nb/2; bw=kd['bay']*1.22
        gf=GF['none']
        if f0==0 and not party and nb:
            sh=rec.o.get('gf'); st_front=toroad or near<14
            if kd is KIN['villa']: gf=GF['plain']
            elif st_front and sh: gf=GF[sh]
            elif st_front and L>5 and rng.random()<rec.zone['street']*(1. if kd is not KIN['civic'] else .3): gf=GF[pick(rng,[('shop',6),('cafe',2),('arcade',1 if kd is KIN['riviera'] and L>18 else 0),('garage',.7 if nb<6 else 0)])]
            elif rng.random()<.2 and near<20: gf=GF['garage']
            else: gf=GF['home']
        T['r'].append([s,q,L,nb,bw,mg if nb else 0,SI[st],pat,gf,(1 if toroad else 0)|(2 if party else 0)|(4 if near<14 else 0),max(road,0),0])
    t0=len(T['t']); T['t'].extend(roofT)
    T['v'].append([f0,f1,pt0,len(E),r0,len(R),t0,len(roofT),LAY.index(roofk) if roofk in LAY else 9,flags,cornice,SI[style],rec.eave if flags&2 else 0,0])
def roof_items(rec,poly,h,n,kd,rng,idx,pool=False):
    """What stands on a flat roof: [type, building, x, z, h above the walls' top, yaw, size x, size z] (types: city_kit.gd)."""
    A=poly.area
    if rec.tier>2 or A<30: return
    c=np.array(poly.minimum_rotated_rectangle.exterior.coords)[:4]; e=c[1]-c[0]; e2=c[2]-c[1]
    if np.hypot(*e2)>np.hypot(*e): e=e2
    yaw=math.atan2(-e[1],e[0]); ux=np.array([math.cos(yaw),-math.sin(yaw)]);uz=np.array([math.sin(yaw),math.cos(yaw)])
    used=[]; inner=big(poly.buffer(-1.0)) or Polygon()
    def put(t,sx,sz,tries=24,dy=0.,gap=.5,yw=None,edge=False,far=2):
        if rec.tier>far or inner.is_empty: return False
        x0,z0,x1,z1=inner.bounds
        for _ in range(tries):
            q=(rng.uniform(x0,x1),rng.uniform(z0,z1))
            if edge: q=inner.exterior.interpolate(rng.random()*inner.exterior.length).coords[0]
            box=Polygon([tuple(np.array(q)+ux*sx/2*a+uz*sz/2*b_) for a,b_ in((1,1),(1,-1),(-1,-1),(-1,1))])
            if poly.buffer(-.35).contains(box) and not any(box.buffer(gap).intersects(u) for u in used):
                used.append(box);T['i'].append([t,idx,q[0],q[1],h+dy,yaw if yw is None else yw,sx,sz]);return True
        return False
    big_=A>160 and n>=4
    mats=[]                                                      # parts of the roof with another floor: a wooden deck, planting, tiles
    if A>140 and rec.tier<2 or A>500:
        for _ in range(rng.randint(1,2+min(4,int(A/350)))):
            k0=len(used)
            if put(13,rng.uniform(4,min(12,3+A/60)),rng.uniform(3,min(8,3+A/110)),20,gap=.3,dy=0.): mats.append(used[-1])
            del used[k0:]
    if pool or (kd in(KIN['riviera'],KIN['tower'],KIN['modern']) and A>330 and rng.random()<.16):
        s=min(1.,math.sqrt(A)/26)
        if put(7,rng.uniform(9,13)*s,rng.uniform(4,5.5)*s,60,gap=1.6):
            for _ in range(rng.randint(4,8)+int(A/300)): put(5,2.8,2.8,16,gap=.6,far=1)
            for _ in range(rng.randint(6,12)+int(A/150)): put(12,2.0,.75,16,gap=.3,far=1)
            for _ in range(int(A/120)): put(6,rng.uniform(1.6,2.8),.8,14,gap=.1,edge=True,far=1)
    if n>=4 and A>70:
        put(1,rng.uniform(2.6,3.6),rng.uniform(3.2,5.5),40)
        if A>600: put(1,rng.uniform(3,5),rng.uniform(4,7),40)
    if big_ and rng.random()<.55: put(11,rng.uniform(1.6,2.6),rng.uniform(1.4,2.2),20)
    if rng.random()<.22 and A>90:
        for _ in range(rng.randint(3,min(10,3+int(A/70)))): put(4,2.1,1.1,16,gap=.25,yw=math.pi if False else None)
    for _ in range(min(14,int(A/65)+(1 if n>2 else 0))): put(0,rng.uniform(.9,1.3),rng.uniform(.45,.9),12)
    if n>=2 and rng.random()<.7: put(2,.5,.5,12,yw=rng.uniform(0,3))
    for _ in range(rng.randint(0,2 if A<400 else 4)): put(3,.7,.7,12,yw=rng.uniform(-.5,.5),far=1)
    if rng.random()<kd['plants']*2.2 and A>80:
        for _ in range(rng.randint(3,min(12,3+int(A/40)))): put(6,rng.uniform(1.2,2.6),.7,14,gap=.1,edge=True,far=1)
        if rng.random()<.5: put(8,rng.uniform(3,5),rng.uniform(2.6,3.4),20,far=1)
        put(5,2.6,2.6,16,far=1)
    if kd in(KIN['belle_town'],KIN['belle_grand']): 
        for _ in range(rng.randint(1,3)): put(9,rng.uniform(.6,1.2),.55,14)
def build():
    skip=RULES['skip']; L=[]
    for b in B0:
        if b.get('part') or b['id'][:8] in skip or b.get('class')=='roof': continue
        b['set']=next((v for k,v in RULES['set'].items() if b['id'].startswith(k)),{})
        if b.get('level',0)<0 and 'level' not in b['set']: continue
        p=Polygon(b['ring'],b.get('holes',[])).buffer(0); p=big(p)
        if p is None: continue
        c=p.representative_point()
        if ground(c.x,c.y)<RULES['sea'] and b['d']>60: continue      # piers, dykes and what stands on land this ground.bin has under water
        L.append((b,p))
    # an outline inside another one is the taller part of it (or a doubled one)
    tr=STRtree([p for _,p in L]); out=[]
    for i,(b,p) in enumerate(L):
        o=[j for j in tr.query(p) if j!=i and L[j][1].area>p.area and L[j][1].intersection(p).area>p.area*.6]
        if o and not b['set'] and not('h' in b or 'floors' in b): continue
        out.append((b,p,[b_ for b_ in o]))
    keep=[(b,p) for b,p,_ in out]
    half=float(P[:,4].mean())/2 if P.shape[1]>4 else 6.
    corr=RL.buffer(half+4.0); tun=tunnel()
    work=[]
    for b,p in keep:
        q=clean(p) if not p.interiors else big(p.simplify(.3))
        if q is None or q.area<10: continue
        if q.intersects(corr):
            inside=q.intersection(corr); over=big(q.intersection(tun)) if tun is not None else None
            rest=q.difference(corr)
            for k,g in enumerate(sorted([g for g in ([rest] if rest.geom_type=='Polygon' else rest.geoms) if g.area>60],key=lambda g:-g.area)):
                g=clean(g)
                if g is not None: work.append((b,g,k,0))
            if over is not None and over.area>60 and b['set'].get('tunnel'): work.append((b,clean(over),9,1))
        else: work.append((b,q,0,0))
    polys=[w[1] for w in work]; tree=STRtree(polys); r=RULES['reach']
    for me,(b,poly,part,on) in enumerate(work):
        rng=random.Random(zlib.crc32((b['id']+str(part)).encode())); rec=Rec(); rec.o=b['set']; d=max(0,poly.distance(RL)-half)
        rec.tier=0 if d<r[0] else 1 if d<r[1] else 2 if d<r[2] else 3
        kind,n,zone=decide(b,poly,rng); kd=KIN[kind]; rec.zone=zone
        if part==9: n=int(rec.o['tunnel'])
        if poly.interiors and poly.area<400: poly=Polygon(poly.exterior)
        c=cw(poly.exterior.coords); got=runs_of(c,poly,tree,polys,me,kd,rng,n,rec.tier)
        if got is None: continue
        E,R=got; idx=len(T['b'])
        style=rec.o.get('style') or rng.choice(kd['styles']); side=kd['side']
        if style=='glass_b' and rec.tier==0 and rng.random()<.5: style='glass_a'
        # where the front door is: the level the storeys are counted from
        s=rec.o.get('front_s'); best=None
        for (i0,q) in R:
            a,b_=E[i0][0],E[i0+q-1][1]
            if E[i0][2]: continue
            for t in(.5,.25,.75):
                m=a+(b_-a)*t
                if s is not None:
                    pt=RL.interpolate((s+S_OFF)%RL.length); w=math.dist(m,(pt.x,pt.y))
                else: w=min(RL.distance(Point(*m))*(1. if rec.tier==0 else 99),dist_street(m,(0,0))*1.6 if rec.tier<3 else 30+rng.random())-.02*float(np.hypot(*(b_-a)))
                if best is None or w<best[0]: best=(w,m)
        front=best[1] if best else np.array([poly.representative_point().x,poly.representative_point().y])
        col=srgb(rng.choice(kd['colors'])); col=srgb(rec.o['color']) if 'color' in rec.o else col; j=1+rng.uniform(-.06,.05); col=[min(.9,v*j*(1+rng.uniform(-.02,.02))) for v in col]; sh=srgb(rng.choice(kd['shutters']))
        sty=kd['storey']+rng.uniform(-.1,.12); gfh=kd['gf']+rng.uniform(-.25,.35)
        roof=rec.o.get('roof') or pick(rng,[(k,v) for k,v in kd['roofs'].items()])
        rect=poly.area/max(1.,poly.minimum_rotated_rectangle.area)
        if roof=='hip' and (poly.area>900 or n>7 or poly.interiors): roof='terrace'
        if roof=='mansard' and (n<4 or poly.area<250 or poly.interiors): roof='terrace'
        top_f=n; vols=[]; v0=len(T['v'])
        # set-back top floors
        sb=rec.o.get('setback',kd['setback']); pent=None
        if roof=='terrace' and n>=5 and poly.area>210 and rng.random()<sb and not poly.interiors and part!=9:
            q=big(poly.buffer(-rng.uniform(1.9,2.6),join_style=2))
            if q is not None:
                q=clean(q,.4)
                if q is not None and q.area>poly.area*.42: pent=q; top_f=n-(2 if n>=11 and rng.random()<.4 else 1)
        # canopy of the neighbours: a roof nobody sees needs nothing on it
        flat_layer='paving' if (pent is not None or rng.random()<.35) else 'gravel'
        parapet=0.; RT=[]; layer=flat_layer; cor=0; fl=0
        cors=list(K['cornices']); cor=cors.index(kd['cornice'])
        if roof=='hip':
            oh=.55 if kind!='villa' else .7; ro=mitre(c,-oh); rec.eave=oh
            base=Polygon(ro) if ro and Polygon(ro).is_valid else Polygon(c)
            RT,caps=slopes(base.simplify(.35) if rec.tier>1 else base,.38+rng.uniform(-.05,.06),3.6)
            for p_,h_ in caps: flat(RT,p_,h_)
            layer='tiles'; fl|=1|(2 if base.area>poly.area*1.01 else 0); RT=[(x,z,h,u,v) for x,z,h,u,v in RT]
        elif roof=='mansard':
            RT,caps=slopes(Polygon(c),2.3,2.9); layer='slate'; T2=[]
            for p_,h_ in caps: flat(T2,p_,h_)
            fl|=4
        else:
            flat(RT,poly.difference(pent) if pent is not None else poly,0.); parapet=(1.05 if kind not in('low','belle_town') else .7) if rec.tier<3 else 0.; fl|=8
        volume(rec,c,E,R,0,top_f,style,side,kd['patterns'],RT,layer,cor,fl,kd,rng)
        topp,toph=poly,0.
        if roof=='mansard':
            t0=len(T['t']); T['t'].extend(T2); T['v'].append([top_f,top_f,0,0,0,0,t0,len(T2),6,4,cor,SI[style],0,0]); topp=big(unary_union([p_ for p_,_ in caps])) if caps else None; toph=2.9
        if pent is not None:
            pc=cw(pent.exterior.coords); g2=runs_of(pc,pent,tree,polys,me,kd,rng,n,rec.tier,True)
            if g2:
                RT=[];flat(RT,pent,0.); st2=style if kind!='belle_grand' else 'stone_a'
                volume(rec,pc,g2[0],g2[1],top_f,n,st2,side,{'0':1},RT,'gravel',cors.index('slab'),8|16,kd,rng); topp=pent
                if rec.tier<2 and rng.random()<.5:                                   # its terrace: hedges, parasols
                    ringp=poly.buffer(-.7).difference(pent.buffer(.35)); m=int(poly.exterior.length/rng.uniform(5,11))
                    for _ in range(m):
                        q=poly.buffer(-.75,join_style=2); 
                        if q.is_empty or q.geom_type!='Polygon': break
                        s_=rng.random()*q.exterior.length; a_=q.exterior.interpolate(s_);b_=q.exterior.interpolate(s_+.3)
                        T['i'].append([6 if rng.random()<.8 else 5,idx,a_.x,a_.y,-(n-top_f)*sty,math.atan2(-(b_.y-a_.y),b_.x-a_.x),rng.uniform(1,2.4),.65])
        if roof!='hip' and topp is not None: roof_items(rec,topp,toph,n,kd,rng,idx,bool(rec.o.get('pool')))
        elif roof=='hip' and rec.tier<3:
            for _ in range(rng.randint(1,2)):
                q=poly.buffer(-1.4)
                if q.is_empty or q.geom_type!='Polygon': break
                a_=q.exterior.interpolate(rng.random()*q.exterior.length); T['i'].append([9,idx,a_.x,a_.y,.9,rng.uniform(0,3),.9,.55])
            if rng.random()<.5: a_=poly.representative_point(); T['i'].append([2,idx,a_.x,a_.y,1.4,rng.uniform(0,3),.5,.5])
        x0,z0,x1,z1=poly.bounds; rc=srgb(rng.choice(K['roof_colors']['tiles' if roof=='hip' else 'slate' if roof=='mansard' else layer]))
        base_y=0.
        if on: 
            ys=[P[np.argmin(np.hypot(P[:,0]-q[0],P[:,1]-q[1])),2] for q in c]; base_y=max(ys)+9.
        elif s is not None:                                      # its door is on the road, whatever the slope beside it does
            pt=RL.interpolate(s); on=2; base_y=P[np.argmin(np.hypot(P[:,0]-pt.x,P[:,1]-pt.y)),2]+.1
        bal=kd['balcony']; rail=rng.choice(bal['rail'])
        if style in('rivi_b',): rail=-2
        elif style in('rivi_a','tower_a','glass_a','glass_b') and rail>=0: rail=-1
        elif style=='rivi_c': rail=rng.choice([0,3,0])
        rc2=srgb(bal['col'])
        T['b'].append([(x0+x1)/2,(z0+z1)/2,front[0],front[1],gfh,sty,n,rec.tier,*col,rng.random(),*sh,on,base_y,v0,len(T['v'])-v0,parapet,*rc,d,rail,*rc2,bal['deep']])
        IDS.append(b['id']); INFO.append([kind,n,round(gfh+(n-1)*sty,1),roof,zone['name']])
def tunnel():
    s=RULES.get('tunnel_s',[1480,1840])
    pts=[RL.interpolate((s[0]+S_OFF+t)%RL.length) for t in np.arange(0,s[1]-s[0],6)]
    return LineString([(p.x,p.y) for p in pts]).buffer(6.5+3.6,cap_style=2)
S_OFF=0.
build()
def face_up():
    """Roof triangles in Godot's winding: seen from above."""
    a=np.array(T['t'],float).reshape(-1,3,5); u=a[:,2,:3]-a[:,0,:3]; w=a[:,1,:3]-a[:,0,:3]                     # (x, z, h)
    up=u[:,1]*w[:,0]-u[:,0]*w[:,1]; f=up<0; a[f]=a[f][:,[0,2,1]]; T['t']=a.reshape(-1,5)
face_up()
off=0; tabs={}; blob=b''
for k,w in COLS.items():
    a=np.array(T[k],'<f4').reshape(-1,w); tabs[k]=[off,len(a),w]; blob+=a.tobytes(); off+=a.size*4
open(f'{D}/city.bin','wb').write(blob)
json.dump({'note':'Made by tools/real/city/plan.py: tables of city.bin [byte offset, rows, columns]; info per building: kind, storeys, height of the walls above the front door, roof, zone','tables':tabs,'ids':IDS,'info':INFO},open(f'{D}/city.json','w'),separators=(',',':'))
import collections
print(len(IDS),'buildings',{k:v[1] for k,v in tabs.items()},len(blob)//1024,'KB'); print(collections.Counter(i[0] for i in INFO),collections.Counter(i[3] for i in INFO)); print('storeys',sorted(collections.Counter(i[1] for i in INFO).items()))
if len(sys.argv)>2:
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    from matplotlib.collections import PolyCollection
    fig,ax=plt.subplots(figsize=(15,15)); V=[];C=[]
    cm={k:plt.cm.tab10(i) for i,k in enumerate(KIN)}
    for i,b in enumerate(T['b']):
        v=T['v'][int(b[17])]; p=np.array(T['p'][v[2]:v[2]+v[3]]); V.append(p); C.append(cm[INFO[i][0]])
        if b[7]<2: ax.text(b[0],b[1],str(INFO[i][1]),fontsize=6,ha='center')
        for r_ in T['r'][v[4]:v[4]+v[5]]:
            q=np.vstack([p,p[:1]])[int(r_[0]):int(r_[0]+r_[1])+1]
            if int(r_[9])&2: ax.plot(q[:,0],q[:,1],'k',lw=1.5)
            elif r_[7]: ax.plot(q[:,0],q[:,1],'lime',lw=1)
            elif r_[8] in(1,5): ax.plot(q[:,0],q[:,1],'red',lw=1)
    ax.add_collection(PolyCollection(V,facecolors=C,edgecolors='#555',linewidths=.3,alpha=.7)); ax.plot(P[:,0],P[:,1],'r',lw=2)
    for k,c_ in cm.items(): ax.plot([],[],'s',color=c_,label=k)
    ax.legend(); ax.set_xlim(-450,680);ax.set_ylim(560,-570);ax.set_aspect('equal');plt.tight_layout();plt.savefig(sys.argv[2],dpi=95)
