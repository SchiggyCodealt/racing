"""Street furniture of the real place near the track: python3 tools/real/road/furniture.py <track.json> [geo folder]
Reads the track (dump_track.gd) and the map data (infrastructure, segment: Overture / OpenStreetMap, ODbL), writes
data/sites/<site>/furniture.json: crossings (m along the lap where a zebra crosses the road) and items [kind, x, z, yaw]
within 70 m of the road and not on it; yaw (radians about +y, 0 = facing +z) turns the thing's front to the nearest street."""
import sys, json
import numpy as np
from shapely.geometry import Point, LineString, Polygon
from shapely.strtree import STRtree
t = json.load(open(sys.argv[1])); geo = sys.argv[2] if len(sys.argv) > 2 else '/home/user/geo/' + t['site']
o = json.load(open(f"data/sites/{t['site']}/road.json"))['origin']
ll = lambda c: ((c[0] - o['lon']) * o['kx'], -(c[1] - o['lat']) * o['ky'])
x, z, hw, nx, nz = (np.array(t[k]) for k in ('x', 'z', 'hw', 'nx', 'nz'))
KINDS = {'bench': 'bench', 'street_lamp': 'lamp', 'traffic_signals': 'signal', 'bollard': 'bollard', 'waste_basket': 'bin', 'fire_hydrant': 'hydrant', 'post_box': 'postbox', 'bus_stop': 'busstop', 'information': 'info',
    'bicycle_rental': 'bikes', 'charging_station': 'charger', 'recycling': 'recycling', 'vending_machine': 'meter', 'stop': 'stop', 'give_way': 'yield'}
street = [LineString([ll(c) for c in f['geometry']['coordinates']]) for f in json.load(open(geo + '/segment.geojson'))['features']
    if f['geometry']['type'] == 'LineString' and f['properties'].get('subtype') == 'road' and f['properties'].get('class') not in ('footway', 'steps', 'path', 'cycleway')]
tree = STRtree(street)
bld = [Polygon(b['ring']).buffer(0) for b in json.load(open(f"data/sites/{t['site']}/buildings.json"))['buildings']]; btree = STRtree(bld)
cross, items, n = [], [], {}
for f in json.load(open(geo + '/infrastructure.geojson'))['features']:
    g = f['geometry']; c = f['properties'].get('class')
    if g['type'] != 'Point': continue
    p = ll(g['coordinates']); d = np.hypot(x - p[0], z - p[1]); i = int(np.argmin(d)); lat = (p[0] - x[i]) * nx[i] + (p[1] - z[i]) * nz[i]; e = d[i] - hw[i]
    if c == 'crossing' and e < 1.0: cross.append(round(i * t['seg'], 1))
    if c in KINDS and 1.5 < e < 70:
        P = Point(p)
        if any(bld[k].contains(P) for k in btree.query(P)): continue
        s = street[tree.nearest(P)]; q = s.interpolate(s.project(P)); a = float(np.arctan2(q.x - p[0], q.y - p[1])) if q.distance(P) > .2 else 0.
        # (along a run of benches the map is all there is: they look at the street or, by the water, away from it)
        items.append([KINDS[c], round(p[0], 1), round(p[1], 1), round(a, 2)]); n[KINDS[c]] = n.get(KINDS[c], 0) + 1
cross = sorted(set(cross)); keep = []
for s in cross:
    if not keep or s - keep[-1] > 9: keep.append(s)
json.dump({'note': 'made by tools/real/road/furniture.py from OpenStreetMap data (ODbL): see its header', 'crossings': keep, 'items': items}, open(f"data/sites/{t['site']}/furniture.json", 'w'), separators=(',', ':'))
print(len(keep), 'crossings', keep, n)
