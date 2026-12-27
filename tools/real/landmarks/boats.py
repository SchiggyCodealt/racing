"""The boats of Port Hercule: motor yachts of 12, 18, 28, 34, 45, 50, 60 and 88 m, a big sloop, a classic ketch, a day sailer and a tender.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/boats.py [name ...]      (from the project's root)
Each has its bow towards +x and its stern at x = 0 (so it can be moored by its stern), y = 0 is the water. Where a corner's
paint is 1 the instance's colour shows (hull or stripe), where it is 0.5 its accent colour (cushions, towels, awnings).
The big ones have a second mesh, "<kind>_near": what is on their decks, only drawn near the camera. Places where people can
stand or sit go to "decks" in landmarks.json: {kind: [[x, y, z, turn in degrees, 1 = sits], ...]} in the boat's own frame."""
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
def inside(L,B,y,sh,**k):
    """the hull skin's half outline at the level height y (the skin is straight between the heights 0.55 and 1)"""
    P=[]
    for (xa,za),(xb,zb) in zip(plan(L,B,0.55,**k),plan(L,B,1.0,**k)):
        t=1.0
        for _ in range(6): x=xa+(xb-xa)*t; h0,h1=sh(xa)*0.55,sh(xb); t=min(max((y-h0)/(h1-h0),0.0),1.0)
        P.append((xa+(xb-xa)*t,za+(zb-za)*t))
    return P
def deck(m,L,B,y,sh,layer='teak',tint=TEAK,inset=0.1,x1=None,**k):
    """a level deck inside the hull at height y, up to x1"""
    P=[(x,z-inset) for x,z in inside(L,B,y,sh,**k) if (x1 is None or x<=x1) and z>inset]; r=P+[(x,-z) for x,z in P[::-1]]; m.flat(orient(r),y,layer,tint)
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
FLAGS={'mc':None,'red':((0,1,(1.05,.10,.12)),(.12,.36)),'blue':((0,1,(.08,.13,.42)),(.62,.95)),'tri':((0,.34,(.12,.2,.75)),(.34,.67,(1.25,1.25,1.2)),(.67,1,(1.15,.12,.12)))}
def ensign(m,x,y,z=0.0,k=1.2,kind='mc'):
    """the flag at the stern on its raked staff: the cloth hangs a little and waves; red over white, or plain colours with a canton"""
    m.tube((x,y,z),(x-0.5*k,y+2.0*k,z),0.03,'teak',(1.0,0.6,0.35),5); n=9; w=1.55*k; h=0.98*k; X,Y=x-0.47*k,y+1.92*k; a=math.radians(202); G=[]
    for i in range(n+1):
        t=i/n; b=0.13*w*t**0.7*math.sin(t*8.0+0.6); G.append([(X+math.cos(a)*w*t-math.sin(a)*b+0.24*h*(1-v),Y-h*(1-v)-0.34*w*t**1.5+0.05*w*math.sin(t*9)*(1-v),z+math.sin(a)*w*t+math.cos(a)*b*(0.7+0.5*(1-v))) for v in(0,.5,1)])
    N=[norm(cross(sub(G[min(i+1,n)][1],G[max(i-1,0)][1]),(0.24,1,0))) for i in range(n+1)]
    for i in range(n):
        for j in(0,1):
            q=[G[i][j],G[i+1][j],G[i+1][j+1],G[i][j+1]]; nn=[N[i],N[i+1],N[i+1],N[i]]; f=FLAGS[kind]
            if f is None: u0,u1=.51+.48*i/n,.51+.48*(i+1)/n; v0,v1=.99-.24*j,.99-.24*(j+1); uv=[(u0,v0),(u1,v0),(u1,v1),(u0,v1)]; lay,t='signs',W
            else:
                uv=None; lay='canvas'; t=[c for c in f if len(c)==3 and c[0]<=(i+.5)/n<=c[1]] or [f[0]]; t=t[0][2]
                if len(f)==2 and len(f[1])==2 and j==1 and i<n*0.42: t=(.08,.12,.40) if kind=='red' else (1.2,1.2,1.15)
            m.poly(q,lay,t,uv,nn); m.poly(q[::-1],lay,t,uv[::-1] if uv else None,[mul(o,-1) for o in nn])
def gangway(m,y0,y1,reach,z=0.0,w=0.45):
    """the passerelle from the stern to the quay"""
    a,b=(0.3,y0),(-reach,y1); t=[(b[0],b[1],z-w),(a[0],a[1],z-w),(a[0],a[1],z+w),(b[0],b[1],z+w)]; t=t if norm(cross(sub(t[1],t[0]),sub(t[2],t[0])))[1]>0 else t[::-1]; m.poly(t,'teak',(1.0,0.95,0.88)); m.poly([(x,y-0.07,zz) for x,y,zz in t[::-1]],'gelcoat',GREY)
    for s in(-w,w):
        m.tube((a[0],a[1],z+s),(b[0],b[1],z+s),0.045,'gelcoat',STEEL,4); m.tube((a[0],a[1]+0.85,z+s),(b[0],b[1]+0.85,z+s),0.02,'gelcoat',STEEL,3)
        for q in(0.05,0.5,0.95): p=(a[0]+(b[0]-a[0])*q,a[1]+(b[1]-a[1])*q); m.tube((p[0],p[1],z+s),(p[0],p[1]+0.85,z+s),0.018,'gelcoat',STEEL,3)
def rope(m,a,b,sag=0.35,r=0.022,tint=(1.05,1.03,0.95),n=5):
    """a mooring line: it hangs"""
    P=[tuple(a[i]+(b[i]-a[i])*t-(sag*4*t*(1-t) if i==1 else 0) for i in range(3)) for t in [j/n for j in range(n+1)]]
    for p,q in zip(P[:-1],P[1:]): m.tube(p,q,r,'canvas',tint,3)
def lines(m,y0,y1,reach,B,x=0.2,w=0.38,tint=(1.05,1.03,0.95)):
    """the stern's mooring lines: one straight, one across on each side"""
    r=0.024 if B>6 else 0.016
    for s in(-1,1): rope(m,(x,y0,s*B*w),(-reach-0.5,y1,s*B*0.60),0.30,r,tint); rope(m,(x,y0,s*B*(w-.03)),(-reach-0.5,y1,-s*B*0.16),0.42,r,tint)
def fenders(m,L,B,y,n,r=0.22,**k):
    P=plan(L,B,1.0,**k)
    for i in range(n):
        x=L*(0.12+0.55*i/max(n-1,1)); z=np.interp(x,[p[0] for p in P],[p[1] for p in P])
        for s in(-1,1): m.lathe((x,y,s*(z+r*0.7)),[(0,0),(r*0.8,r*0.4),(r,r),(r,r*3.2),(r*0.8,r*3.9),(0,r*4.3)],6,'canvas',(0.16,0.2,0.32)); m.tube((x,y+r*4.2,s*(z+r*0.6)),(x,y+r*4.2+0.7,s*z),0.015,'canvas',(0.9,0.9,0.85),3)
def ports(m,L,B,free,y0,y1,u0,u1,n,sheer=0.35,**k):
    """long dark windows in the hull"""
    P=plan(L,B,0.7,**k); X=[p[0] for p in P]; Z=[p[1] for p in P]
    for i in range(n):
        a=u0+(u1-u0)*i/n+0.25; b=u0+(u1-u0)*(i+1)/n-0.25; za,zb=np.interp(a,X,Z)+0.05,np.interp(b,X,Z)+0.05
        ds=0.07*(y1-y0)
        for s in(1,-1):
            q=[(a+0.2,y0,s*(za-ds)),(b-0.35,y0,s*(zb-ds)),(b,y1,s*zb),(a,y1,s*za)]; q=q if s>0 else q[::-1]; m.poly(q,'ship_glass')

def small_motor(name,L,B,free,tiers,kw=None,helipad=False,ports_=None,beach=0.0,fly=None,mast_at=None,mast_h=4.0,tender=False,sheer=0.35,stripe=None,gang=4.5,pool_=False,rays=12):
    """a motor yacht. tiers: [(x aft, x front, half beam, storey, nose, roof aft overhang, rake)...] in metres"""
    m=Mesh(name); kw=kw or {}; sh=hull(m,L,B,free,sheer,bulwark=0.75 if L>25 else 0.35,**kw); y=free; aft=max(beach,0)
    deck(m,L,B,y,sh,'teak',TEAK,0.12,**kw)
    # stern: a bathing platform with steps up to the main deck
    pb=B*0.42; m.box(-beach,0.4,0.35,0.6,-pb,pb,'teak',TEAK,'r') if beach else None
    if beach:
        m.box(-beach,0.1,0.05,0.36,-pb,pb,'gelcoat',GEL,'ur')
        for s in(-1,1):
            k=max(3,int((free-0.6)/0.3))
            for i in range(k): m.box(-1.5+1.6*i/k,0.35,0.6+(free-0.6)*i/k,0.6+(free-0.6)*(i+1)/k,s*pb*0.72-0.55,s*pb*0.72+0.55,'teak',TEAK,'rd')
        m.poly([(-0.02,0.7,-pb*0.45),(-0.02,0.7,pb*0.45),(-0.12,free-0.1,pb*0.45),(-0.12,free-0.1,-pb*0.45)],'gelcoat',GREY,paint=1.0)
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
        for j in range(24): a,b=-2*math.pi*j/24,-2*math.pi*(j+1)/24; m.poly([(c[0]+R0*.9*math.cos(a),c[1]+0.03,R0*.9*math.sin(a)),(c[0]+R0*math.cos(a),c[1]+0.03,R0*math.sin(a)),(c[0]+R0*math.cos(b),c[1]+0.03,R0*math.sin(b)),(c[0]+R0*.9*math.cos(b),c[1]+0.03,R0*.9*math.sin(b))],'gelcoat',(1.2,1.1,0.3))
        for a in((-1.2,1.2,-0.18,0.18),(-1.2,-0.8,-1.0,1.0),(0.8,1.2,-1.0,1.0)): m.box(c[0]+a[0],c[0]+a[1],c[1]+0.03,c[1]+0.04,a[2],a[3],'gelcoat',(1.25,1.25,1.25),'d')
    elif L>15: pad(m,xf+fd*0.22,free+0.02,0,B*0.34,fd*0.22); L>25 and sofa(m,xf+fd*0.07,free,0,B*0.4,0.8,1)
    for s in(-1,1): m.box(L*0.93-0.5,L*0.93,free,free+0.5,s*0.45-0.2,s*0.45+0.2,'gelcoat',GREY,'d')
    if L>25: m.tube((L*0.965,sh(L*0.965),0),(L*0.965,sh(L*0.965)+2.2,0),0.05,'gelcoat',GEL,4)
    if L<=25: bow_rail(m,L,B,sh,L*0.42,L*0.985,0.62,**kw)
    if tender:
        tx=xf+fd*0.34 if not helipad else tiers[1][0]-tiers[1][5]*0.2
        rib(m,(tx-2.6,(free+0.25) if not helipad else free+tiers[0][3]+0.5,B*0.12 if not helipad else B*0.2),5.2 if L>50 else 4.0); m.tube((tx,free,-B*0.12),(tx+0.2,free+2.4,-B*0.12),0.13,'gelcoat',GEL,6); m.tube((tx+0.2,free+2.4,-B*0.12),(tx,free+2.6,B*0.14),0.10,'gelcoat',GEL,5)
    if ports_: ports(m,L,B,free,*ports_,sheer=sheer,**kw)
    if stripe:                                                 # an accent line in the instance's colour under the first deck
        o=offset(bullet(*[tiers[0][j] for j in(0,1,2,2,4)]),0.02)
    ensign(m,0.25,free+0.2,0,1.0 if L<25 else 1.5); fenders(m,L,B,0.5 if L<25 else 0.9,3 if L<25 else 5,0.17 if L<25 else 0.3,**kw)
    if gang: gangway(m,free*0.9 if L<40 else free*0.75,2.15 if L>20 else 0.95,gang,B*0.18 if L<40 else -B*0.24); lines(m,free+0.2,2.1 if L>20 else 0.9,gang,B)
    return out(name,[m],L,rays)
# ---- the big yachts ----------------------------------------------------------------------------------------------------
SPOT={}                                                         # kind: places for people
VARN=(0.50,0.25,0.13); CREAM=(1.20,1.15,1.03); LEAF=(0.42,0.62,0.30)
def acc(m,f,*a,**k):
    """draws something in the accent colour"""
    p=m.paint; m.paint=0.5; f(m,*a,**k); m.paint=p
def soft(m,x0,x1,y0,y1,z0,z1,tint=CREAM,r=0.07):
    """an upholstered block: rounded upper edges"""
    q=lambda e:[(x0+e,z1-e),(x1-e,z1-e),(x1-e,z0+e),(x0+e,z0+e)]; R=[[(x,y,z) for x,z in q(e)] for e,y in((0,y0),(0,y1-r),(r,y1))]; m.loft(R,'canvas',tint,True); m.poly([(x,y1,z) for x,z in q(r)],'canvas',tint)
def couch(n,x,y,z,w,d=0.95,face=1,pill=True):
    """a sofa across the boat, w wide, its back away from `face` (+1 = one looks to the bow); white base, cushions, a few in the accent colour"""
    b=x-face*d/2; n.box(x-d/2,x+d/2,y+0.05,y+0.24,z-w/2,z+w/2,'gelcoat',GEL,'d'); k=max(1,round(w/0.95))
    for i in range(k): z0=z-w/2+w*i/k; soft(n,x-d/2,x+d/2,y+0.24,y+0.45,z0+.01,z0+w/k-.01); soft(n,min(b,b+face*.24),max(b,b+face*.24),y+0.45,y+0.82,z0+.02,z0+w/k-.02)
    if pill:
        for i in range(k):
            if i%2==0 or k<3: z0=z-w/2+w*(i+.5)/k; acc(n,soft,min(b+face*.24,b+face*.40),max(b+face*.24,b+face*.40),y+0.46,y+0.80,z0-.2,z0+.2,W,0.1)
def side_couch(n,x0,x1,y,z,s,d=0.85):
    """a sofa along the side s"""
    n.box(x0,x1,y+0.05,y+0.24,min(z,z-s*d),max(z,z-s*d),'gelcoat',GEL,'d'); k=max(1,round((x1-x0)/0.95))
    for i in range(k): a=x0+(x1-x0)*i/k; e=a+(x1-x0)/k; soft(n,a+.01,e-.01,y+0.24,y+0.45,min(z,z-s*d),max(z,z-s*d)); soft(n,a+.02,e-.02,y+0.45,y+0.8,min(z,z-s*.22),max(z,z-s*.22))
def lounger(n,x,y,z,face=1,towel=True):
    """a sun bed, the head end away from `face`"""
    f=lambda a,b:(min(x+face*a,x+face*b),max(x+face*a,x+face*b)); n.box(*f(-.95,.95),y+0.18,y+0.24,z-.33,z+.33,'gelcoat',GREY,''); [n.box(*f(a,a+.05),y,y+.18,z-.3,z+.3,'gelcoat',GREY,'ud') for a in(-.8,.75)]
    soft(n,*f(-.35,.95),y+0.24,y+0.34,z-.33,z+.33,CREAM,.04); q=[(x-face*.95,y+.62,z-.33),(x-face*.95,y+.62,z+.33),(x-face*.33,y+.34,z+.33),(x-face*.33,y+.34,z-.33)]; q=q if norm(cross(sub(q[1],q[0]),sub(q[2],q[0])))[1]>0 else q[::-1]; n.poly(q,'canvas',CREAM); n.poly([(a,b-.08,c) for a,b,c in q[::-1]],'canvas',mul(CREAM,.8))
    if towel: acc(n,soft,*f(.45,.62),y+.33,y+.47,z-.27,z+.27,W,.06)
def plant(n,x,y,z,k=1.0,bloom=None,seed=[0]):
    """a square pot with a clipped or a loose bush, some in flower"""
    seed[0]+=1; e=seed[0]; n.box(x-.21*k,x+.21*k,y,y+.42*k,z-.21*k,z+.21*k,'gelcoat',(1.12,1.10,1.05) if e%3 else (.34,.35,.37),'ud'); K=8
    for q,(dx,dz,r,h0) in enumerate(((0,0,.30,.34),(.13,.08,.20,.62),(-.11,-.10,.19,.56))):
        w=lambda j,i:r*(1+.22*math.sin(j*2.7+i*1.9+q*3+e)); R=[[(x+(dx+w(j,i)*c*math.cos(-2*math.pi*j/K))*k,y+(h0+r*u)*k,z+(dz+w(j,i)*c*math.sin(-2*math.pi*j/K))*k) for j in range(K)] for i,(c,u) in enumerate(((.55,0),(1.0,.45),(.95,.95),(.55,1.4),(.02,1.6)))]; n.loft(R,'grass',(.62,.74,.46),False,tile=.7)
    if bloom:
        for i in range(11): a=i*2.4; r=(.24+.10*(i%3)/2)*k; u=y+(.55+.36*((i*7)%5)/4)*k; g=.032*k; X,Z=x+r*math.cos(a),z+r*math.sin(a); n.lathe((X,u,Z),[(0,-g),(g*1.3,0),(0,g)],4,'canvas',bloom)
def dining(n,x,y,w,d=1.15,chairs=True):
    """a long table across the boat, laid, with chairs and flowers"""
    K=14; n.lathe((x,y+.70,0),[(1.0,0),(1.0,.05)],K,'teak',(1.25,.95,.7),True,sx=d/2,sz=w/2); n.poly([(x+d/2*math.cos(-2*math.pi*j/K),y+.75,w/2*math.sin(-2*math.pi*j/K)) for j in range(K)],'teak',(1.3,1.05,.8)); [n.lathe((x,y,s*w*.25),[(.30,0),(.10,.1),(.09,.70)],7,'gelcoat',STEEL) for s in(-1,1)]
    k=max(2,int(w/.85))
    for i in range(k):
        z=(i-(k-1)/2)*w*.78/max(k-1,1)
        for s in(-1,1):
            e=math.sqrt(max(1-(z/(w/2))**2,.1)); X=x+s*(d/2*e+.28); n.poly([(x+s*(d/2*e-.22)+.13*math.cos(-2*math.pi*j/6),y+.765,z+.13*math.sin(-2*math.pi*j/6)) for j in range(6)],'gelcoat',(1.35,1.35,1.33))
            if chairs: soft(n,X-.24,X+.24,y+.40,y+.50,z-.24,z+.24,CREAM,.04); n.box(X-.22,X+.22,y+.36,y+.40,z-.22,z+.22,'gelcoat',VARN,'u'); [n.box(X+a-.02,X+a+.02,y,y+.36,z+b-.02,z+b+.02,'gelcoat',VARN,'ud') for a in(-.2,.2) for b in(-.2,.2)]; b=X+s*.23; soft(n,b-.04,b+.04,y+.5,y+.88,z-.23,z+.23,CREAM,.03)
    n.lathe((x,y+.75,0),[(.06,0),(.10,.12),(.05,.24)],6,'gelcoat',(1.2,1.25,1.3)); n.lathe((x,y+.93,0),[(.05,0),(.17,.08),(.16,.2),(0,.28)],7,'canvas',(1.2,.75,.85)); [n.lathe((x,y+.75,s*w*.27),[(.03,0),(.04,.18),(0,.2)],5,'gelcoat',(1.0,1.15,1.1)) for s in(-1,1)]
def plate(m,P,z0,z1,layer='gelcoat',tint=GEL,paint=None):
    """an upright slab along the boat: its outline (x, y), counter-clockwise seen from +z, between z0 < z1"""
    m.poly([(x,y,z1) for x,y in P],layer,tint,paint=paint); m.poly([(x,y,z0) for x,y in P[::-1]],layer,tint,paint=paint); n=len(P)
    for i in range(n): a,b=P[i],P[(i+1)%n]; m.poly([(a[0],a[1],z1),(a[0],a[1],z0),(b[0],b[1],z0),(b[0],b[1],z1)],layer,tint,paint=paint)
def doors(n,x,y,h,w,k=4):
    """the saloon's sliding doors in the after wall: tall panes with curtains, slim frames, a sill"""
    with n.wall((x-.03,-w),(x-.03,w),y):
        for i in range(k): u0,u1=2*w*i/k,2*w*(i+1)/k; n.poly([(u0,.06,0),(u1,.06,0),(u1,h,0),(u0,h,0)],'curtain',(1.15,1.02,.82),[(i*.5,1),(i*.5+.5,1),(i*.5+.5,0),(i*.5,0)]); n.box(u0-.03,u0+.03,.06,h,0,.05,'gelcoat',(.5,.52,.55),'bud')
        n.box(-.12,2*w+.12,h,h+.10,0,.08,'gelcoat',(.5,.52,.55),'b'); n.box(-.12,-.02,0,h,0,.08,'gelcoat',(.5,.52,.55),'bud'); n.box(2*w-.02,2*w+.12,0,h,0,.08,'gelcoat',(.5,.52,.55),'bud')
def lamps(n,x0,x1,y,hw,dx=1.5,dz=1.5):
    """down lights in a deck's ceiling, seen from the quay"""
    for i in range(max(1,int((x1-x0)/dx))):
        for j in range(-int(hw/dz),int(hw/dz)+1): x,z=x0+(i+.5)*dx,j*dz; n.poly([(x-.07,y,z-.07),(x+.07,y,z-.07),(x+.07,y,z+.07),(x-.07,y,z+.07)],'gelcoat',(2.0,1.9,1.6))
def handrail(n,o,y,x_to,h=0.95,inset=0.12,tint=VARN):
    """the varnished cap on a railing and its stanchions"""
    r=offset(o,-inset); k=len(r)
    for i in range(k):
        a,b=r[i],r[(i+1)%k]
        if max(a[0],b[0])>x_to: continue
        n.tube((a[0],y+h,a[1]),(b[0],y+h,b[1]),.035,'teak',tint,5); L=math.hypot(b[0]-a[0],b[1]-a[1]); q=max(1,round(L/1.5))
        for j in range(q): t=j/q; x,z=a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t; n.tube((x,y,z),(x,y+h,z),.022,'gelcoat',STEEL,4)
def shade(m,n,x0,x1,y,hw,h=2.3,sag=0.28):
    """an awning in the accent colour on four poles"""
    K=6; f=lambda i,j:(x0+(x1-x0)*i/K,y+h-sag*4*(i/K)*(1-i/K)*.5-sag*.5*(1-(j-1)**2)+(.25*i/K),(-1+j)*hw)
    for i in range(K):
        for j in(0,1): q=[f(i,j),f(i,j+1),f(i+1,j+1),f(i+1,j)]; m.poly(q,'canvas',W,paint=.5); m.poly(q[::-1],'canvas',(.8,.8,.8),paint=.5)
    for i in(0,K):
        for j in(0,2): p=f(i,j); n.tube((p[0],y,p[2]),p,.035,'gelcoat',STEEL,5)
def jetski(n,x,y,z,yaw=0.0):
    with n.yaw((x,y,z),yaw):
        R=[[(-1.3,.12,.40),(.7,.12,.40),(1.45,.30,.05),(1.45,.30,-.05),(.7,.12,-.40),(-1.3,.12,-.40)],[(-1.35,.48,.50),(.7,.52,.50),(1.6,.72,.06),(1.6,.72,-.06),(.7,.52,-.50),(-1.35,.48,-.50)],[(-1.1,.60,.30),(.6,.80,.32),(1.2,.86,.05),(1.2,.86,-.05),(.6,.80,-.32),(-1.1,.60,-.30)]]
        n.loft(R[:2],'gelcoat',(1.2,1.2,1.2),False); acc(n,lambda m:m.loft(R[1:],'gelcoat',W,False)); n.poly(R[2],'gelcoat',DARK); soft(n,-1.0,.25,.58,.92,-.17,.17,(.22,.22,.24),.08); n.box(.35,.5,.8,1.12,-.05,.05,'gelcoat',DARK,'d'); n.tube((.42,1.12,-.36),(.42,1.12,.36),.025,'gelcoat',DARK,4)
TRANSOM={}                                                      # kind: what harbour.py needs for the name on the stern: (x at y0, y0, slope, y of the letters, half width)
def stern(m,n,name,L,B,free,bul,beach,xs,kw,door=1.0,name_y=None):
    """the after end below the main deck: a teak platform, stairs on both sides between sculpted wings, the garage door"""
    hb=B/2*kw.get('stern',.9); wt=.24; sw=1.05 if L>40 else .80; pw=hb*.95; c=.7; y0=.62
    P=orient([(xs,pw),(-beach+c,pw),(-beach+c*.3,pw-c*.3),(-beach,pw-c),(-beach,-pw+c),(-beach+c*.3,-pw+c*.3),(-beach+c,-pw),(xs,-pw)])
    m.sweep(P,.06,[(-.35,0),(0,.22),(0,.46),(-.05,.52)],'gelcoat',GEL); m.flat(offset(P,-.05),.58,'gelcoat',GEL); m.flat(offset(P,-.24),.60,'teak',TEAK); [n.tube((-beach+.1,.30,s*pw*.5-1.2),(-beach+.1,.30,s*pw*.5+1.2),.05,'gelcoat',(.2,.22,.25),5) for s in(-1,1)]
    top=free+bul; K=9; cv=[]                                    # the wings
    for i in range(K+1): t=i/K; e=t*t*(3-2*t); cv.append((xs+.02-(xs+.55)*t,top+(.86-top)*(.75*e+.25*t),hb*(1-.018*t)))
    for s in(-1,1):
        for (xa,ya,za),(xb,yb,zb) in zip(cv[:-1],cv[1:]):
            q=[(xb,.32,s*zb*.93),(xa,.32,s*za*.93),(xa,ya,s*za),(xb,yb,s*zb)]; m.poly(q if s>0 else q[::-1],'gelcoat',GEL,paint=1.0); q=[(xb,.6,s*(zb-wt)),(xa,.6,s*(za-wt)),(xa,ya,s*(za-wt)),(xb,yb,s*(zb-wt))]; m.poly(q[::-1] if s>0 else q,'gelcoat',GEL)
            q=[(xb,yb+.03,s*(zb+.03)),(xa,ya+.03,s*(za+.03)),(xa,ya+.03,s*(za-wt-.02)),(xb,yb+.03,s*(zb-wt-.02))]; m.poly(q if s>0 else q[::-1],'gelcoat',VARN); q=[(xb,yb-.05,s*(zb+.03)),(xa,ya-.05,s*(za+.03)),(xa,ya+.03,s*(za+.03)),(xb,yb+.03,s*(zb+.03))]; n.poly(q if s>0 else q[::-1],'gelcoat',VARN)
        x,y,z=cv[-1]; q=[(x,.32,s*(z*.93-wt+.1)),(x,.32,s*z*.93),(x,y+.03,s*(z+.0)),(x,y+.03,s*(z-wt))]; m.poly(q if s>0 else q[::-1],'gelcoat',GEL,paint=1.0)
        zi=s*(hb-wt-sw/2); k=max(4,round((free-y0)/.25)); r=(xs-.2)/k      # the stairs
        for i in range(k):
            xa=.2+r*i; yb=y0+(free-y0)*(i+1)/k; m.box(xa,xs+.05,yb-(free-y0)/k,yb,zi-sw/2,zi+sw/2,'gelcoat',GEL,'rdfb'); m.poly([(xa+.02,yb+.012,zi-sw/2),(xa+.02,yb+.012,zi+sw/2),(xa+r+.03,yb+.012,zi+sw/2),(xa+r+.03,yb+.012,zi-sw/2)],'teak',TEAK)
        n.tube((.25,y0+.95,s*(hb-wt-sw)),(xs,free+.95,s*(hb-wt-sw)),.028,'gelcoat',STEEL,5); [n.tube((.25+(xs-.25)*t,y0+(free-y0)*t,s*(hb-wt-sw)),(.25+(xs-.25)*t,y0+(free-y0)*t+.95,s*(hb-wt-sw)),.022,'gelcoat',STEEL,4) for t in(0,.33,.66,1)]
    cw=hb-wt-sw-.02; yt=free+.40; sl=.30; f=lambda u,y,o=0:(.35+sl*(y-y0)-o*.958,y+o*.287,u); ch=.30
    A=lambda y:[(xs+.3,y,cw),(f(0,y)[0]+ch,y,cw),(f(0,y)[0],y,cw-ch),(f(0,y)[0],y,-cw+ch),(f(0,y)[0]+ch,y,-cw),(xs+.3,y,-cw)]
    R=[A(y0-.05),A(yt)]; 
    if area2([(p[0],p[2]) for p in R[0]])>0: R=[r[::-1] for r in R]
    m.loft(R,'gelcoat',GEL,False,paint=1.0); m.poly([(p[0],yt,p[2]) for p in R[1]],'gelcoat',GEL)
    def bar(u0,y1,u1,y2,w=.025,o=.012,t=(.12,.13,.15),lay='gelcoat'):
        """a thin line on the transom"""
        q=[f(u0-(w if u0==u1 else 0),y1-(w if y1==y2 else 0),o),f(u1+(w if u0==u1 else 0),y1-(w if y1==y2 else 0),o),f(u1+(w if u0==u1 else 0),y2+(w if y1==y2 else 0),o),f(u0-(w if u0==u1 else 0),y2+(w if y1==y2 else 0),o)]; n.poly(q,lay,t)
    dw=(cw-ch)*.88*door; bar(-dw,y0+.12,-dw,free-.05); bar(dw,y0+.12,dw,free-.05); bar(-dw,free-.05,dw,free-.05); bar(-dw,y0+.12,dw,y0+.12); [bar(u-.35,free+.12,u+.35,free+.12,.03,.02,STEEL) for u in(-dw*.55,dw*.55)]
    TRANSOM[name]=(.35,y0,sl,y0+(free-y0)*.60,dw)
    pd=(f(0,yt)[0]+.15,xs+.2); k=max(2,round(2*cw/.95))         # the sun pad on top, bolsters at its fore end
    for i in range(k): z=-cw+.1+(2*cw-.2)*i/k; e=(2*cw-.2)/k; soft(n,pd[0],pd[1]-.3,yt,yt+.20,z+.01,z+e-.01); i%2==0 and acc(n,soft,pd[1]-.55,pd[1]-.32,yt+.20,yt+.42,z+.15,z+e-.15,W,.1)
    soft(n,pd[1]-.3,pd[1],yt,yt+.55,-cw+.1,cw-.1); bz=[(pd[0]-.08,cw-.05),(pd[0]-.08,-cw+.05)]; n.card(bz[1],bz[0],yt,.55,'rail',(1.05,1.06,1.08))
    return xs+.3,cw
def motor(name,L,B,free,tiers,kw=None,helipad=False,ports_=None,beach=2.0,fly=None,mast_at=None,mast_h=4.0,tender=False,sheer=0.35,gang=4.5,rays=12,sup=GEL,flag='mc',awn=None,ski=0,boot=(0.42,0.08,0.07),work=False,band=(0.24,0.84)):
    """a big motor yacht. tiers: [(x aft, x front, half beam, storey, nose, roof aft overhang, rake)...] in metres"""
    m=Mesh(name); n=Mesh(name+'_near'); sp=SPOT.setdefault(name,[]); sp.clear(); bul=.75; run=(free-.62)*1.12; xs=.2+run; kw=dict(kw or {},x0=xs); hb=B/2*kw.get('stern',.9)
    sh=hull(m,L,B,free,sheer,bulwark=bul,boot=boot,**kw); y=free; deck(m,L,B,y,sh,'teak',TEAK,.10,**kw)
    top=plan(L,B,1.0,**kw); ins=[(x-(.12 if x>L*.9 else 0),max(z-.16,0)) for x,z in top]      # the bulwark's inside and its cap
    for s in(1,-1):
        for i in range(len(top)-1):
            (xa,za),(xb,zb),(ia,ja),(ib,jb)=top[i],top[i+1],ins[i],ins[i+1]; q=[(ia,free,s*ja),(ib,free,s*jb),(ib,sh(xb),s*jb),(ia,sh(xa),s*ja)]; m.poly(q[::-1] if s>0 else q,'gelcoat',GEL); q=[(xa,sh(xa)+.03,s*(za+.04)),(xb,sh(xb)+.03,s*(zb+.04)),(ib,sh(xb)+.03,s*(jb-.03)),(ia,sh(xa)+.03,s*(ja-.03))]; m.poly(q if s>0 else q[::-1],'gelcoat',VARN)
    rub=[[(x,sh(x)*v,z+.05) for x,z in plan(L,B,v,**kw)] for v in(.70,.735)]      # a steel rubbing strake
    for s in(1,-1):
        for i in range(len(rub[0])-1): q=[rub[0][i],rub[0][i+1],rub[1][i+1],rub[1][i]]; q=[(a,b,s*c) for a,b,c in q]; m.poly(q if s>0 else q[::-1],'gelcoat',STEEL)
    xd,cw=stern(m,n,name,L,B,free,bul,beach,xs,kw)
    big=L>40; t_=.24; o=None; Y=[]
    for i,(x0,x1,h_,h,nose,oa,rk) in enumerate(tiers):
        r=bullet(x0,x1,h_,h_*.97,nose); house(m,r,y,h,rk,.18+.06*i,(.30,.82) if i==0 else band,tint=sup); lastt=i==len(tiers)-1
        o=roof(m,shrink(r,rk*.8,.18+.06*i),y+h,.55,oa,t_,'teak' if not lastt or big or fly else 'gelcoat',sup,TEAK if not lastt or big or fly else None)
        a=x0-oa; Y.append((y,a,x0,h_,h,o)); lamps(n,a+.6,x0,y+h-.012,h_*.8); doors(n,x0,y,min(h*.84,2.25),h_*.72)
        for s in(-1,1): z=s*h_; plate(m,[(x0+.05,y),(x0+.05,y+h),(x0-oa*.52,y+h),(x0-oa*.40,y+h*.72),(x0-oa*.20,y+h*.38),(x0-oa*.17,y)],min(z,z-s*.16),max(z,z-s*.16),'gelcoat',sup); m.tube((a+.75,y-.1,s*h_*.88),(a+1.0,y+h+.05,s*h_*.90),.08,'gelcoat',STEEL,6)
        k=len(r)                                                # window posts
        for j in range(k):
            p,q=r[j],r[(j+1)%k]; l=math.hypot(q[0]-p[0],q[1]-p[1])
            if l<1.6 or (abs(p[0]-x0)<.1 and abs(q[0]-x0)<.1): continue
            g=(.30,.82) if i==0 else band
            with n.wall(p,q,y):
                for e in range(1,int(l/2.1)): u=l*e/int(l/2.1); n.poly([(u-.04,h*g[0],.02-(.18+.06*i)*g[0]),(u+.04,h*g[0],.02-(.18+.06*i)*g[0]),(u+.04,h*g[1],.02-(.18+.06*i)*g[1]),(u-.04,h*g[1],.02-(.18+.06*i)*g[1])],'gelcoat',(.16,.17,.19))
        y+=h+t_; xt=(max(p[0] for p in o)*.4+min(p[0] for p in o)*.6) if lastt and not fly else x1-nose*.9; rails(m,o,y,.95,.12,x_to=xt); handrail(n,o,y,min(xt,x0+6))
    # life on the after decks
    y0,a,x0,h_,h,_=Y[0]; d0=xd+.2
    if work:                                                    # an explorer's working deck: tender on chocks, crane, toys, boxes
        rib(m,(d0+.8,free+.35,-B*.16),7.0); m.tube((d0+4.2,free,B*.30),(d0+4.2,free+3.0,B*.30),.20,'gelcoat',GEL,8); m.tube((d0+4.2,free+3.0,B*.30),(d0+.4,free+3.7,-B*.02),.13,'gelcoat',GEL,6); m.tube((d0+4.2,free+1.6,B*.30),(d0+2.5,free+3.2,B*.16),.06,'gelcoat',STEEL,5); jetski(n,d0+1.6,free+.05,B*.27,8); jetski(n,d0+6.6,free+.05,B*.27,4); [n.box(d0+8+e*1.3,d0+9.1+e*1.3,free,free+.7,-B*.34,-B*.22,'gelcoat',(1.1,1.1,1.08),'d') for e in(0,1)]
        sp+=[[d0+.5,free,B*.1,180,0],[d0+7.5,free,B*.05,150,0]]
    else:
        ln=x0-d0; couch(n,d0+.55,free,0,min(cw*1.8,h_*1.5)); dining(n,d0+ln*.50 if ln>4.5 else d0+2.3,free,min(h_*1.25,4.6 if big else 3.2)); [plant(n,d0+.4,free,s*(hb-.75),1.0,(1.15,.35,.50)) for s in(-1,1)]; [plant(n,x0-.5,free,s*h_*.86,1.25) for s in(-1,1)]
        sp+=[[d0+.6,free,z,0,1] for z in(-1.0,.9)]+[[d0+ln*.5+1.2,free,h_*.55,200,0],[d0+ln*.5-.6,free,-h_*.62,170,0],[x0-.9,free,.4,180,0]]
    sp+=[[1.5,free+.6,cw*.5,180,1],[-beach*.4,.6,-cw*.4,180,0]]
    for i in range(1,len(Y)):
        y1,a1,x1_,h1,hh,_=Y[i]; e=Y[i-1][1]+.4; ln=x1_-e; s=1 if i%2 else -1                 # the deck above: its open part runs from the overhang's edge to the next house
        if ln>3.0:
            couch(n,e+.75,y1,0,h1*1.35); ln>5 and side_couch(n,e+1.6,e+1.6+min(ln*.35,2.8),y1,s*h1*.80,s); 
            if i==1 and ln>6: dining(n,e+ln*.58,y1,min(h1*1.1,3.6))
            else: n.lathe((e+2.2,y1,0),[(.35,0),(.12,.08),(.12,.40),(.55,.42),(.55,.47)],10,'gelcoat',GEL); n.poly([(e+2.2+.55*math.cos(-2*math.pi*j/10),y1+.47,.55*math.sin(-2*math.pi*j/10)) for j in range(10)],'teak',(1.25,1.0,.8))
            [plant(n,e+.6,y1,q*h1*.90,.9,(1.25,1.2,1.1) if i%2 else (1.1,.25,.35)) for q in(-1,1)]; sp+=[[e+.25,y1,h1*.45,180,0],[e+.25,y1,h1*.45+.7,190,0],[e+.8,y1,-h1*.3,0,1],[e+ln*.5,y1,-h1*.7,120,0]]
            [n.tube((e+ln*.72,y1+.55,q*(h1+.10)),(e+ln*.72+1.05,y1+.55,q*(h1+.10)),.27,'gelcoat',GEL,8) for q in(-1,1)]          # life rafts in their canisters
    x0,x1,h_,h,nose,oa,rk=tiers[-1]; X=mast_at if mast_at is not None else x0+(x1-x0)*.5; e=min(p[0] for p in o)
    if fly:                                                     # the open bridge: screen, seats, a wing on four legs
        f0,f1,fb=fly; sc=bullet(f0,f1,fb,fb*.92,(f1-f0)*.35); m.loft([[(p[0],y,p[1]) for p in sc],[(p[0],y+.55,p[1]) for p in shrink(sc,.3,.05)]],'gelcoat',sup,True); m.loft([[(p[0],y+.55,p[1]) for p in sc if p[0]>f1-(f1-f0)*.5],[(p[0]-.45,y+1.05,p[1]*.95) for p in sc if p[0]>f1-(f1-f0)*.5]],'ship_glass',W,True,closed=False)
        couch(n,f0+.7,y,0,fb*1.5); n.box(f0+1.7,f0+2.4,y+.62,y+.68,-fb*.4,fb*.4,'teak',(1.2,.95,.75),''); n.box(f0+1.95,f0+2.15,y,y+.62,-.1,.1,'gelcoat',GREY,'ud'); soft(n,f1-(f1-f0)*.42,f1-(f1-f0)*.42+.6,y,y+.9,-fb*.65,-fb*.05); soft(n,f1-(f1-f0)*.42,f1-(f1-f0)*.42+.6,y,y+.9,fb*.05,fb*.65); n.box(f1-(f1-f0)*.28,f1-(f1-f0)*.2,y,y+1.0,-fb*.6,fb*.6,'gelcoat',DARK,'d')
        hz=(f0+(f1-f0)*.12,f1-(f1-f0)*.30); H=orient([(hz[0],fb*.9),(hz[1]-.5,fb*.95),(hz[1],fb*.6),(hz[1],-fb*.6),(hz[1]-.5,-fb*.95),(hz[0],-fb*.9)]); m.sweep(H,y+2.05,[(-.25,0),(0,.07),(0,.13),(-.2,.20)],'gelcoat',sup); m.flat(offset(H,-.2),y+2.25,'gelcoat',sup); m.flat(offset(H,-.25),y+2.05,'gelcoat',mul(sup,.9),down=True); [m.tube((x,y+.3,s*fb*.92),(x-.35,y+2.1,s*fb*.86),.08,'gelcoat',sup,5) for x in(hz[0]+.7,hz[1]-.2) for s in(-1,1)]; mast(m,(hz[0]+hz[1])/2+.6,y+2.2,mast_h*.55,fb*.45); [lounger(n,e+1.2,y,s*fb*.55,1) for s in(-1,0,1)] if f0-e>2.6 else None; sp+=[[f0+.8,y,.6,0,1],[f0+3.0,y,-fb*.5,40,0],[e+.6,y,fb*.6,180,0]]
    else:
        mast(m,X,y,mast_h,min(h_*.6,2.4)); w=x0-e; [lounger(n,e+1.5,y,(j-1.5)*h_*.42,1) for j in range(4)]; r=x0+(x1-x0)*.24; m.lathe((r,y,0),[(1.45,0),(1.45,.60),(1.1,.60),(1.1,.3)],14,'gelcoat',GEL); m.poly([(r+1.1*math.cos(-2*math.pi*j/12),y+.45,1.1*math.sin(-2*math.pi*j/12)) for j in range(12)],'mosaic',(1.3,1.3,1.3)); [soft(n,r+1.6,r+3.2,y,y+.4,s*h_*.42-.8,s*h_*.42+.8) for s in(-1,1)]; sp+=[[e+.4,y,h_*.3,180,0],[e+.4,y,-h_*.5,175,0],[e+1.6,y,h_*.2,180,1]]
    if awn: shade(m,n,awn[0],awn[1],Y[awn[3]][0] if awn[3]<len(Y) else y,awn[2])
    # foredeck
    xf=max(p[0] for p in bullet(*[tiers[0][j] for j in(0,1,2,2,4)])); fd=L-xf
    if helipad:
        c=(xf+fd*.45,free+.02); m.poly([(c[0]+fd*.26*math.cos(-2*math.pi*j/24),c[1]+.01,fd*.26*math.sin(-2*math.pi*j/24)) for j in range(24)],'gelcoat',(.55,.58,.6)); R0=fd*.24
        for j in range(24): a,b=-2*math.pi*j/24,-2*math.pi*(j+1)/24; m.poly([(c[0]+R0*.9*math.cos(a),c[1]+.03,R0*.9*math.sin(a)),(c[0]+R0*math.cos(a),c[1]+.03,R0*math.sin(a)),(c[0]+R0*math.cos(b),c[1]+.03,R0*math.sin(b)),(c[0]+R0*.9*math.cos(b),c[1]+.03,R0*.9*math.sin(b))],'gelcoat',(1.2,1.1,.3))
        for a in((-1.2,1.2,-.18,.18),(-1.2,-.8,-1.0,1.0),(.8,1.2,-1.0,1.0)): m.box(c[0]+a[0],c[0]+a[1],c[1]+.03,c[1]+.04,a[2],a[3],'gelcoat',(1.25,1.25,1.25),'d')
    else:
        x=xf+fd*.16; k=max(2,round(B*.36/.9)); [soft(m,x,x+fd*.20,free,free+.35,-B*.18+B*.36*i/k+.01,-B*.18+B*.36*(i+1)/k-.01) for i in range(k)]; acc(n,soft,x-.05,x+.3,free+.35,free+.55,-B*.17,B*.17,W,.1); [soft(n,x+fd*.24,x+fd*.24+.8,free,free+.45,s*B*.10-.7,s*B*.10+.7) for s in(-1,1)]
    for s in(-1,1): m.box(L*.93-.5,L*.93,free,free+.5,s*.45-.2,s*.45+.2,'gelcoat',GREY,'d')
    for s in(-1,1):                                             # the anchors in their pockets
        P1,P2=plan(L,B,.62,**kw),plan(L,B,.85,**kw); xa=L*.90; za,zb=np.interp(xa,[p[0] for p in P1],[p[1] for p in P1]),np.interp(xa,[p[0] for p in P2],[p[1] for p in P2]); xb=xa+1.3; zc,zd=np.interp(xb,[p[0] for p in P1],[p[1] for p in P1]),np.interp(xb,[p[0] for p in P2],[p[1] for p in P2]); q=[(xa,sh(xa)*.62,s*(za+.05)),(xb,sh(xb)*.62,s*(zc+.05)),(xb,sh(xb)*.85,s*(zd+.05)),(xa,sh(xa)*.85,s*(zb+.05))]; m.poly(q if s>0 else q[::-1],'gelcoat',(.25,.27,.30))
    m.tube((L*.965,sh(L*.965),0),(L*.965,sh(L*.965)+2.4,0),.05,'gelcoat',GEL,4)
    if tender: tx=xf+fd*.34 if not helipad else tiers[1][0]-tiers[1][5]*.2; rib(m,(tx-2.6,(free+.25) if not helipad else free+tiers[0][3]+.5,B*.12 if not helipad else B*.2),5.2 if L>50 else 4.0); m.tube((tx,free,-B*.12),(tx+.2,free+2.4,-B*.12),.13,'gelcoat',GEL,6); m.tube((tx+.2,free+2.4,-B*.12),(tx,free+2.6,B*.14),.10,'gelcoat',GEL,5)
    if ports_: ports(m,L,B,free,*ports_,sheer=sheer,**kw)
    for j in range(ski): jetski(n,-beach*.45,.6,(-1 if j else 1)*cw*.55,170 if j else 190)
    yq=2.12; z=cw*.45; ensign(m,1.2,free+.75,-cw*.55 if big else -cw*.7,1.35 if big else 1.0,flag); fenders(m,L,B,.9,5 if big else 4,.30 if big else .24,**kw)
    y1=free+.45; q=[(-gang,yq,z-.42),(.9,y1,z-.42),(.9,y1,z+.42),(-gang,yq,z+.42)]; q=q if norm(cross(sub(q[1],q[0]),sub(q[2],q[0])))[1]>0 else q[::-1]; m.poly(q,'teak',(1.05,1.0,.92)); m.poly([(a,b-.09,c) for a,b,c in q[::-1]],'gelcoat',GREY)      # the passerelle, a runner in the accent colour
    acc(n,lambda M:M.poly([(a,b+.012,z+(c-z)*.62) for a,b,c in q],'canvas',W))
    for s in(-1,1):
        w=z+s*.42; m.tube((.9,y1-.04,w),(-gang,yq-.04,w),.06,'gelcoat',STEEL,4); n.tube((.9,y1+.95,w),(-gang,yq+.95,w),.022,'gelcoat',STEEL,4)
        for t in(.03,.35,.67,.98): X,Yy=.9-(.9+gang)*t,y1+(yq-y1)*t; n.tube((X,Yy,w),(X,Yy+.95,w),.020,'gelcoat',STEEL,4)
    lines(n,free+.35,yq,gang,B,xs+.1,hb/B-.02,(.16,.20,.34) if L in(60.0,34.0,50.0) else (1.05,1.03,.95)); print(name,'body',m.count(),'near',n.count()); return out(name,[m,n],L,rays)
def rib(m,c,L=5.2):
    """an inflatable tender lying on deck or at the pontoon"""
    with m.push(c):
        r=0.24; b=L*0.17; P=[(0.1,b),(L*0.65,b),(L*0.85,b*0.7),(L*0.97,b*0.25),(L*0.97,-b*0.25),(L*0.85,-b*0.7),(L*0.65,-b),(0.1,-b)]
        for i in range(len(P)-1): m.tube((P[i][0],0.45+0.10*(P[i][0]/L)**2,P[i][1]),(P[i+1][0],0.45+0.10*(P[i+1][0]/L)**2,P[i+1][1]),r,'canvas',(0.42,0.44,0.47),6)
        m.flat(orient(P),0.40,'gelcoat',(0.9,0.9,0.92)); m.poly([(0.1,0.3,b),(0.1,-0.02,0),(L*0.75,0.0,0),(L*0.95,0.4,0),(L*0.7,0.35,b)],'gelcoat',GEL); m.poly([(L*0.7,0.35,-b),(L*0.95,0.4,0),(L*0.75,0.0,0),(0.1,-0.02,0),(0.1,0.3,-b)],'gelcoat',GEL)
        m.box(L*0.38,L*0.52,0.4,1.0,-0.32,0.32,'gelcoat',GEL,'d'); m.box(L*0.2,L*0.34,0.4,0.75,-0.4,0.4,'canvas',CUSH,'d'); m.box(-0.35,0.1,0.35,1.05,-0.2,0.2,'gelcoat',DARK,'d')
def out(name,ms,L,rays=12): return save(OUT+'boat_%s.glb'%name,ms,(0,0),rays=rays)

def mega(): return motor('mega',88.0,14.2,3.6,[(20,68,6.1,2.9,9,9.5,1.6),(24,64,5.7,2.8,8,8.5,1.8),(29,60,5.2,2.7,7.5,8.0,2.0),(34,56,4.4,2.6,7,6.0,2.2)],dict(full=0.52,stern=0.93,rake=0.085),helipad=True,ports_=(1.9,2.9,16,66,7),beach=3.4,mast_at=42,mast_h=7.5,tender=True,gang=6.0,flag='red',ski=2,boot=(.10,.12,.16))
def super60(): return motor('super60',60.0,11.0,3.0,[(14,47,4.7,2.7,7,7.5,1.4),(17,44,4.4,2.6,6.5,7.0,1.6),(21,40,3.7,2.5,6,5.0,1.9)],dict(full=0.48,stern=0.92,rake=0.09),ports_=(1.5,2.35,12,46,6),beach=2.6,mast_at=30,mast_h=6.0,tender=True,gang=5.5,flag='red',awn=(16.3,21.5,3.2,3))
def tri45(): return motor('tri45',45.0,8.8,2.5,[(10,35,3.8,2.5,6,6.0,1.6),(13,32,3.5,2.4,5.5,5.5,1.8)],dict(full=0.46,stern=0.92,rake=0.10),ports_=(1.15,1.85,8,34,5),beach=2.2,mast_at=22,mast_h=5.0,tender=True,gang=5.0,ski=1)
def explorer50(): return motor('explorer50',50.0,10.0,2.9,[(21,41,4.3,2.7,3.5,4.6,.5),(22.5,40,4.0,2.6,3.2,4.2,-.5),(25,38,3.4,2.5,3.0,3.4,-.6)],dict(full=0.60,stern=0.94,rake=0.03,fine=1.8,flare=2.6),ports_=(1.4,2.1,18,40,5),beach=1.6,mast_at=32,mast_h=6.5,gang=5.0,sheer=0.55,work=True,flag='blue',boot=(.55,.12,.08),band=(.34,.80),sup=(1.18,1.17,1.12))
def sport34(): return motor('sport34',34.0,7.4,2.0,[(9.5,27.5,3.1,2.25,8.5,5.2,4.2)],dict(full=0.38,stern=0.90,rake=0.15,flare=2.2),ports_=(1.0,1.6,8,25,2),beach=2.4,fly=(8.0,17.0,2.4),mast_h=3.0,gang=4.2,sheer=0.30,ski=1,flag='tri',boot=(.10,.12,.16))
def cruiser28(): return motor('cruiser28',28.0,6.6,1.95,[(7.6,21.5,2.75,2.35,5.0,4.2,2.2)],dict(full=0.40,stern=0.90,rake=0.13,flare=2.2),ports_=(0.95,1.5,8,21,3),beach=1.6,fly=(6.6,16.0,2.35),mast_h=3.4,gang=4.0)
def fly18(): return small_motor('fly18',18.0,4.9,1.45,[(4.6,13.6,2.0,2.0,3.8,2.7,1.9)],dict(full=0.38,stern=0.90,rake=0.14,flare=2.2),ports_=(0.7,1.1,6,13,2),beach=1.3,fly=(4.2,10.0,1.75),mast_h=2.4,gang=3.0,sheer=0.42)
def open12():
    m=Mesh('open12'); L,B=12.0,3.5; kw=dict(full=0.36,stern=0.88,rake=0.16,flare=2.0); sh=hull(m,L,B,1.15,0.38,bulwark=0.15,**kw); deck(m,L,B,0.85,sh,'teak',TEAK,0.16,x1=7.6,**kw); P=[(x,z-0.08) for x,z in inside(L,B,1.36,sh,**kw) if x>=7.2 and z>0.1]; r=P+[(x,-z) for x,z in P[::-1][1:]]; m.flat(orient(r),1.36,'gelcoat',GEL); m.poly([(7.25,0.85,-1.45),(7.25,0.85,1.45),(7.25,1.36,1.5),(7.25,1.36,-1.5)][::-1],'gelcoat',GEL)
    pad(m,8.7,1.36,0,1.8,2.0); m.box(5.0,6.0,0.85,1.95,-0.6,0.6,'gelcoat',GEL,'d'); m.poly([(6.05,1.9,0.75),(6.05,1.9,-0.75),(5.65,2.5,-0.65),(5.65,2.5,0.65)],'ship_glass'); sofa(m,4.2,0.85,0,1.5,0.6,1); sofa(m,1.3,0.85,0,2.2,0.7,1); tab(m,2.4,0.85,0,1.1,0.7)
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
        yb=y+1.6+L*0.012; m.tube((x-0.2,yb,0),(x-boom,yb+0.15,0),r*0.8,'gelcoat' if not wood else 'teak',c,6); m.loft([[(x-0.3-boom*0.95*t,yb+r*0.6+(0.55*a_*(1-0.55*t)+0.06*math.sin(t*40))*(0.5+L/70),bb*(0.5+L/70)*(1-0.4*t)) for a_,bb in((0,.18),(0.5,.24),(1,.0),(0.5,-.24),(0,-.18))] for t in(0,.12,.3,.5,.75,1.0)],'canvas',cover,True)
def sloop(name,L,B,free,mh,boom,gang,crew=True,rays=12):
    m=Mesh(name); kw=dict(full=0.44,stern=0.72,rake=0.16,fine=1.5,flare=2.0); sh=hull(m,L,B,free,0.18,levels=(0,0.14,0.17,0.55,1.0),bulwark=0.12,**kw); 
    P=[(x,z-0.08) for x,z in inside(L,B,free+0.02,sh,**kw) if z>0.1]; r=orient(P+[(x,-z) for x,z in P[::-1]]); m.flat(r,free+0.02,'teak',TEAK)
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
    L,B,free=44.0,7.6,1.9; m=Mesh('ketch'); kw=dict(full=0.45,stern=0.35,rake=0.20,fine=1.6,flare=1.9,over=0.03); sh=hull(m,L,B,free,0.30,levels=(0,0.14,0.18,0.55,1.0),boot=(0.16,0.34,0.24),bulwark=0.35,**kw); P=[(x,z-0.06) for x,z in inside(L,B,free,sh,**kw) if z>0.1]; r=orient(P+[(x,-z) for x,z in P[::-1]]); m.flat(r,free,'teak',TEAK); W1=(0.95,0.48,0.28)
    for x0,x1,h in((9,15,1.1),(19,25,1.0),(28.5,31,0.8)): m.box(x0,x1,free,free+h,-1.35,1.35,'teak',W1,'d'); m.box(x0-0.1,x1+0.1,free+h,free+h+0.08,-1.45,1.45,'gelcoat',GEL,''); [m.poly([(x0+0.4+i*(x1-x0-0.8)/3,free+h*0.35,s*1.37),(x0+0.4+(i+0.75)*(x1-x0-0.8)/3,free+h*0.35,s*1.37),(x0+0.4+(i+0.75)*(x1-x0-0.8)/3,free+h*0.8,s*1.37),(x0+0.4+i*(x1-x0-0.8)/3,free+h*0.8,s*1.37)][::s],'ship_glass') for i in range(3) for s in(-1,1)]
    m.tube((L*0.96,sh(L)-0.1,0),(L+5.0,sh(L)+1.0,0),0.17,'teak',W1,7,0.09); WD=(1.2,0.78,0.48)
    rig(m,L*0.62,free,36.0,13.5,B,L,2,(L+4.7,None),r=0.24,cover=(1.10,1.02,0.86),wood=WD); rig(m,L*0.24,free,27.0,9.0,B,L,1,None,r=0.19,cover=(1.10,1.02,0.86),wood=WD); m.tube((L*0.62,free+35,0),(L*0.24,free+26.5,0),0.03,'gelcoat',STEEL,3); m.tube((L*0.62,free+25,0),(L*0.99,sh(L)+0.2,0),0.03,'gelcoat',STEEL,3)
    bw=[(x,z-0.05) for x,z in plan(L,B,1.0,**kw) if z>0.15]; path=bw+[(L*0.985,0)]+[(x,-z) for x,z in bw[::-1]]; u=0
    for a,b in zip(path[:-1],path[1:]): u=m.card(a,b,free+0.4,0.75,'rail',(1.0,1.0,1.02),u0=u)
    m.lathe((5.6,free+0.75,0),[(0.62,0),(0.62,0.06),(0.5,0.06)],12,'teak',W1); sofa(m,7.4,free,0,2.4,0.6,-1); ensign(m,-0.8,free+0.4,0,1.5); fenders(m,L,B,0.5,4,0.2,**kw); gangway(m,free,2.15,4.0,0.6,0.32); lines(m,free+0.4,2.1,4.0,B); return out('ketch',[m],L)
KINDS=['mega','super60','tri45','explorer50','sport34','cruiser28','fly18','open12','tender','sail36','sail14','ketch']
if __name__=='__main__':
    for t in sys.argv[1:] or KINDS: globals()[t]()
    p='data/sites/monaco/landmarks.json'; d=json.load(open(p)); d.setdefault('decks',{}).update({k:[[round(q,2) for q in s] for s in l] for k,l in SPOT.items() if l}); d.setdefault('transoms',{}).update({k:[round(q,3) for q in v] for k,v in TRANSOM.items()})
    open(p,'w').write('{\n'+',\n'.join('%s: %s'%(json.dumps(k),json.dumps(v,ensure_ascii=False)) for k,v in d.items())+'\n}\n')
