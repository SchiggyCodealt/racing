# Land, sea and tunnel: where everything comes from

## Textures (Poly Haven, CC0, polyhaven.com)

Colour, normal and roughness maps, made smaller and packed into `tex/land/albedo.webp` and
`tex/land/detail.webp` by `tools/real/land/textures.py`.

| Layer | Asset |
|---|---|
| asphalt | asphalt_04 |
| paving | concrete_pavement_02 |
| concrete | concrete_floor_02 |
| grass | leafy_grass |
| scrub | aerial_rocks_01 |
| rock | marble_cliff_06 |
| rubble | old_stone_wall |
| blocks | sandstone_blocks_08 |
| tunnel lining | concrete_wall_008 |

## Heights

- Copernicus DEM GLO-30 (European Space Agency), for `data/sites/monaco/ground.bin` and the mountains
  and coast in `land.scn`. Free use with this credit: "Produced using Copernicus WorldDEM-30
  © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the
  European Union and ESA; all rights reserved."
  The heights are changed: buildings taken out, streets, terraces, quays and cliffs worked in.

## Map data

- OpenStreetMap contributors and Overture Maps Foundation, ODbL 1.0: streets, coast, parks, piers and
  building outlines behind `land.scn`, `land_mask.png`, `land_shore.png` and the far houses.
  Credit to show in the game: "Map data © OpenStreetMap contributors, Overture Maps Foundation".

## Made here

- `tex/land/water.png` (waves), the masks, all meshes, and the shaders `world/real/land_*.gdshader`.
  Makers: `tools/real/land/`.
