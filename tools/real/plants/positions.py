"""Where the plants of a real place stand -> data/sites/<id>/plants.json (read by world/real/plants.gd)
   godot --headless --path . --script res://tools/real/plants/track.gd -- monaco /tmp/track.json
   python3 tools/real/plants/positions.py /home/user/geo/monaco monaco /tmp/track.json [map.png]
Three things together:
  1. the trees and tree rows of the map data (OpenStreetMap, (c) its contributors, ODbL): their species from the tags, else
     from the area they stand in (AREAS), else the site's usual mix;
  2. filling by rules: what grows on each kind of land (FILL: class of land_use / land -> species, metres between them, how far
     from the track), hedges along the edges of gardens near the track, flowers in flower beds, grass blades by the road, green in
     the gaps between the houses;
  3. what never happens: nothing on a street, a building, a pitch, in the water, in the pits, or within MARGIN of the track's edge.
     A real tree that stands there is moved to the nearest free spot up to 7 m away, else left out. No crown reaches over the
     road lower than 6 m (they get their distance by the crown's radius). The land's own mask (land_mask.png: streets, paving,
     lawns, houses as they are drawn) has the last word: bushes and grass never on paving, nothing on asphalt; stands and pits stay clear;
  4. rows along the lap (SITES rows, tubs): palms on the pavements of the boulevard and the harbour, hedges in stone tubs behind the wall.
Format: {"species": [id], "trees": [...], "fill": [...], "grass": [...]}, each item [species, variant, x, z, scale, yaw degrees,
tint 0-99, yellow 0-99]; heights come from site.height() in the game. "fill" and "grass" are in random order: a lower quality level
takes the first part of them."""
import sys,json,math,os
import numpy as np
import shapely
from shapely.geometry import shape,Point,Polygon,LineString,MultiPolygon,box
from shapely.ops import unary_union,nearest_points
from shapely.prepared import prep
from shapely.strtree import STRtree
GEO,ID,TRACK=sys.argv[1:4]; ROOT=os.path.dirname(os.path.abspath(__file__))+'/../../..'; D=f'{ROOT}/data/sites/{ID}'
R=np.random.default_rng(1929); KIT=json.load(open(f'{ROOT}/assets/real/models/plants/kit.json')); SP=list(KIT)
road=json.load(open(f'{D}/road.json'))['origin']; T=json.load(open(TRACK)); G=json.load(open(f'{D}/ground.json')); H=np.fromfile(f'{D}/ground.bin',np.float32).reshape(G['nz'],G['nx'])
MARGIN=2.4          # m from the track's edge to a trunk: the wall, the fence and a metre of air
# ---- what is particular about each place ------------------------------------------------
SITES={'monaco':{
 # areas by outline (x, z in the site's frame), first hit counts: species and their weights for trees without a species
 'areas':[
  ('casino gardens',[(140,-460),(300,-460),(320,-265),(250,-215),(120,-330)],{'date_palm':4,'palm_slim':2,'evergreen':3,'feather':1,'fan_palm':1,'umbrella_pine':1}),
  ('casino square',[(260,-300),(330,-300),(330,-230),(260,-230)],{'date_palm':1}),
  ('massenet',[(240,-190),(330,-190),(330,-90),(200,-90)],{'fan_palm':3,'date_palm':1}),
  ('mirabeau',[(320,-460),(450,-460),(450,-330),(330,-330)],{'evergreen':3,'umbrella_pine':2,'date_palm':2,'feather':1,'olive':1,'fan_palm':1}),
  ('larvotto',[(500,-560),(720,-560),(720,-380),(500,-380)],{'fan_palm':3,'date_palm':2}),
  ('port hercule',[(-260,-20),(60,-20),(60,30),(-190,60),(-60,560),(-260,560)],{'umbrella_pine':1}),
  ('condamine',[(-520,80),(-230,80),(-230,600),(-520,600)],{'plane':3,'olive':1,'evergreen':1}),
  ('the rock',[(-400,520),(420,440),(420,900),(-400,900)],{'pine':3,'evergreen':2,'umbrella_pine':2,'cypress':1}),
 ],
 'usual':{'evergreen':4,'olive':2,'umbrella_pine':2,'cypress':1,'palm_slim':1,'date_palm':1,'feather':1},
 'tags':{'Areca':'palm_slim','palmier':'date_palm','olivier':'olive','Olea europaea':'olive','Albizia':'feather','Ceiba insigna':'plane'},
 'leaf':{'needleleaved':{'umbrella_pine':3,'pine':1},'broadleaved':{'plane':3,'evergreen':2}},
 'inland_from':7.0,  # m above the sea: below it the gaps between houses are quays and pavements, above it gardens
 'smaller':{'port hercule':.74,'condamine':.86},
 # along the lap: from, to (m from the line), side (1 left, -1 right), species, metres between, metres from the track's edge
 'rows':[(3040,3307,1,'palm_slim',15,3.0),(0,150,1,'palm_slim',15,3.0),(150,235,-1,'fan_palm',9,3.6),(255,640,-1,'fan_palm',17,3.2),(300,640,1,'olive',21,4.2),
         (690,790,1,'date_palm',14,4.4),(1330,1450,-1,'date_palm',13,3.4),(1330,1450,1,'fan_palm',13,3.4),(1890,2060,1,'fan_palm',12,3.4),(2060,2420,1,'fan_palm',13,2.9),(2080,2420,-1,'date_palm',16,3.4),
         (2430,2900,1,'palm_slim',16,3.2),(2430,2900,-1,'fan_palm',16,3.6),(2900,3040,1,'fan_palm',12,3.4)],
 'promenades':[(1890,2420,1),(1890,2420,-1),(2430,3040,1),(2430,3040,-1)],
 # hedges in stone tubs: from, to, side, how many together, metres free between the groups
 'tubs':[(20,140,1,3,9),(170,230,-1,4,5),(270,640,1,3,14),(700,800,1,3,6),(860,960,1,3,8),(1040,1100,1,3,6),(1290,1330,1,3,5),(1340,1440,1,4,6),(1350,1440,-1,3,8),(2080,2400,1,3,12),(2440,2900,1,3,15),(3060,3300,1,3,10)],
}}
S=SITES[ID]
# class of land -> [(species and weights, metres between them, up to m from the track, layer)]
GARDEN={'evergreen':3,'date_palm':2,'olive':2,'umbrella_pine':1,'cypress':1,'feather':1,'fan_palm':1}; LOWG={'bush':3,'oleander':2,'bougainvillea':1.2,'dwarf_palm':1,'agave':2,'scrub':2}
FILL={
 'park':[(GARDEN,11,700,'trees'),(LOWG,6.5,240,'fill')],'garden':[(GARDEN,10.5,700,'trees'),(LOWG,6,240,'fill')],
 'grass':[(GARDEN,17,300,'trees'),(LOWG,9,160,'fill')],'cemetery':[({'cypress':4,'olive':1},9,900,'trees')],
 'wood':[({'pine':4,'evergreen':3,'umbrella_pine':2,'cypress':1},5.6,1000,'trees'),({'scrub':3,'bush':2},4.4,170,'fill')],
 'forest':[({'pine':4,'evergreen':4,'umbrella_pine':1,'cypress':1},5.8,1000,'trees'),({'scrub':3,'bush':2},4.4,170,'fill')],
 'scrub':[({'scrub':5,'bush':2,'agave':1},3.8,260,'fill'),({'pine':2,'olive':2,'evergreen':1},13,1100,'trees')],
 'heath':[({'scrub':5,'bush':1},4.5,260,'fill')],'orchard':[({'olive':1},7.5,1000,'trees')],'meadow':[({'olive':1,'cypress':1},9,300,'trees')],
 'bare_rock':[({'scrub':4,'agave':2},7,300,'fill'),({'pine':1},17,700,'trees')],'shrubbery':[({'bush':2,'oleander':1},3.5,240,'fill')]}
WIDTH={'motorway':5,'primary':5,'secondary':4.5,'tertiary':4,'residential':3.2,'living_street':3,'unclassified':3.2,'service':2.4,'unknown':2.4,'pedestrian':2.2,'track':1.6,'footway':.9,'steps':1.0,'path':.7}
HARD=('pitch','playground','track','stadium','railway','construction','quarry','plaza')   # nothing is filled there
# ---- the map ------------------------------------------------------------------------------
def F(g): return shapely.transform(g,lambda a:np.column_stack([(a[:,0]-road['lon'])*road['kx'],-(a[:,1]-road['lat'])*road['ky']]))
def feats(n): return json.load(open(f'{GEO}/{n}.geojson'))['features']
line=LineString(np.column_stack([T['px'],T['pz']]).tolist()+[(T['px'][0],T['pz'][0])]); hw=max(T['hw'])
strip=unary_union([LineString([(T['px'][i],T['pz'][i]),(T['px'][(i+2)%len(T['px'])],T['pz'][(i+2)%len(T['px'])])]).buffer(T['hw'][i]+.3) for i in range(0,len(T['px']),2)])
near=line.buffer(1150); inside=box(G['x0']+4,G['z0']+4,G['x0']+(G['nx']-2)*G['step'],G['z0']+(G['nz']-2)*G['step']); near=near.intersection(inside)
houses=[Polygon(b['ring']).buffer(0) for b in json.load(open(f'{D}/buildings.json'))['buildings'] if len(b['ring'])>2 and not b.get('part')]
TAKEN=[Polygon(a).buffer(.6) for a in T.get('taken',[])]
houses+=[g for g in (F(shape(x['geometry'])).buffer(0) for x in feats('building')) if g.distance(line)>640 and g.intersects(near)]
streets=[]; walks=[]
for x in feats('segment'):
    p=x['properties']; 
    if p.get('subtype') not in('road','rail') or x['geometry']['type']!='LineString': continue
    fl=json.dumps(p.get('road_flags') or p.get('rail_flags') or []); c=p.get('class')
    if 'is_tunnel' in fl: continue
    g=F(shape(x['geometry']))
    if g.intersects(near): (walks if c in('footway','steps','path','pedestrian') else streets).append(g.buffer(WIDTH.get(c,2.5)))
water=[F(shape(x['geometry'])).buffer(0) for x in feats('water') if 'Polygon' in x['geometry']['type']]
land={}
for n in('land_use','land'):
    for x in feats(n):
        if 'Polygon' in x['geometry']['type']:
            g=F(shape(x['geometry'])).buffer(0)
            if g.intersects(near): land.setdefault(x['properties']['class'],[]).append(g.intersection(near))
HO,ST,WA,WT=(unary_union([g for g in L if g.intersects(near)]) for L in(houses,streets,walks,water))
hard=unary_union([g for c in HARD for g in land.get(c,[])])
print('map read:',len(houses),'houses,',{k:len(v) for k,v in land.items()},flush=True)
def h(x,z):
    a=np.clip((x-G['x0'])/G['step'],0,G['nx']-1.001); b=np.clip((z-G['z0'])/G['step'],0,G['nz']-1.001); i,k=int(a),int(b); a-=i; b-=k; return (H[k,i]*(1-a)+H[k,i+1]*a)*(1-b)+(H[k+1,i]*(1-a)+H[k+1,i+1]*a)*b
def free(wall,walk,water_=1.0): return unary_union([HO.buffer(wall),unary_union(TAKEN).buffer(wall*.4),ST.buffer(.5),WA.buffer(walk),WT.buffer(water_),strip.buffer(MARGIN)])
from PIL import Image
M=np.asarray(Image.open(f'{D}/land_mask.png')).astype(int) # asphalt, paving, green, houses: 128 + 16 a metre inside, 1 m a pixel
def mask(x,z):
    i,k=int(x-G['x0']),int(z-G['z0']); return M[k,i] if 0<=k<M.shape[0] and 0<=i<M.shape[1] else np.array([0,0,0,0])
def ok(x,z,layer):
    """May it stand there by the ground as it is drawn? layer 'wild': like trees, but not on paving either."""
    r,g,b,a=mask(x,z); tree=layer in('trees','wild')
    return r<(110 if tree else 119) and a<(106 if tree else 118) and (layer=='trees' or g<(118 if layer=='wild' else 122))
no_tree=free(1.6,.2); no_bush=free(.9,.2); no_low=free(.25,.0,.6); shapely.prepare(no_tree); shapely.prepare(no_bush); shapely.prepare(no_low)
AR=[(n,Polygon(p),w) for n,p,w in S['areas']]
def area(p): return next(((n,w) for n,g,w in AR if g.contains(p)),(None,None))
def pick(w): k=list(w); q=np.array([w[i] for i in k],float); return k[R.choice(len(k),p=q/q.sum())]
def item(sp,x,z,scale=None,yaw=None):
    # each species varies in size as it does in nature
    s=scale if scale else {'date_palm':R.uniform(.78,1.12),'fan_palm':R.uniform(.7,1.25),'palm_slim':R.uniform(.7,1.2),'agave':R.uniform(.6,1.25),'cypress':R.uniform(.65,1.2)}.get(sp,R.uniform(.74,1.16))
    return [SP.index(sp),int(R.integers(len(KIT[sp]))),round(x,2),round(z,2),round(s,2),int(yaw if yaw is not None else R.integers(360)),int(np.clip(R.normal(50,20),0,99)),int(np.clip(R.exponential(9),0,60))]
TALL={'date_palm','fan_palm','palm_slim','umbrella_pine','pine','plane'}
def reach(sp,s):
    """How far a trunk keeps from the track's edge: crowns that start above 5 m may hang over the wall, the others not."""
    r=max(v['r'] for v in KIT[sp])*s; return max(MARGIN,.35*r if sp in TALL else .95*r+.7)
out={'trees':[],'fill':[],'grass':[]}; taken=[]
def dist(p): return p.distance(strip)
def add(layer,sp,x,z,scale=None,yaw=None,gap=0,kind=None):
    it=item(sp,x,z,scale,yaw); p=Point(x,z); d=dist(p)
    if d<reach(sp,it[4])-.001:
        q=nearest_points(strip,p)[0]; k=reach(sp,it[4]); v=np.array([x-q.x,z-q.y]); L=np.hypot(*v)
        if L<.5: return False
        # pushed off the road along the way it already stands from it
        p=Point(q.x+v[0]/L*k,q.y+v[1]/L*k); it[2],it[3]=round(p.x,2),round(p.y,2)
        if no_tree.contains(p) or dist(p)<k-.6: return False
    if not ok(it[2],it[3],kind or layer): return False
    if gap and any((it[2]-a)**2+(it[3]-b)**2<gap*gap for a,b in taken): return False
    out[layer].append(it); taken.append((it[2],it[3])); return True
# 1. the real trees
moved=lost=0
def real(x,z,tg):
    global moved,lost
    p=Point(x,z)
    if not near.contains(p): return
    if no_tree.contains(p):
        q=nearest_points(shapely.boundary(no_tree),p)[0]
        if p.distance(q)>7: lost+=1; return
        moved+=1; p=Point(q.x+(q.x-p.x)*.05,q.y+(q.y-p.y)*.05)
    n,w=area(p); sp=next((S['tags'][v] for v in tg.values() if v in S['tags']),None)
    if sp is None: sp=pick(S['leaf'][tg['leaf_type']]) if tg.get('leaf_type') in S['leaf'] and n!='port hercule' else pick(w or S['usual'])
    it=item(sp,0,0); s=it[4]*S['smaller'].get(n,1.0)
    if n=='casino square': s=1.0
    if not ok(p.x,p.y,'trees'): # the map's tree stands in the street as it is drawn: the nearest free place
        c=[(r_,a_) for r_ in(1,2,3,4,5,6.5) for a_ in range(0,360,30)]; q=next((Point(p.x+r_*math.cos(math.radians(a_)),p.y+r_*math.sin(math.radians(a_))) for r_,a_ in c if ok(p.x+r_*math.cos(math.radians(a_)),p.y+r_*math.sin(math.radians(a_)),'trees') and not no_tree.contains(Point(p.x+r_*math.cos(math.radians(a_)),p.y+r_*math.sin(math.radians(a_))))),None)
        if q is None: lost+=1; return
        moved+=1; p=q
    if not add('trees',sp,p.x,p.y,scale=s): lost+=1
for x in feats('land'):
    p=x['properties']; tg=dict(tuple(q) for q in p.get('source_tags') or [])
    if p['class']=='tree': c=F(shape(x['geometry'])); real(c.x,c.y,tg)
    elif p['class']=='tree_row':
        g=F(shape(x['geometry'])); [real(q.x,q.y,tg) for q in (g.interpolate(d) for d in np.arange(2,g.length,7.5))]
nr=len(out['trees']); print('real trees',nr,'of them moved',moved,'left out',lost,flush=True)
# along the lap (before the filling, which keeps its distance from it)
n_=len(T['px'])
def at(m,side,off): i=int(round(m/T['seg']))%n_; v=side*(T['hw'][i]+off); return T['px'][i]+T['nx'][i]*v,T['pz'][i]+T['nz'][i]*v,math.degrees(math.atan2(-(T['pz'][(i+1)%n_]-T['pz'][i]),T['px'][(i+1)%n_]-T['px'][i]))%360
rows=tubs=0; no_row=unary_union([HO.buffer(1.5),WT.buffer(1.),unary_union(TAKEN).buffer(.6),strip.buffer(MARGIN)]); shapely.prepare(no_row)
for a,b,side,sp,step,off in S.get('rows',[]):
    n1=rows
    for m in np.arange(a+step/2,b,step):
        for o in(off,off+.9,off+1.8,off+3): # (the first place along the pavement that is free)
            x,z,_=at(m,side,o)
            if h(x,z)<1.2 or no_row.contains(Point(x,z)): continue
            if add('trees',sp,x,z,scale=R.uniform(.82,.98),gap=5.5): rows+=1; break
    print('   ',a,b,side,sp,rows-n1,'of',int((b-a)/step))
for a,b,side,many,free_ in S.get('tubs',[]):
    m=a
    while m<b:
        for j in range(many):
            x,z,yaw=at(m,side,3.05); p=Point(x,z); m+=2.52
            if no_low.contains(p) or h(x,z)<1.2 or not ok(x,z,'fillx') and mask(x,z)[0]>119 or mask(x,z)[3]>112 or any((x-q)**2+(z-w)**2<1.6 for q,w in taken): continue
            it=item('planter',x,z,scale=1.0,yaw=yaw); it[7]=2; out['fill'].append(it); taken.append((x,z)); tubs+=1
        m+=free_
# the promenades by the harbour: single palms and pines on the wide paving
prom=0
for a,b,side in S.get('promenades',[]):
    for m in np.arange(a,b,11):
        for o in(9,20,31,42):
            x,z,_=at(m+R.uniform(-3,3),side,o+R.uniform(-3,3)); q=mask(x,z); p=Point(x,z)
            if R.random()>.62 or q[1]<150 or q[0]>84 or q[3]>80 or h(x,z)<1.4 or no_row.contains(p) or dist(p)<7: continue
            prom+=add('trees',pick({'fan_palm':5,'date_palm':2,'umbrella_pine':2}),x,z,scale=R.uniform(.7,.95),gap=7)
print('  promenades',prom)
print('  rows',rows,'tubs',tubs,flush=True)
# 2. filling by the kind of land
def scatter(g,step):
    """Points about `step` apart in g, not in rows."""
    if g.is_empty: return []
    x0,z0,x1,z1=g.bounds; shapely.prepare(g); nx,nz=int((x1-x0)/step)+1,int((z1-z0)/step)+1
    if nx*nz<1: return []
    a,b=np.meshgrid(np.arange(nx),np.arange(nz)); X=x0+(a+.5*(b%2)+R.uniform(.12,.88,a.shape))*step; Z=z0+(b+R.uniform(.12,.88,a.shape))*step; ok=shapely.contains_xy(g,X,Z); return np.column_stack([X[ok],Z[ok]])
def fill(g,rules,name):
    n0={k:len(v) for k,v in out.items()}
    for w,step,far,layer in rules:
        q=g.intersection(line.buffer(far+hw)).difference(no_tree if layer=='trees' else no_bush)
        if q.is_empty: continue
        for x,z in scatter(q,step):
            sp=pick(w); d=dist(Point(x,z))
            if layer=='trees': add(layer,sp,x,z,gap=step*.62)
            else: add(layer,sp,x,z,gap=2.0 if d<170 else 0)
    return {k:len(v)-n0[k] for k,v in out.items()}
for c,rules in FILL.items():
    if c in land: print(' ',c,fill(unary_union(land[c]).difference(hard),rules,c),flush=True)
# the gaps between the houses above the harbour: small gardens
green=unary_union([g for c in FILL for g in land.get(c,[])]); paved=unary_union([g for c in('pedestrian','marina','beach','beach_resort','commercial','retail','brownfield','hospital') for g in land.get(c,[])]+[hard,green])
gaps=near.difference(paved).difference(no_tree); k=0
for x,z in scatter(gaps,6.2):
    y=h(x,z); p=Point(x,z); d=dist(p)
    if y<S['inland_from'] or R.random()>(.86 if d<700 else .6): continue
    k+=add('trees',pick({'evergreen':5,'olive':2,'cypress':2,'umbrella_pine':1.5,'pine':1.5,'plane':.6,'palm_slim':.6,'date_palm':.6,'feather':.6}),x,z,scale=R.uniform(.62,1.05),gap=4.4,kind='wild')
print('  gaps between houses',k,flush=True)
STEEP={'bougainvillea':4,'scrub':4,'agave':2,'oleander':2,'bush':2}
for x,z in scatter(near.intersection(line.buffer(190)).difference(paved).difference(no_bush),3.4):
    sl=math.hypot(h(x+3,z)-h(x-3,z),h(x,z+3)-h(x,z-3))/6; d=dist(Point(x,z))
    if sl<.2 and d<60 and mask(x,z)[2]<130: continue # (flat town ground looks paved: no bush without a bed)
    if h(x,z)>S['inland_from']-3 and R.random()<(.8 if d<70 else .4): add('fill',pick(STEEP if sl>.45 else LOWG),x,z,gap=2.0)
# steep green ground near the lap (terraces, the slope inside the hairpin): thicker
for x,z in scatter(near.intersection(line.buffer(75)).difference(hard).difference(no_bush),3.0):
    sl=math.hypot(h(x+3,z)-h(x-3,z),h(x,z+3)-h(x,z-3))/6
    if sl>.33 and h(x,z)>2.5 and R.random()<.62: add('fill',pick(STEEP),x,z,gap=2.1)
# flower beds, and round the palms of the square
def bed(g,colours):
    for x,z in scatter(g.buffer(-.35),1.05):
        if not no_low.contains(Point(x,z)) and ok(x,z,'fill'): out['fill'].append(item(colours[int((x*.35+z*.21)%len(colours))],x,z,scale=R.uniform(.85,1.1)))
C=['flowers_pink','flowers_red','flowers_white','flowers_orange']
for g in land.get('flowerbed',[]):
    if g.distance(line)<260: bed(g,C)
for i in list(out['trees']):
    p=Point(i[2],i[3])
    if area(p)[0]=='casino square': bed(p.buffer(1.75).difference(p.buffer(.5)),C[:3])
    elif area(p)[0] in('casino gardens','massenet') and SP[i[0]] in('date_palm','fan_palm') and dist(p)<90: bed(p.buffer(1.6).difference(p.buffer(.55)),[C[int(i[2]*.31)%4],C[int(i[2]*.31+1)%4]])
# ribbons of flowers inside the lawns' edges near the lap, with gaps, a colour every few metres
rib=0
for g in [g for c in('garden','park','grass') for g in land.get(c,[])]:
    if g.area<120 or g.distance(line)>60: continue
    for x,z in scatter(g.buffer(-1.7).difference(g.buffer(-2.75)).intersection(line.buffer(hw+42)),1.0):
        if math.sin(x*.21+z*.13)+math.sin(z*.17-x*.08)<.35 or no_low.contains(Point(x,z)) or mask(x,z)[2]<136: continue
        out['fill'].append(item(C[int((x+z*.6)//5)%4],x,z,scale=R.uniform(.85,1.1))); rib+=1
print('ribbons',rib)
nb=len(out['fill'])
# hedges along the gardens' edges that face the track, 2 m pieces end to end
hedges=0
for c in('garden','park','grass'):
    for g in land.get(c,[]):
        for poly in getattr(g,'geoms',[g]):
            if poly.geom_type!='Polygon' or poly.area<250 or poly.distance(line)>70: continue
            e=poly.exterior.simplify(.6).buffer(0) if False else LineString(poly.buffer(-.9).exterior.coords) if poly.buffer(-.9).geom_type=='Polygon' and not poly.buffer(-.9).is_empty else None
            if e is None: continue
            for s0 in np.arange(0,e.length-2,2.0):
                a,b=e.interpolate(s0),e.interpolate(s0+2.0); m=Point((a.x+b.x)/2,(a.y+b.y)/2); d=dist(m)
                if d>26 or d<MARGIN+.4 or no_low.contains(m) or no_low.contains(a) or no_low.contains(b): continue
                if math.hypot(b.x-a.x,b.y-a.y)<1.8 or not ok(m.x,m.y,'fill'): continue
                it=item('hedge',m.x,m.y,scale=1.0,yaw=math.degrees(math.atan2(-(b.y-a.y),b.x-a.x))%360); it[7]=4; out['fill'].append(it); hedges+=1
print('flowers and hedges',len(out['fill'])-nb+0,'hedges',hedges)
# grass blades where a lawn or a wood comes near the road
lawn=unary_union([g for c in('garden','park','grass','meadow') for g in land.get(c,[])]).intersection(line.buffer(hw+30)).difference(no_low); wild=unary_union([g for c in('wood','forest','scrub','heath') for g in land.get(c,[])]).intersection(line.buffer(hw+30)).difference(no_low)
# (a mown lawn is the ground's own picture; tufts only stand where nobody mows: along its edges and round the bushes)
low=shapely.STRtree(shapely.points([(i[2],i[3]) for i in out['fill']+out['trees']]))
for x,z in scatter(lawn.difference(wild),.8):
    b_=mask(x,z)[2]
    if b_<136: continue
    edge=b_<146 or len(low.query(Point(x,z).buffer(1.5),predicate='intersects'))>0
    if edge and R.random()<.3: out['grass'].append(item('lawn',x,z,scale=R.uniform(.7,1.3)))
for x,z in scatter(wild,1.7):
    if ok(x,z,'fill'): out['grass'].append(item('wild_grass',x,z,scale=R.uniform(.55,1.15)))
for k in('fill','grass'): R.shuffle(out[k])
# checks: what may never happen
bad=0; tk=unary_union(TAKEN)
for k,v in out.items():
    P=shapely.points([(i[2],i[3]) for i in v]); bad+=int((shapely.distance(P,strip)<1.0).sum())+int(shapely.contains_xy(tk,[i[2] for i in v],[i[3] for i in v]).sum())+sum(mask(i[2],i[3])[0]>126 or mask(i[2],i[3])[3]>126 for i in v)
assert bad==0,f'{bad} plants within 1 m of the track, on a street, in a house or a stand'
json.dump({'note':'made by tools/real/plants/positions.py; trees of the map data (c) OpenStreetMap contributors (ODbL)','species':SP,**out},open(f'{D}/plants.json','w'),separators=(',',':'))
import collections
for k,v in out.items(): print(k,len(v),dict(collections.Counter(SP[i[0]] for i in v).most_common()))
print(os.path.getsize(f'{D}/plants.json')//1024,'KB')
if len(sys.argv)>4:
    from PIL import Image,ImageDraw
    X0,Z0,X1,Z1,s=-500,-650,750,720,1.2; im=Image.new('RGB',(int((X1-X0)*s),int((Z1-Z0)*s)),(238,235,228)); d=ImageDraw.Draw(im); q=lambda c:[((a-X0)*s,(b-Z0)*s) for a,b in c]
    def pl(g,c):
        for p in getattr(g,'geoms',[g]):
            if p.geom_type=='Polygon': d.polygon(q(p.exterior.coords),fill=c); [d.polygon(q(r.coords),fill=(238,235,228)) for r in p.interiors if c!=(150,190,220)]
    pl(green,(205,228,190)); pl(WT,(150,190,220)); pl(ST,(255,255,255)); [pl(g,(196,188,182)) for g in houses]; pl(strip,(70,70,70)); COL={'date_palm':(210,90,0),'fan_palm':(230,140,0),'palm_slim':(200,120,60),'umbrella_pine':(0,90,60),'pine':(0,70,50),'cypress':(30,50,90),'olive':(130,140,90),'plane':(110,170,30),'evergreen':(20,120,30),'hedge':(0,60,0)}
    for k,r in(('grass',.5),('fill',1.0),('trees',2.2)):
        for i in out[k]: a,b=q([(i[2],i[3])])[0]; n=SP[i[0]]; c=COL.get(n,(230,60,150) if 'flower' in n or n in('oleander','bougainvillea') else (90,150,60)); d.ellipse([a-r*s,b-r*s,a+r*s,b+r*s],fill=c)
    im.save(sys.argv[4])
