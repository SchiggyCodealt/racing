"""Building outlines around a site's road, in the site's own frame -> data/sites/<id>/buildings.json
   python3 tools/site/buildings.py <geo folder with building.geojson> data/sites/<id> [reach m, default 650]"""
import json,sys,numpy as np
from shapely.geometry import shape,Polygon,LineString
geo,out=sys.argv[1],sys.argv[2];reach=float(sys.argv[3]) if len(sys.argv)>3 else 650
r=json.load(open(f'{out}/road.json'));o=r['origin'];road=LineString([(p[0],p[1]) for p in r['points']])
T=lambda c:[[round((a-o['lon'])*o['kx'],2),round(-(b-o['lat'])*o['ky'],2)] for a,b,*_ in c]
L=[]
for part in('building','building_part'):
    for f in json.load(open(f'{geo}/{part}.geojson'))['features']:
        g=f['geometry'];p=f['properties'];P=[g['coordinates']] if g['type']=='Polygon' else g['coordinates'] if g['type']=='MultiPolygon' else []
        for k,q in enumerate(P):
            ring=T(q[0]);poly=Polygon(ring).buffer(0)
            if poly.area<12: continue
            d=poly.distance(road)
            if d>reach: continue
            b={'id':p['id'][:12]+(f'-{k}' if k else ''),'ring':ring[:-1],'d':round(d,1),'area':round(poly.area)}
            if len(q)>1: b['holes']=[T(h)[:-1] for h in q[1:]]
            n=(p.get('names') or {}).get('primary')
            if n: b['name']=n
            for a,c in(('height','h'),('num_floors','floors'),('min_height','min_h'),('class','class'),('subtype','subtype'),('roof_shape','roof'),('facade_color','facade_color'),('roof_color','roof_color'),('level','level')):
                if p.get(a) is not None: b[c]=p[a]
            if part=='building_part': b['part']=True
            L.append(b)
L.sort(key=lambda b:b['d']);json.dump({'note':'(c) OpenStreetMap contributors and others, via Overture Maps (ODbL)','buildings':L},open(f'{out}/buildings.json','w'),ensure_ascii=False,separators=(',',':'))
print(len(L),sum('h' in b for b in L),sum(b['d']<60 for b in L));print([ (b['id'],b['name'],b.get('h'),b['d'],b['area']) for b in L if 'name' in b and b['d']<150][:80])
