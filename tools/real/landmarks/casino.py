"""The Casino de Monte-Carlo (front to the square, Salle Garnier to the sea) and the round lawn with its fountain.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/casino.py        (from the project's root)
y = 0 is the square. The entrance axis runs from (315.8, -239.8) to the sea front's middle (363.6, -204.9)."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
CREAM=(1.06,0.95,0.76); TRIM=(1.12,1.04,0.88); BASE=(0.98,0.88,0.70); SLATE=(0.86,0.90,0.96); GILT=(1.1,1.0,0.9)
OUT='assets/real/models/monaco/'

def towers(m,c,yaw,w,y0,y1,k=1.0):
    """a square tower: shaft with corner pilasters, an open belvedere, a green copper dome with a lantern and spire"""
    with m.yaw(c,yaw):
        h=w/2; sq=lambda r:[(-r,r),(r,r),(r,-r),(-r,-r)]
        R=sq(h); H=y1-y0
        for i in range(4):
            a,b=R[i],R[(i+1)%4]
            m.facade(a,b,y0,[dict(H=H*0.62,w=w*0.30,h=H*0.40,sill=H*0.10,arch=True,win=('win_c',0),frame=0.2,key=True)],n=1,wall='stone',tint=CREAM,trim_tint=TRIM)
            with m.wall(a,b,y0):
                for u in(0.35,w-0.35): m.pilaster(u,0,H*0.62,0.7,0.14,'stone',TRIM)
        y=y0+H*0.62; m.sweep(R,y-0.5,CORNICE,'stone',TRIM,band=(1,0)); y+=0.95; m.flat(offset(R,0.8),y-0.02,'stone',TRIM)
        # belvedere: four corner piers, an arch and two columns on each side
        g=H*0.38; b=h-0.25
        for sx in(-1,1):
            for sz in(-1,1): m.box(sx*b-0.45,sx*b+0.45,y,y+g,sz*b-0.45,sz*b+0.45,'stone',TRIM,'d')
        for i in range(4):
            with m.wall(sq(b+0.2)[i],sq(b+0.2)[(i+1)%4],y):
                L=m.L; r=(L-1.9)/2; k=10; yy=g-r-0.35
                A=[(L/2-r*math.cos(math.pi*t/k),yy+r*math.sin(math.pi*t/k)) for t in range(k+1)]
                for q in range(k):
                    p1,p2=A[q],A[q+1]; m.poly([(p1[0],p1[1],0),(p2[0],p2[1],0),(p2[0],g,0),(p1[0],g,0)],'stone',TRIM); m.poly([(p1[0],p1[1],-0.5),(p2[0],p2[1],-0.5),(p2[0],p2[1],0),(p1[0],p1[1],0)][::-1],'stone',TRIM); m.poly([(p2[0],p2[1],-0.5),(p1[0],p1[1],-0.5),(p1[0],g,-0.5),(p2[0],g,-0.5)],'stone',TRIM)
                m.card((0.9,-0.1),(L-0.9,-0.1),0,1.0,'baluster',TRIM)
        m.flat(sq(b),y+0.05,'gravel'); m.flat(sq(b),y+g-0.1,'stone',TRIM,down=True)
        y+=g; m.sweep(sq(b+0.45),y,[(0,0),(0.15,0.1),(0.45,0.35),(0.45,0.55),(0,0.6)],'stone',TRIM); y+=0.55; m.flat(sq(b+0.5),y,'copper')
        # the dome: four curved sides, ribs in gilt, a lantern
        r=b+0.35; P=[(1.0,0),(1.05,0.22),(1.0,0.58),(0.84,0.98),(0.60,1.30),(0.38,1.52),(0.24,1.72)]
        m.loft([[(x*q,y+hh*r*0.95,z*q) for x,z in [(-r,r),(0,r*1.0),(r,r),(r*1.0,0),(r,-r),(0,-r*1.0),(-r,-r),(-r*1.0,0)]] for q,hh in P],'copper',W,smooth=False)
        for sx,sz in((-1,1),(1,1),(1,-1),(-1,-1)):
            for i in range(len(P)-1): m.tube((sx*r*P[i][0],y+P[i][1]*r*0.95,sz*r*P[i][0]),(sx*r*P[i+1][0],y+P[i+1][1]*r*0.95,sz*r*P[i+1][0]),0.12,'copper',(0.8,0.85,0.8),5)
        for i in range(4):                                     # oval windows in the dome
            with m.yaw((0,y,0),90*i): m.box(-0.5,0.5,r*0.18,r*0.18+1.1,r*0.9,r*1.06,'stone',TRIM); m.poly([(-0.3,r*0.18+0.15,r*1.07),(0.3,r*0.18+0.15,r*1.07),(0.3,r*0.18+0.8,r*1.07),(0,r*0.18+0.98,r*1.07),(-0.3,r*0.18+0.8,r*1.07)],'ship_glass')
        y+=1.72*r*0.95; q=0.26*r
        for i in range(6): t=math.pi*i/3; m.tube((q*0.9*math.cos(t),y,q*0.9*math.sin(t)),(q*0.9*math.cos(t),y+1.3,q*0.9*math.sin(t)),0.09,'stone',TRIM,5)
        m.lathe((0,y+1.3,0),[(q*1.25,0),(q*1.25,0.12),(q*1.05,0.35),(q*0.55,0.8),(0.1,1.1),(0.0,1.1)],10,'copper'); m.finial((0,y+2.3,0),1.1)

def casino():
    out=ring_of('33ce'); F=Mesh('casino_front'); S=Mesh('casino_sea'); N=Mesh('casino_east'); 
    d=(-0.6033,0.7975); n=(-0.7975,-0.6033)                    # along the front (to the right of someone facing it), towards the square
    C=(315.77,-239.82)                                         # the middle of the entrance front
    at=lambda u,w:(C[0]+d[0]*u+n[0]*w,C[1]+d[1]*u+n[1]*w)      # u along the front, w out of it
    # ---- the front block, 40 m wide, 24 m deep ----
    hw=10.25; wl=-21.4; wr=17.2
    ring=[at(wl,-24),at(wl,-1.8),at(-hw,-1.8),at(-hw,0),at(hw,0),at(hw,-1.8),at(wr,-1.8),at(wr,-24)]
    big=dict(H=8.6,w=2.3,h=5.9,sill=1.1,arch=True,win=('win_c',0),frame=0.22,key=True,depth=0.45,sillbox=True,pil=(0.62,0.16))
    up=dict(H=4.6,w=1.35,h=2.5,sill=0.95,win=('win_a',None),frame=0.18,hood='flat',depth=0.3,pil=(0.5,0.1))
    F.sweep(ring,-6,[(0.12,0),(0.12,6.7),(0.0,6.85)],'ashlar',BASE,closed=False)
    for i in range(7):
        a,b=ring[i],ring[i+1]; l=math.hypot(b[0]-a[0],b[1]-a[1])
        if i==3: continue
        F.facade(a,b,0,[big,up],bay=3.75,wall='ashlar',tint=CREAM,trim_tint=TRIM,seed=i)
    F.sweep(ring,8.2,GENERAL,'stone',TRIM,closed=False); F.sweep(ring,13.2-0.65,CORNICE,'stone',TRIM,closed=False,band=(1,1))
    F.flat(ring,13.9,'gravel'); F.balustrade(offset(ring,0.25,False),14.0,1.05,TRIM,closed=False,post=3.75,urn=1)
    # entrance: three doors between coupled columns, over them three windows, an attic with the clock
    with F.wall(ring[3],ring[4],0):
        L=F.L; door=dict(w=2.5,h=5.4,sill=0.75,arch=True,win=('win_c',2),win_tint=(1.2,1.1,1.0),frame=0.24,key=True,depth=0.6)
        for i in range(5):
            u0,u1=L*i/5,L*(i+1)/5
            F.opening(u0,u1,0,8.6,door if i in(1,2,3) else dict(big,w=2.0,h=5.2),'ashlar',CREAM,'stone',TRIM); F.opening(u0,u1,8.6,13.2,dict(up,w=1.7,h=2.9,arch=True,hood=None,key=True,win=('win_a',i%4)),'stone',CREAM,'stone',TRIM,i)
            for q in(-0.0,): F.pilaster(min(max(u0+q,0.35),L-0.35),0.6,8.4,0.62,0.18,'stone',TRIM)
            F.pilaster(min(max(u0,0.3),L-0.3),9.0,12.7,0.5,0.14,'stone',TRIM)
        F.pilaster(L-0.35,0.6,8.4,0.62,0.18,'stone',TRIM); F.pilaster(L-0.3,9.0,12.7,0.5,0.14,'stone',TRIM)
        for i in(1,2,3): c=L*(i+0.5)/5; F.balcony(c-1.7,c+1.7,9.3,0.8,'stone',1.0,TRIM)
        # steps and landing
        for k in range(5): F.box(3.0-0.35*(4-k)+0.0-1.4,L-3.0+0.35*(4-k)+1.4,-3,0.15*(k+1),0,4.4+0.38*(4-k),'stone',(0.95,0.92,0.86),'bd')
        F.box(L/2-1.6,L/2+1.6,0.75,0.765,0,4.4,'canvas',(0.62,0.05,0.07),'bd')
        # attic: a block with garlands, the clock, a round pediment, reclining figures and a gilt crown
        y=13.9; F.box(2.2,L-2.2,y,y+3.2,-5,0.05,'stone',CREAM,'bd'); F.box(1.9,L-1.9,y+3.2,y+3.6,-5,0.4,'stone',TRIM,'b')
        F.poly([(2.6,y+0.9,0.07),(L/2-2.4,y+0.9,0.07),(L/2-2.4,y+2.5,0.07),(2.6,y+2.5,0.07)],'ornament',TRIM,[(0,.495),(1.0,.495),(1.0,.255),(0,.255)]); F.poly([(L/2+2.4,y+0.9,0.07),(L-2.6,y+0.9,0.07),(L-2.6,y+2.5,0.07),(L/2+2.4,y+2.5,0.07)],'ornament',TRIM,[(0,.495),(1.0,.495),(1.0,.255),(0,.255)])
        F.box(L/2-2.3,L/2+2.3,y,y+5.0,-1.6,0.35,'stone',TRIM,'bd')
        A=[(L/2+2.75*math.cos(math.radians(25+130*i/10))/math.cos(math.radians(25)),y+5.0+2.4*(math.sin(math.radians(25+130*i/10))-math.sin(math.radians(25)))) for i in range(11)]; F.poly([(x,yy,0.6) for x,yy in A],'stone',TRIM)
        for i in range(10): F.poly([(A[i][0],A[i][1],0.6),(A[i][0],A[i][1],-0.7),(A[i+1][0],A[i+1][1],-0.7),(A[i+1][0],A[i+1][1],0.6)],'stone',TRIM)
        F.poly([(x,yy,-0.7) for x,yy in A[::-1]],'stone',TRIM); F.box(L/2-2.8,L/2+2.8,y+4.75,y+5.05,-1.6,0.7,'stone',TRIM,'b')
        cy=y+3.15; r=1.45; K=20
        ring_=lambda rr,w:[(L/2+rr*math.cos(2*math.pi*i/K),cy+rr*math.sin(2*math.pi*i/K),w) for i in range(K)]
        F.poly(ring_(r+0.03,0.635),'signs',W,[(.25+.246*math.cos(2*math.pi*i/K),.25-.246*math.sin(2*math.pi*i/K)) for i in range(K)])
        O,I=ring_(r+0.28,0.62),ring_(r,0.62); I2=ring_(r,0.42); O2=ring_(r+0.28,0.3)
        for i in range(K): j=(i+1)%K; F.poly([I[i],O[i],O[j],I[j]],'gold',GILT); F.poly([I2[i],I[i],I[j],I2[j]],'gold',GILT); F.poly([O[i],O2[i],O2[j],O[j]],'gold',GILT)
        V,T,NN=figure('lie'); BR=(0.62,0.80,0.68)
        F.stamp([(-v[0],v[1],v[2]) for v in V],[t[::-1] for t in T],[(-q[0],q[1],q[2]) for q in NN],(L/2-4.3,y+3.6,-0.4),1.75,'stone',TRIM); F.stamp(V,T,NN,(L/2+4.3,y+3.6,-0.4),1.75,'stone',TRIM)
        F.urn((L/2,y+6.35,-0.1),1.3,TRIM)
        for x in(2.6,L-2.6): F.urn((x,y+3.6,-0.4),1.5,TRIM)
        F.sign(L/2,8.75,0.4,5.0,0.95,'CASINO',0.3,(0.72,0.55,0.28))
        # the glass canopy: iron ribs in a fan, three bays, a lantern-lit fringe
        R=6.4; y0=5.9; cx=L/2
        for s0,cx0,rr in((0,L/2,4.6),):
            ang=[math.pi*i/14 for i in range(15)]; P0=[(cx-7.2*math.cos(t),y0+0.95-0.25*math.sin(t),0.2+5.6*math.sin(t)) for t in ang]; P1=[(cx-4.8*math.cos(t),y0+1.7,0.2+2.9*math.sin(t)) for t in ang]; P2=[(cx-3.4*math.cos(t),y0+1.95,0.15) for t in ang]
            for i in range(14):
                F.poly([P0[i],P0[i+1],P1[i+1],P1[i]],'stone',(0.80,0.90,0.88),mat='glass'); F.poly([P1[i],P1[i+1],P2[i+1],P2[i]],'stone',(0.80,0.90,0.88),mat='glass')
            IR=(0.17,0.20,0.18)
            for i in range(15): F.tube(P0[i],P1[i],0.05,'gelcoat',IR,4); F.tube(P1[i],P2[i],0.05,'gelcoat',IR,4)
            for i in range(14):
                F.tube(P0[i],P0[i+1],0.09,'gelcoat',IR,5); F.tube(P1[i],P1[i+1],0.05,'gelcoat',IR,4); a,b=P0[i],P0[i+1]; F.poly([(a[0],a[1]-0.42,a[2]),(b[0],b[1]-0.42,b[2]),b,a],'stone',(0.95,0.80,0.45),[(0,.998),(.2,.998),(.2,.88),(0,.88)],mat='cut')
        for t in(0.26,0.74): x=cx-7.2*math.cos(math.pi*t); z=0.2+5.6*math.sin(math.pi*t); F.cyl((x,0,z-0.15),0.10,y0+0.6,8,'gelcoat',(0.17,0.20,0.18))
    # lamps on the steps
    for u in(-8.6,8.6):
        x,z=at(u,5.6); F.lathe((x,0,z),[(0.35,0),(0.32,0.5),(0.12,0.7),(0.08,3.2),(0.2,3.35),(0.06,3.5)],8,'gelcoat',(0.16,0.19,0.17))
        for t in range(3): a=2*math.pi*t/3; F.lathe((x+0.45*math.cos(a),3.5,z+0.45*math.sin(a)),[(0,0),(0.18,0.1),(0.2,0.3),(0,0.48)],8,'gelcoat',(1.4,1.35,1.15)); F.tube((x,3.3,z),(x+0.45*math.cos(a),3.5,z+0.45*math.sin(a)),0.03,'gelcoat',(0.16,0.19,0.17),4)
        F.lathe((x,3.6,z),[(0,0),(0.22,0.12),(0.24,0.36),(0,0.58)],8,'gelcoat',(1.4,1.35,1.15))
    # mansard behind the balustrade, the two towers at the flanks of the middle
    body=[at(wl+1.5,-23),at(wl+1.5,-3.4),at(wr-1.5,-3.4),at(wr-1.5,-23)]
    F.mansard(body,13.9,4.6,3.0,'slate',SLATE,'copper',W,dormers=(3.8,1.0,1.5,1.2),trim_tint=TRIM)
    yaw=math.degrees(math.atan2(d[1],d[0]))
    for u in(-hw+1.0,hw-1.0): x,z=at(u,-5.4); towers(F,(x,0,z),yaw,5.0,13.9,27.5)
    # ---- the hall between, with its long lantern roof ----
    mid=[at(-18,-42),at(-18,-23.5),at(17.0,-23.5),at(17.0,-42)]
    for i in(0,2): S.facade(mid[i],mid[i+1],0,[big,up],bay=3.75,wall='ashlar',tint=CREAM,trim_tint=TRIM,seed=i+20)
    S.sweep(mid,-22,[(0.35,0),(0.35,21.5),(0,21.8)],'blocks',(1.25,1.12,0.92)); S.sweep(mid,8.2,GENERAL,'stone',TRIM); S.sweep(mid,13.2-0.65,CORNICE,'stone',TRIM,band=(1,1)); S.balustrade(offset(mid,0.25),14.0,1.05,TRIM,post=3.75,urn=1)
    mid=offset(mid,-2.5); S.prism(mid,13.9,17.0,'plaster',CREAM,'gravel'); S.sweep(mid,16.2,GENERAL,'stone',TRIM)
    sky=[at(-9,-39),at(-9,-26),at(9,-26),at(9,-39)]; S.prism(sky,17,18.6,'curtain'); S.mansard(sky,18.6,3.2,4.4,'copper',W,None,W,curve=0,cap=False); S.flat(offset(sky,-4.4),21.8,'copper')
    # ---- Salle Garnier, 32.3 m wide, its front to the sea with two towers and three huge windows ----
    e=(353.85,-192.0),(373.27,-217.76); dd=((e[1][0]-e[0][0])/32.26,(e[1][1]-e[0][1])/32.26); nn=(-dd[1],dd[0]); Q=lambda u,w:(e[0][0]+dd[0]*u+nn[0]*w,e[0][1]+dd[1]*u+nn[1]*w)
    hall=[Q(-2,-24),Q(-2,-1.5),Q(6.6,-1.5),Q(6.6,0),Q(25.66,0),Q(25.66,-1.5),Q(32.26,-1.5),Q(32.26,-24)]
    S.sweep(hall,-22,[(0.6,0),(0.35,21.2),(0.0,21.5)],'blocks',(1.25,1.12,0.92),closed=False)
    huge=dict(H=11.5,w=4.3,h=9.6,sill=0.8,arch=True,win=('win_c',1),frame=0.4,key=True,depth=0.8,seg=14); sm=dict(H=11.5,w=1.9,h=6.4,sill=1.4,arch=True,win=('win_c',0),frame=0.24,key=True,depth=0.4,pil=(0.6,0.16))
    top=dict(H=5.0,w=1.5,h=2.5,sill=1.0,win=('win_a',None),frame=0.16,hood='flat',pil=(0.5,0.1))
    for i in range(7): S.facade(hall[i],hall[i+1],0,[dict(huge,pil=(0.95,0.28)) if i==3 else sm,dict(top,w=1.9) if i==3 else top],n=3 if i==3 else None,bay=4.6,wall='ashlar',tint=CREAM,trim_tint=TRIM,seed=i+40)
    S.sweep(hall,11.1,GENERAL,'stone',TRIM,closed=False); S.sweep(hall,15.9,CORNICE,'stone',TRIM,closed=False,band=(1,1)); S.flat(offset(hall,0.2),17.25,'gravel'); S.balustrade(offset(hall,0.25,False),17.3,1.05,TRIM,closed=False,post=4.6,urn=1)
    with S.wall(hall[3],hall[4],0):
        L=S.L
        for i in range(3): c=L*(i+.5)/3; S.balcony(c-2.7,c+2.7,0.8,1.5,'stone',1.0,TRIM)
        S.box(4,L-4,17.3,21.2,-3,0.1,'stone',TRIM,'bd'); S.box(3.6,L-3.6,21.2,21.6,-3,0.5,'stone',TRIM,'b'); S.poly([(5,18.2,0.12),(L-5,18.2,0.12),(L-5,20.4,0.12),(5,20.4,0.12)],'ornament',TRIM,[(0,.495),(1,.495),(1,.255),(0,.255)])
        V,T,NN=figure('sit')
        for x in(5.4,L-5.4): S.stamp(V,T,NN,(x,21.6,-1.2),1.7,'stone',TRIM)
        S.urn((L/2,21.6,-1.0),2.0,TRIM)
    dome=[Q(3,-21),Q(3,-6),Q(29.2,-6),Q(29.2,-21)]
    S.prism(offset(dome,0.8),17.2,19.4,'stone',CREAM,'gravel'); S.sweep(offset(dome,0.8),19.0,GENERAL,'stone',TRIM); K=[(0,0),(0.6,1.7),(1.8,3.3),(3.6,4.7),(5.9,5.6)]
    R=[offset(dome,-i) for i,_ in K]
    for k in range(len(K)-1): S.loft([[(p[0],19.45+K[k+t][1],p[1]) for p in R[k+t]] for t in(0,1)],'copper',W,smooth=False)
    S.flat(R[-1],25.05,'copper'); S.balustrade(offset(R[-1],-0.2),25.05,0.8,(0.75,0.8,0.75),post=6)
    ya=math.degrees(math.atan2(dd[1],dd[0]))
    for u in(2.0,28.2): x,z=Q(u,-4.6); towers(S,(x,0,z),ya,6.0,17.2,33.5)
    # terrace in front of the opera
    ter=[Q(-14,0),Q(-14,13),Q(46,13),Q(46,0)]; S.prism(ter,-24,-0.6,'blocks',(1.25,1.12,0.92),'stone',(0.95,0.9,0.8),skip=(3,)); S.balustrade([ter[0],ter[1],ter[2],ter[3]],-0.6,1.0,TRIM,closed=False,urn=2,post=5)
    # ---- the gaming rooms: the long wing to the north-east, on the real outline ----
    wing=[at(wl,-24),(373.27,-217.76),(376.5,-226.2),(374.4,-236.26),(383.0,-247.66),(390.9,-245.0),(408.4,-268.4),(404.09,-275.61),(412.5,-287.0),(427.7,-315.0),(423.5,-322.2),(406.6,-335.5),(401.4,-337.9),(398.11,-337.39),(335.8,-254.77),at(wl,-4)]
    wing=orient(wing); lowf=dict(H=9.4,w=2.4,h=6.2,sill=1.3,arch=True,win=('win_c',0),frame=0.22,key=True,depth=0.45,pil=(0.62,0.16)); hi=dict(H=3.6,w=1.3,h=1.8,sill=0.8,win=('win_a',None),frame=0.14,pil=(0.5,0.1))
    N.sweep(wing,-24,[(0.5,0),(0.3,11.6),(0.0,12.0)],'blocks',(1.25,1.12,0.92)); lo=dict(w=1.8,h=3.4,sill=1.0,arch=True,win=('win_c',0),depth=0.35,seg=6)
    for i in range(len(wing)): N.facade(wing[i],wing[(i+1)%len(wing)],-12.0,[dict(lo,H=5.7),dict(lo,H=5.7,h=3.6)],bay=4.8,wall='ashlar',tint=BASE,trim_tint=TRIM,seed=i) if math.hypot(wing[i][0]-wing[(i+1)%len(wing)][0],wing[i][1]-wing[(i+1)%len(wing)][1])>4 and i!=len(wing)-1 else N.facade(wing[i],wing[(i+1)%len(wing)],-12.0,[dict(H=11.4,blank=True)],wall='ashlar',tint=BASE)
    N.sweep(wing,-6.45,GENERAL,'stone',TRIM); N.sweep(wing,-0.6,[(0,0),(0.1,0.05),(0.22,0.4),(0.22,0.6),(0,0.65)],'stone',TRIM)
    for i in range(len(wing)): 
        a,b=wing[i],wing[(i+1)%len(wing)]
        N.facade(a,b,0,[lowf,hi],bay=4.8,wall='ashlar',tint=CREAM,trim_tint=TRIM,seed=i*7)
    N.sweep(wing,9.0,GENERAL,'stone',TRIM); N.sweep(wing,12.3,CORNICE,'stone',TRIM,band=(1,0)); N.flat(offset(wing,0.2),13.65,'gravel'); N.balustrade(offset(wing,0.25),13.7,1.0,TRIM,post=4.4,urn=2)
    for c0,c1,wd in((352,-262,17),(377,-292,17),(400,-318,14)):    # roofs of the halls: slate with glass lanterns
        with N.yaw((c0,0,c1),math.degrees(math.atan2(-82.6,62.3))):
            r=[(-14.5,wd/2-1),(14.5,wd/2-1),(14.5,-wd/2+1),(-14.5,-wd/2+1)]; T=N.mansard(r,13.7,4.0,3.2,'slate',SLATE,'gravel',W,dormers=(4.2,1.0,1.4,1.0),trim_tint=TRIM)
            g=[(-8,2.4),(8,2.4),(8,-2.4),(-8,-2.4)]; N.prism(g,17.7,18.5,'stone',TRIM); N.mansard(g,18.5,1.6,2.0,'curtain',W,'copper',curve=0,cap=False)
    for u in(wl+0.6,wr-0.6): x,z=at(u,-2.6); F.flag((x,14.9,z),7.0,2.6)
    x,z=Q(16,-13); S.flag((x,25,z),9,3.2)
    check('casino',[F,S,N],43.9); return save(OUT+'casino.glb',[F,S,N],(345,-245))

def square():
    """the round lawn: kerb, grass, a low ring of clipped box, a stone basin with a tiered fountain"""
    m=Mesh('casino_square'); ring=lambda r,n=48:[(r*math.cos(-2*math.pi*j/n),r*math.sin(-2*math.pi*j/n)) for j in range(n)]
    m.sweep(ring(11.0),0.0,[(0.18,-0.1),(0.18,0.16),(-0.18,0.16),(-0.18,0.0)],'stone',(1.0,0.97,0.9))
    # the ground falls 2 m from one side to the other: a planted bank carries the lower half, with two rows of clipped box and flowers
    for (r0,y0),(r1,y1),t in(((11.18,0.0),(11.75,-0.25),(1.5,1.6,1.2)),((12.35,-0.28),(13.0,-1.05),(1.5,1.6,1.2)),((13.55,-1.08),(14.1,-2.4),(1.5,1.6,1.2))): m.loft([[(x,y1,z) for x,z in ring(r1)],[(x,y0,z) for x,z in ring(r0)]],'grass',t,False)
    for r,y,t in((11.75,-0.75,(0.8,1.05,0.65)),(13.0,-1.55,(0.8,1.05,0.65))): m.sweep(ring(r),y,[(0.60,0),(0.60,0.72),(0.52,0.82),(0.06,0.82),(0,0.72),(0,0.45)],'grass',t)
    g=[(10.9,0.10),(9,0.20),(6.6,0.30),(5.2,0.32)]; m.lathe((0,0,0),g,48,'grass',(1.7,1.75,1.4))
    for r,h,w,t in((10.2,0.45,0.35,(0.55,0.75,0.5)),(5.6,0.42,0.3,(0.55,0.75,0.5))): m.lathe((0,0.1,0),[(r+w,0),(r+w+0.04,h),(r+w-0.08,h+0.10),(r-w+0.08,h+0.10),(r-w,h),(r-w,0)],48,'grass',(1.0,1.2,0.9),smooth=False)
    # flower beds between: white and red, low mounds
    for i in range(8):
        a=2*math.pi*(i+0.5)/8; m.lathe((8.1*math.cos(a),0.18,8.1*math.sin(a)),[(0.95,0),(0.75,0.22),(0.3,0.34),(0,0.36)],10,'canvas',((1.15,0.30,0.34),(1.2,1.15,1.05))[i%2],smooth=False)
        m.lathe((8.1*math.cos(a),0.14,8.1*math.sin(a)),[(1.25,0),(1.2,0.14),(0.9,0.18)],10,'grass',(0.7,0.9,0.6))
    m.sweep(ring(4.3),0.0,[(0.45,0),(0.42,0.5),(0.55,0.62),(0.55,0.78),(-0.1,0.78),(-0.1,0.3)],'stone',(1.06,1.0,0.9)); m.poly([(x,0.60,z) for x,z in ring(4.25,48)],'stone',W,[(x/2,z/2) for x,z in ring(4.25,48)],mat='water')
    m.lathe((0,0.2,0),[(0.9,0),(0.8,0.5),(0.35,0.8),(0.3,1.5),(0.5,1.65),(1.75,1.95),(1.85,2.1),(1.7,2.12),(0.3,1.95),(0.22,2.7),(0.35,2.8),(0.95,3.0),(1.0,3.12),(0.9,3.13),(0.15,3.0),(0.12,3.5),(0,3.7)],16,'stone',(1.04,0.99,0.9))
    for i in range(12):                                         # jets: thin arcs of water
        a=2*math.pi*i/12; P=[(3.6-2.2*t,0.6+4.4*t*(1-t)*1.25+0.9*t) for t in(0,.2,.4,.6,.8,1)]
        for k in range(5): m.jet(P[k],P[k+1],a,0.016+0.009*k)
    m.jet((0,3.6),(0.01,5.4),0,0.05)
    check('casino_square',[m],43.5,at=(285,-265)); return save(OUT+'casino_square.glb',[m],(0,0))
if __name__=='__main__': square(); casino()
