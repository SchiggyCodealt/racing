"""The grand hotel and the cafe on the Casino square, the Hermitage and the Belle Epoque house on the climb.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/hotels.py [name ...]      (from the project's root)"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from shapely.geometry import Polygon,Point
OUT='assets/real/models/monaco/'
Y0=44.6          # the grand hotel's zero above the sea: the road before it + dy in places.py
WHITE=(1.13,1.08,0.97); TRIM=(1.20,1.17,1.09); SLATE=(0.86,0.90,0.96)

def belle(m,ring,y,floors,tint=WHITE,trim=TRIM,wall='plaster',edges=None,plain=(),bay=3.5,roof=None,cornice=CORNICE,band=(1,1),foot=6.0,base='ashlar',seed=0,quoin=0.0,closed=True,flat=True):
    """a Belle Epoque block: floors (see Mesh.facade) on every edge, simple ones on the edges in `plain`; string courses, cornice, roof"""
    n=len(ring); H=sum(f['H'] for f in floors); PL=[dict(H=f['H'],w=f.get('w',1.3)*0.95,h=min(f.get('h',2.3),f['H']-1.0),sill=f.get('sill',0.9),win=f.get('win',('win_a',None)),depth=0.2) for f in floors]
    m.sweep(ring,y-foot,[(0.10,0),(0.10,foot+0.55),(0.0,foot+0.65)],base,tint,closed)
    for i in range(n if closed else n-1): m.facade(ring[i],ring[(i+1)%n],y,PL if i in plain else floors,bay=bay,wall=wall,tint=tint,trim_tint=trim,seed=seed+i*11,quoin=0 if i in plain else quoin)
    v=y
    for f in floors[:-1]:
        v+=f['H']
        if f.get('band',True): m.sweep(ring,v-0.32,f.get('course',[(0,0),(0.09,0.05),(0.20,0.2),(0.20,0.32),(0,0.36)]),'stone',trim,closed)
    top=y+H; m.sweep(ring,top-0.65,cornice,'stone',trim,closed,band=band)
    if flat: m.flat(offset(ring,0.1),top+0.78,'gravel')
    return top+0.8

def grand_hotel():
    A=Mesh('hotel_paris'); B=Mesh('hotel_paris_round'); C=Mesh('hotel_paris_back')
    q=lambda u,w:(-0.7986*u+0.6018*w,-0.6018*u-0.7986*w)         # u along the square's side (left to right for someone in the square), w towards the square
    front=[q(-110.2,341.7),q(-99.5,341.7),q(-99.5,346.4),q(-84,346.4),q(-84,347.5),q(-63,347.5),q(-63,346.4),q(-48.5,346.4),q(-48.5,347.5),q(-39.6,347.5)]
    G=dict(H=6.2,w=2.0,h=4.5,sill=0.5,arch=True,win=('win_c',2),frame=0.2,key=True,depth=0.4,wall='ashlar')
    def f(H,h,kind=None,hood=None,**k): return dict(dict(H=H,w=1.45,h=h,sill=0.12 if kind else 0.85,win=('win_a',None),frame=0.17,hood=hood,depth=0.3,balcony=(kind,0.85) if kind else None),**k)
    F=[G,f(4.7,3.2,'stone','arc'),f(4.3,2.9,'iron','flat'),f(4.1,2.8,'iron',None,key=True),f(3.7,2.2,None,None,sillbox=True)]
    body=front+[(233.2,-257.6),(190.3,-198.3),(243.8,-158.1),(242.1,-155.8),(250.6,-149.4),(260.4,-162.4),(286.6,-197.3)]
    n=len(body); top=0; 
    # the street front and the ends in detail, the rest plain and in a mesh of its own
    A.sweep(front,-6,[(0.1,0),(0.1,6.6),(0,6.7)],'ashlar',WHITE,False); belle_edges=list(range(len(front)-1))
    for i in belle_edges:
        pav=i in(4,8); fl=[dict(x) for x in F]
        if pav: fl[1]=dict(fl[1],w=1.7,hood='ped',pil=(0.55,0.16)); fl[2]=dict(fl[2],pil=(0.55,0.16),balcony=('stone',0.9)); fl[3]=dict(fl[3],pil=(0.55,0.16)); fl[4]=dict(fl[4],arch=True)
        A.facade(front[i],front[i+1],0,fl,bay=3.5,wall='plaster',tint=WHITE,trim_tint=TRIM,seed=i*13,n={4:6,8:2}.get(i))
    v=0
    for x in F[:-1]: v+=x['H']; A.sweep(front,v-0.32,[(0,0),(0.09,0.05),(0.20,0.2),(0.20,0.32),(0,0.36)],'stone',TRIM,False)
    H=sum(x['H'] for x in F); A.sweep(front,H-0.65,CORNICE,'stone',TRIM,False,band=(1,1));
    end=[(286.6,-197.3),front[0]]                              # the end towards the climb, seen by everyone who comes up the hill
    A.sweep(end,-6,[(0.1,0),(0.1,6.6),(0,6.7)],'ashlar',WHITE,False); A.facade(end[0],end[1],0,F,n=3,wall='plaster',tint=WHITE,trim_tint=TRIM,seed=5,quoin=0.7); A.sweep(end,H-0.65,CORNICE,'stone',TRIM,False,band=(1,1)); v=0
    for x in F[:-1]: v+=x['H']; A.sweep(end,v-0.32,[(0,0),(0.09,0.05),(0.20,0.2),(0.20,0.32),(0,0.36)],'stone',TRIM,False)
    back=[body[i] for i in range(len(front)-1,n)]
    belle(C,back,0,[dict(x,balcony=None,frame=0,hood=None,key=False,arch=False,win=('win_a',None),w=1.4,h=min(x['h'],2.8)) for x in F],plain=range(len(back)),bay=4.0,closed=False,flat=False,band=None)
    A.flat(offset(body,0.1),H+0.78,'gravel')
    # roofs: a slate mansard all round, higher over the pavilions, with domes at both ends of the front
    R=offset(body,-0.3); A.mansard(R,H+0.8,5.2,3.4,'slate',SLATE,'gravel',W,dormers=(3.5,1.15,1.7,0.7),trim_tint=TRIM); C.balustrade(offset(body,-4.0),H+6.0,0.9,TRIM,post=6)
    set_back=offset(body,-7.5); C.prism(set_back,H+5.5,H+8.8,'curtain',W,'gravel'); C.sweep(offset(set_back,0.4),H+8.6,[(0,0),(0.6,0.1),(0.6,0.4),(0,0.4)],'stone',TRIM)
    mid=[q(-84,347.3),q(-63,347.3),q(-63,337),q(-84,337)]
    with A.wall(front[4],front[5],0):                          # the middle: gable with sculpture, name, glass canopy
        L=A.L; y=H+0.8
        A.box(3.4,L-3.4,y,y+3.4,-3.0,0.05,'stone',TRIM,'bd'); P=[(L/2+(L/2-3.0)*math.cos(math.pi*i/12),y+3.4+3.1*math.sin(math.pi*i/12)) for i in range(13)]; A.poly([(x,yy,0.3) for x,yy in P],'stone',TRIM)
        for i in range(12): A.poly([(P[i][0],P[i][1],0.3),(P[i][0],P[i][1],-3),(P[i+1][0],P[i+1][1],-3),(P[i+1][0],P[i+1][1],0.3)],'stone',TRIM)
        A.sweep([(x,0.3) for x in(3.2,L-3.2)],y+3.1,GENERAL,'stone',TRIM,False); A.sign(L/2,y+1.0,0.12,8.6,1.75,'HOTEL',0.06,(0.75,0.58,0.3))
        A.poly([(L/2-3.4,y+3.9,0.33),(L/2+3.4,y+3.9,0.33),(L/2+2.2,y+5.4,0.33),(L/2-2.2,y+5.4,0.33)],'ornament',TRIM,[(0,.495),(.5,.495),(.42,.255),(.08,.255)])
        V,T,NN=figure('sit')
        for x in(4.6,L-4.6): A.stamp(V,T,NN,(x,y+3.6+0.9,-0.3),1.5,'stone',TRIM)
        V,T,NN=figure('stand')
        for i in(1,2,3,4,5):                                   # figures carrying the upper balconies
            A.stamp(V,T,NN,(L*i/6,6.3,0.35),1.35,'stone',TRIM)
        A.balcony(L*0.5-5.3,L*0.5+5.3,F[0]['H']+F[1]['H'],1.05,'stone',1.0,TRIM)
        IR=(0.17,0.20,0.18); c=L/2; ang=[math.pi*i/10 for i in range(11)]; P0=[(c-4.4*math.cos(t),5.3-0.2*math.sin(t),0.1+1.7*math.sin(t)) for t in ang]; P1=[(c-3.6*math.cos(t),5.95,0.1+0.4*math.sin(t)) for t in ang]
        for i in range(10): A.poly([P0[i],P0[i+1],P1[i+1],P1[i]],'stone',(0.8,0.9,0.88),mat='glass'); A.tube(P0[i],P0[i+1],0.07,'gelcoat',IR,4); A.tube(P0[i],P1[i],0.04,'gelcoat',IR,4)
        for u in(1.6,L-1.6): A.flag((u,H+0.9,0.2),7.5,2.8)
    def dome(m,c,yaw,w,y,k=1.0,n=8):
        """an octagonal slate dome on a drum with round windows"""
        with m.yaw((c[0],y,c[1]),yaw):
            r=w/2; O=lambda s:[(s*r*math.cos(-2*math.pi*(j+.5)/n)/math.cos(math.pi/n),s*r*math.sin(-2*math.pi*(j+.5)/n)/math.cos(math.pi/n)) for j in range(n)]
            m.prism(O(1.0),0,2.6*k,'stone',TRIM); m.sweep(O(1.0),2.3*k,[(0,0),(0.3,0.15),(0.45,0.35),(0.45,0.5),(0,0.5)],'stone',TRIM)
            for j in range(n):
                a,b=O(1.0)[j],O(1.0)[(j+1)%n]
                with m.wall(a,b,0): L=m.L; K=10; rr=0.62*k; m.poly([(L/2+rr*math.cos(2*math.pi*i/K),1.3*k+rr*math.sin(2*math.pi*i/K),0.03) for i in range(K)],'ship_glass'); 
            P=[(1.0,2.8*k),(1.0,3.6*k),(0.93,4.6*k),(0.78,5.6*k),(0.56,6.4*k),(0.34,6.9*k),(0.24,7.0*k)]
            m.loft([[(x*s,yy,z*s) for x,z in O(1.0)] for s,yy in P],'slate',SLATE,smooth=False)
            for j in range(n):
                for i in range(len(P)-1): x,z=O(1.0)[j]; m.tube((x*P[i][0],P[i][1],z*P[i][0]),(x*P[i+1][0],P[i+1][1],z*P[i+1][0]),0.09,'stone',(0.62,0.66,0.7),4)
            m.lathe((0,7.0*k,0),[(r*.24,0),(r*.24,1.2*k),(r*.30,1.25*k),(r*.30,1.4*k),(r*.16,2.0*k),(0.05,2.5*k)],8,'copper'); m.finial((0,9.4*k,0),1.1*k)
    yaw=math.degrees(math.atan2(-0.6018,-0.7986)); dome(A,q(-44.0,342.6),yaw,8.4,H+0.8,1.05); dome(A,q(-105.0,338.0),yaw,8.8,H+0.8,1.05)
    # the round wing over Massenet: arcades, balconies on every floor, a terrace and a flat slate dome
    c=(275.2,-178.6); N=26; rot=arc(c[0],c[1],21.5,131,-57,N); FR=[dict(G,w=2.3),f(4.7,3.2,'stone','flat',long=True),f(4.3,2.9,'iron',None,long=True,key=True),f(4.1,2.7,'iron',None,long=True)]
    B.sweep(rot,-6,[(0.1,0),(0.1,6.6),(0,6.7)],'ashlar',WHITE,False)
    for i in range(N): B.facade(rot[i],rot[i+1],0,FR,n=1,tint=WHITE,trim_tint=TRIM,seed=i*3)
    HR=sum(x['H'] for x in FR); B.sweep(rot,6.0,GENERAL,'stone',TRIM,False); B.sweep(rot,HR-0.65,CORNICE,'stone',TRIM,False,band=(1,1)); B.flat(rot,HR+0.7,'stone',(0.95,0.9,0.82)); B.balustrade(offset(rot,0.3,False),HR+0.75,1.0,TRIM,False,urn=1,post=5.4)
    in_=arc(c[0],c[1],16.0,140,-66,20); 
    for i in range(20): B.facade(in_[i],in_[i+1],HR+0.7,[dict(H=4.2,w=1.7,h=3.2,sill=0.1,arch=True,win=('win_c',2),frame=0.16)],n=1,tint=WHITE,trim_tint=TRIM)
    B.sweep(in_,HR+4.6,[(0,0),(0.2,0.1),(0.6,0.35),(0.6,0.6),(0,0.65)],'stone',TRIM,False)
    P=[(1.0,0),(0.96,1.1),(0.84,2.4),(0.66,3.5),(0.44,4.3),(0.22,4.7),(0.16,4.75)]; full=arc(c[0],c[1],16.0,360,0,28)[:-1]; B.loft([[(c[0]+(x-c[0])*s,HR+5.2+yy,c[1]+(z-c[1])*s) for x,z in full] for s,yy in P],'slate',SLATE,smooth=True)
    B.lathe((c[0],HR+9.9,c[1]),[(2.6,0),(2.6,1.6),(3.0,1.7),(3.0,1.95),(1.6,2.9),(0.1,3.8)],12,'copper'); B.finial((c[0],HR+13.6,c[1]),1.4)
    for i in range(1,20,3):                                    # sun shades on the terrace
        a=math.radians(131-188*i/20); parasol(B,(c[0]+18.9*math.cos(a),HR+0.75,c[1]+18.9*math.sin(a)),1.5,(1.18,1.12,1.0))
    D=forecourt(q,front,Polygon(body)); check('hotel_paris',[A,B,C,D],Y0-0.1); return save(OUT+'hotel_paris.glb',[A,B,C,D],(255,-205))

def forecourt(q,front,house):
    """what stands before the hotel's front: a step of pale paving, awnings over the arches, lanterns, tubs with clipped box, the carpet"""
    D=Mesh('hotel_paris_near'); BRASS=(0.95,0.72,0.35); CLOTH=(1.26,1.18,0.98)
    ap=Polygon([q(-111.5,338),q(-111.5,350.4),q(-40,350.4),q(-40,338)]).difference(house).difference(road_line(3.0))
    paving(D,ap,Y0,((-0.7986,-0.6018),(0.6018,-0.7986)))
    R=road_line(3.6)
    for i,n in((0,3),(2,4),(4,6),(6,4)):
        with D.wall(front[i],front[i+1],0.0):
            free=lambda u,w: not R.contains(Point(*[D.f.p((u,0,w))[t] for t in(0,2)])); L=D.L; mid=i==4; gy=lambda u,w: ground(*[D.f.p((u,0,w))[t] for t in(0,2)])-Y0+0.10; bay=L/n
            for j in range(n):
                u=bay*(j+.5)
                if (not mid or j in(0,n-1)) and free(u-1.3,1.4) and free(u+1.3,1.4):                     # an awning on brackets
                    y0,y1,o=4.95,3.95,1.35; p=[(u-1.25,y0,.05),(u+1.25,y0,.05),(u+1.25,y1,o),(u-1.25,y1,o)]; D.poly(p[::-1],'canvas',CLOTH); D.poly(p,'canvas',mul(CLOTH,0.75))
                    D.poly([(u-1.25,y1-.28,o),(u+1.25,y1-.28,o),(u+1.25,y1,o),(u-1.25,y1,o)],'canvas',CLOTH); D.poly([(u-1.25,y1-.28,o+.01),(u+1.25,y1-.28,o+.01),(u+1.25,y1-.20,o+.01),(u-1.25,y1-.20,o+.01)],'canvas',(0.30,0.42,0.34))
                    for s in(-1,1): t=[(u+s*1.25,y0,.05),(u+s*1.25,y1,o),(u+s*1.25,y1,.05)]; D.poly(t,'canvas',mul(CLOTH,.92)); D.poly(t[::-1],'canvas',mul(CLOTH,.92))
            for j in range(n+1):
                u=min(max(bay*j,0.45),L-0.45); lantern(D,(u,2.75,0.34)); D.box(u-.04,u+.04,3.45,3.52,0.0,0.36,'gelcoat',(0.10,0.10,0.10),'')
                if not (mid and j in(2,3,4)) and free(u,1.4): tub(D,(u,gy(u,.85)-.03,0.85))
            if mid:                                            # the carpet and its brass posts under the canopy
                g0,g1=gy(L/2,0),gy(L/2,2.6); RED=(0.55,0.05,0.07); e=lambda u,w:(u,max(gy(u,w),0.0 if w<0.1 else -9)+0.03,w)
                D.poly([e(L/2-1.5,2.6),e(L/2+1.5,2.6),e(L/2+1.5,0),e(L/2-1.5,0)],'canvas',RED)
                for s in(-1,1):
                    k=s*1.85; D.poly([(L/2+s*1.5+t,e(L/2+s*1.5+t,w)[1]+.006,w) for t,w in((-.09,2.6),(.09,2.6),(.09,0),(-.09,0))],'canvas',BRASS)
                    for w in(0.4,2.3): D.lathe((L/2+k,gy(L/2+k,w),w),[(.17,0),(.15,.04),(.025,.06),(.025,.92),(.05,.95),(.05,1.0),(0,1.04)],7,'gold')
                    a,b,c=[(L/2+k,gy(L/2+k,w)+h,w) for w,h in((.4,.86),(1.35,.70),(2.3,.86))]; D.tube(a,b,.03,'canvas',RED,4); D.tube(b,c,.03,'canvas',RED,4)
                for s in(-1,1): tub(D,(L/2+s*3.2,gy(L/2+s*3.2,1.0)-.04,1.0),1.25)
    return D
def lantern(m,c,k=1.0): m.lathe((c[0],c[1],c[2]),[(0,0),(.10*k,.05*k),(.17*k,.55*k)],6,'gelcoat',(1.9,1.55,0.95),smooth=False); m.lathe((c[0],c[1]+.55*k,c[2]),[(.20*k,0),(.11*k,.16*k),(.03*k,.22*k),(0,.32*k)],6,'gelcoat',(0.10,0.10,0.10),smooth=False)
def tub(m,c,k=1.0): m.box(c[0]-.34*k,c[0]+.34*k,c[1],c[1]+.62*k,c[2]-.34*k,c[2]+.34*k,'stone',(1.12,1.06,0.95),'d'); m.lathe((c[0],c[1]+.60*k,c[2]),[(.10*k,0),(.36*k,.10*k),(.47*k,.36*k),(.44*k,.60*k),(.27*k,.82*k),(0,.92*k)],9,'grass',(0.95,1.25,0.75))

def parasol(m,c,r=1.6,tint=W,h=2.5):
    m.tube((c[0],c[1],c[2]),(c[0],c[1]+h+0.35,c[2]),0.03,'gelcoat',(0.8,0.8,0.8),4); n=8; E=[(c[0]+r*math.cos(-2*math.pi*j/n),c[1]+h-0.12,c[2]+r*math.sin(-2*math.pi*j/n)) for j in range(n)]; t=(c[0],c[1]+h+0.35,c[2])
    for j in range(n): a,b=E[j],E[(j+1)%n]; m.poly([a,b,t],'canvas',tint); m.poly([t,b,a],'canvas',mul(tint,0.75)); m.poly([(a[0],a[1]-0.2,a[2]),(b[0],b[1]-0.2,b[2]),b,a],'canvas',tint)
def table(m,c,seat=(0.55,0.36,0.2),n=3,yaw=0.0):
    m.cyl((c[0],c[1]+0.70,c[2]),0.38,0.03,10,'gelcoat',(1.1,1.08,1.02)); m.cyl((c[0],c[1],c[2]),0.03,0.70,4,'gelcoat',(0.2,0.2,0.2),cap=False)
    for i in range(n):
        with m.yaw((c[0]+0.75*math.cos(yaw+i*2*math.pi/n),c[1],c[2]+0.75*math.sin(yaw+i*2*math.pi/n)),math.degrees(yaw+i*2*math.pi/n)-90): m.box(-0.2,0.2,0.42,0.47,-0.2,0.2,'canvas',seat,''); m.box(-0.2,0.2,0.47,0.88,0.17,0.21,'canvas',seat,''); [m.box(x-0.02,x+0.02,0,0.42,z-0.02,z+0.02,'gelcoat',(0.25,0.2,0.15),'ud') for x in(-0.18,0.18) for z in(-0.17,0.18)]

def cafe():
    A=Mesh('cafe'); T=Mesh('cafe_terrace_near'); CR=(1.12,1.03,0.86); TR=(1.18,1.13,1.02); GR=(0.20,0.33,0.26)
    ring=[(319.2,-355.3),(288.6,-314.3),(291.6,-303.6),(296.6,-296.3),(332,-271.1),(361.3,-309),(357.8,-325.2),(351.9,-335.9),(341.4,-344.5),(342.7,-350.3),(338.2,-356.5),(330.4,-356.4),(327.6,-353.9)]
    ring=orient(ring); i0=ring.index((319.2,-355.3)); ring=ring[i0:]+ring[:i0]
    G=dict(H=5.6,w=2.9,h=4.4,sill=0.35,arch=True,win=('win_c',2),win_tint=(1.1,1.0,0.85),frame=0.2,key=True,depth=0.4,pil=(0.55,0.15),seg=8); F1=dict(H=4.6,w=1.8,h=3.1,sill=0.25,win=('win_a',None),frame=0.18,hood='arc',depth=0.3,balcony=('iron',0.8),pil=(0.5,0.12)); F2=dict(H=3.7,w=1.5,h=2.3,sill=0.75,win=('win_a',None),frame=0.16,key=True,sillbox=True,pil=(0.45,0.1))
    belle(A,ring,0,[G,F1,F2],CR,TR,'plaster',bay=4.2,plain=range(5,13),foot=8,flat=True); H=13.9
    A.mansard(offset(ring,-0.3),H+0.78,4.4,2.8,'slate',SLATE,'gravel',W,dormers=(4.2,1.2,1.5,0.6),trim_tint=TR)
    core=offset(ring,-9); A.prism(core,H+5,H+8.2,'curtain',W,'gravel'); A.sweep(core,H+8.0,[(0,0),(0.9,0.1),(0.9,0.4),(0,0.4)],'stone',TR)
    # corner turret between the road and the square
    c=(293.2,-307.6); r=5.4; tur=arc(c[0],c[1],r,360,0,12)[:-1]
    for i in range(12): A.facade(tur[i],tur[(i+1)%12],0,[dict(G,w=1.7,pil=None,h=4.3),dict(F1,w=1.4,pil=None),dict(F2,w=1.2,pil=None)],n=1,tint=CR,trim_tint=TR,seed=i)
    A.sweep(tur,-6,[(0.1,0),(0.1,6.5),(0,6.6)],'ashlar',CR); A.sweep(tur,H-0.65,CORNICE,'stone',TR,band=(1,1)); A.sweep(tur,5.3,GENERAL,'stone',TR); A.sweep(tur,9.9,GENERAL,'stone',TR)
    P=[(1.06,0),(1.06,1.2),(0.98,2.7),(0.80,4.2),(0.54,5.3),(0.30,5.9),(0.2,6.0)]; A.loft([[(c[0]+(x-c[0])*s,H+0.8+yy,c[1]+(z-c[1])*s) for x,z in tur] for s,yy in P],'copper',W,smooth=False); A.lathe((c[0],H+6.8,c[1]),[(1.1,0),(1.1,1.3),(1.4,1.4),(1.4,1.6),(0.6,2.6),(0.05,3.3)],10,'copper'); A.finial((c[0],H+10,c[1]),1.2)
    # the glass front to the square: an iron veranda with a curved roof, red-and-cream awnings
    a,b=(296.6,-296.3),(332.0,-271.1)
    with A.wall(a,b,0):
        L=A.L; D=5.2; IR=GR; n=12; A.box(0.6,L-1.0,0,0.45,0.05,D,'stone',TR,'bd')
        for i in range(n):
            u0,u1=0.6+(L-1.6)*i/n,0.6+(L-1.6)*(i+1)/n; e=0.004; A.poly([(u0,0.45,D-0.05),(u1,0.45,D-0.05),(u1,3.35,D-0.05),(u0,3.35,D-0.05)],'win_c',(1.0,1.15,1.05),[(0+e,1-e),(.5-e,1-e),(.5-e,.5+e),(0+e,.5+e)])
            Q=[(D,3.75),(D*0.82,4.45),(D*0.5,4.95),(0.05,5.2)]
            for k in range(3): A.poly([(u0,Q[k][1],Q[k][0]),(u1,Q[k][1],Q[k][0]),(u1,Q[k+1][1],Q[k+1][0]),(u0,Q[k+1][1],Q[k+1][0])],'curtain',(0.9,1.25,1.15),[(u0/3,.2+.25*k),(u1/3,.2+.25*k),(u1/3,.45+.25*k),(u0/3,.45+.25*k)])
            for u in((u0,) if i<n-1 else (u0,u1)): A.box(u-0.08,u+0.08,0.45,3.8,D-0.12,D+0.08,'gelcoat',IR,'bdu'); [A.tube((u,Q[k][1]+0.03,Q[k][0]),(u,Q[k+1][1]+0.03,Q[k+1][0]),0.06,'gelcoat',IR,4) for k in range(3)]
            aw=(1.20,0.22,0.20) if i%2 else (1.2,1.14,1.02); A.poly([(u0+0.1,2.75,D+1.7),(u1-0.1,2.75,D+1.7),(u1-0.1,3.45,D+0.1),(u0+0.1,3.45,D+0.1)],'canvas',(1.12,0.20,0.17)); A.poly([(u0+0.1,3.44,D+0.1),(u1-0.1,3.44,D+0.1),(u1-0.1,2.74,D+1.7),(u0+0.1,2.74,D+1.7)],'canvas',(0.7,0.13,0.11)); A.poly([(u0+0.1,2.45,D+1.72),(u1-0.1,2.45,D+1.72),(u1-0.1,2.78,D+1.72),(u0+0.1,2.78,D+1.72)],'stone',W,[(0,.997),(.4,.997),(.4,.88),(0,.88)],mat='cut')
        A.box(0.5,L-0.9,3.35,3.8,D-0.1,D+0.14,'gelcoat',IR,'b'); A.sign(L/2,3.95,D+0.02,6.2,1.55,'CAFE',0.12,(0.62,0.5,0.26))
        for s0 in(0.6,L-1.0): k=1 if s0>5 else -1; p=[(s0,0.45,0.05),(s0,0.45,D),(s0,3.75,D),(s0,4.45,D*.82),(s0,4.95,D*.5),(s0,5.2,0.05)]; A.poly(p if k<0 else p[::-1],'win_c',(1,1.1,1.05),[(z/D*.49,.99-yy/5.4*.48) for _,yy,z in (p if k<0 else p[::-1])])
        T.push((a[0],0,a[1]),((b[0]-a[0])/L,0,(b[1]-a[1])/L))
        for i in range(13):
            for j in range(3):
                u,w=1.8+i*(L-4)/12+(0.5 if j%2 else 0),D+2.7+j*2.15
                table(T,(u,0.02,w),yaw=i*1.7+j)
                if (i+j)%2==0: parasol(T,(u+0.9,0,w+0.9),1.45,(1.18,1.12,1.0) if j%2 else (1.1,0.25,0.22))
        for i in range(10): u=1.0+i*(L-3)/9; T.box(u-0.9,u+0.9,0,0.55,D+8.9,D+9.4,'gelcoat',GR,'bd'); T.box(u-0.85,u+0.85,0.55,1.05,D+8.93,D+9.37,'grass',(1.1,1.3,1.0),'bd')
        T.pop()
        for u in(6,L-6): A.flag((u,H+0.9,-0.4),6.5,2.4)
    # awnings along the road
    a,b=ring[0],ring[1]
    with A.wall(a,b,0):
        L=A.L; k=round(L/4.2)
        for i in range(k): u=L*(i+.5)/k; A.poly([(u-1.55,3.9,1.15),(u+1.55,3.9,1.15),(u+1.55,4.9,0.16),(u-1.55,4.9,0.16)],'canvas',(1.12,0.20,0.17)); A.poly([(u-1.55,3.6,1.17),(u+1.55,3.6,1.17),(u+1.55,3.92,1.17),(u-1.55,3.92,1.17)],'stone',W,[(0,.997),(.4,.997),(.4,.88),(0,.88)],mat='cut')
        A.sign(L*0.5,5.62,0.30,5.0,1.1,'CAFE',0.1,(0.62,0.5,0.26))
    check('cafe',[A,T],42.8); return save(OUT+'cafe.glb',[A,T],(322,-318))

def hermitage():
    A=Mesh('hermitage'); B=Mesh('belle_epoque'); C=Mesh('hermitage_back'); CR=(1.16,1.05,0.84); TR=(1.2,1.16,1.06); PINK=(1.14,0.93,0.76)
    f=lambda H,h,kind=None,hood=None,**k: dict(dict(H=H,w=1.4,h=h,sill=0.12 if kind else 0.85,win=('win_a',None),frame=0.16,hood=hood,depth=0.28,balcony=(kind,0.8) if kind else None),**k)
    # the house on the climb: 45 m along the road
    r=[(145.2,-112.1),(139.6,-108.9),(144.4,-94.0),(159.6,-99.5),(167.7,-102.0),(187.0,-106.5),(178.7,-133.9),(170.5,-130.5),(166.6,-125.3),(147.6,-117.9)]; r=orient(r); i0=r.index((139.6,-108.9)); r=r[i0:]+r[:i0]
    fl=[dict(H=5.4,w=2.1,h=4.0,sill=0.5,arch=True,win=('win_c',2),frame=0.18,key=True,wall='ashlar',depth=0.35),f(4.4,3.0,'stone','arc'),f(4.0,2.8,'iron','flat'),f(3.9,2.7,'iron',None,key=True),f(3.4,2.0,None,None,sillbox=True)]
    top=belle(B,r,0,fl,CR,TR,plain=(5,6,7,8,9),bay=3.6,foot=7); B.mansard(offset(r,-0.3),top,4.6,2.8,'slate',SLATE,'gravel',W,dormers=(3.6,1.1,1.6,0.6),trim_tint=TR)
    for c in((147.2,-98.6),(183.4,-109.4)): turret(B,c,3.6,top-0.2,TR)
    # the Hermitage: the wing whose loggias look over the harbour
    w=orient([(190.4,-106.4),(213.3,-114.2),(210.4,-124.1),(205.4,-129.2),(205.4,-147.1),(215.3,-151.1),(221.0,-159.2),(201.7,-175.0),(190.2,-159.2),(183.9,-144.2),(181.5,-131.9),(186.5,-116.7)]); i0=w.index((190.4,-106.4)); w=w[i0:]+w[:i0]
    ln=dict(long=True); fl2=[dict(H=6.0,w=2.6,h=4.9,sill=0.2,arch=True,win=('win_c',2),frame=0.2,key=True,depth=1.6,pil=(0.6,0.2)),f(4.8,3.6,'stone','flat',long=True,w=1.9,arch=True,pil=(0.5,0.14)),f(4.3,3.0,'iron','flat',pil=(0.5,0.14)),f(4.2,2.9,'iron',None,key=True,pil=(0.5,0.14)),f(4.0,2.6,'iron',None),f(3.5,2.1,None,None,sillbox=True)]
    top=belle(A,w,0,fl2,PINK,TR,plain=(4,5,6,7,8,9,10),bay=3.55,foot=7,seed=5); A.balustrade(offset(w,0.3),top,1.0,TR,urn=2,post=5); A.mansard(offset(w,-2.2),top,4.6,3.0,'slate',SLATE,'gravel',W,dormers=(3.8,1.1,1.6,0.8),trim_tint=TR)
    with A.wall(w[0],w[1],0):
        L=A.L; A.box(L/2-4.4,L/2+4.4,top,top+3.4,-3,-0.2,'stone',TR,'bd'); P=[(L/2+4.8*math.cos(math.pi*i/10),top+3.4+2.6*math.sin(math.pi*i/10)) for i in range(11)]; A.poly([(x,y,0.0) for x,y in P],'stone',TR); [A.poly([(P[i][0],P[i][1],0),(P[i][0],P[i][1],-3),(P[i+1][0],P[i+1][1],-3),(P[i+1][0],P[i+1][1],0)],'stone',TR) for i in range(10)]
        A.sign(L/2,top+1.0,-0.1,7.0,1.5,'HOTEL',0.05,(0.75,0.58,0.3)); A.poly([(L/2-2.6,top+3.7,0.03),(L/2+2.6,top+3.7,0.03),(L/2+1.8,top+5.0,0.03),(L/2-1.8,top+5.0,0.03)],'ornament',TR,[(0,.495),(.5,.495),(.42,.255),(.08,.255)]); A.flag((L/2,top+5.9,-1.5),6,2.4)
    # the older wings behind, round their courtyard
    o=orient([(140.0,-171.6),(118.7,-116.6),(102.7,-106.3),(63.2,-125.2),(56.5,-111.2),(64.6,-111.0),(99.0,-93.9),(126.8,-106.6),(136.4,-125.6),(150.7,-125.0),(162.6,-129.1),(173.9,-156.7),(173.2,-158.9)])
    top=belle(C,o,2,[dict(H=5.0,w=1.7,h=3.6,sill=0.4,arch=True,win=('win_a',None),frame=0),f(4.0,2.8,'iron'),f(3.8,2.6,'iron'),f(3.7,2.5,'iron'),f(3.6,2.4)],CR,TR,plain=(0,2,3,4,5,10,11,12),bay=4.2,foot=10); C.mansard(offset(o,-0.4),top,4.4,2.8,'slate',SLATE,'gravel',W,dormers=(4.2,1.1,1.5,0.6),trim_tint=TR)
    c=(147,-136); full=arc(c[0],c[1],7.5,360,0,16)[:-1]; C.prism(full,top,top+3.5,'stone',TR); C.loft([[(c[0]+(x-c[0])*s,top+3.5+y,c[1]+(z-c[1])*s) for x,z in full] for s,y in((1.05,0),(1.0,1.6),(.8,3.6),(.5,5),(.2,5.7),(.12,5.8))],'curtain',(0.9,1.3,1.2)); C.lathe((c[0],top+9.2,c[1]),[(1,0),(1,1),(1.2,1.1),(.1,2.4)],8,'copper')
    check('hermitage',[A,B,C],39.5); return save(OUT+'hermitage.glb',[A,B,C],(170,-130))

def turret(m,c,r,y,trim=TRIM,roof='slate',tint=SLATE):
    """a round corner turret on a roof: drum with windows, pointed dome"""
    n=10; m.lathe((c[0],y,c[1]),[(r,0),(r,2.6),(r+0.35,2.75),(r+0.35,3.1)],n,'stone',trim,smooth=False)
    for j in range(n):
        a=-2*math.pi*(j+.5)/n; x,z=c[0]+r*0.955*math.cos(a),c[1]+r*0.955*math.sin(a)
        with m.push((x,y,z),(math.sin(a),0,-math.cos(a))): m.poly([(-0.5,0.5,0.05),(0.5,0.5,0.05),(0.5,2.2,0.05),(-0.5,2.2,0.05)],'win_a',W,[(0,.49),(.49,.49),(.49,0),(0,0)])
    m.lathe((c[0],y+3.1,c[1]),[(r+0.3,0),(r+0.2,0.8),(r*0.86,2.2),(r*0.6,3.8),(r*0.3,5.2),(0.12,6.4)],n,roof,tint); m.finial((c[0],y+9.4,c[1]),1.0)
if __name__=='__main__':
    todo=sys.argv[1:] or ['grand_hotel','cafe','hermitage']
    for t in todo: globals()[t]()
