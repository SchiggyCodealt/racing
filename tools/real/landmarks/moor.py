"""Moors the boats: stern-to along the quays and pontoons of the harbour (its outline and its piers from the map), some at
anchor outside. Writes "boats" and "paints" into data/sites/monaco/landmarks.json.
   python3 tools/real/landmarks/moor.py <folder with the map's .geojson> [picture.png]      (from the project's root)"""
import json,math,random,sys
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
SITE='data/sites/monaco/'; GEO=sys.argv[1]; random.seed(11)
O=json.load(open(SITE+'road.json'))['origin']; ll=lambda c:((c[0]-O['lon'])*O['kx'],-(c[1]-O['lat'])*O['ky'])
#      length, beam, gangway's reach
KIND=dict(mega=(88,14.2,6.0),super60=(60,11,5.5),tri45=(45,8.8,5.0),explorer50=(50,10,5.0),sport34=(34,7.4,4.2),cruiser28=(28,6.6,4.0),fly18=(18,4.9,3.0),open12=(12,3.5,0.9),tender=(6.4,2.3,0.6),sail36=(36,7.6,4.5),sail14=(14,4.1,2.6),ketch=(49,7.6,4.0))
PAINT=[[1,1,1],[1,1,1],[0.97,0.97,0.95],[0.055,0.085,0.18],[0.40,0.43,0.47],[0.80,0.74,0.63],[0.05,0.05,0.06],[0.56,0.68,0.74],[0.42,0.05,0.06]]
WEIGHT=[8,8,4,5,3,2,1,2,1]
FAVOUR=dict(explorer50=[3,4,3,6],sport34=[4,0,5,7,0],ketch=[0,3],super60=[0,2,0,3,1,5],tri45=[0,1,4,0,2,7],mega=[1,3,0,5])      # paints in turn
ACCENT=[[0.06,0.11,0.27],[0.42,0.36,0.30],[0.60,0.09,0.09],[0.07,0.36,0.40],[0.86,0.82,0.74],[0.80,0.36,0.12],[0.36,0.56,0.72],[0.20,0.21,0.23]]
def feats(f,cls): return [x for x in json.load(open('%s/%s.geojson'%(GEO,f)))['features'] if x['properties'].get('class')==cls]
def poly(x):
    c=x['geometry']['coordinates']; return Polygon([ll(p) for p in c[0]],[[ll(p) for p in h] for h in c[1:]])
marina=[poly(x) for x in feats('land_use','marina') if x['geometry']['type']=='Polygon']; port=[m for m in marina if m.contains(Point(60,200))][0]
piers=[poly(x) for x in feats('infrastructure','pier') if x['geometry']['type']=='Polygon']; piers=[p for p in piers if p.buffer(3).intersects(port)]; solid=unary_union(piers).buffer(0.3)
placed=[]; out={}
def foot(x,z,dx,dz,L,B,gap=0.55,ahead=2.5):
    n=(-dz,dx); b=B/2+gap; return Polygon([(x+dx*0.5+n[0]*b,z+dz*0.5+n[1]*b),(x+dx*(L+ahead)+n[0]*b*0.5,z+dz*(L+ahead)+n[1]*b*0.5),(x+dx*(L+ahead)-n[0]*b*0.5,z+dz*(L+ahead)-n[1]*b*0.5),(x+dx*0.5-n[0]*b,z+dz*0.5-n[1]*b)])
def put(kind,x,z,dx,dz,area=port,free=False):
    L,B,_=KIND[kind]; f=foot(x,z,dx,dz,L,B)
    if not free and (not area.contains(f) or solid.intersects(f)): return False
    if any(f.intersects(q) for q in placed): return False
    placed.append(f); p=0 if kind in('open12','tender') and random.random()<0.5 else random.choices(range(len(PAINT)),WEIGHT)[0]
    if kind in FAVOUR: p=FAVOUR[kind][len(out.get(kind,[]))%len(FAVOUR[kind])]
    out.setdefault(kind,[]).append([round(x,2),round(z,2),round(math.degrees(math.atan2(-dz,dx)),1),p]); return True
def row(a,b,kinds,start=1.5,end=1.5,area=port,fill=1.0,side=None):
    """boats side by side with their sterns to the edge a-b; the water is on the side of the port's inside"""
    l=math.hypot(b[0]-a[0],b[1]-a[1]); d=((b[0]-a[0])/l,(b[1]-a[1])/l); s=start; k=0; n=(-d[1],d[0]); 
    m=(a[0]+d[0]*l/2,a[1]+d[1]*l/2); w=side or (1 if area.difference(solid).contains(Point(m[0]+n[0]*2,m[1]+n[1]*2)) else -1); n=(n[0]*w,n[1]*w)
    while s<l-end:
        done=False
        for t in range(len(kinds)):
            kind=kinds[(k+t)%len(kinds)]; L,B,r=KIND[kind]; c=s+B/2
            if c+B/2>l-end+0.5: continue
            if random.random()>fill: s+=B*0.8; done=True; break
            if put(kind,a[0]+d[0]*c+n[0]*r,a[1]+d[1]*c+n[1]*r,n[0],n[1],area): s+=B+random.uniform(1.0,1.9); done=True; k+=t+1; break
        if not done: s+=1.0
big=['super60','tri45','explorer50','sail36','tri45','cruiser28']; mid=['tri45','cruiser28','sail36','sport34','cruiser28']; small=['fly18','sail14','fly18','open12','sail14','fly18','open12']
# the great quay below the climb (left of the cars from the chicane to Tabac), then the west quay, the pool's mole, Antoine I
row((44,4.6),(-99.9,25.6),['super60','tri45','explorer50','sail36','sport34','super60','ketch','tri45','cruiser28']); row((-99.9,25.6),(-138.3,31.3),mid)
row((-161.6,80.1),(-166.7,99.5),mid); row((-168.6,109.8),(-170.6,140.0),['cruiser28','cruiser28','sail36']); 
row((221.2,-19.8),(136,-8.3),['tri45','sport34','super60','explorer50']); row((245.6,100),(221.2,-19.8),['tri45','sail36','super60','cruiser28'],start=3); row((251.1,-14.4),(279,133),['super60','tri45','explorer50','sail36','sport34'],start=16)
row((-65.6,174.7),(-37.4,319.8),['super60','tri45','explorer50','sail36','super60','sport34'],start=3); row((-60.6,261),(-99.3,268.5),['cruiser28']); 
row((257.6,228),(298.5,375),['mega','super60','mega','tri45'],start=30); row((307.9,281.5),(352.4,318),['tri45','super60','ketch']); row((352.4,318),(393.2,311.2),['tri45','cruiser28'])
for a,b in(((-40.3,472.3),(-24,467.7)),((-18.8,466.2),(7.7,458.8)),((10.1,458.1),(41,449.2)),((48.1,447.3),(103.3,431.2)),((116.6,427.1),(150.9,415.6)),((153.5,415.6),(198.2,403.5)),((200.7,402.9),(231.7,393.5)),((233.5,393),(265,384.3)),((278.8,380.6),(298.5,375.3))): row(a,b,['cruiser28','tri45','cruiser28','sail36','cruiser28'])
for a,b in(((-113.6,325.5),(-104,375.5)),((-99,388.4),(-83.8,412.5)),((-78.2,418.2),(-59.8,431.3)),((-119.6,189.3),(-109.1,246.5)),((-104.3,245.7),(-114.3,188.4)),((-125.7,249.8),(-140.9,173.4))): row(a,b,['cruiser28','cruiser28'],fill=0.9)
for a,b in(((387.5,-52.4),(368.3,-46.8)),((365.9,-45.1),(335.6,-36.5)),((333.2,-36),(322.5,-33.6)),((320.7,-33),(251.1,-14.4))): row(a,b,['cruiser28','cruiser28'],start=2.5)
# both sides of every pontoon
for p in piers:
    q=p.minimum_rotated_rectangle; c=list(q.exterior.coords); e=sorted([(math.hypot(c[i+1][0]-c[i][0],c[i+1][1]-c[i][1]),i) for i in range(4)])[-2:]; w=min(math.hypot(c[i+1][0]-c[i][0],c[i+1][1]-c[i][1]) for i in range(4))
    if w>12: continue
    for l,i in e:
        a,b=c[i],c[i+1]; m=((a[0]+b[0])/2,(a[1]+b[1])/2); n=(-(b[1]-a[1])/l,(b[0]-a[0])/l); s=-1 if q.contains(Point(m[0]+n[0]*0.3,m[1]+n[1]*0.3)) else 1; row(a,b,random.sample(small,len(small)),start=1.0,end=0.5,fill=0.94,side=s)
for i in range(60):                                            # tenders in odd corners along the quays
    e=list(port.exterior.coords); j=random.randrange(len(e)-1); a,b=e[j],e[j+1]; l=math.hypot(b[0]-a[0],b[1]-a[1])
    if l<6 or max(a[0],b[0])>420: continue
    row(a,((a[0]+b[0])/2,(a[1]+b[1])/2),['tender'],fill=0.35)
# at anchor in the bay and under way outside the breakwaters
for k,x,z,a in(('mega',640,-150,200),('super60',760,60,160),('sail36',600,40,215),('tri45',700,-330,185),('mega',980,-40,175),('ketch',560,-215,230),('super60',880,-260,150),('cruiser28',560,150,120),('sail36',820,240,190),('sail14',520,-250,75),('tri45',620,330,140),('super60',430,560,205),('mega',600,640,190),('sail36',380,700,160),('cruiser28',470,480,30)): r=math.radians(a); put(k,x,z,math.cos(r),math.sin(r),free=True)
p=SITE+'landmarks.json'; d=json.load(open(p)); d['boats']=out; d['paints']=PAINT; d['accents']=ACCENT; json.dump(d,open(p,'w'),indent=1,ensure_ascii=False)
s=json.dumps(d,ensure_ascii=False); open(p,'w').write('{\n'+',\n'.join('%s: %s'%(json.dumps(k),json.dumps(v,ensure_ascii=False)) for k,v in d.items())+'\n}\n')
print('moored',{k:len(v) for k,v in out.items()},sum(len(v) for v in out.values()),'boats')
if len(sys.argv)>2:
    from PIL import Image,ImageDraw
    im=Image.new('RGB',(1500,1400),(235,230,215)); D=ImageDraw.Draw(im); T=lambda q:[((x+230)*2.1,(z+90)*2.1) for x,z in q]
    D.polygon(T(port.exterior.coords),fill=(150,190,220)); [D.polygon(T(q.exterior.coords),fill=(170,150,120)) for q in piers]; [D.polygon(T(q.exterior.coords),fill=(250,250,250),outline=(40,40,60)) for q in placed]; im.save(sys.argv[2])
