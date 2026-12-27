"""The boats of Port Hercule: motor yachts of 12, 18, 28, 45, 60 and 88 m, a big sloop, a classic ketch, a day sailer and a tender.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/boats.py [name ...]      (from the project's root)
Each has its bow towards +x and its stern at x = 0 (so it can be moored by its stern), y = 0 is the water. Where a corner's
paint is 1 the instance's colour shows (hull or stripe)."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
OUT='assets/real/models/monaco/'
GEL=(1.24,1.24,1.22); GREY=(0.80,0.82,0.84); TEAK=(1.35,1.28,1.18); CUSH=(1.12,1.08,0.98); DARK=(0.10,0.11,0.13); STEEL=(0.95,0.97,1.0)

def plan(L,B,v,full=0.42,stern=0.90,rake=0.10,fine=1.45,flare=2.5,n=16,x0=0.0,over=0.0):
    """the outline of a hull at height v (0 water, 1 deck): port side from the stern to the bow and back; [(x, z)...]"""
    p=fine+(flare-fine)*v; le=L*(1-rake*(1-v)); xs=x0-over*L*v; P=[]
    for i in range(n+1):
        t=1-(1-i/n)**1.35; f=1.0
        if t>full: f=max(1-((t-full)/(1-full))**p,0.0)
        elif t<0.35: f=stern+(1-stern)*math.sin(t/0.35*math.pi/2)
        b=B/2*f*(0.86+0.14*v**0.5); P.append((xs+(le-xs)*t,b))
    return P
def hull(m,L,B,free,sheer=0.35,levels=(0,0.16,0.18,0.55,1.0),boot=(0.42,0.08,0.07),paint=1.0,color=GEL,bulwark=0.0,**k):
    """hull skin with a boot stripe, a rubbing strake; returns the deck's outline (z both sides) and the sheer function"""
    top=free+bulwark; sh=lambda x:top+sheer*top*max((x/L-0.35)/0.65,0)**2; R=[]
    for v in levels:
        P=plan(L,B,v,**k); full_=[(x,z) for x,z in P]+[(x,-z) for x,z in P[::-1][1:]]      # port = +z ... around the bow to -z
        ring=[(x,(-0.7 if v==0 else 0.0) + (sh(x) if v==1.0 else sh(x)*v),z) for x,z in full_]; 
        if area2([(q[0],q[2]) for q in ring])>0: ring=ring[::-1]
        R.append(ring)
    m.loft(R[:3],'gelcoat',boot,True); m.loft(R[2:],'gelcoat',color,True,paint=paint)
    return sh
def deck(m,L,B,y,layer='teak',tint=TEAK,inset=0.1,x1=None,**k):
    """a level deck inside the hull at height y, up to x1"""
    P=[(x,z-inset) for x,z in plan(L,B,1.0,**k) if (x1 is None or x<=x1) and z>inset]; r=P+[(x,-z) for x,z in P[::-1]]; m.flat(orient(r),y,layer,tint)
def bullet(x0,x1,b0,b1,nose,n=6,tail=0.0):
    """a deckhouse's plan: square (or rounded) aft, a rounded front of length nose; half widths b0 aft, b1 forward"""
    P=[(x0,b0*(1-tail))]+([(x0+tail*b0,b0)] if tail else []); P+=[(x1-nose,b1)]; P+=[(x1-nose+nose*math.sin(math.pi/2*i/n),b1*max(math.cos(math.pi/2*i/n),0.0)**0.8) for i in range(1,n)]+[(x1,0.0)]
    return orient(P+[(x,-z) for x,z in P[::-1][1:]])
def shrink(r,front,side,back=0.0,x0=None,x1=None):
    """the plan at the top of raked walls"""
    xs=[p[0] for p in r]; a,b=min(xs),max(xs); zs=max(abs(p[1]) for p in r); return [(p[0]+back-(front+back)*((p[0]-a)/(b-a)),p[1]*(1-side/zs)) for p in r]
def house(m,r,y,h,front=1.0,side=0.15,glass=(0.32,0.82),tint=GEL,back=0.0,aft_glass=True,paint=0.0):
    """one storey: wall, a dark band of windows all round, wall"""
    lv=[0,glass[0],glass[1],1.0]; R=[[(p[0],y+h*v,p[1]) for p in shrink(r,front*v,side*v,back*v)] for v in lv]
    m.loft(R[0:2],'gelcoat',tint,True,paint=paint); m.loft(R[1:3],'ship_glass',(1.0,1.0,1.0),True); m.loft(R[2:4],'gelcoat',tint,True,paint=paint)
def roof(m,r,y,over=0.5,aft=0.0,t=0.22,top='gelcoat',tint=GEL,top_tint=None):
    """a deck slab with overhang, longer aft (the shade of the deck below); returns its outline"""
    o=offset(r,over); a=min(p[0] for p in o); o=[(p[0]-(aft if p[0]<a+0.6 else 0),p[1]) for p in o]
    m.sweep(o,y,[(-over*0.9-0.3,0),(-0.12,0.0),(0,t*0.45),(0,t*0.7),(-0.1,t)],'gelcoat',tint); m.flat(offset(o,-0.1),y+t,top,top_tint or tint); m.flat(offset(o,-0.12),y,'gelcoat',mul(tint,0.9),down=True); return o
def rails(m,r,y,h=0.95,inset=0.18,x_from=-9e9,x_to=9e9):
    o=offset(r,-inset); u=0.0
    for i in range(len(o)):
        a,b=o[i],o[(i+1)%len(o)]
        if min(a[0],b[0])>=x_from and max(a[0],b[0])<=x_to: u=m.card(a,b,y,h,'rail',(1.05,1.06,1.08),u0=u)
def bow_rail(m,L,B,sh,x0,x1,h=0.9,kind='rail',**k):
    P=[(x,z-0.12) for x,z in plan(L,B,1.0,**k) if x0<=x<=x1 and z>0.1]+[(min(x1,L*0.995),0.0)]; P=P+[(x,-z) for x,z in P[::-1][1:]]; u=0
    for a,b in zip(P[:-1],P[1:]):
        r,l0,_=CUT[kind]; l=math.hypot(b[0]-a[0],b[1]-a[1]); v0,v1=r/8+.002,(r+1)/8-.002; m.poly([(a[0],sh(a[0]),a[1]),(b[0],sh(b[0]),b[1]),(b[0],sh(b[0])+h,b[1]),(a[0],sh(a[0])+h,a[1])],'stone',(1.05,1.06,1.08),[(u/8/h,v1),((u+l)/8/h,v1),((u+l)/8/h,v0),(u/8/h,v0)],mat='cut'); u+=l
def sofa(m,x,y,z,w,d,face=1,c=CUSH):
    """a bench across the boat, w wide, its back on the side away from `face` (+1 = looks towards the bow)"""
    m.box(x-d/2,x+d/2,y,y+0.42,z-w/2,z+w/2,'canvas',c,'d'); b=x-face*(d/2-0.1); m.box(b-0.1,b+0.1,y+0.42,y+0.78,z-w/2,z+w/2,'canvas',mul(c,0.95),'d')
def pad(m,x,y,z,w,d,c=CUSH): m.box(x-d/2,x+d/2,y,y+0.28,z-w/2,z+w/2,'canvas',c,'d')
def tab(m,x,y,z,w,d): m.box(x-d/2,x+d/2,y+0.66,y+0.72,z-w/2,z+w/2,'teak',(1.1,0.95,0.8),''); m.box(x-0.1,x+0.1,y,y+0.66,z-0.1,z+0.1,'gelcoat',STEEL,'ud')
def mast(m,x,y,h,w=1.8,tint=GEL):
    """radar arch: two raked legs, a wing, domes, scanners, aerials"""
    for s in(-1,1): m.loft([[(x+a,y,s*w+b) for a,b in((-.35,.12),(.35,.12),(.35,-.12),(-.35,-.12))],[(x-h*0.45+a*0.7,y+h*0.62,s*w*0.45+b) for a,b in((-.35,.1),(.35,.1),(.35,-.1),(-.35,-.1))]],'gelcoat',tint,False)
    m.box(x-h*0.45-0.55,x-h*0.45+0.55,y+h*0.6,y+h*0.6+0.16,-w*0.95,w*0.95,'gelcoat',tint,''); X=x-h*0.45; Y=y+h*0.6+0.16
    for s in(-1,1): m.lathe((X,Y,s*w*0.68),[(0.28,0),(0.42,0.2),(0.44,0.5),(0.30,0.78),(0,0.9)],8,'gelcoat',GEL)
    m.tube((X,Y,0),(X-0.2,Y+h*0.5,0),0.09,'gelcoat',tint,5,0.04); m.box(X-0.9*0.1,X+0.09,Y+0.55,Y+0.72,-0.95,0.95,'gelcoat',GREY,''); m.box(X-0.07,X+0.07,Y+h*0.3,Y+h*0.3+0.12,-0.6,0.6,'gelcoat',GREY,'')
    for s in(-1,1): m.tube((X+0.2,Y,s*0.5),(X+0.1,Y+h*0.55,s*0.55),0.025,'gelcoat',GREY,3)
def ensign(m,x,y,z=0.0,k=1.2): m.tube((x,y,z),(x-0.5*k,y+1.9*k,z),0.03,'gelcoat',(0.8,0.6,0.4),4); m.flag((x-0.5*k,y+1.95*k,z),0.0,1.1*k,mast=False,deg=200)
def gangway(m,y0,y1,reach,z=0.0,w=0.45):
    """the passerelle from the stern to the quay"""
    a,b=(0.3,y0),(-reach,y1); t=[(b[0],b[1],z-w),(a[0],a[1],z-w),(a[0],a[1],z+w),(b[0],b[1],z+w)]; t=t if norm(cross(sub(t[1],t[0]),sub(t[2],t[0])))[1]>0 else t[::-1]; m.poly(t,'teak',(1.0,0.95,0.88)); m.poly([(x,y-0.07,zz) for x,y,zz in t[::-1]],'gelcoat',GREY)
    for s in(-w,w):
        m.tube((a[0],a[1],z+s),(b[0],b[1],z+s),0.045,'gelcoat',STEEL,4); m.tube((a[0],a[1]+0.85,z+s),(b[0],b[1]+0.85,z+s),0.02,'gelcoat',STEEL,3)
        for q in(0.05,0.5,0.95): p=(a[0]+(b[0]-a[0])*q,a[1]+(b[1]-a[1])*q); m.tube((p[0],p[1],z+s),(p[0],p[1]+0.85,z+s),0.018,'gelcoat',STEEL,3)
def lines(m,y0,y1,reach,B):
    """the stern's mooring lines"""
    for s in(-1,1): m.tube((0.2,y0,s*B*0.38),(-reach-0.6,y1,s*B*0.62),0.03,'canvas',(0.95,0.93,0.85),3); m.tube((0.2,y0,s*B*0.34),(-reach-0.6,y1,-s*B*0.12),0.03,'canvas',(0.95,0.93,0.85),3)
def fenders(m,L,B,y,n,r=0.22,**k):
    P=plan(L,B,1.0,**k)
    for i in range(n):
        x=L*(0.12+0.55*i/max(n-1,1)); z=np.interp(x,[p[0] for p in P],[p[1] for p in P])
        for s in(-1,1): m.lathe((x,y,s*(z+r*0.7)),[(0,0),(r*0.8,r*0.4),(r,r),(r,r*3.2),(r*0.8,r*3.9),(0,r*4.3)],6,'canvas',(0.16,0.2,0.32)); m.tube((x,y+r*4.2,s*(z+r*0.6)),(x,y+r*4.2+0.7,s*z),0.015,'canvas',(0.9,0.9,0.85),3)
def ports(m,L,B,free,y0,y1,x0,x1,n,sheer=0.35,**k):
    """long dark windows in the hull"""
    P=plan(L,B,0.7,**k); X=[p[0] for p in P]; Z=[p[1] for p in P]
    for i in range(n):
        a=x0+(x1-x0)*i/n+0.25; b=x0+(x1-x0)*(i+1)/n-0.25; za,zb=np.interp(a,X,Z)+0.05,np.interp(b,X,Z)+0.05
        ds=0.07*(y1-y0)
        m.poly([(a,y0,za-ds),(b,y0,zb-ds),(b,y1,zb),(a,y1,za)],'ship_glass') if False else None
        for s in(1,-1):
            q=[(a+0.2,y0,s*(za-ds)),(b-0.35,y0,s*(zb-ds)),(b,y1,s*zb),(a,y1,s*za)]; q=q if s>0 else q[::-1]; m.poly(q,'ship_glass')

def motor(name,L,B,free,tiers,kw=None,helipad=False,ports_=None,beach=0.0,fly=None,mast_at=None,mast_h=4.0,tender=False,sheer=0.35,stripe=None,gang=4.5,pool_=False,rays=12):
    """a motor yacht. tiers: [(x aft, x front, half beam, storey, nose, roof aft overhang, rake)...] in metres"""
    m=Mesh(name); kw=kw or {}; sh=hull(m,L,B,free,sheer,bulwark=0.75 if L>25 else 0.35,**kw); y=free; aft=max(beach,0)
    deck(m,L,B,y,'teak',TEAK,0.12,**kw)
    # stern: a bathing platform with steps up to the main deck
    pb=B*0.42; m.box(-beach,0.4,0.35,0.6,-pb,pb,'teak',TEAK,'r') if beach else None
    if beach:
        m.box(-beach,0.1,0.05,0.36,-pb,pb,'gelcoat',GEL,'ur')
        for s in(-1,1):
            k=max(3,int((free-0.6)/0.3))
            for i in range(k): m.box(-1.5+1.6*i/k,0.35,0.6+(free-0.6)*i/k,0.6+(free-0.6)*(i+1)/k,s*pb*0.72-0.55,s*pb*0.72+0.55,'teak',TEAK,'rd')
        m.poly([(0.02 if False else -0.02,0.7,-pb*0.45),(-0.02,0.7,pb*0.45),(-0.12,free-0.1,pb*0.45),(-0.12,free-0.1,-pb*0.45)],'gelcoat',GREY,paint=1.0)
    prev=None; top=y
    for i,(x0,x1,hb,h,nose,oa,rk) in enumerate(tiers):
        r=bullet(x0,x1,hb,hb*0.97,nose); house(m,r,y,h,rk,0.18+0.06*i,(0.30,0.80) if i==0 else (0.24,0.84))
        o=roof(m,shrink(r,rk*0.8,0.18+0.06*i),y+h,0.55 if L>25 else 0.25,oa,0.24 if L>25 else 0.14,'teak' if (L>25 and i<len(tiers)-1) or fly else 'gelcoat',GEL,TEAK if (L>25 and i<len(tiers)-1) or fly else None); y+=h+(0.24 if L>25 else 0.14)
        if oa>2.5:                                               # pillars under the overhang, and life on the deck below
            for s in(-1,1): m.tube((x0-oa+0.5,y-h-0.2,s*hb*0.86),(x0-oa+0.9,y-0.2,s*hb*0.9),0.09,'gelcoat',GEL,5)
            yd=y-h-(0.24 if L>25 else 0.14); tab(m,x0-oa*0.5,yd,0,hb*0.9,1.3); sofa(m,x0-oa+0.9,yd,0,hb*1.3,0.9,1); [sofa(m,x0-oa*0.5+1.4,yd,s*hb*0.4,hb*0.5,0.6,-1) for s in(-1,1)]
        if L>25 or fly: rails(m,o,y,0.95,0.12,x_to=(max(p[0] for p in o)*0.4+min(p[0] for p in o)*0.6) if i==len(tiers)-1 and not fly else x1-nose*0.9)
        prev=(o,r); top=y
    x0,x1,hb,h,nose,oa,rk=tiers[-1]; X=mast_at if mast_at is not None else x0+(x1-x0)*0.5
    if fly:                                                    # the open bridge: screen, seats, wheel, bimini
        fx0,fx1,fb=fly; sc=bullet(fx0,fx1,fb,fb*0.92,(fx1-fx0)*0.35); m.loft([[(p[0],top,p[1]) for p in sc],[(p[0],top+0.55,p[1]) for p in shrink(sc,0.3,0.05)]],'gelcoat',GEL,True); m.loft([[(p[0],top+0.55,p[1]) for p in sc if p[0]>fx1-(fx1-fx0)*0.5],[(p[0]-0.35,top+0.95,p[1]*0.95) for p in sc if p[0]>fx1-(fx1-fx0)*0.5]],'ship_glass',W,True,closed=False)
        sofa(m,fx0+0.6,top,0,fb*1.4,0.7,1); tab(m,fx0+1.6,top,fb*0.3,fb*0.7,0.7); sofa(m,fx1-(fx1-fx0)*0.45,top,-fb*0.35,fb*0.8,0.6,1); pad(m,fx1-(fx1-fx0)*0.18,top+0.1,0,fb*0.9,1.2)
        hz=(fx0+(fx1-fx0)*0.15,fx1-(fx1-fx0)*0.30); m.box(hz[0],hz[1],top+2.0,top+2.12,-fb*0.92,fb*0.92,'gelcoat',GEL,''); [m.tube((x,top+0.3,s*fb*0.9),(x-0.25,top+2.0,s*fb*0.85),0.06,'gelcoat',GEL,4) for x in(hz[0]+0.4,hz[1]) for s in(-1,1)]; mast(m,(hz[0]+hz[1])/2+0.6,top+2.1,mast_h*0.55,fb*0.45)
    else:
        mast(m,X,top,mast_h,min(hb*0.6,2.4))
        if L>35:
            r=[(x0-0.5,hb*0.5),(x0+(x1-x0)*0.28,hb*0.5),(x0+(x1-x0)*0.28,-hb*0.5),(x0-0.5,-hb*0.5)]; pad(m,x0+0.6,top,hb*0.42,hb*0.6,2.0); pad(m,x0+0.6,top,-hb*0.42,hb*0.6,2.0); m.lathe((x0+(x1-x0)*0.24,top,0),[(1.35,0),(1.35,0.55),(1.1,0.55),(1.1,0.3)],12,'gelcoat',GEL); m.poly([(x0+(x1-x0)*0.24+1.1*math.cos(-2*math.pi*j/12),top+0.42,1.1*math.sin(-2*math.pi*j/12)) for j in range(12)],'mosaic',(1.3,1.3,1.3))
    # foredeck
    xf=max(p[0] for p in bullet(*[tiers[0][j] for j in(0,1,2,2,4)])); fd=(L-xf)
    if helipad:
        c=(xf+fd*0.45,free+0.02); m.poly([(c[0]+fd*0.26*math.cos(-2*math.pi*j/24),c[1]+0.01,fd*0.26*math.sin(-2*math.pi*j/24)) for j in range(24)],'gelcoat',(0.55,0.58,0.6)); R0=fd*0.24
        for j in range(24): a,b=-2*math.pi*j/24,-2*math.pi*(j+1)/24; m.poly([(c[0]+R0*math.cos(a),c[1]+0.03,R0*math.sin(a)),(c[0]+R0*math.cos(b),c[1]+0.03,R0*math.sin(b)),(c[0]+R0*.9*math.cos(b),c[1]+0.03,R0*.9*math.sin(b)),(c[0]+R0*.9*math.cos(a),c[1]+0.03,R0*.9*math.sin(a))][::-1] if False else [(c[0]+R0*.9*math.cos(a),c[1]+0.03,R0*.9*math.sin(a)),(c[0]+R0*math.cos(a),c[1]+0.03,R0*math.sin(a)),(c[0]+R0*math.cos(b),c[1]+0.03,R0*math.sin(b)),(c[0]+R0*.9*math.cos(b),c[1]+0.03,R0*.9*math.sin(b))],'gelcoat',(1.2,1.1,0.3))
        for a in((-1.2,1.2,-0.18,0.18),(-1.2,-0.8,-1.0,1.0),(0.8,1.2,-1.0,1.0)): m.box(c[0]+a[0],c[0]+a[1],c[1]+0.03,c[1]+0.04,a[2],a[3],'gelcoat',(1.25,1.25,1.25),'d')
    elif L>15: pad(m,xf+fd*0.22,free+0.02,0,B*0.34,fd*0.22); L>25 and sofa(m,xf+fd*0.07,free,0,B*0.4,0.8,1)
    for s in(-1,1): m.box(L*0.93-0.5,L*0.93,free,free+0.5,s*0.45-0.2,s*0.45+0.2,'gelcoat',GREY,'d')
    if L>25: m.tube((L*0.965,sh(L*0.965),0),(L*0.965,sh(L*0.965)+2.2,0),0.05,'gelcoat',GEL,4)
    if L<=25: bow_rail(m,L,B,sh,L*0.42,L*0.985,0.62,**kw)
    if tender:
        tx=xf+fd*0.30 if not helipad else tiers[1][0]-tiers[1][5]*0.2
        rib(m,(tx-2.6,(free+0.25) if not helipad else free+tiers[0][3]+0.5,B*0.2),5.2); m.tube((tx,free,-B*0.12),(tx+0.2,free+2.4,-B*0.12),0.13,'gelcoat',GEL,6); m.tube((tx+0.2,free+2.4,-B*0.12),(tx,free+2.6,B*0.22),0.10,'gelcoat',GEL,5)
    if ports_: ports(m,L,B,free,*ports_,sheer=sheer,**kw)
    if stripe:                                                 # an accent line in the instance's colour under the first deck
        o=offset(bullet(*[tiers[0][j] for j in(0,1,2,2,4)]),0.02)
    ensign(m,0.25,free+0.2,0,1.0 if L<25 else 1.5); fenders(m,L,B,0.5 if L<25 else 0.9,3 if L<25 else 5,0.17 if L<25 else 0.3,**kw)
    if gang: gangway(m,free*0.9 if L<40 else free*0.75,2.15 if L>20 else 0.95,gang,B*0.18 if L<40 else -B*0.24); lines(m,free+0.2,2.1 if L>20 else 0.9,gang,B)
    return out(name,[m],L,rays)
def rib(m,c,L=5.2):
    """an inflatable tender lying on deck or at the pontoon"""
    with m.push(c):
        r=0.24; b=L*0.17; P=[(0.1,b),(L*0.65,b),(L*0.85,b*0.7),(L*0.97,b*0.25),(L*0.97,-b*0.25),(L*0.85,-b*0.7),(L*0.65,-b),(0.1,-b)]
        for i in range(len(P)-1): m.tube((P[i][0],0.45+0.10*(P[i][0]/L)**2,P[i][1]),(P[i+1][0],0.45+0.10*(P[i+1][0]/L)**2,P[i+1][1]),r,'canvas',(0.42,0.44,0.47),6)
        m.flat(orient(P),0.40,'gelcoat',(0.9,0.9,0.92)); k=[(0.1,0.35,b*0.9),(L*0.7,0.35,b*0.8),(L*0.95,0.45,0.0)]; m.poly([(0.1,0.3,b),(0.1,-0.02,0),(L*0.75,0.0,0),(L*0.95,0.4,0),(L*0.7,0.35,b)],'gelcoat',GEL); m.poly([(0.1,0.3,b),(0.1,-0.02,0),(L*0.75,0.0,0),(L*0.95,0.4,0),(L*0.7,0.35,b)][::-1] if False else [(L*0.7,0.35,-b),(L*0.95,0.4,0),(L*0.75,0.0,0),(0.1,-0.02,0),(0.1,0.3,-b)],'gelcoat',GEL)
        m.box(L*0.38,L*0.52,0.4,1.0,-0.32,0.32,'gelcoat',GEL,'d'); m.box(L*0.2,L*0.34,0.4,0.75,-0.4,0.4,'canvas',CUSH,'d'); m.box(-0.35,0.1,0.35,1.05,-0.2,0.2,'gelcoat',DARK,'d')
def out(name,ms,L,rays=12): return save(OUT+'boat_%s.glb'%name,ms,(0,0),rays=rays)

def mega(): return motor('mega',88.0,14.2,3.6,[(20,68,6.1,2.9,9,9.5,1.6),(24,64,5.7,2.8,8,8.5,1.8),(29,60,5.2,2.7,7.5,8.0,2.0),(34,56,4.4,2.6,7,6.0,2.2)],dict(full=0.52,stern=0.93,rake=0.085),helipad=True,ports_=(1.9,2.9,16,66,7),beach=4.2,mast_at=42,mast_h=7.5,tender=True,gang=6.0)
def super60(): return motor('super60',60.0,11.0,3.0,[(14,47,4.7,2.7,7,7.5,1.4),(17,44,4.4,2.6,6.5,7.0,1.6),(21,40,3.7,2.5,6,5.0,1.9)],dict(full=0.48,stern=0.92,rake=0.09),ports_=(1.5,2.35,12,46,6),beach=3.2,mast_at=30,mast_h=6.0,tender=True,gang=5.5)
def tri45(): return motor('tri45',45.0,8.8,2.5,[(10,35,3.8,2.5,6,6.0,1.6),(13,32,3.5,2.4,5.5,5.5,1.8)],dict(full=0.46,stern=0.92,rake=0.10),ports_=(1.15,1.85,8,34,5),beach=2.6,mast_at=22,mast_h=5.0,tender=True,gang=5.0)
def cruiser28(): return motor('cruiser28',28.0,6.6,1.95,[(7,21.5,2.75,2.35,5.0,4.2,2.2)],dict(full=0.40,stern=0.90,rake=0.13,flare=2.2),ports_=(0.95,1.5,8,21,3),beach=1.9,fly=(6.0,16.0,2.35),mast_h=3.4,gang=4.0)
def fly18(): return motor('fly18',18.0,4.9,1.45,[(4.6,13.6,2.0,2.0,3.8,2.7,1.9)],dict(full=0.38,stern=0.90,rake=0.14,flare=2.2),ports_=(0.7,1.1,6,13,2),beach=1.3,fly=(4.2,10.0,1.75),mast_h=2.4,gang=3.0,sheer=0.42)
def open12():
    m=Mesh('open12'); L,B=12.0,3.5; kw=dict(full=0.36,stern=0.88,rake=0.16,flare=2.0); sh=hull(m,L,B,1.15,0.38,bulwark=0.15,**kw); deck(m,L,B,0.85,'teak',TEAK,0.16,x1=7.6,**kw); P=[(x,z-0.08) for x,z in plan(L,B,1.0,**kw) if x>=7.2]; r=P+[(x,-z) for x,z in P[::-1][1:]]; m.flat(orient(r),1.36,'gelcoat',GEL); m.poly([(7.2,0.85,1.4),(7.2,0.85,-1.4),(7.2,1.36,-1.45),(7.2,1.36,1.45)] if False else [(7.25,0.85,-1.45),(7.25,0.85,1.45),(7.25,1.36,1.5),(7.25,1.36,-1.5)][::-1],'gelcoat',GEL)
    for q in(1,-1): pass
    pad(m,8.7,1.36,0,1.8,2.0); m.box(5.0,6.0,0.85,1.95,-0.6,0.6,'gelcoat',GEL,'d'); m.poly([(6.0,1.95,-0.75),(6.0,1.95,0.75),(5.6,2.55,0.65),(5.6,2.55,-0.65)] if False else [(6.05,1.9,0.75),(6.05,1.9,-0.75),(5.65,2.5,-0.65),(5.65,2.5,0.65)],'ship_glass'); sofa(m,4.2,0.85,0,1.5,0.6,1); sofa(m,1.3,0.85,0,2.2,0.7,1); tab(m,2.4,0.85,0,1.1,0.7)
    m.box(3.4,6.1,2.95,3.05,-1.05,1.05,'gelcoat',GEL,''); [m.tube((x,0.85,s*0.75),(x-0.1,2.95,s*0.85),0.045,'gelcoat',GREY,4) for x in(4.2,5.8) for s in(-1,1)]
    for s in(-0.45,0.45): m.box(-0.75,-0.1,0.55,1.45,s-0.2,s+0.2,'gelcoat',DARK,'d'); m.box(-0.6,-0.35,-0.5,0.55,s-0.08,s+0.08,'gelcoat',DARK,'ud')
    bow_rail(m,L,B,sh,7.0,11.8,0.4,**kw); return out('open12',[m],L)
def tender(): m=Mesh('tender'); rib(m,(0,-0.12,0),6.4); return out('tender',[m],6.4)

def rig(m,x,y,h,boom,B,L,spread=3,forestay=None,sail=(1.18,1.14,1.02),r=0.16,cover=(0.10,0.16,0.34),wood=None):
    """a mast with spreaders, stays, a boom with its furled sail and a rolled jib"""
    c=wood or GEL; m.tube((x,y-0.2,0),(x-h*0.012,y+h,0),r,'gelcoat' if not wood else 'teak',c,7,r*0.6); s_=max(0.018,L*0.0008); top=(x-h*0.012,y+h*0.98,0)
    for s in(-1,1):
        pr=(x,y+0.1-0.0,s*B*0.44)
        for k in range(1,spread+1):
            q=k/(spread+1.0); w=B*0.36*(1-0.35*q); t=(x-h*0.012*q-0.25,y+h*q,s*w); m.tube((x-h*0.012*q,y+h*q,0),t,0.05,'gelcoat',c if not wood else GREY,4); m.tube(pr,t,s_,'gelcoat',STEEL,3); pr=t
        m.tube(pr,top,s_,'gelcoat',STEEL,3)
    m.tube(top,(0.3,y+0.3,0),s_,'gelcoat',STEEL,3)
    if forestay: m.tube(top if forestay[1] is None else (x,y+h*forestay[1],0),(forestay[0],y+0.35,0),s_,'gelcoat',STEEL,3); a=(forestay[0]-(forestay[0]-x)*0.03,y+0.9,0); b_=(forestay[0]-(forestay[0]-x)*0.93,y+h*(forestay[1] or 0.98)*0.93,0); m.tube(a,b_,L*0.0048+0.05,'canvas',sail,6,L*0.002+0.03)
    if boom:
        yb=y+1.6+L*0.012; m.tube((x-0.2,yb,0),(x-boom,yb+0.15,0),r*0.8,'gelcoat' if not wood else 'teak',c,6); m.lathe((0,0,0),[(0,0)],3,'canvas') if False else m.loft([[(x-0.3-boom*0.95*t,yb+r*0.6+(0.55*a_*(1-0.55*t)+0.06*math.sin(t*40))*(0.5+L/70),bb*(0.5+L/70)*(1-0.4*t)) for a_,bb in((0,.18),(0.5,.24),(1,.0),(0.5,-.24),(0,-.18))] for t in(0,.12,.3,.5,.75,1.0)],'canvas',cover,True)
def sloop(name,L,B,free,mh,boom,gang,crew=True,rays=12):
    m=Mesh(name); kw=dict(full=0.44,stern=0.72,rake=0.16,fine=1.5,flare=2.0); sh=hull(m,L,B,free,0.18,levels=(0,0.14,0.17,0.55,1.0),bulwark=0.12,**kw); 
    P=[(x,z-0.08) for x,z in plan(L,B,1.0,**kw)]; r=orient(P+[(x,-z) for x,z in P[::-1][1:]]); m.flat(r,free+0.02,'teak',TEAK)
    k=L/36; cab=bullet(L*0.30,L*0.60,B*0.24,B*0.20,L*0.10); house(m,cab,free,0.75*k+0.25,L*0.05,0.12,(0.25,0.85)); m.flat([(p[0]*1.0,p[1]) for p in shrink(cab,L*0.05,0.12)],free+0.75*k+0.25,'gelcoat',GEL); ck=[(L*0.14,B*0.22),(L*0.29,B*0.24),(L*0.29,-B*0.24),(L*0.14,-B*0.22)]; m.sweep(orient(ck),free,[(0.12,0),(0.12,0.35),(-0.12,0.35),(-0.12,0.05)],'gelcoat',GEL)
    for x in(0.17,0.25): sofa(m,L*x,free+0.05,B*0.12,B*0.18,0.6,1); 
    for s in(-1,1): m.lathe((L*0.105,free+0.45*k+0.3,s*B*0.18),[(0.38*k+.15,0),(0.38*k+.15,0.05)],10,'gelcoat',DARK)
    bw=[(x,z-0.1) for x,z in plan(L,B,1.0,**kw) if z>0.15]; path=bw+[(L*0.985,0)]+[(x,-z) for x,z in bw[::-1]]; u=0
    for a,b in zip(path[:-1],path[1:]): u=m.card(a,b,free+0.12,0.72,'rail',(1.0,1.0,1.02),u0=u)
    rig(m,L*0.56,free+0.75*k+0.2,mh,boom,B,L,4 if L>25 else 2,(L*0.965,None),r=0.17*k+0.05); ensign(m,0.2,free+0.2,0,0.7+0.4*k); fenders(m,L,B,0.35,3,0.12+0.06*k,**kw)
    if gang: gangway(m,free*0.9,2.15 if L>20 else 0.95,gang,B*0.1,0.3); lines(m,free+0.2,2.1 if L>20 else 0.9,gang,B)
    return out(name,[m],L,rays)
def sail36(): return sloop('sail36',36.0,7.6,1.75,43.0,13.0,4.5)
def sail14(): return sloop('sail14',14.0,4.1,1.15,18.5,5.2,2.6)
def ketch():
    """a classic of the 1920s: long overhangs, two wooden masts, varnished houses, a bowsprit"""
    L,B,free=44.0,7.6,1.9; m=Mesh('ketch'); kw=dict(full=0.45,stern=0.35,rake=0.20,fine=1.6,flare=1.9,over=0.03); sh=hull(m,L,B,free,0.30,levels=(0,0.14,0.18,0.55,1.0),boot=(0.16,0.34,0.24),bulwark=0.35,**kw); P=[(x,z-0.06) for x,z in plan(L,B,1.0,**kw)]; r=orient(P+[(x,-z) for x,z in P[::-1][1:]]); m.flat(r,free,'teak',TEAK); W1=(0.95,0.48,0.28)
    for x0,x1,h in((9,15,1.1),(19,25,1.0),(28.5,31,0.8)): m.box(x0,x1,free,free+h,-1.35,1.35,'teak',W1,'d'); m.box(x0-0.1,x1+0.1,free+h,free+h+0.08,-1.45,1.45,'gelcoat',GEL,''); [m.poly([(x0+0.4+i*(x1-x0-0.8)/3,free+h*0.35,s*1.37),(x0+0.4+(i+0.75)*(x1-x0-0.8)/3,free+h*0.35,s*1.37),(x0+0.4+(i+0.75)*(x1-x0-0.8)/3,free+h*0.8,s*1.37),(x0+0.4+i*(x1-x0-0.8)/3,free+h*0.8,s*1.37)][::s],'ship_glass') for i in range(3) for s in(-1,1)]
    m.tube((L*0.96,sh(L)-0.1,0),(L+5.0,sh(L)+1.0,0),0.17,'teak',W1,7,0.09); WD=(1.2,0.78,0.48)
    rig(m,L*0.62,free,36.0,13.5,B,L,2,(L+4.7,None),r=0.24,cover=(1.10,1.02,0.86),wood=WD); rig(m,L*0.24,free,27.0,9.0,B,L,1,None,r=0.19,cover=(1.10,1.02,0.86),wood=WD); m.tube((L*0.62,free+35,0),(L*0.24,free+26.5,0),0.03,'gelcoat',STEEL,3); m.tube((L*0.62,free+25,0),(L*0.99,sh(L)+0.2,0),0.03,'gelcoat',STEEL,3)
    m.tube((L*0.62-0.4,free+3.4,0.5),(L*0.62-11,free+13,0.5),0.10,'teak',WD,5) if False else None
    bw=[(x,z-0.05) for x,z in plan(L,B,1.0,**kw) if z>0.15]; path=bw+[(L*0.985,0)]+[(x,-z) for x,z in bw[::-1]]; u=0
    for a,b in zip(path[:-1],path[1:]): u=m.card(a,b,free+0.4,0.75,'rail',(1.0,1.0,1.02),u0=u)
    m.lathe((5.6,free+0.75,0),[(0.62,0),(0.62,0.06),(0.5,0.06)],12,'teak',W1); sofa(m,7.4,free,0,2.4,0.6,-1); ensign(m,-0.8,free+0.4,0,1.5); fenders(m,L,B,0.5,4,0.2,**kw); gangway(m,free,2.15,4.0,0.6,0.32); lines(m,free+0.4,2.1,4.0,B); return out('ketch',[m],L)
KINDS=['mega','super60','tri45','cruiser28','fly18','open12','tender','sail36','sail14','ketch']
if __name__=='__main__':
    for t in sys.argv[1:] or KINDS: globals()[t]()
