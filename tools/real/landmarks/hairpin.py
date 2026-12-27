"""The terraced hotel above the hairpin and over the tunnel's start, and the terraces over the tunnel's end.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/hairpin.py [name ...]      (from the project's root)
The underside over the road is y = 0, 9.4 m above it."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from shapely.geometry import Polygon,Point
OUT='assets/real/models/monaco/'
CON=(1.16,1.10,0.99); WARM=(1.02,0.90,0.74)

# the drive before the hotel, a deck level with the road at the hairpin's outer side: its edge, height above the sea, what stands on it
DECK=dict(ring=[(434.5,-318),(438.5,-333),(441.5,-341),(447,-349),(455,-353.5),(466,-354.5),(478,-355),(489,-356),(486,-350),(471.2,-332.05),(448.76,-334.1),(440.2,-321.8)],y=25.02,
 cars=[(452.5,-340.5,8,'saloon','black'),(459.5,-341.2,8,'saloon','silver'),(468.0,-341.5,12,'sport','red'),(475.5,-346.0,52,'sport','blue'),(480.0,-351.0,52,'sport','white')],
 tubs=[(447.8,-336.6),(471.6,-334.8),(454.5,-347.6),(460.0,-348.4),(465.6,-348.9)])

def under(m,poly,y0,y1,land,sea,tint=CON):
    """the parts beside the road under the building: plain walls on the land side, rooms and pillars on the sea side"""
    R=road_line(4.2); rest=poly.difference(R)
    for r in shapes(rest,40,0.3):
        c=Polygon(r).representative_point(); (land if height0(c.x,c.y)>5.0 else sea)(m,r)
def height0(x,z,H={}):
    if not H:
        g=json.load(open(SITE+'ground.json')); H['g']=g; H['h']=np.fromfile(SITE+'ground.bin','<f4').reshape(g['nz'],g['nx'])
    g=H['g']; return float(H['h'][int(np.clip((z-g['z0'])/g['step'],0,g['nz']-1)),int(np.clip((x-g['x0'])/g['step'],0,g['nx']-1))])

def hairpin_hotel():
    A=Mesh('hairpin_north'); B=Mesh('hairpin_sea'); C=Mesh('hairpin_roof'); N=7; FH=3.2
    ring=[(507.3,-376.1),(485.3,-350.4),(471.2,-332.05),(448.76,-334.1),(440.2,-321.8),(435.5,-312.8),(430.0,-288.4),(441.7,-264.4),(433.7,-245.4),(468.2,-241.1),(474.3,-225.9),(454.5,-200.0),(432.4,-202.7),(424.1,-224.0),(413.2,-209.2),(426.5,-181.8),(438.6,-182.5),(472.2,-179.0),(504.7,-224.0),(497.75,-242.25),(520.3,-270.4),(512.5,-288.6),(530.05,-310.8),(521.8,-328.5),(532.3,-343.3),(519.1,-371.7)]
    assert area2(ring)<0; full=Polygon(ring)
    # which edges face the sea, the hairpin and the Casino's terraces
    n=len(ring); sea=set(range(17,25)); steps=[0.0]*n
    for i in sea: steps[i]=1.35
    steps[24]=0.6
    for i in(1,2,3,4): steps[i]=0.55
    # the soffit over the road and the edge beam
    A.flat(ring,0.0,'concrete',(0.9,0.88,0.84),down=True); A.sweep(ring,0,[(0,0),(0,1.0)],'concrete',CON); A.flat(offset(ring,-0.05),1.0,'gravel')
    main=set(range(1,8)); M=A
    # floors: one mesh for the side of the hairpin, one for the sea
    for m,part in((A,[i for i in range(n) if i not in sea]),(B,sorted(sea))):
        terraced(PartMesh(m,part),ring,1.0,N,FH,3.9,0,1.9,CON,plants=range(n),steps=steps,upstand=0.42,awnings=((1.24,1.18,1.05),(1.24,1.18,1.05),(1.22,0.92,0.52),(1.10,0.46,0.30)),share=0.26)
    R=list(ring)
    for k in range(N-1): R=inset(R,steps)
    top=1.0+N*FH; C.sweep(R,top,[(-1.9,-0.26),(0.25,-0.26),(0.25,0.15)],'stone',CON); C.flat(offset(R,0.25),top+0.15,'gravel',(1.1,1.05,0.98)); C.sweep(R,top+0.15,[(0,0),(0,0.95),(-0.15,0.95),(-0.15,0)],'stone',CON)
    for i in range(0,n,1):
        if i in sea or i in(1,2,3): a,b=R[i],R[(i+1)%n]; C.card(a,b,top+1.0,0.5,'glass')
    y=top+0.16
    # the roof: pool, decks, shades, a restaurant pavilion, plant rooms
    with C.yaw((478,y,-232.0),-55):
        C.box(-15,15,0,0.25,-9,7,'teak',(1.3,1.25,1.2),'d'); C.sweep([(-8,3.2),(8,3.2),(8,-3.2),(-8,-3.2)],0.25,[(0.5,0),(0.5,0.18),(0,0.18),(0,0)],'stone',(1.1,1.08,1.02)); C.poly([(-8,0.32,3.2),(8,0.32,3.2),(8,0.32,-3.2),(-8,0.32,-3.2)],'stone',(1.1,1.2,1.2),[(0,0),(8,0),(8,3.2),(0,3.2)],mat='water')
        for i in range(9):
            for s in(-1,1): C.box(-12+i*3-0.3,-12+i*3+0.3,0.45,0.55,s*5.4-0.9,s*5.4+0.9,'canvas',(1.2,1.18,1.12),'d')
            if i%2==0: parasol2(C,(-12+i*3+1.3,0.25,5.4))
    pav=[(462,-331),(446,-312),(442,-292),(458,-300),(476,-322)]; pav=orient(pav); C.prism(pav,y,y+3.6,'curtain',W,'gravel'); C.sweep(offset(pav,0.0),y+3.4,[(0,0),(1.3,0.05),(1.3,0.4),(0,0.45)],'stone',CON)
    for x,z,a,b,h in((500,-330,7,5,2.6),(512,-352,8,5,2.8),(452,-262,8,6,2.6),(446,-220,7,5,2.4),(492,-300,6,9,3.0)): 
        with C.yaw((x,y,z),-52): C.box(-a/2,a/2,0,h,-b/2,b/2,'concrete',(1.05,1.02,0.96),'d'); C.box(-a/2+.6,a/2-.6,h,h+0.5,-b/2+.6,b/2-.6,'shutter',(0.8,0.8,0.8),'d')
    # towards the hairpin: name, canopy over the drive, glazed lobby
    a,b=ring[2],ring[3]
    with A.wall(a,b,0):
        L=A.L; y1=7.0                                         # the drive lies about 25 m above the sea
        A.box(1.0,L-1.0,y1+3.3,y1+3.75,-0.5,7.5,'stone',CON,'b'); A.box(1.2,L-1.2,y1+3.0,y1+3.3,-0.5,7.3,'gelcoat',(1.0,0.8,0.5),'bu')
        for u in(2.4,L/2,L-2.4): A.cyl((u,y1-9,6.6),0.28,12.0,10,'stone',CON,cap=False)
        A.poly([(1,y1-0.4,0.15),(L-1,y1-0.4,0.15),(L-1,y1+3.1,0.15),(1,y1+3.1,0.15)],'curtain',W,[(0,1),(6,1),(6,0),(0,0)])
        for i in range(3): A.flag((L*(0.25+0.25*i),y1+3.75,6.4),4.2,1.9)
        with C.wall(R[2],R[3],top): L=C.L; C.box(L/2-7.4,L/2+7.4,0.9,1.0,-0.35,-0.25,'gelcoat',(0.5,0.5,0.5)); C.sign(L/2,1.05,-0.2,11.0,2.2,'HOTEL',0.12,(0.8,0.78,0.72))
    # the drive itself: a deck of pale stone on a wall, box hedge and railing towards the road
    y1=7.0; dk=Polygon(DECK['ring']).difference(road_line(3.4)).difference(full.buffer(0.02))
    for r in shapes(dk,30,0.2):
        A.prism(r,-1.5,y1,'blocks',(1.25,1.15,0.98),'ashlar',(1.12,1.06,0.96)); q=len(r)
        for i in range(q):
            a,b=r[i],r[(i+1)%q]; p=Point((a[0]+b[0])/2,(a[1]+b[1])/2)
            if full.distance(p)<0.6 or math.hypot(b[0]-a[0],b[1]-a[1])<0.5: continue
            with A.wall(a,b,y1): L=A.L; A.box(0,L,0,0.45,-0.95,0.0,'stone',CON,'d'); A.box(0.1,L-0.1,0.45,1.0,-0.85,-0.12,'grass',(1.0,1.25,0.8),'d')
    # below the soffit
    def land(m,r): m.prism(r,-13,0.02,'concrete',(1.06,1.0,0.9))
    def seaside(m,r):
        i=offset(r,-1.2); m.prism(i,-13.5,0.02,'curtain',(1.0,1.02,1.0)); 
        for k in range(1,4): m.sweep(r,-13.5+k*3.35,[(-1.2,-0.25),(0,-0.25),(0,0.85),(-0.14,0.85),(-0.14,0.02),(-1.2,0.02)],'stone',CON)
        m.flat(r,-13.4,'concrete',(0.8,0.78,0.74),down=True); m.sweep(r,-13.4,[(0,0),(0,0.9),(-1.2,0.9)],'concrete',CON)
        for j in range(len(r)):                                # pillars standing in the sea
            a,b=i[j],i[(j+1)%len(r)]; l=math.hypot(b[0]-a[0],b[1]-a[1]); q=int(l/7.5)
            for t in range(q): x,z=a[0]+(b[0]-a[0])*(t+.5)/q,a[1]+(b[1]-a[1])*(t+.5)/q; m.cyl((x,-26,z),0.55,12.7,8,'concrete',(0.95,0.92,0.86),cap=False)
    under(B,full,-14,0,land,seaside)
    check('hairpin_hotel',[A,B,C],18.0); return save(OUT+'hairpin_hotel.glb',[A,B,C],(475,-285),rays=16)
def parasol2(m,c):
    from hotels import parasol; parasol(m,c,1.5,(1.18,1.14,1.05))
class PartMesh:
    """a Mesh that takes only the edges in `part` of what terraced() builds"""
    def __init__(s,m,part): s.m=m; s.part=set(part)
    def sweep(s,ring,y,prof,layer,tint=W,closed=True,**k):
        rs=[offset(ring,w) if abs(w)>1e-6 else list(ring) for w,_ in prof]; n=len(ring)
        for i in s.part:
            j=(i+1)%n
            for q in range(len(prof)-1): a,b=rs[q],rs[q+1]; y0,y1=y+prof[q][1],y+prof[q+1][1]; s.m.poly([(a[i][0],y0,a[i][1]),(a[j][0],y0,a[j][1]),(b[j][0],y1,b[j][1]),(b[i][0],y1,b[i][1])],layer,tint)
    def wall(s,a,b,y=0.0): r=s.m.wall(a,b,y); s.L=s.m.L; return r
    def __getattr__(s,k): return getattr(s.m,k)

def star():
    """white terraces over the end of the tunnel, stepping back from the harbour"""
    A=Mesh('star'); ring=[(315.2,-111.0),(321.5,-96.6),(316.6,-94.0),(322.6,-79.7),(353.7,-76.4),(361.0,-84.8),(396.8,-80.4),(422.6,-117.7),(409.0,-144.6),(436.6,-181.6),(426.5,-181.8),(413.2,-209.2),(385.0,-170.4),(374.4,-157.0),(362.0,-145.4),(345.0,-132.2)]
    ring=orient(ring); full=Polygon(ring); n=len(ring); A.flat(ring,0,'concrete',(0.9,0.88,0.84),down=True); A.sweep(ring,0,[(0,0),(0,0.8)],'stone',CON); A.flat(offset(ring,-0.05),0.8,'stone',(0.95,0.9,0.82))
    seaE=[i for i in range(n) if (ring[i][1]+ring[(i+1)%n][1])/2>-0.93*((ring[i][0]+ring[(i+1)%n][0])/2-400)-125 or i in(0,1,2,3)]; steps=[0.0]*n
    for i in range(n):
        a,b=ring[i],ring[(i+1)%n]; nx,nz=-(b[1]-a[1]),(b[0]-a[0])
        if nz>0 or nx<0 and nz>-abs(nx)*0.3 and a[0]<330: steps[i]=1.6 if nz>0 else 1.0
    land=[i for i in range(n) if steps[i]==0]
    R,y=terraced(A,ring,0.8,4,3.3,4.4,0,2.2,(1.2,1.18,1.12),upstand=0.35,steps=steps,plants=range(0,n,2),awnings=((1.24,1.20,1.10),(0.55,0.72,0.92)),share=0.22)
    A.sweep(R,y,[(-2.2,-0.3),(0.5,-0.3),(0.5,0.2),(0,0.25)],'stone',(1.2,1.18,1.12)); A.flat(offset(R,0.1),y+0.22,'gravel',(1.1,1.05,0.98)); I=offset(R,-6); A.prism(I,y+0.2,y+3.4,'curtain',W,'gravel'); A.sweep(I,y+3.3,[(0,0),(1.5,0.05),(1.5,0.35),(0,0.4)],'stone',(1.2,1.18,1.12)); [A.card(R[i],R[(i+1)%n],y+0.22,1.0,'glass') for i in range(n)]
    def landw(m,r): m.prism(r,-9.5,0.02,'blocks',(1.3,1.2,1.05))
    def seaw(m,r):
        m.sweep(r,-9.5,[(0,0),(0,1.0)],'blocks',(1.3,1.2,1.05)); k=len(r)
        for i in range(k):
            a,b=r[i],r[(i+1)%k]; m.facade(a,b,-8.5,[dict(H=8.52,w=3.4,h=6.6,sill=0.0,arch=True,win=('win_c',3),frame=0.25,depth=0.8,seg=8)],bay=5.4,wall='ashlar',tint=CON,trim_tint=(1.18,1.14,1.05),seed=i)
    under(A,full,-9,0,landw,lambda m,r: seaw(m,r)); check('star',[A],17.2); return save(OUT+'star.glb',[A],(370,-130),rays=16)
if __name__=='__main__':
    for t in sys.argv[1:] or ['hairpin_hotel','star']: globals()[t]()
