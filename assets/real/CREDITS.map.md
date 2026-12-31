# Credits: the real circuits (Silverstone, Spielberg, Le Mans; v8.4)

The courses, run-off, barriers, buildings, woods, fields and water of `data/sites/{silverstone,spielberg,le-mans}/` are made from map data by
`tools/site/extract.py`, `tools/site/circuits.py` and `tools/land/real*.py`; the trimmed extracts lie in `tools/site/raw/` (not part of the game file).

| What | From | Licence |
| --- | --- | --- |
| Race tracks, gravel traps, barriers, stands | OpenStreetMap, (c) OpenStreetMap contributors (Daylight distribution) | ODbL 1.0 |
| Buildings, streets, land, land use, water, infrastructure | Overture Maps Foundation, release 2026-12-16 (OpenStreetMap contributors and others) | ODbL 1.0 |
| Centre lines of Silverstone and Spielberg (to check the courses) | bacinger/f1-circuits, (c) Tomislav Bacinger | MIT |
| Heights, all three | Terrain Tiles (Terrarium), Mapzen, on the AWS open data registry | see its sources: |
| - Silverstone | LIDAR Composite DTM 2 m, (c) Environment Agency copyright and/or database right | OGL v3.0 |
| - Spielberg | Digitales Geländemodell 10 m, Land Kärnten / data.gv.at | CC BY 4.0 |
| - Le Mans | EU-DEM, produced using Copernicus data and information funded by the European Union | free with this notice |

The data under `data/sites/` of these three places is a derived database: ODbL 1.0.
