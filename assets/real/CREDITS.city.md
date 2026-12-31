# The city: where everything comes from

Everything here is free to use in the game. Nothing shows a real brand, shop or logo.

## Textures (`assets/real/tex/tr_city*`)

Made by `tools/real/city/textures.py`. `tr_city` packs these surfaces from Poly Haven (https://polyhaven.com, CC0 1.0)
into two texture arrays, with their colour taken out and their relief changed:

| Layer | Asset | Used for |
|---|---|---|
| 0 | white_stucco_02 | plaster |
| 1 | plaster_grey_04 | older plaster, party walls |
| 2 | marble_01 | stone fronts |
| 3 | white_sandstone_blocks_02 | ashlar, ground floors |
| 4 | concrete_wall_009 | concrete |
| 5 | clay_roof_tiles_02 | tiled roofs |
| 6 | gravel_concrete_02 | flat roofs |
| 7 | stone_tile_wall | cladding, terraces |
| 8 | roof_slates_02 | slate and zinc mansards |

Our own work, drawn by the same script: the noise, the railings (`tr_cityrail`), the shop signs with 32 invented names
(`tr_citysign`, lettered with the free DejaVu, GNU FreeFont and Liberation fonts; only the picture is in the game),
the shop interiors (`tr_cityshop`) and the leaves (`tr_cityleaf`).

## Outlines and heights

`data/sites/monaco/city.bin` and `city.json` are made by `tools/real/city/plan.py` from `data/sites/monaco/buildings.json`:
building outlines and some heights from Overture Maps and OpenStreetMap, (c) OpenStreetMap contributors, ODbL 1.0.
The plan is a derived database and is under the ODbL 1.0 too. The kinds, storeys and most heights are our own estimates.

## The cities, stands and fairs of the walled tracks (v8.3)

`tr_town/signs.png` (16 posters, 16 neon words, 16 upright signs, all of invented names) is our own work, drawn by
`tools/real/town/signs.py` and lettered with free fonts (Inter, DejaVu, GNU FreeFont, Liberation); only the picture is in the game.
Everything else (`world/wild/town*.gd`, `town_*.gdshader`: towers, grandstands, pits, bridge, station, funfair, pier, church, traffic)
is built by our own code. The houses use the kinds and textures listed above, the boats are Monaco's.
`data/sites/<id>/town.json`, `city.bin` and `city.json` of these tracks are made up by `tools/land/town.py`: no map data in them.
