"""Things that stand about in the forecourts: parked cars and tubs with clipped box, one mesh a kind, drawn as a MultiMesh.
   PYTHONPATH=<folder with bpy> python3 tools/real/landmarks/props.py       (from the project's root)
Writes prop_<kind>.glb and "props" of landmarks.json: {kind: [[x, z, turn in degrees, r, g, b, (height)], ...]}; without a
height a thing stands on the ground. Corners with paint 1 take the colour. A car's nose points to +x, its middle is at 0."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from shapely.geometry import Polygon,Point
OUT='assets/real/models/monaco/'; BLACK=(0.07,0.07,0.08); CHROME=(1.1,1.12,1.15)

def car(name,L,stations,belt,roof,yb,yr,wheels,rw):
    """stations: (x, half width, bottom, top); belt and roof: (x0, x1, half width at the back, in front) of the glasshouse"""
    m=Mesh(name); h=L/2; ring=[]
    for x,w,y0,y1 in stations:
        y=y0+0.62*(y1-y0); side=[(w*0.90,y0),(w*0.985,y0+0.10),(w,y),(w*0.965,y1-0.07),(w*0.86,y1)]
        ring.append([(x-h,b,a) for a,b in side]+[(x-h,b,-a) for a,b in side[::-1]])
    m.loft([r[::-1] for r in ring],'gelcoat',W,True,paint=1.0); 
    for r,s in((ring[0],1),(ring[-1],-1)): m.poly(r[::s] if s<0 else r[::-1][::-1],'gelcoat',W,paint=1.0); m.poly(r[::-1],'gelcoat',W,paint=1.0)
    def plan(q,y): x0,x1,a,b=q; return [(x0-h+.10,y,a*0.9),(x0-h,y,a*0.6),(x0-h,y,-a*0.6),(x0-h+.10,y,-a*0.9),((x0+x1)/2-h,y,-(a+b)/2),(x1-h-.12,y,-b*0.9),(x1-h,y,-b*0.55),(x1-h,y,b*0.55),(x1-h-.12,y,b*0.9),((x0+x1)/2-h,y,(a+b)/2)]
    B,R=plan(belt,yb),plan(roof,yr); f=lambda P: P if area2([(q[0],q[2]) for q in P])<0 else P[::-1]
    B,R=f(B),f(R); m.loft([B,R],'ship_glass',W,True); C=[((q[0]-(roof[0]+roof[1])/2+h)*0.8+(roof[0]+roof[1])/2-h,yr+0.05,q[2]*0.8) for q in R]; m.loft([R,C],'gelcoat',W,True,paint=1.0); m.poly(C,'gelcoat',W,paint=1.0)
    m.paint=1.0
    for i in(0,3,5,8): m.tube(B[i],R[i],0.045,'gelcoat',W,4)     # pillars
    m.paint=0.0
    for x in wheels:
        for s in(-1,1):
            z=s*(stations[len(stations)//2][1]-0.10); K=12; c=lambda r,zz:[(x-h+r*math.cos(2*math.pi*i/K),rw+r*math.sin(2*math.pi*i/K),zz) for i in range(K)]
            o=z+s*0.115; m.poly(c(rw+0.055,o-s*0.012)[::s],'gelcoat',(0.02,0.02,0.02)); m.poly(c(rw,o)[::s],'canvas',(0.10,0.10,0.10)); m.poly(c(rw*0.68,o+s*0.008)[::s],'gelcoat',(0.72,0.74,0.78)); 
            for i in range(5): a=2*math.pi*i/5+0.3; p=[(0.09,a-0.35),(rw*0.60,a+0.42),(rw*0.60,a+0.86)]; m.poly([(x-h+r*math.cos(t),rw+r*math.sin(t),o+s*0.014) for r,t in p][::s],'gelcoat',(0.05,0.05,0.06))
            for i in range(K//2+1,K): t0,t1=2*math.pi*i/K,2*math.pi*(i+1)/K; q=[(x-h+rw*math.cos(t),rw+rw*math.sin(t),zz) for t,zz in((t0,o),(t1,o),(t1,o-s*0.24),(t0,o-s*0.24))]; m.poly(q[::-s],'canvas',(0.10,0.10,0.10))
    # lamps, grille, plate
    x0,w0,b0,t0=stations[0]; x1,w1,b1,t1=stations[-1]; xa,wa,ba,ta=stations[-2]; xr,wr,br,tr=stations[1]
    for s in(-1,1):
        q=[(x1-h+0.02,b1+(t1-b1)*0.55,s*w1*0.55),(x1-h-0.10,b1+(t1-b1)*0.60,s*w1*1.03),(x1-h-0.22,t1+0.015,s*w1*1.00),(x1-h-0.02,t1-0.01,s*w1*0.55)]; m.poly(q[::-s],'gelcoat',(1.7,1.7,1.6)); m.poly(q[::s],'gelcoat',(1.7,1.7,1.6))
        q=[(x0-h-0.015,t0-0.24,s*w0*0.42),(x0-h-0.015,t0-0.24,s*w0*0.94),(x0-h-0.015,t0-0.10,s*w0*0.92),(x0-h-0.015,t0-0.10,s*w0*0.42)]; m.poly(q[::s],'gelcoat',(1.3,0.06,0.05))
    m.poly([(x1-h+0.015,b1+0.03,w1*0.62),(x1-h+0.015,b1+0.03,-w1*0.62),(x1-h+0.015,b1+(t1-b1)*0.5,-w1*0.5),(x1-h+0.015,b1+(t1-b1)*0.5,w1*0.5)],'gelcoat',BLACK)
    m.poly([(x0-h-0.015,b0+0.02,-w0*0.8),(x0-h-0.015,b0+0.02,w0*0.8),(x0-h-0.015,b0+0.16,w0*0.8),(x0-h-0.015,b0+0.16,-w0*0.8)],'gelcoat',BLACK)
    m.box(-L*0.44,L*0.44,0.10,0.24,-stations[3][1]*0.86,stations[3][1]*0.86,'gelcoat',(0.03,0.03,0.03),'')
    return save(OUT+'prop_%s.glb'%name,[m],(0,0),rays=12)
def sport(): return car('sport',4.55,[(0.0,.76,.40,.84),(.16,.88,.26,.93),(.95,.975,.17,.95),(1.7,.95,.15,.90),(2.8,.94,.15,.86),(3.55,.965,.16,.80),(4.2,.88,.20,.66),(4.5,.66,.26,.52)],(0.55,3.05,.76,.80),(1.45,2.35,.52,.56),0.87,1.21,(0.88,3.55),0.34)
def saloon(): return car('saloon',5.25,[(0.0,.80,.42,.90),(.18,.92,.28,1.02),(1.0,.97,.20,1.04),(2.0,.97,.18,1.01),(3.2,.97,.18,1.00),(4.1,.96,.20,.97),(4.95,.91,.26,.88),(5.2,.80,.34,.76)],(0.75,3.75,.80,.82),(1.35,2.95,.62,.63),0.99,1.48,(1.0,4.15),0.36)
def ball():
    m=Mesh('ball'); m.lathe((0,0,0),[(0.30,0),(0.42,0.62),(0.47,0.62),(0.47,0.72),(0.36,0.72)],10,'stone',(1.12,1.04,0.92)); m.flat([(0.4*math.cos(-math.pi*i/4),0.4*math.sin(-math.pi*i/4)) for i in range(8)],0.68,'grass',(0.4,0.3,0.2))
    m.lathe((0,0.70,0),[(0.12,0),(0.42,0.13),(0.58,0.42),(0.55,0.70),(0.36,0.95),(0,1.06)],11,'grass',(0.95,1.25,0.75)); return save(OUT+'prop_ball.glb',[m],(0,0),rays=12)

COL=dict(black=(.05,.05,.06),silver=(.62,.64,.67),blue=(.05,.10,.30),red=(.72,.05,.05),yellow=(.95,.68,.06),white=(.95,.95,.93),green=(.05,.20,.13),orange=(.95,.33,.05),grey=(.22,.23,.25))
def places():
    """where they stand: round the lawn, before the Casino, in the drive of the hotel over the hairpin"""
    P={'sport':[],'saloon':[],'ball':[]}; R=road_line(3.6); B=[Polygon(ring_of(k)) for k in('33ce','1499','edb0','a486')]
    def put(k,x,z,a,c,y=None,free=1.2):
        p=Point(x,z)
        if y is None and (R.buffer(free).contains(p) or any(b.buffer(free).contains(p) for b in B)): print('!! no room for',k,x,z); return
        P[k].append([round(x,2),round(z,2),round(a,1),*COL.get(c,(1,1,1))]+([y] if y is not None else []))
    for i,(k,c) in enumerate((('saloon','black'),('sport','red'),('sport','silver'),('saloon','white'),('sport','yellow'),('sport','black'),('saloon','blue'),('sport','orange'),('saloon','grey'))):
        a=math.radians(-72+18.5*i); put(k,285+16.9*math.cos(a),-265+16.9*math.sin(a),180-math.degrees(a)+14,c)       # noses to the lawn
    C=(315.77,-239.82); d=(-0.6033,0.7975); n=(-0.7975,-0.6033); yaw=math.degrees(math.atan2(-d[1],d[0]))
    for u,w,k,c in((-17.5,4.2,'saloon','black'),(-11.5,4.4,'sport','blue')): put(k,C[0]+d[0]*u+n[0]*w,C[1]+d[1]*u+n[1]*w,yaw,c)
    for u in(-7.6,7.6): put('ball',C[0]+d[0]*u+n[0]*7.0,C[1]+d[1]*u+n[1]*7.0,0,'x')
    from hairpin import DECK
    for x,z,a,k,c in DECK['cars']: put(k,x,z,a,c,DECK['y'])
    for x,z in DECK['tubs']: put('ball',x,z,0,'x',DECK['y'])
    return P
if __name__=='__main__':
    for t in sys.argv[1:] or ['sport','saloon','ball']: globals()[t]()
    p=SITE+'landmarks.json'; d=json.load(open(p)); d['props']=places(); print('placed',{k:len(v) for k,v in d['props'].items()})
    open(p,'w').write('{\n'+',\n'.join('%s: %s'%(json.dumps(k),json.dumps(v,ensure_ascii=False)) for k,v in d.items())+'\n}\n')
