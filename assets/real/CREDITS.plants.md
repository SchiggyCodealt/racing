# Plants: where everything comes from

## Leaves, flowers, grass and bark (Poly Haven, CC0, polyhaven.com)

Only the pictures of single leaves and of bark are used (`tools/real/plants/fetch.py`), put together to sprays, fronds and
flower beds in `models/plants/leaves_albedo.png` and `leaves_normal.png` by `tools/real/plants/leaves.py`.

- Leaves: fern_02, fir_tree_01, flower_gazania, flower_ursinia, grass_bermuda_01, grass_medium_02, island_tree_01, jacaranda_tree, othonna_cerarioides, periwinkle_plant, pine_tree_01, potted_plant_01, searsia_lucida, shrub_01, shrub_02, shrub_03, shrub_04
- Bark: bark_platanus, bark_willow, japanese_hackberry_bark, palm_tree_bark, pine_bark

## Models

Made here from numbers by `tools/real/plants/trees.py`; the pictures of them for far away (`far_albedo.png`, `far_normal.png`) by
`tools/real/plants/far.gd`. No bought or copied models.

## Where they stand

`data/sites/monaco/plants.json`: trees, tree rows, gardens and woods of the map from Overture Maps / OpenStreetMap,
(c) OpenStreetMap contributors, ODbL 1.0; filled up by rules in `tools/real/plants/positions.py`.

## The wild tracks and the eight walled tracks (`models/plants/wild/`)

- Pictures (`leaves_albedo.png`, `leaves_normal.png`): put together by `tools/real/plants/wild_leaves.py` from the CC0 pictures above and drawn from
  numbers. For the walled tracks `wild_crops.py` takes cypress, olive, plane, fan palm, oleander, bougainvillea, plane bark and clipped hedge from the
  Monaco picture above and draws the rest itself: vine leaves and grapes, wheat and maize, sunflowers, lavender, thrift, poppies, cow parsley, willowherb.
- Models: made from numbers by `wild_trees.py` and `wild_crops.py` (vines, lavender, corn, hedges), packed by `wild_pack.gd`; their far pictures by `wild_far.py`.
- Where they stand: by the rules in `tools/land/plants.py` and `fields.py`. Nothing bought, copied or taken from a map.
