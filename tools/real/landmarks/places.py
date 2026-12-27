"""Which building of buildings.json is which landmark; writes the "replaces" list the city leaves out.
   python3 tools/real/landmarks/places.py            (from the project's root)
Keys are the first eight letters of the ids. Everything inside ROCK (the old town) is replaced as well."""
import json,os
from shapely.geometry import Polygon,Point
SITE='data/sites/monaco/'
PLACES={
 'casino':['33ce33b5'],                                   # Casino de Monte-Carlo with the Salle Garnier
 'hotel_paris':['1499fd6e','0ee663e4'],                   # the grand hotel west of the square, its patio
 'cafe':['edb022f3'],                                     # the cafe east of the square
 'hairpin_hotel':['a4865ff2','8006a264'],                 # the terraced hotel over the tunnel's start
 'hermitage':['68bcfeb4','4beb','eae8a10a','9cfb','b4db952f'],   # Hermitage and the Belle Epoque house below it
 'star':['5a4a3873'],                                     # the terraces over the tunnel's end
 'auditorium':['8d01e7a1'],                               # the hexagonal hall at the tunnel exit (and its parts)
 'yacht_club':['f5822db8'],
 'pool':['5cafb3c0','e9fe7598'],                          # stands and entrance of the swimming stadium
 'rascasse':['1097153a'],
 'devote':['1db97521'],
 'palace':['14da5710'],
 'cathedral':['5385a946'],
 'museum':['d612ffc2'],
 'fort':['f803dbd6'],
}
# Where the models stand: the point their zero is at (x, z) and what gives the height: the road's level nearest to a point
# ("road"), the ground's at a point ("ground") or a fixed one ("y"), plus dy.
MODELS=[
 dict(file='casino',x=345,z=-245,road=[290,-232]),
 dict(file='hotel_paris',x=255,z=-205,road=[290,-232],dy=0.6),
 dict(file='cafe',x=322,z=-318,road=[262,-296]),
 dict(file='hermitage',x=170,z=-130,road=[190,-100],dy=0.3),
 dict(file='hairpin_hotel',x=475,z=-285,road=[510,-340],dy=9.4),
 dict(file='star',x=370,z=-130,road=[365,-108],dy=9.8),
 dict(file='yacht_club',x=315,z=-50,y=3.0),
 dict(file='pool',x=-170,z=285,road=[-139,230],dy=0.45),
 dict(file='rascasse',x=-65,z=494,road=[-46,480],dy=0.05),
 dict(file='auditorium',x=446,z=-146,road=[425,-157],dy=0.1),
 dict(file='devote',x=-225,z=-45,y=10.0),
 dict(file='casino_square',x=285,z=-265,ground=[285,-265],dy=1.1),
 # the Rock and the harbour (rock.py, harbour.py)
 dict(file='palace',x=-303,z=625,y=59.3),
 dict(file='cathedral',x=-103,z=740,y=66.4),
 dict(file='museum',x=124,z=692,y=46.2),
 dict(file='fort',x=316,z=437,y=2.6),
 dict(file='old_town',x=-50,z=660,y=0.0),
 dict(file='ramparts',x=-80,z=580,y=0.0),
 dict(file='quayside',x=60,z=200,y=0.0,near=200),
 dict(file='lights',x=264,z=129,y=0.0),
]
# Ground the models count on, for the land: [what, level above the sea, [[x, z], ...]]
LEVELS=[
 ['Casino square and round the Casino',43.8,[[254,-262],[296,-206],[313,-198],[356,-182],[374,-214],[338,-252],[332,-270],[296,-298],[270,-300]]],
 ['cafe',42.8,[[286,-314],[296,-298],[332,-270],[362,-309],[340,-358],[318,-356]]],
 ['drive of the hairpin hotel',24.8,[[436,-344],[478,-342],[471,-331],[446,-333]]],
 ['little square and chapel of Sainte-Devote, a gorge under the viaduct (deck 26.5)',10.0,[[-262,-66],[-240,-43],[-222,-24],[-206,-34],[-232,-58],[-251,-72]]],
 ['deck of the swimming stadium',2.35,[[-206,250],[-150,238],[-142,296],[-186,336]]],
]
ROCK=Polygon([(-400,556),(-215,565),(-60,556),(0,545),(150,522),(190,502),(300,505),(300,830),(-400,830)])
AUDITORIUM=Polygon([(414,-178),(478,-178),(486,-143),(455,-96),(430,-98),(414,-140)])
def load(): return json.load(open(SITE+'buildings.json'))['buildings']
def resolve():
    B=load(); out={}
    for k,l in PLACES.items():
        for pre in l:
            m=[b['id'] for b in B if b['id'].startswith(pre)]
            assert len(m)==1,(pre,m); out.setdefault(k,[]).append(m[0])
    used={i for l in out.values() for i in l}
    for b in B:
        if b['id'] in used: continue
        c=Polygon(b['ring']).representative_point()
        if AUDITORIUM.contains(c) and b.get('part'): out['auditorium'].append(b['id'])
        elif ROCK.contains(c): out.setdefault('old_town',[]).append(b['id'])
    return out
if __name__=='__main__':
    r=resolve(); p=SITE+'landmarks.json'; d=json.load(open(p)) if os.path.exists(p) else {}
    d['note']='Made by tools/real/landmarks/. replaces: ids of buildings.json that the city leaves out (modelled in world/real/landmarks.gd); places: which is which.'
    d['replaces']=sorted({i for l in r.values() for i in l}); d['places']=r; d['models']=MODELS; d['levels']=LEVELS
    json.dump(d,open(p,'w'),indent=1,ensure_ascii=False); print({k:len(v) for k,v in r.items()},len(d['replaces']))
