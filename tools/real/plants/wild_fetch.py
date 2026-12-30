"""wild_fetch.py (v8.2): what the wild plants and rocks are made of, from Poly Haven (CC0), into /tmp/plants (tools here read it there).
  python3 tools/real/plants/fetch.py ; python3 tools/real/plants/wild_fetch.py"""
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fetch import get  # noqa: E402

BARKS = {"bark_brown": "bark_brown_02", "bark_smooth": "japanese_zelkova_bark", "bark_oak": "jolcham_oak_bark_01", "bark_cedar": "chinese_cedar_bark"}
ROCKS = {"rock_alpine": "rock_face_03", "rock_red": "marble_cliff_03", "rock_pale": "rock_boulder_dry", "rock_moss": "mossy_rock"}
MODELS = ["boulder_01", "namaqualand_boulder_02", "namaqualand_boulder_03", "namaqualand_boulder_04", "namaqualand_boulder_05", "namaqualand_boulder_06",
          "rock_moss_set_01", "rock_moss_set_02", "rock_face_01", "rock_face_02", "dead_tree_trunk", "dead_tree_trunk_02", "tree_stump_01", "tree_stump_02",
          "dry_branches_medium_01"]

if __name__ == "__main__":
    os.makedirs("/tmp/plants_src", exist_ok=True)
    for n, a in {**BARKS, **ROCKS}.items():
        f = json.loads(get("https://api.polyhaven.com/files/" + a))
        for k, key in {"d": "Diffuse", "n": "nor_gl", "r": "arm"}.items():
            p = f"/tmp/plants_src/{n}_{k}.jpg"
            if not os.path.exists(p) and key in f:
                open(p, "wb").write(get(f[key]["1k"]["jpg"]["url"]))
        print(n, a)
    for m in MODELS:
        if not os.path.exists(f"/tmp/plants/ph/{m}"):
            subprocess.run([sys.executable, "tools/site/polyhaven.py", "model", m, "1k", f"/tmp/plants/ph/{m}"], check=True)
