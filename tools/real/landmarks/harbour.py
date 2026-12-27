"""The harbour front: yacht club, swimming stadium, the restaurant at Rascasse, the hexagonal hall by the tunnel's end.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/harbour.py [name ...]      (from the project's root)"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from hotels import parasol,table
from shapely.geometry import Polygon,Point
OUT='assets/real/models/monaco/'
WHITE=(1.24,1.23,1.20); STEEL=(1.05,1.07,1.08); DARK=(0.24,0.26,0.28)

def yacht_club():
    """200 m of white decks, stepped like a ship's; masts, booms and canvas on the harbour side. y = 0 is the quay"""
    A=Mesh('yacht_club'); D=Mesh('yacht_club_near')
    # the outline, straightened: a long body with a round bow in the west
    p=Polygon([(243.0,-42.6),(238.6,-40.6),(235.6,-36.6),(234.9,-32.2),(236.0,-28.4),(238.4,-25.4),(242.0,-23.6),(246.3,-22.9),(399.6,-67.0),(392.4,-73.6)]); p=p.difference(road_line(4.6)); r=orient(list(max(getattr(p,'geoms',[p]),key=lambda g:g.area).simplify(0.4).exterior.coords)[:-1])
    dx,dz=(399.6-246.3)/159.5,(-67.0+22.9)/159.5; ax=(dx,dz); q=lambda u,w:(246.3+dx*u-dz*w,-22.9+dz*u+dx*w)       # u along the harbour side to the east, w out over the quay
    body=Polygon(r); from shapely.geometry import box as bx
    def cut(u0,u1,w0,w1): return Polygon([q(u0,w0),q(u1,w0),q(u1,w1),q(u0,w1)]).intersection(body)
    H=[0,4.9,8.7,12.5,16.0]; ext=[(-12,160,-40,0),(-8,158,-40,-1.5),(2,150,-40,-4.5),(18,118,-40,-7.0)]
    for k,(u0,u1,w0,w1) in enumerate(ext):
        for g in shapes(cut(u0,u1,w0,w1).buffer(-0.01),60,0.15):
            I=offset(g,-2.6 if k else -0.8); h=H[k+1]-H[k]
            for i in range(len(I)):                             # glazing with slim posts
                a,b=I[i],I[(i+1)%len(I)]; L=math.hypot(b[0]-a[0],b[1]-a[1])
                if L<0.3: continue
                with A.wall(a,b,H[k]):
                    n=max(1,round(L/3.2)); A.poly([(0,0,0),(L,0,0),(L,h,0),(0,h,0)],'curtain',(1.05,1.05,1.02),[(0,1),(n,1),(n,0),(0,0)])
            # the slab above, thin and wide, tapering to its edge
            S=offset(g,0.9); A.sweep(S,H[k+1]-0.55,[(-2.2,-0.05),(0,0.27),(0,0.42),(-0.2,0.55)],'gelcoat',WHITE); A.flat(offset(S,-0.2),H[k+1],'teak',(1.35,1.3,1.22)); A.flat(offset(S,-2.2),H[k+1]-0.6,'gelcoat',(1.0,1.0,0.98),down=True)
            if k<len(ext): 
                R=offset(S,-0.35); [A.card(R[i],R[(i+1)%len(R)],H[k+1],1.05,'rail',W) for i in range(len(R))]
    A.sweep(r,-3,[(0.15,0),(0.15,3.2),(0,3.25)],'stone',(1.1,1.08,1.02))
    top=[q(30,-9),q(96,-9),q(96,-15),q(30,-15)]; top=orient(top); A.prism(top,H[4],H[4]+3.0,'curtain',W); S=offset(top,1.6); A.sweep(S,H[4]+2.9,[(-1.6,-0.05),(0,0.2),(0,0.35),(-0.2,0.45)],'gelcoat',WHITE); A.flat(offset(S,-0.2),H[4]+3.35,'gravel',(1.2,1.2,1.2)); A.flat(offset(S,-1.6),H[4]+2.85,'gelcoat',(1,1,1),down=True)
    for i in range(10): 
        a=[q(33+i*6.2,-10),q(38+i*6.2,-10),q(38+i*6.2,-14),q(33+i*6.2,-14)]; A.poly([(a[0][0],H[4]+3.5,a[0][1]),(a[1][0],H[4]+3.5,a[1][1]),(a[2][0],H[4]+4.1,a[2][1]),(a[3][0],H[4]+4.1,a[3][1])],'ship_glass',(2.5,3.2,5.0))
    # masts with booms, stays and sun sails every 9 m on the harbour side
    for i in range(16):
        u=2+i*9.6; x,z=q(u,1.7); hh=15.5 if 1<i<13 else 11.5; A.cyl((x,0,z),0.17,hh,8,'gelcoat',WHITE,0.09)
        for k,l in((1,5.0),(2,5.4)):
            y=H[k]+2.9; b=q(u,1.7+l*0.72); c=q(u,-3.0); A.tube((x,y,z),(b[0],y+0.25,b[1]),0.07,'gelcoat',WHITE,5); A.tube((x,y,z),(c[0],y,c[1]),0.07,'gelcoat',WHITE,5); A.tube((b[0],y+0.25,b[1]),(x,min(y+3.6,hh),z),0.025,'gelcoat',STEEL,3)
            if i<15 and k==1 and i%3!=2:
                e=q(u+9.6,1.7); f=q(u+9.6,1.7+l*0.72); P=[(x,y+0.1,z),(e[0],y+0.1,e[1]),(f[0],y+0.28,f[1]),(b[0],y+0.28,b[1])]; mid=tuple(sum(t[j] for t in P)/4-(0.45 if j==1 else 0) for j in range(3))
                for j in range(4): t=[P[j],P[(j+1)%4],mid]; A.poly(t,'canvas',(1.25,1.24,1.18)); A.poly(t[::-1],'canvas',(1.05,1.04,1.0))
    # the tall signal mast at the bow, dressed with flags
    x,z=q(-6,-6); y=H[3]+0.0; A.cyl((x,H[2],z),0.22,24,8,'gelcoat',WHITE,0.08); A.tube(tuple([x-4*dx,H[2]+13,z-4*dz]),tuple([x+4*dx,H[2]+13,z+4*dz]),0.07,'gelcoat',WHITE,5)
    for s in(-1,1): A.tube((x+s*4*dx,H[2]+13,z+s*4*dz),(x,H[2]+23,z),0.02,'gelcoat',STEEL,3)
    A.flag((x,H[2]+15,z),8.4,3.4,mast=False)
    cols=[(1.2,.15,.15),(1.2,1.1,.2),(.15,.3,1.1),(1.2,1.2,1.2)]
    for s in(-1,1):
        for i in range(9): t=(i+.5)/9; bx_=x+s*(16*t)*dx; bz=z+s*(16*t)*dz; yy=H[2]+23.5-t*17; A.poly([(bx_,yy,bz),(bx_+0.9*dx,yy-0.9*s,bz+0.9*dz),(bx_+0.45*dx,yy-1.1,bz+0.45*dz)],'canvas',cols[i%4]); A.poly([(bx_,yy,bz),(bx_+0.45*dx,yy-1.1,bz+0.45*dz),(bx_+0.9*dx,yy-0.9*s,bz+0.9*dz)],'canvas',cols[i%4])
    # name on the harbour side and on the road side
    a,b=q(20,0.95),q(120,0.95)
    with A.wall((a[0],a[1]),(b[0],b[1]),0): A.sign(18,H[2]-0.55-1.9,0.05,13.5,1.7,'YACHT CLUB',0.08,(0.9,0.9,0.92))
    k=max(range(len(r)),key=lambda i:math.hypot(r[i][0]-r[(i+1)%len(r)][0],r[i][1]-r[(i+1)%len(r)][1]) if (r[i][0]>r[(i+1)%len(r)][0]) else 0)
    with A.wall(r[k],r[(k+1)%len(r)],0): A.sign(A.L*0.45,2.9,-0.35,9.5,1.2,'YACHT CLUB',0.3,(0.9,0.9,0.92))
    for i in range(24):                                        # life on the decks
        u=6+i*5.6; t=q(u,-3.6-(i%3)*0.9); table(D,(t[0],H[1]+0.02 if i%2 else H[2]+0.02,t[1]) if not i%2 else (q(u,-0.6)[0],H[1]+0.02,q(u,-0.6)[1]),(1.1,1.1,1.05),4,i)
        if i%3==0: t=q(u+1,-5.6); parasol(D,(t[0],H[3]+0.02,t[1]),1.6,(1.2,1.19,1.12))
    check('yacht_club',[A,D],5.0); return save(OUT+'yacht_club.glb',[A,D],(315,-50),rays=16)

def pool():
    """the swimming stadium between the track and the pit straight. y = 0 is the deck, about 2.4 m above the sea"""
    A=Mesh('pool'); P=[(-172.7,244.9),(-163.9,293.6),(-145.1,290.3),(-153.9,241.6)]; P=orient(P); BL=(0.95,1.05,1.15); TILE_=(1.15,1.13,1.06)
    d=((-163.9+172.7)/49.49,(293.6-244.9)/49.49); n=(d[1],-d[0]); q=lambda u,w:(-172.7+d[0]*u+n[0]*w,244.9+d[1]*u+n[1]*w)       # u along the pool to the south, w across to the harbour (19.1 m)
    deck=Polygon([q(-7,-14),q(60,-14),q(60,25),q(-7,25)]).difference(road_line(3.4)); 
    for r in shapes(deck,50,0.3): A.sweep(r,-1.5,[(0,0),(0,1.5)],'stone',TILE_); A.flat(r,0.0,'stone',(1.05,1.02,0.95),holes=[offset(P,0.45)],tile=2.0)
    A.sweep(P,-0.35,[(0.0,0),(0.0,0.5),(0.45,0.5),(0.45,0.35)],'stone',(1.25,1.24,1.2)); A.sweep(P,0,[(0.45,0),(0.45,0.15),(0,0.15)],'stone',(1.25,1.24,1.2)); A.sweep(offset(P,-0.0),-1.0,[(0,0),(-0.02,1.12)][::-1],'mosaic',(1.2,1.2,1.2))
    A.poly([(P[i][0],-0.05,P[i][1]) for i in range(4)],'stone',(1.0,1.12,1.15),[(0,0),(1,0),(1,1),(0,1)],mat='water')
    for i in range(1,8):                                       # lane ropes and starting blocks
        w=19.1*i/8
        for k in range(24): a,b=q(0.3+k*2.04,w),q(0.3+(k+1)*2.04,w); A.tube((a[0],-0.02,a[1]),(b[0],-0.02,b[1]),0.055,'gelcoat',((1.25,.2,.18),(1.25,1.25,1.22))[k%2],4)
    for i in range(8):
        for u,s in((-0.9,1),(50.3,-1)): x,z=q(u,19.1*(i+.5)/8); A.push((x,0.1,z),(n[0],0,n[1])); A.box(-0.28,0.28,0,0.62,-0.3,0.3,'gelcoat',(1.2,1.2,1.18),'d'); A.pop()
    # the diving tower: a concrete blade, three platforms, a stair
    x,z=q(50.8,8.6)
    with A.push((x,0,z),(n[0],0,n[1])):                         # u across the pool, w away from the harbour ... the pool lies towards -w
        A.box(-0.45,0.45,0,10.8,0.2,3.4,'concrete',(1.2,1.18,1.12),'d'); 
        for h,l,wd in((10.0,5.4,1.6),(7.5,4.2,1.3),(5.0,4.6,1.5),(3.0,3.6,1.1)):
            o={10.0:0,7.5:-1.5,5.0:1.55,3.0:-1.45}[h]; A.box(o-wd,o+wd,h-0.28,h,-l+1.0,3.0,'concrete',(1.25,1.23,1.18),''); p=[(o-wd+.06,-l+1.4),(o-wd+.06,2.9),(o+wd-.06,2.9),(o+wd-.06,-l+1.4)]; [A.card(p[i],p[i+1],h,1.05,'rail',W) for i in range(3)]; A.box(o-wd,o+wd,h,h+0.015,-l+1.0,-l+1.8,'canvas',(0.2,0.55,1.1),'d')
        for k in range(4): h0,h1=2.5*k,2.5*(k+1); s=1 if k%2 else -1; A.poly([(-1.9,h0,3.5 if s<0 else 6.6),(-0.8,h0,3.5 if s<0 else 6.6),(-0.8,h1,6.6 if s<0 else 3.5),(-1.9,h1,6.6 if s<0 else 3.5)],'concrete',(1.1,1.08,1.02)); A.poly([(-1.9,h1-.1,6.6 if s<0 else 3.5),(-0.8,h1-.1,6.6 if s<0 else 3.5),(-0.8,h0-.1,3.5 if s<0 else 6.6),(-1.9,h0-.1,3.5 if s<0 else 6.6)],'concrete',(0.8,0.78,0.74)); A.box(-2.0,-0.7,h1-0.2,h1,6.5 if s<0 else 2.4,7.6 if s<0 else 3.6,'concrete',(1.15,1.12,1.06),'')
        for sx in(-1.95,-0.75): A.cyl((sx,0,7.4),0.09,11,6,'gelcoat',STEEL,cap=False)
    # the grandstand's building along the pit straight: arcades below, tiers with blue seats towards the pool
    s0,s1=(-201.8,270.02),(-190.48,267.79); f=(-188.39,331.03); L=62.0; e=((f[0]-s0[0])/62.47,(f[1]-s0[1])/62.47); m=(e[1],-e[0]); g=lambda u,w:(s0[0]+e[0]*u+m[0]*w,s0[1]+e[1]*u+m[1]*w)      # u to the south, w to the pool
    ring=orient([g(0,0),g(0,3.2),g(L,3.2),g(L,0)]); A.sweep(ring,-3,[(0,0),(0,3)],'concrete',WHITE)
    for i in range(4):
        a,b=ring[i],ring[(i+1)%4]; A.facade(a,b,0,[dict(H=3.7,w=2.6,h=2.75,sill=0.15,win=('win_b',None),depth=0.6),dict(H=3.3,w=3.0,h=1.5,sill=1.0,win=('win_b',None),depth=0.35)],bay=4.0,wall='plaster',tint=(1.22,1.18,1.08),trim_tint=WHITE,seed=i)
    A.sweep(ring,3.5,[(0,0),(0.9,0.05),(0.9,0.22),(0,0.27)],'stone',WHITE); A.sweep(ring,7.0,[(0,-0.1),(0.5,0),(0.5,0.35),(-0.2,0.4)],'stone',WHITE); A.flat(ring,7.25,'gravel')
    for i in range(9):
        w0,w1=3.2+i*0.78,3.2+(i+1)*0.78; y=4.3-i*0.45; pp=[g(L,w1),g(0,w1)]
        c=lambda u,w,y:(g(u,w)[0],y,g(u,w)[1]); A.poly([c(L,w0,y),c(0,w0,y),c(0,w1,y),c(L,w1,y)],'concrete',(1.15,1.12,1.06)); A.poly([c(0,w1,y-0.45),c(0,w1,y),c(L,w1,y),c(L,w1,y-0.45)],'concrete',(1.05,1.02,0.96)); A.poly([c(L,w1,y-0.45),c(L,w1,y),c(0,w1,y),c(0,w1,y-0.45)],'concrete',(1.05,1.02,0.96))
        if i<8:
            for k in range(5):
                u0,u1=1.0+k*12.2,1.0+k*12.2+11.0; A.poly([c(u1,w0+.12,y+.42),c(u0,w0+.12,y+.42),c(u0,w0+.52,y+.40),c(u1,w0+.52,y+.40)],'canvas',(0.16,0.45,1.05)); A.poly([c(u1,w0+.10,y+.80),c(u0,w0+.10,y+.80),c(u0,w0+.12,y+.42),c(u1,w0+.12,y+.42)],'canvas',(0.13,0.38,0.95)); A.poly([c(u1,w0+.52,y+.02),c(u1,w0+.52,y+.40),c(u0,w0+.52,y+.40),c(u0,w0+.52,y+.02)][::-1],'canvas',(0.10,0.30,0.8))
    for u in(0,L): ys=[g(u,3.2),g(u,3.2+7.02)]; t=[(ys[0][0],0,ys[0][1]),(ys[1][0],0,ys[1][1]),(ys[1][0],0.3,ys[1][1]),(ys[0][0],4.3,ys[0][1])]; A.poly(t,'plaster',WHITE); A.poly(t[::-1],'plaster',WHITE)
    # a thin roof on raking steel over the upper rows
    for k in range(9): u=1.0+k*7.5; a,b=g(u,2.6),g(u,8.6); A.tube((a[0],7.3,a[1]),(b[0],9.6,b[1]),0.11,'gelcoat',WHITE,5); c_=g(u,0.4); A.tube((c_[0],7.3,c_[1]),(a[0],10.4,a[1]),0.09,'gelcoat',WHITE,5); A.tube((a[0],10.4,a[1]),(b[0],9.6,b[1]),0.04,'gelcoat',WHITE,3)
    a,b,c1,d1=g(0,1.4),g(L,1.4),g(L,8.8),g(0,8.8); rr=[(a[0],9.0,a[1]),(b[0],9.0,b[1]),(c1[0],9.75,c1[1]),(d1[0],9.75,d1[1])]; up=[rr[0],rr[3],rr[2],rr[1]]; lo=[(x,y-0.12,z) for x,y,z in rr]
    if norm(cross(sub(up[1],up[0]),sub(up[2],up[0])))[1]<0: up=up[::-1]; lo=lo[::-1]
    A.poly(up,'canvas',(1.22,1.22,1.2)); A.poly(lo,'canvas',(0.95,0.95,0.95)); A.sweep(orient([a,b,c1,d1]),9.2,[(0,-0.25),(0.05,-0.25),(0.05,0.35),(0,0.35)],'gelcoat',(0.25,0.55,1.1))
    for i in range(4):
        a,b=ring[i],ring[(i+1)%4]
        if math.hypot(b[0]-a[0],b[1]-a[1])>50 and -(b[1]-a[1])<0: 
            with A.wall(a,b,0): A.sign(A.L*0.5,7.5,0.45,12.0,1.5,'STADE NAUTIQUE',0.1,(0.9,0.92,0.95)); [A.flag((A.L*(k+.5)/6,7.4,0.2),6.0,2.0) for k in range(6)]
    # the entrance pavilion, sun beds, parasols, a hedge of planters
    r=orient(ring_of('e9fe')); A.facade(r[0],r[1],0,[dict(H=4.6,w=2.2,h=3.2,sill=0.2,win=('win_b',None),depth=0.3)],tint=(1.22,1.18,1.08)); [A.facade(r[i],r[(i+1)%4],0,[dict(H=4.6,w=2.2,h=3.2,sill=0.2,win=('win_b',None),depth=0.3)],bay=4.2,tint=(1.22,1.18,1.08)) for i in(1,2,3)]; A.sweep(r,-2,[(0,0),(0,2)],'concrete',WHITE); A.sweep(r,4.5,[(0,0),(0.4,0.05),(0.4,0.3),(0,0.35)],'stone',WHITE); A.flat(r,4.8,'gravel')
    for i in range(14):
        x,z=q(2+i*3.4,21.6)
        if road_line(3.6).contains(Point(x,z)): continue
        if road_line(6.0).contains(Point(x,z)): continue
        with A.push((x,0,z),(d[0],0,d[1])): A.box(-0.3,0.3,0.22,0.34,-0.95,0.95,'canvas',(1.22,1.2,1.1) if i%3 else (0.3,0.6,1.1),'d'); A.box(-0.3,0.3,0.30,0.75,-1.0,-0.85,'canvas',(1.22,1.2,1.1),'d')
        if i%2: parasol(A,(x+0.9,0,z+0.9),1.3,(1.2,1.18,1.08) if i%4==1 else (0.25,0.5,1.0))
    check('pool',[A],2.4); return save(OUT+'pool.glb',[A],(-170,285),rays=16)

def rascasse():
    """the low restaurant in the crook of the Rascasse hairpin; its glass front follows the track"""
    A=Mesh('rascasse'); D=Mesh('rascasse_near'); core=Polygon(ring_of('1097')); near=core.buffer(7,quad_segs=10).difference(road_line(3.3)); near=max(getattr(near,'geoms',[near]),key=lambda g:g.area)
    c=core.centroid; r=orient(list(near.buffer(-2.2).buffer(2.2,quad_segs=8).simplify(0.12).exterior.coords)[:-1]); terr=r
    body=orient(list(Polygon(r).buffer(-2.6).intersection(core.buffer(4)).simplify(0.12).exterior.coords)[:-1]); up_=orient(list(Polygon(body).buffer(-3.4).simplify(0.2).exterior.coords)[:-1]); RED=(0.95,0.16,0.14)
    A.sweep(terr,-1.6,[(0,0),(0,1.75),(-0.25,1.75)],'stone',(1.1,1.06,0.98)); A.flat(offset(terr,-0.2),0.15,'teak',(1.25,1.2,1.12))
    for i in range(len(terr)): A.card(offset(terr,-0.2)[i],offset(terr,-0.2)[(i+1)%len(terr)],0.15,1.0,'glass')
    def level(ring,y,h,lay='win_c'):
        for i in range(len(ring)):
            a,b=ring[i],ring[(i+1)%len(ring)]; L=math.hypot(b[0]-a[0],b[1]-a[1])
            if L<0.2: continue
            with A.wall(a,b,y): n=L/3.2; A.poly([(0,0,0),(L,0,0),(L,h,0),(0,h,0)],'curtain',(1.3,1.2,1.0),[(0,1),(n,1),(n,0),(0,0)]); A.box(-0.06,0.06,0,h,-0.02,0.1,'gelcoat',DARK,'bud')
    level(body,0.15,3.2); A.sweep(body,3.3,[(-0.1,-0.05),(1.5,0.05),(1.5,0.5),(0.9,0.55)],'gelcoat',WHITE); A.flat(offset(body,0.9),3.85,'teak',(1.25,1.2,1.12)); A.sweep(offset(body,1.52),3.42,[(0,0),(0.03,0),(0.03,0.22),(0,0.22)],'gelcoat',RED)
    R=offset(body,0.75); [A.card(R[i],R[(i+1)%len(R)],3.85,1.05,'rail') for i in range(len(R))]
    level(up_,3.85,3.0); A.sweep(up_,6.8,[(-0.1,-0.05),(1.8,0.1),(1.8,0.38),(0,0.5)],'gelcoat',WHITE); A.flat(up_,7.25,'gravel')
    x,z=c.x,c.y; A.box(x-2.5,x+2.5,7.2,8.6,z-1.5,z+1.5,'shutter',(0.9,0.9,0.9),'d'); A.flag((x+4,7.2,z),6.5,2.4); A.flag((x-6,7.2,z+1),6.5,2.4,deg=22)
    # the name, towards the cars coming from the pool and towards the pit entry
    B=[(math.hypot(body[(i+1)%len(body)][0]-body[i][0],body[(i+1)%len(body)][1]-body[i][1]),i) for i in range(len(body))]
    for _,i in sorted(B)[-3:]:
        with A.wall(offset(body,1.5)[i],offset(body,1.5)[(i+1)%len(body)],0): A.sign(A.L/2,4.0,-0.05,min(8.0,A.L*0.9),0.95,'RESTAURANT',0.06,DARK)
    P=Polygon(body).buffer(1.0); T=Polygon(terr).buffer(-0.9)
    for i in range(80):
        a=i*2.399; rr=3+0.17*i; t=Point(x+rr*1.4*math.cos(a),z+rr*math.sin(a))
        if T.contains(t) and not P.contains(t): table(D,(t.x,0.15,t.y),(1.1,1.05,0.95),3,a)
        elif Polygon(body).buffer(0.1).contains(t) and not Polygon(up_).buffer(0.8).contains(t) and i%2: table(D,(t.x,3.85,t.y),(1.1,0.25,0.2),3,a); parasol(D,(t.x+.8,3.85,t.y),1.4,(1.2,1.17,1.05))
    check('rascasse',[A,D],2.1); return save(OUT+'rascasse.glb',[A,D],(-65,494),rays=16)

def auditorium():
    """the six-sided hall on the sea by the end of the tunnel, its terraces and its coloured roof"""
    A=Mesh('auditorium'); full=Polygon(ring_of('8d01')).difference(road_line(5.0)); r=shapes(full,300,0.4)[0]; CON=(1.2,1.16,1.08)
    A.sweep(r,-9,[(0.4,0),(0.2,9.0),(0.2,9.9),(-0.2,9.9),(-0.2,9.0)],'blocks',(1.3,1.2,1.05)); A.flat(offset(r,-0.15),0.0,'stone',(0.98,0.94,0.86)); A.railing(offset(r,0.0),0.9,0.9,'rail',W,True)
    c=(446.5,-146.5); ang=26.0; H=lambda s,yaw=ang:[(c[0]+s*math.cos(math.radians(yaw-60*i)),c[1]+s*math.sin(math.radians(yaw-60*i))) for i in range(6)]; ok=lambda h: Polygon(h).difference(road_line(5.0))
    base=shapes(ok(H(26)),50,0.2)[0]
    for i in range(len(base)): A.facade(base[i],base[(i+1)%len(base)],0,[dict(H=4.4,w=3.4,h=3.5,sill=0.05,win=('win_c',3),frame=0.0,depth=0.7)],bay=4.4,wall='concrete',tint=CON,seed=i)
    A.sweep(base,4.2,[(0,0),(1.4,0.1),(1.4,0.75),(1.1,0.9),(-0.2,0.9)],'stone',CON); A.flat(offset(base,0.6),5.05,'stone',(1.0,0.96,0.88))
    # the roof: rings of lozenges, faceted, in the blues, greens and earths of enamelled lava
    pal=[(0.10,0.30,0.75),(0.12,0.52,0.60),(0.80,0.78,0.70),(0.62,0.22,0.16),(0.16,0.20,0.42),(0.20,0.62,0.42),(0.85,0.62,0.22)]
    hts=[(23.5,5.0),(20.0,6.3),(16.0,7.4),(12.0,8.2),(8.0,8.8),(4.0,9.1),(0.01,9.2)]
    b2=shapes(ok(H(23.5)),50,0.2)[0]
    for k in range(len(hts)-1):
        (s0,y0),(s1,y1)=hts[k],hts[k+1]; a0,a1=H(s0),H(s1); q=6-k
        for i in range(6):
            j=(i+1)%6
            for t in range(q):
                f=lambda P,u:(P[i][0]+(P[j][0]-P[i][0])*u,P[i][1]+(P[j][1]-P[i][1])*u)
                p0,p1=f(a0,t/q),f(a0,(t+1)/q); r1,r0=(f(a1,(t+1)/q),f(a1,t/q)); 
                if road_line(4.8).contains(Point(p0)) or road_line(4.8).contains(Point(p1)): continue
                mid=((p0[0]+p1[0]+r0[0]+r1[0])/4,(y0+y1)/2+0.35,(p0[1]+p1[1]+r0[1]+r1[1])/4); C=[(p0[0],y0,p0[1]),(p1[0],y0,p1[1]),(r1[0],y1,r1[1]),(r0[0],y1,r0[1])]
                for z in range(4): A.poly([C[z],C[(z+1)%4],mid],'gelcoat',mul(pal[(k*2+t+i+(z//2)*3)%7],0.9+0.12*(z%2)))
    A.sweep(b2,5.0,[(0.3,0),(0.3,0.5),(-0.4,0.5)],'stone',CON)
    for x,z,l in((446,-112,1),(470,-143,1)): A.flag((x,0,z),9,2.6)
    check('auditorium',[A],7.9); return save(OUT+'auditorium.glb',[A],(446,-146),rays=16)

if __name__=='__main__':
    for t in sys.argv[1:] or ['yacht_club','pool','rascasse','auditorium']: globals()[t]()
