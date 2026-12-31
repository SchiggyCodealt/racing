"""extract.py (v8.4): trims the map data of a real circuit to what tools/land/real*.py needs, so that the repository can make it all again.

  /opt/bpyenv/bin/python tools/site/extract.py silverstone|spielberg|le-mans [folder with the map data, default /home/user/geo]

Reads <folder>/<id>/*.geojson (Overture Maps: tools/site/fetch.py), <folder>/<id>/dem.npz (Terrarium height tiles: tools/site/dem.py),
<folder>/osm/*.json (OpenStreetMap ways as WKT with their tags) and <folder>/{gb-1948,at-1969}.geojson (centre lines, bacinger/f1-circuits).
Writes tools/site/raw/<id>.json.gz and <id>_dem.npz, in the site's own frame: x = east, z = south (m from the origin), heights in m above the sea:
  origin {lon, lat, kx, ky}; line [[x, z] ...] (the centre line; Le Mans has none)
  osm        [{id, tags, line}]                    raceways, gravel traps, barriers, stands ...
  roads      [{c: class, n: name, s: surface, w: width, r: road|rail, line}]
  buildings  [{k: subtype/class, n: name, h, f: floors, roof, part, ring}]      within REACH m of the road
  land, use, water, infra  [{k: subtype/class, n: name, ring|line|at, holes, t: more tags}]      within WIDE m
  dem: h (0.02 m steps, int16 over `base`), x0, z0, step
(c) OpenStreetMap contributors and Overture Maps (ODbL); heights: Environment Agency lidar (OGL v3), Land Kaernten/data.gv.at (CC BY), EU-DEM Copernicus.
"""
import glob
import gzip
import json
import os
import re
import sys

import numpy as np
from scipy.ndimage import map_coordinates
from shapely.geometry import LineString, box, shape
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
PLACES = {  # origin (lon, lat), the centre line, the heights' step
    "silverstone": dict(at=(-1.0170, 52.0720), line="gb-1948", step=6.0),
    "spielberg": dict(at=(14.7640, 47.2220), line="at-1969", step=6.0),
    "le-mans": dict(at=(0.2230, 47.9360), line=None, step=12.0),
}
REACH = 950.0
WIDE = 1500.0


def origin(lon, lat):
    p = np.radians(lat)  # metres per degree on the ellipsoid (WGS 84)
    return dict(lon=lon, lat=lat, kx=float(111412.84 * np.cos(p) - 93.5 * np.cos(3 * p) + 0.118 * np.cos(5 * p)),
                ky=float(111132.92 - 559.82 * np.cos(2 * p) + 1.175 * np.cos(4 * p)))


def main():
    tid, geo = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "/home/user/geo")
    P = PLACES[tid]
    o = origin(*P["at"])

    def xz(c, nd=2):
        return [[round((q[0] - o["lon"]) * o["kx"], nd), round(-(q[1] - o["lat"]) * o["ky"], nd)] for q in c]

    osm = []
    for f in sorted(glob.glob(geo + "/osm/*.json")):
        for r in json.load(open(f)):
            if r["t"] == tid:
                c = [[float(a) for a in p.split()] for p in re.findall(r"[-\d.]+ [-\d.]+", r["wkt"])]
                osm.append(dict(id=int(r["id"]), tags={k: v for k, v in r["tags"].items() if not k.startswith(("wiki", "source", "name:"))}, line=xz(c)))
    osm.sort(key=lambda r: r["id"])
    line = None
    if P["line"]:
        line = xz(json.load(open("%s/%s.geojson" % (geo, P["line"])))["features"][0]["geometry"]["coordinates"])
        road = LineString(line)
    else:
        road = unary_union([LineString(r["line"]) for r in osm if r["tags"].get("highway") == "raceway" and r["tags"].get("sport") != "karting"]
                           + [LineString(xz([[0.2445, 47.9215], [0.2430, 47.9132], [0.2198, 47.9222], [0.2160, 47.9210], [0.2095, 47.9330]]))])
    x0, z0, x1, z1 = road.bounds
    wide = box(x0 - WIDE, z0 - WIDE, x1 + WIDE, z1 + WIDE)

    def load(kind):
        return json.load(open("%s/%s/%s.geojson" % (geo, tid, kind)))["features"]

    def name(p):
        n = (p.get("names") or {}).get("primary")
        return dict(n=n) if n else {}

    def parts(f, area, reach, eps):
        """the feature's shapes near the road: (ring or line or point, holes)"""
        g = f["geometry"]
        s = shape(dict(type=g["type"], coordinates=np_xz(g["coordinates"])))
        if not s.is_valid:
            s = s.buffer(0)
        if s.is_empty or not s.intersects(area) or s.distance(road) > reach:
            return
        s = s.intersection(area)
        s = s.simplify(eps) if eps else s
        for q in getattr(s, "geoms", [s]):
            if q.geom_type == "Polygon" and q.area > 4:
                h = [np.round(np.array(i.coords)[:-1], 1).tolist() for i in q.interiors if i.length > 12]
                yield dict(ring=np.round(np.array(q.exterior.coords)[:-1], 1).tolist(), **(dict(holes=h) if h else {}))
            elif q.geom_type == "LineString" and q.length > 1:
                yield dict(line=np.round(np.array(q.coords), 1).tolist())
            elif q.geom_type == "Point":
                yield dict(at=[round(q.x, 1), round(q.y, 1)])

    def np_xz(c):
        if isinstance(c[0], (int, float)):
            return [(c[0] - o["lon"]) * o["kx"], -(c[1] - o["lat"]) * o["ky"]]
        return [np_xz(q) for q in c]

    out = dict(site=tid, origin=o, line=line, osm=osm, note="(c) OpenStreetMap contributors and Overture Maps (ODbL); centre lines bacinger/f1-circuits (MIT)")
    out["roads"] = []
    for f in load("segment"):
        p = f["properties"]
        if p.get("subtype") not in ("road", "rail"):
            continue
        for q in parts(f, wide, WIDE, 0.05 if p.get("class") in ("primary", "secondary", "tertiary") else 0.2):
            s = [r.get("value") for r in p.get("road_surface") or [] if r]
            w = [r.get("value") for r in p.get("width_rules") or [] if r]
            fl = [v for r in p.get("road_flags") or [] if r for v in r.get("values") or []]
            out["roads"].append(dict(c=p.get("class") or "", r=p["subtype"], **name(p), **(dict(s=s[0]) if s else {}), **(dict(w=w[0]) if w else {}),
                                     **(dict(f=sorted(set(fl))) if fl else {}), **q))
    out["buildings"] = []
    for kind in ("building", "building_part"):
        for f in load(kind):
            p = f["properties"]
            for q in parts(f, wide, REACH, 0.0):
                more = {b: p[a] for a, b in (("height", "h"), ("num_floors", "f"), ("roof_shape", "roof"), ("level", "level"), ("min_height", "min")) if p.get(a) is not None}
                out["buildings"].append(dict(k="%s/%s" % (p.get("subtype") or "", p.get("class") or ""), **name(p), **more, **(dict(part=1) if kind != "building" else {}), **q))
    for key, kind, eps in (("land", "land", 0.5), ("use", "land_use", 0.5), ("water", "water", 0.4), ("infra", "infrastructure", 0.2)):
        out[key] = []
        for f in load(kind):
            p = f["properties"]
            k = "%s/%s" % (p.get("subtype") or "", p.get("class") or "")
            if f["geometry"]["type"] == "Point" and k not in ("tree/tree", "tower/lighting", "tower/communication", "power/power_tower", "transportation/street_lamp", "barrier/gate", "airport/helipad",
                                                              "recreation/camp_site", "power/power_pole", "airport/windsock"):
                continue
            for q in parts(f, wide, REACH if key == "infra" else WIDE, eps):
                t = {a: v for a, v in (p.get("source_tags") or {}).items() if a in ("height", "crop", "leaf_type", "barrier", "surface", "genus", "species", "layer", "bridge", "aeroway", "sport", "lanes")} \
                    if isinstance(p.get("source_tags"), dict) else {}
                out[key].append(dict(k=k, **name(p), **(dict(h=p["height"]) if p.get("height") is not None else {}), **(dict(t=t) if t else {}), **q))
    raw = os.path.join(HERE, "raw")
    os.makedirs(raw, exist_ok=True)
    with open("%s/%s.json.gz" % (raw, tid), "wb") as f, gzip.GzipFile("", "wb", 9, f, 0) as z:
        z.write(json.dumps(out, separators=(",", ":"), ensure_ascii=False, sort_keys=True).encode())
    # the heights, on a grid of the frame
    d = np.load("%s/%s/dem.npz" % (geo, tid))
    st, n = P["step"], 2 ** int(d["z"])
    m = 2100.0 if tid != "le-mans" else 1000.0
    gx, gz = np.arange(np.floor((x0 - m) / st), np.ceil((x1 + m) / st) + 1) * st, np.arange(np.floor((z0 - m) / st), np.ceil((z1 + m) / st) + 1) * st
    X, Z = np.meshgrid(gx, gz)
    lon, lat = o["lon"] + X / o["kx"], o["lat"] - Z / o["ky"]
    v = (1 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) / 2 * n
    u = (lon + 180) / 360 * n
    a, b = (v - float(d["Y0"])) * 256 - 0.5, (u - float(d["X0"])) * 256 - 0.5
    inside = (a.min() >= 0, b.min() >= 0, a.max() < d["h"].shape[0], b.max() < d["h"].shape[1])
    H = map_coordinates(d["h"], [a, b], order=1, mode="nearest")
    base = float(np.floor(H.min()))
    np.savez_compressed("%s/%s_dem.npz" % (raw, tid), h=np.round((H - base) * 50).astype(np.uint16), base=base, scale=0.02, x0=gx[0], z0=gz[0], step=st)
    print(tid, "bounds", [round(q) for q in road.bounds], "osm %d roads %d buildings %d land %d use %d water %d infra %d" % tuple(len(out[k]) for k in ("osm", "roads", "buildings", "land", "use", "water", "infra")),
          "dem", H.shape, H.min(), H.max(), "inside", inside, "%.2f + %.2f MB" % (os.path.getsize("%s/%s.json.gz" % (raw, tid)) / 1e6, os.path.getsize("%s/%s_dem.npz" % (raw, tid)) / 1e6))


if __name__ == "__main__":
    main()
