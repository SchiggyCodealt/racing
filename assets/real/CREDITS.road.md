# Road and trackside: where everything comes from

## Textures (Poly Haven, CC0, polyhaven.com)

| Used for | Asset |
|---|---|
| the road's surface (`tex/asphalt_pit_lane`, as it is) | asphalt_pit_lane |
| tones, old tyre marks and stains in `tex/tr_road_macro` | aerial_asphalt_01 |
| worn paint and dirt in `tex/tr_trackside` | concrete_floor_worn_001 |
| concrete blocks in `tex/tr_trackside` | concrete_layers_02 |
| checker plate in `tex/tr_trackside` | metal_plate |

`tools/real/road/textures.py` puts them together; everything else in the `tr_` textures (paint, cloth, tyres, nets,
road decals, signs, banners) is drawn by that script.

## Models

`models/trackside.glb` (barriers, fences, stands, pits, gantry, posts, crane, lamps, furniture) is made here by
`tools/real/road/meshes.py`, `kit.py` and `kit_pits.py`. No model comes from elsewhere.

## Names and lettering

The names on the banners are invented for this game. Lettering: Barlow Condensed (SIL Open Font License 1.1, see
`assets/fonts`).

## The tracks with walls all the way (v8.3)

Made here, nothing comes from elsewhere: `tex/wr_setts` (cobbles), `tex/wr_masonry` (coursed stone), `tex/wr_boards` (hoardings, motorway
signs) and `tex/wr_names` (the circuits' names) by `tools/real/wild_road/textures_race.py`; `models/wild_race.glb` (barriers, masts, signs) by
`tools/real/wild_road/kit_race.py`. The brands (Orsa, Nova, Soleada, Voltage) are invented. Lettering: Barlow Condensed (SIL Open Font
License 1.1).

## Map data

- OpenStreetMap contributors and Overture Maps Foundation, ODbL 1.0: zebra crossings, benches, bollards, bins, hydrants,
  signals and lamps in `data/sites/monaco/furniture.json` (`tools/real/road/furniture.py`).
- `data/sites/monaco/trackside.json` (kerbs, barriers, stands, posts) is written by hand; `road_line.json` is worked out
  by `tools/real/road/line.py` from the game's own track.
