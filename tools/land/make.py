"""make.py (v8.2): makes data/sites/<id>/ for the tracks with land of their own (docs/3d-offroad.md).

  /opt/bpyenv/bin/python tools/land/make.py [track ...] [--from terrain|road|town|places|plants|solids|look|far|rocks]

(v8.4) The three real circuits (lib.REAL, docs/3d-circuits.md) go the same way; their "terrain" is real.py: the ground, edges, houses, lines and fields from the
map in tools/site/raw/ (their roads: tools/site/circuits.py, then tools/gen_tracks.gd).

Steps, each reading what the ones before wrote: the roads as built (dump.gd, by Godot), terrain.py (ground, cover, spots),
road_look.py (the racing line, for the ruts; the snow line), places.py (buildings), plants.py (trees, stones), and here the solids of
both -> solids.json (sim/land.gd); then what the land's look needs: look.py (maps for the ground's shader), far.py (the land to the
horizon), rocks.py (rock faces on the steep parts).
"""
import hashlib
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import far  # noqa: E402
import lib  # noqa: E402
import look  # noqa: E402
import places  # noqa: E402
import plants  # noqa: E402
import real  # noqa: E402
import road_look  # noqa: E402
import rocks  # noqa: E402
import terrain  # noqa: E402
import town  # noqa: E402

GODOT = os.environ.get("GODOT", "/opt/godot/Godot_v4.7.2-stable_linux.x86_64")


def solids(tid):
    out = dict(round=[], box=[])
    for part in ("places", "plants"):
        p = lib.read(lib.work(tid, part + ".json"))
        out["round"] += p["round"]
        out["box"] += p["box"]
    out["sig"] = hashlib.md5(json.dumps(out).encode()).hexdigest()[:6]
    lib.write(lib.site(tid, "solids.json"), out)
    return "%d round, %d boxes" % (len(out["round"]), len(out["box"]))


STEPS = [("terrain", terrain.build), ("road", road_look.build), ("town", town.build), ("places", places.build), ("plants", plants.build), ("solids", solids),
         ("look", look.build), ("far", far.build), ("rocks", rocks.build)]


NOTHING = dict(places=dict(things=[]), town=dict())


def unbuilt(tid):
    """Landmarks no one has built yet (or that town.py builds) are left out by places.py."""
    for s in lib.read(lib.site(tid, "spots.json")):
        name = s["kind"].replace("mark:", "mark_")
        if name.startswith("mark_") and not hasattr(places.Places, name):
            print("%-16s %-8s no %s in places.py: left out" % (tid, "places", name), flush=True)
            setattr(places.Places, name, lambda self, s: None)


def main():
    args = sys.argv[1:]
    first = args.pop(args.index("--from") + 1) if "--from" in args else "terrain"
    ids = [a for a in args if not a.startswith("--")] or lib.WILD + lib.WALLED + lib.REAL
    subprocess.run([GODOT, "--headless", "--path", lib.ROOT, "--script", "res://tools/land/dump.gd", "--", "track=" + ",".join(ids)],
                   check=True, stdout=subprocess.DEVNULL)
    names = [s[0] for s in STEPS]
    for tid in ids:
        for name, fn in STEPS[names.index(first):]:
            t = time.time()
            if name == "places":
                unbuilt(tid)
            if name == "terrain" and tid in lib.REAL:
                fn = real.build
            try:
                print("%-16s %-8s %s (%.1f s)" % (tid, name, fn(tid), time.time() - t), flush=True)
            except KeyError as e:  # (a real circuit whose place a step doesn't know yet: nothing of it stands there)
                if tid not in lib.REAL or name in ("terrain", "road", "solids"):
                    raise
                print("%-16s %-8s does not know %s yet: left out" % (tid, name, e), flush=True)
                if name in NOTHING:
                    lib.write(lib.work(tid, name + ".json"), dict(round=[], box=[]))
                    if not os.path.exists(lib.site(tid, name + ".json")):
                        lib.write(lib.site(tid, name + ".json"), NOTHING[name])


if __name__ == "__main__":
    main()
