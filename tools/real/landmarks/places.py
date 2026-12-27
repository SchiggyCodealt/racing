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
    d['replaces']=sorted({i for l in r.values() for i in l}); d['places']=r
    json.dump(d,open(p,'w'),indent=1,ensure_ascii=False); print({k:len(v) for k,v in r.items()},len(d['replaces']))
