"""The Rock: the Prince's Palace, the old town, the cathedral, the Oceanographic Museum and Fort Antoine. Seen from 300-800 m.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/rock.py [name ...]      (from the project's root)
y = 0 is the ground at each model's own point (places.py), the walls go on some metres below it. The old town and the
ramparts follow the ground itself (ground.bin at the time of building): their y = 0 is the sea."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from shapely.geometry import Polygon,Point
import random
OUT='assets/real/models/monaco/'
CREAM=(1.22,1.08,0.80); TR=(1.24,1.19,1.06); LIME=(1.26,1.22,1.12)

def ground():
    """the land's height at (x, z), like Site.height()"""
    g=json.load(open(SITE+'ground.json')); H=np.fromfile(SITE+'ground.bin','<f4').reshape(int(g['nz']),int(g['nx']))
    def h(x,z):
        u,v=(x-g['x0'])/g['step'],(z-g['z0'])/g['step']; i,k=int(u),int(v); u-=i; v-=k; return float((H[k,i]*(1-u)+H[k,i+1]*u)*(1-v)+(H[k+1,i]*(1-u)+H[k+1,i+1]*u)*v)
    return h
def merlons(m,ring,y,layer='plaster',tint=CREAM,w=1.1,gap=0.9,h=1.25,closed=True,skip=()):
    """a battlement: a wall walk's parapet and square merlons"""
    m.sweep(ring,y-0.35,[(0,0),(0.28,0.2),(0.28,1.0),(-0.25,1.0),(-0.25,0.35)],layer,tint,closed); n=len(ring)
    for i in range(n if closed else n-1):
        a,b=ring[i],ring[(i+1)%n]; L=math.hypot(b[0]-a[0],b[1]-a[1]); k=int(L/(w+gap))
        if k<1 or i in skip: continue
        with m.wall(a,b,y+0.6):
            for j in range(k): u=L*(j+.5)/k; m.box(u-w/2,u+w/2,0,h,-0.25,0.28,layer,tint,'d')
def windows(m,a,b,y,floors,bay=3.4,w=1.1,h=1.75,shut=None,lay='win_a',first=0.9,fh=3.2,arch0=False,trim=True):
    """windows laid on a wall far away: a pane, a pale surround, two shutters"""
    with m.wall(a,b,y):
        L=m.L; k=int((L-1.0)/bay)
        if k<1: return
        for f in range(floors):
            for j in range(k):
                u=L*(j+.5)/k; v=f*fh+first; c=(j*5+f*3+int(abs(a[0]*3+a[1])))%4; cu,cv=(c%2)*.5+.003,(c//2)*.5+.003
                if trim: m.poly([(u-w/2-.14,v-.12,.03),(u+w/2+.14,v-.12,.03),(u+w/2+.14,v+h+.14,.03),(u-w/2-.14,v+h+.14,.03)],'stone',TR)
                m.poly([(u-w/2,v,.05),(u+w/2,v,.05),(u+w/2,v+h,.05),(u-w/2,v+h,.05)],lay,W,[(cu,cv+.494),(cu+.494,cv+.494),(cu+.494,cv),(cu,cv)])
                if shut:
                    for s in(-1,1): x=u+s*(w*0.78); m.poly([(x-w*.24,v,.09),(x+w*.24,v,.09),(x+w*.24,v+h,.09),(x-w*.24,v+h,.09)],'shutter',shut,[(0,h),(.5,h),(.5,0),(0,0)])
def tower(m,c,yaw,w,h,layer='plaster',tint=CREAM,base=None,roof=False):
    with m.yaw((c[0],0,c[1]),yaw):
        r=w/2; sq=[(-r,r),(r,r),(r,-r),(-r,-r)]
        if base: m.sweep(offset(sq,0.9),-10,[(0,0),(0,10),(-0.9,h*0.45)],base,TR)
        for i in range(4):
            a,b=sq[i],sq[(i+1)%4]; m.poly([(a[0],-10,a[1]),(b[0],-10,b[1]),(b[0],h,b[1]),(a[0],h,a[1])],layer,tint); windows(m,a,b,h-7.0,2,2.8,0.8,1.5,None,fh=3.2)
        m.sweep(sq,h-1.2,[(0,0),(0.5,0.6),(0.5,1.2)],layer,tint); o=offset(sq,0.5); merlons(m,o,h,layer,tint,0.95,0.7,1.2); m.flat(offset(o,-0.2),h+0.1,'gravel')
def palace():
    A=Mesh('palace'); r=orient(ring_of('14da')); p=Polygon(r).simplify(1.0); r=orient(list(p.exterior.coords)[:-1]); n=len(r); H=14.0
    holes=[[tuple(q) for q in h] for h in [v for k,v in buildings().items() if k.startswith('14da')][0].get('holes',[]) if abs(area2(h))>150]
    A.sweep(r,-12,[(1.6,0),(0.35,11.5),(0,12)],'blocks',(1.35,1.2,0.95)); fr=[]
    for i in range(n):
        a,b=r[i],r[(i+1)%n]; L=math.hypot(b[0]-a[0],b[1]-a[1]); nx,nz=-(b[1]-a[1])/max(L,.1),(b[0]-a[0])/max(L,.1); front=nx*0.71+nz*0.70>0.6
        if front and L>14:                                     # the side to the palace square: arcade, gallery, cornice
            A.facade(a,b,0,[dict(H=5.2,w=2.0,h=3.7,sill=0.2,arch=True,win=('win_c',2),frame=0.2,depth=0.5,seg=6),dict(H=4.8,w=1.5,h=2.9,sill=0.9,win=('win_a',None),frame=0.2,hood='ped',depth=0.3),dict(H=4.0,w=1.3,h=1.9,sill=1.0,win=('win_a',None),frame=0.16,depth=0.25)],bay=4.4,tint=CREAM,trim_tint=TR,seed=i)
        else: A.poly([(a[0],0,a[1]),(b[0],0,b[1]),(b[0],H,b[1]),(a[0],H,a[1])],'plaster',CREAM); windows(A,a,b,0.6,3,4.2,1.2,2.0,None,fh=4.4)
    A.sweep(r,5.0,[(0,0),(.15,.1),(.15,.35),(0,.4)],'stone',TR); A.sweep(r,9.8,[(0,0),(.15,.1),(.15,.35),(0,.4)],'stone',TR)
    for h in holes: h=orient(h)[::-1]; [A.poly([(h[i][0],0,h[i][1]),(h[(i+1)%len(h)][0],0,h[(i+1)%len(h)][1]),(h[(i+1)%len(h)][0],H,h[(i+1)%len(h)][1]),(h[i][0],H,h[i][1])],'plaster',(1.2,1.12,0.95)) for i in range(len(h))]
    A.flat(r,H,'clay',(1.05,1.05,1.05),holes=holes); merlons(A,r,H)
    o=offset(r,-4.5); 
    # towers: at both ends of the front, on the harbour side, the old keep, and the clock tower with the flag
    ya=math.degrees(math.atan2(-70,68))
    for c,w,h,b in(((-255.5,634.0),9.5,21.5,'blocks'),((-317.0,694.5),9.0,20.0,'blocks'),((-276.5,612.5),8.0,23.0,None),((-324.0,576.5),10.0,22.0,'blocks'),((-359.0,618.5),10.5,20.0,'blocks'),((-352.0,599.0),8.0,24.0,None)): tower(A,c,ya,w,h,base=b)
    tower(A,(-299.0,664.0),ya,6.2,25.0); A.flag((-299,25.3,664),10,3.6)
    with A.yaw((-299.0,0,664.0),ya): A.poly([(1.5*math.cos(2*math.pi*i/16),20.5+1.5*math.sin(2*math.pi*i/16),3.2) for i in range(16)],'signs',W,[(.25+.246*math.cos(2*math.pi*i/16),.25-.246*math.sin(2*math.pi*i/16)) for i in range(16)])
    return save(OUT+'palace.glb',[A],(-303,625),rays=10)

def cathedral():
    """white stone, Romanesque-Byzantine: long nave, transept, a ring of chapels, two turrets at the front, a crossing tower"""
    A=Mesh('cathedral'); 
    with A.yaw((-105.5,0,740.0),93.0):  # u runs along the nave to the front (south), w to the west
        def blk(u0,u1,w,h,roof=True,rh=4.2,cl=0,win=3.2):
            R=[(u0,w),(u1,w),(u1,-w),(u0,-w)]
            for i in range(4): a,b=R[i],R[(i+1)%4]; A.facade(a,b,cl,[dict(H=h-cl,w=1.2,h=min(3.6,(h-cl)*0.5),sill=(h-cl)*0.32,arch=True,win=('win_c',0),frame=0.18,depth=0.4,seg=6)],bay=4.6,wall='ashlar',tint=LIME,trim_tint=TR)
            if cl==0: A.sweep(R,-9,[(0.3,0),(0.3,9.8),(0,10)],'blocks',LIME)
            A.sweep(R,h-0.6,[(0,0),(.35,.25),(.35,.6),(0,.65)],'stone',LIME)
            if roof: A.poly([(u0,h,w+.3),(u1,h,w+.3),(u1,h+rh,0),(u0,h+rh,0)],'slate',(1.3,1.3,1.3)); A.poly([(u1,h,-w-.3),(u0,h,-w-.3),(u0,h+rh,0),(u1,h+rh,0)],'slate',(1.3,1.3,1.3)); [A.poly(t,'ashlar',LIME) for t in([(u1,h,w),(u1,h,-w),(u1,h+rh,0)],[(u0,h,-w),(u0,h,w),(u0,h+rh,0)])]
            else: A.flat(R,h,'gravel')
        blk(-22,33,11.8,8.5,False); blk(-24,34,6.0,18.5,cl=8.4); blk(-14,-3.5,17.5,16.0); 
        # the choir and its chapels
        for (u,w,r,h) in((-24,0,8.8,13.0),(-31,-6.0,3.4,8.0),(-33.4,0,3.4,8.0),(-31,6.0,3.4,8.0),(-25,10.0,3.4,8.0),(-25,-10.0,3.4,8.0)): A.lathe((u,-9,w),[(r+.2,0),(r,9),(r,h+9),(r+.4,h+9.3),(r+.4,h+9.6),(0.1,h+9.6+r*0.55)],14,'ashlar',LIME); 
        c=(-8.7,0); A.lathe((c[0],17,0),[(5.6,0),(5.6,7.5),(6.1,7.9),(6.1,8.4),(4.6,10.2),(2.4,12.0),(0.1,13.2)],8,'ashlar',LIME,smooth=False); A.finial((c[0],30,0),1.8,'stone',LIME)
        for i in range(8): t=math.pi*(2*i+1)/8; A.push((c[0]+5.25*math.cos(t),19,5.25*math.sin(t)),(math.sin(t),0,-math.cos(t))); A.poly([(-.7,0,.1),(.7,0,.1),(.7,3.6,.1),(-.7,3.6,.1)],'ship_glass'); A.pop()
        # the front: a great arch over three doors, gable, turrets with stone caps
        A.push((36,0,11.0),(0,0,-1)); L=22.0; A.box(0,L,-9,0,-3,1.0,'blocks',LIME,'bd'); A.box(0,L,0,19.5,-3,0,'ashlar',LIME,'bd'); A.poly([(2,19.5,0),(L-2,19.5,0),(L/2,25.5,0)],'ashlar',LIME); A.poly([(L-2,19.5,-3),(2,19.5,-3),(L/2,25.5,-3)],'ashlar',LIME); A.poly([(L-2,19.5,0.2),(L-2,19.5,-3),(L/2,25.6,-3),(L/2,25.6,0.2)],'stone',LIME); A.poly([(L/2,25.6,0.2),(L/2,25.6,-3),(2,19.5,-3),(2,19.5,0.2)],'stone',LIME)
        A.push((0,0,0.05)); A.opening(L/2-5,L/2+5,1.0,16.0,dict(w=6.6,h=12.5,arch=True,win=('win_c',1),frame=0.7,depth=1.2),'ashlar',LIME,'stone',TR); [A.opening(u-2.2,u+2.2,1.0,9.5,dict(w=2.0,h=5.4,arch=True,win=('win_c',2),frame=0.35,depth=0.6),'ashlar',LIME,'stone',TR) for u in(3.6,L-3.6)]; A.pop()
        for u in(1.2,L-1.2): A.box(u-2.1,u+2.1,-9,23.0,-3.6,0.8,'ashlar',LIME,'d'); A.box(u-2.4,u+2.4,22.6,23.2,-3.9,1.1,'stone',LIME,''); A.lathe((u,23.2,-1.4),[(1.9,0),(1.9,3.4),(2.2,3.6),(2.2,3.9),(1.2,5.8),(0.1,7.4)],8,'stone',LIME,smooth=False)
        A.box(L/2-.12,L/2+.12,25.4,27.6,-1.6,-1.36,'stone',TR,'d'); A.box(L/2-.7,L/2+.7,26.6,26.85,-1.6,-1.36,'stone',TR,'d'); A.pop()
    return save(OUT+'cathedral.glb',[A],(-103,740),rays=10)

def museum():
    """the Oceanographic Museum: a white temple of the sea on the edge of the cliff, its foundations far down the rock"""
    A=Mesh('museum'); a,b=(88.2,743.18),(168.82,679.93); L=math.hypot(b[0]-a[0],b[1]-a[1])
    # u along the sea front, w out over the sea; depth 18 m, the middle and the ends stand forward
    d=((b[0]-a[0])/L,(b[1]-a[1])/L)
    with A.push((a[0],0,a[1]),(d[0],0,d[1])):
        ST=LIME; H=21.0
        def block(u0,u1,w0,w1,h,deep,base='blocks',cor=True,win=True,seed=0):
            R=[(u0,w1),(u1,w1),(u1,w0),(u0,w0)]; A.sweep(R,-deep,[(1.4,0),(0.5,deep-1.0),(0,deep)],base,(1.45,1.36,1.16))
            for i in range(4):
                if win: A.facade(R[i],R[(i+1)%4],0,[dict(H=8.0,w=2.5,h=5.6,sill=1.2,arch=True,win=('win_c',0),frame=0.3,depth=0.6,seg=5,pil=(0.8,0.25)),dict(H=h-8.0,w=2.3,h=min(h-8.0-3.2,7.6),sill=1.4,arch=True,win=('win_c',1),frame=0.3,depth=0.6,seg=5,pil=(0.8,0.25))],bay=6.6,wall='ashlar',tint=ST,trim_tint=TR,seed=seed+i)
            A.sweep(R,7.7,GENERAL,'stone',TR); A.sweep(R,h-1.2,[(q[0]*1.5,q[1]*1.5) for q in CORNICE],'stone',TR,band=(1,1)); A.flat(offset(R,.3),h+0.95,'gravel'); A.sweep(offset(R,.6),h+0.98,[(0,0),(0,1.2),(-0.4,1.2),(-0.4,0)],'stone',TR)
        block(0,L,-16.5,-1.0,H,34); block(L/2-13,L/2+13,-18.5,1.6,H+5.0,36,seed=7); block(1,12,-17.5,0.4,H+1.5,36,seed=3); block(L-12,L-1,-17.5,0.4,H+1.5,36,seed=5)
        for w,dd in((1.6,1),(-18.5,-1)):                       # giant columns before the middle, front and back
            for i in range(7):
                u=L/2-10.5+i*3.5; z=w+dd*1.6
                A.column((u,7.6,z),13.6,0.72,'stone',TR,7)
            A.box(L/2-13.4,L/2+13.4,-3 if dd<0 else -30,7.6,min(w,w+dd*2.9),max(w,w+dd*2.9),'ashlar',ST,''); A.box(L/2-12.6,L/2+12.6,21.2,24.4,min(w,w+dd*2.7),max(w,w+dd*2.7),'stone',TR,''); A.box(L/2-13.2,L/2+13.2,24.4,25.2,min(w,w+dd*3.3),max(w,w+dd*3.3),'stone',TR,'')
        A.box(L/2-10,L/2+10,H+5.9,H+9.4,-13,-4,'ashlar',ST,'d'); A.box(L/2-10.6,L/2+10.6,H+9.4,H+10.2,-13.6,-3.4,'stone',TR,'d')
        V,T,NN=figure('sit')
        for u in(L/2-8,L/2+8): A.stamp(V,T,NN,(u,H+6.2,2.0),3.0,'stone',TR)
        for u in(8,L-8): A.flag((u,H+2.5,-8),9,3)
        for k in range(6):                                     # the great arches of the foundations on the sea side
            u=8+(L-16)*(k+.5)/6; 
            if abs(u-L/2)<13: continue
            A.push((u,-20,-0.35)); A.opening(-4,4,0,17,dict(w=5.0,h=14.5,arch=True,win=('ship_glass',0),frame=0.6,depth=1.4),'blocks',(1.45,1.36,1.16),'stone',TR); A.pop()
        # the wing behind, towards the town
        block(28,52,-27,-16,12.5,14,seed=9)
    return save(OUT+'museum.glb',[A],(124,692),rays=10)

def fort():
    """Fort Antoine: a small round fortress of 1720, now an open-air theatre, with a pepper-pot sentry box"""
    A=Mesh('fort'); c=(316.0,439.0); R=14.5; K=26; ring=arc(c[0],c[1],R,390,150,K)+[(302.0,449.5),(318.0,452.0)]; ring=orient(ring); ST=(1.4,1.26,1.0)
    A.sweep(ring,-4,[(1.4,0),(0,15.5),(0.35,15.7),(0.35,16.1),(0,16.3),(0,17.6),(-1.0,17.6),(-1.0,16.2)],'rubble',ST); A.flat(offset(ring,-0.9),12.2,'stone',(1.0,0.94,0.82))
    for k in range(5): r=12.2-k*1.3; A.sweep(orient(arc(c[0],c[1],r,380,170,16)+[(c[0]-r*0.5,c[1]+3),(c[0]+r*0.5,c[1]+3)]),12.2,[(0,0),(0,2.6-k*0.5),(-1.3,2.6-k*0.5)],'stone',(1.1,1.04,0.92))
    merlons(A,ring[:K+1],13.5,'rubble',ST,1.8,1.0,0.9,False)
    for a in(25,160): x,z=c[0]+R*math.cos(math.radians(-a)),c[1]+R*math.sin(math.radians(-a)); A.lathe((x,10.6,z),[(0.2,0),(1.2,2.0),(1.2,5.0),(1.45,5.2),(1.45,5.4),(0.6,6.6),(0,7.2)],10,'stone',(1.3,1.18,0.95))
    A.flag((c[0]+4,13.6,c[1]+6),9,3); return save(OUT+'fort.glb',[A],(316,437),rays=10)

def houses(p,rnd):
    """a block of the map cut into the narrow houses it is made of: slices across its long side, 7-13 m wide"""
    q=p.minimum_rotated_rectangle; c=list(q.exterior.coords); e=[(math.hypot(c[i+1][0]-c[i][0],c[i+1][1]-c[i][1]),i) for i in range(2)]; (L,i),(w,_)=sorted(e)[::-1]
    if p.area<260 or L<20: return [p]
    a,b=c[i],c[i+1]; d=((b[0]-a[0])/L,(b[1]-a[1])/L); m=c[(i+2)%4]; n=((m[0]-b[0])/w,(m[1]-b[1])/w); O=[]; u=0.0; deep=[(0,w)] if w<24 else [(0,w*.5),(w*.5,w)]
    while u<L-0.1:
        v=min(u+rnd.uniform(8,14),L); v=L if L-v<6 else v
        for w0,w1 in deep:
            g=p.intersection(Polygon([(a[0]+d[0]*s_+n[0]*t,a[1]+d[1]*s_+n[1]*t) for s_,t in((u,w0-.1),(v,w0-.1),(v,w1+(.1 if w1==w else 0)),(u,w1+(.1 if w1==w else 0)))])); O+=[k for k in getattr(g,'geoms',[g]) if k.geom_type=='Polygon' and k.area>12]
        u=v
    return O
def old_town():
    """the houses of Monaco-Ville on their real outlines: ochre and rose plaster, shutters, clay roofs; one mesh per quarter"""
    ids=json.load(open(SITE+'landmarks.json'))['places']['old_town']; rnd=random.Random(5); hy=ground(); Q={}; B=buildings(); at={}
    walls=[(1.26,0.98,0.62),(1.26,1.04,0.74),(1.24,0.86,0.66),(1.25,1.12,0.88),(1.22,0.80,0.60),(1.27,1.18,0.98),(1.20,0.92,0.55),(1.25,1.0,0.82)]; shut=[(0.30,0.48,0.40),(0.36,0.46,0.52),(0.55,0.42,0.30),(0.75,0.75,0.70),(0.28,0.40,0.34)]
    for i in ids:
        b=B[i]; r=orient([tuple(p) for p in b['ring']]); p=Polygon(r).buffer(0).simplify(0.5)
        if p.area<14 or b.get('part'): continue
        r=orient(list(p.exterior.coords)[:-1]); c=p.representative_point(); key=(int((c.x+400)//110),int((c.y-480)//90)); m=Q.setdefault(key,Mesh('town_%d_%d'%key)); at.setdefault(key,[]).append((c.x,c.y,p.area))
        if i.startswith('026e'):                               # terraces over the car park by the sea
            m.f=Frame((0,max(hy(*q) for q in r)-4.0,0)); m.sweep(r,-14,[(0.4,0),(0,18.5),(0.2,18.6),(0.2,19.5),(-0.3,19.5),(-0.3,18.2)],'blocks',(1.35,1.24,1.02)); m.flat(offset(r,-0.2),4.2,'grass',(1.5,1.6,1.2)); continue
        whole=p.buffer(-0.35); f0=min(max(int(b.get('floors') or 0) or 3,3),4)
        for p in houses(p,rnd):
            r=orient(list(p.simplify(.3).exterior.coords)[:-1]); f=max(2,f0+rnd.choice((-1,0,0,0,1))) if p.area>40 else 2
            m.f=Frame((0,sorted(hy(*q) for q in r)[len(r)//3]-0.2,0)); fh=3.15; H=f*fh+0.9+rnd.uniform(-.5,.7); t=rnd.choice(walls); s=rnd.choice(shut); n=len(r)
            for k in range(n):
                a,e=r[k],r[(k+1)%n]; m.poly([(a[0],-9,a[1]),(e[0],-9,e[1]),(e[0],H,e[1]),(a[0],H,a[1])],'plaster',t); whole.contains(Point((a[0]+e[0])/2,(a[1]+e[1])/2)) or windows(m,a,e,0,f,2.9,1.0,1.75,s,fh=fh,trim=False)
            m.sweep(r,H-0.25,[(0,0),(0.12,0.05),(0.5,0.2),(0.5,0.32)],'stone',mul(t,0.95)); ins=min(p.minimum_rotated_rectangle.area/max(p.minimum_rotated_rectangle.length,1)*1.7,4.6); e0=offset(r,0.5); E=[(q[0],H+0.07,q[1]) for q in e0]
            inn=[q for q in shapes(p.buffer(-ins,join_style='mitre'),3,0.3)]
            if n<=5 and len(inn)==1 and len(inn[0])==n: T=inset(r,[ins]*n); top=H+0.07+(ins+0.5)*0.42; m.loft([E,[(q[0],top,q[1]) for q in T]],'clay',W,False); m.flat(T,top,'clay')
            else:                                                    # any other shape: the slope as strips, then a flat of tiles
                ins=min(ins,2.4); T=offset(r,-ins); 
                if Polygon(T).is_valid: top=H+0.07+(ins+0.5)*0.42; m.loft([E,[(q[0],top,q[1]) for q in T]],'clay',W,False); m.flat(T,top,'clay')
                else: m.flat(e0,H+0.1,'clay')
            for k in range(max(1,int(p.area/160))): 
                x,z=rnd.uniform(p.bounds[0],p.bounds[2]),rnd.uniform(p.bounds[1],p.bounds[3])
                if p.buffer(-2).contains(Point(x,z)): m.box(x-.35,x+.35,H+0.3,H+3.0,z-.5,z+.5,'plaster',t,'d'); m.box(x-.45,x+.45,H+3.0,H+3.15,z-.6,z+.6,'clay',W,'d')
    for m in Q.values(): m.f=Frame()
    return save(OUT+'old_town.glb',[Q[k] for k in sorted(Q)],(-50,660),rays=8)

def ramparts():
    """the walls of the Rock on the harbour's side: a high one along the slope under the palace and the town, with a wall walk,
    merlons and sentry boxes, and a low parapet along the edge of the cliff"""
    hy=ground(); ST=(1.42,1.30,1.06); X=np.arange(-396,236,4.0); line=[]; edge=[]
    for x in X:
        zs=np.arange(505,680,1.0); h=np.array([hy(x,z) for z in zs]); lim=51.0 if x<90 else 51.0-(x-90)*0.02
        k=np.argmax(h>lim); line.append(zs[k] if h.max()>lim else np.nan); up=np.argmax(h-np.roll(h,4)>9) if (h[4:]-h[:-4]).max()>9 else None; edge.append((zs[up]+1.0,) if up else None)
    ms=[]
    def wall(P,tops,deep,kind,m):
        """P: points seen from the harbour side from east to west; tops: level of the walk at each"""
        n=len(P)
        for i in range(n-1):
            a,b=P[i],P[i+1]; y=tops[i]; L=math.hypot(b[0]-a[0],b[1]-a[1])
            with m.wall(a,b,0):
                y0=min(hy(*a),hy(*b))-deep; m.poly([(0,y0,1.1),(L,y0,1.1),(L,y-1.0,0),(0,y-1.0,0)],'rubble',ST); m.box(0,L,y-1.0,y-.72,-.6,.18,'stone',TR,'b'); m.box(0,L,y-.72,y+.1,-.5,.02,'rubble',ST,''); 
                if kind: k=max(1,int(L/2.3)); [m.box(L*(j+.5)/k-.62,L*(j+.5)/k+.62,y+.1,y+1.05,-.5,.02,'rubble',ST,'d') for j in range(k)]
                if i and abs(tops[i-1]-y)>.05: m.box(-.5,.5,y0,max(tops[i-1],y)+.6,-.7,1.0,'ashlar',ST,'')
    def box(m,x,z,y):
        """a pepper-pot sentry box on its corbel"""
        m.lathe((x,y-2.2,z),[(.15,0),(1.05,1.6),(1.05,4.0),(1.3,4.2),(1.3,4.4),(.75,5.4),(.12,6.1),(0,6.2)],8,'stone',(1.35,1.24,1.0)); m.lathe((x,y+3.9,z),[(.14,0),(.2,.15),(0,.4)],6,'stone',TR); [m.box(x-.12,x+.12,y+.4,y+1.1,z-1.07,z-1.03,'ship_glass',W,'')]
    for part,(x0,x1) in enumerate(((-396,-250),(-250,-104),(-104,40),(40,236))):
        m=Mesh('ramparts_%d'%part); idx=[i for i in range(len(X)) if x0<=X[i]<=x1]
        for data,deep,kind,step in((line,5,1,3),(edge,9,0,2)):
            run=[]
            for i in idx[::-1]+[None]:
                v=None if i is None or data[i] is None or (kind and np.isnan(data[i])) or (not kind and X[i]<-190) else (float(X[i]),float(data[i] if kind else data[i][0]))
                if v is not None: run.append(v); continue
                if len(run)>step*2:
                    z=np.array([q[1] for q in run]); K=5; z=np.convolve(np.pad(z,K//2,'edge'),np.ones(K)/K,'valid')+(2.0 if kind else 0.0); P=[(q[0],float(w)) for q,w in zip(run,z)][::step]; 
                    if P[-1][0]!=run[-1][0]: P.append((run[-1][0],float(z[-1])))
                    lv=[max(hy(a[0]*(1-t)+b[0]*t,a[1]*(1-t)+b[1]*t+2.5) for t in(0,.5,1)) for a,b in zip(P[:-1],P[1:])]; lv=[round((v_+(1.3 if kind else .9))/1.5)*1.5 for v_ in lv]; wall(P,lv+[lv[-1]],deep,kind,m)
                    if kind: [box(m,P[j][0],P[j][1]-.6,lv[min(j,len(lv)-1)]) for j in range(1,len(P)-1,5)]
                run=[]
        if m.count(): ms.append(m)
    return save(OUT+'ramparts.glb',ms,(-80,580),rays=8)
if __name__=='__main__':
    for t in sys.argv[1:] or ['palace','cathedral','museum','fort','old_town','ramparts']: globals()[t]()
