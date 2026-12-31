# Sky and light of the realistic tracks

All from [Poly Haven](https://polyhaven.com) ("Pure Sky" editions), CC0. Changed by `tools/real/sky/make_sky.py`: the upper half only,
the sun taken out, brightness set to 1 on level ground; those since v8.2 also with the sun's height moved a little, rows closer at the horizon, smaller;
`city` also without its stars and with the glow of a town laid over its horizon.

| File | From | Author | Size |
|---|---|---|---|
| `sky/riviera.hdr` | [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | Greg Zaal and Jarod Guest | 4096 x 1024 |
| `sky/alpine.hdr` (hairpin-valley) | [Kloofendal 38d Partly Cloudy](https://polyhaven.com/a/kloofendal_38d_partly_cloudy_puresky) | Greg Zaal and Jarod Guest | 3072 x 640 |
| `sky/pass.hdr` (mountain-pass) | [Kloppenheim 03](https://polyhaven.com/a/kloppenheim_03_puresky) | Greg Zaal and Jarod Guest | 3072 x 640 |
| `sky/desert.hdr` (ramp-rally) | [Scythian Tombs](https://polyhaven.com/a/scythian_tombs_puresky) | Jarod Guest and Sergej Majboroda | 3072 x 640 |
| `sky/canyon.hdr` (canyon-run) | [Evening Road 01](https://polyhaven.com/a/evening_road_01_puresky) | Jarod Guest and Sergej Majboroda | 3072 x 640 |
| `sky/autumn.hdr` (forest-rally) | [Kloofendal 28d Misty](https://polyhaven.com/a/kloofendal_28d_misty_puresky) | Greg Zaal and Jenelle van Heerden | 1024 x 256 |
| `sky/arctic.hdr` (northern-lights) | [Qwantani Moonrise](https://polyhaven.com/a/qwantani_moonrise_puresky) | Greg Zaal and Jarod Guest | 1536 x 384 |
| `sky/highland.hdr` (summit-rush) | [Farm Field](https://polyhaven.com/a/farm_field_puresky) | Dimitrios Savva and Jarod Guest | 3072 x 640 |
| `sky/pinewood.hdr` (pine-ridge) | [Sunflowers](https://polyhaven.com/a/sunflowers_puresky) | Jarod Guest and Sergej Majboroda | 3072 x 640 |
| `sky/dunes.hdr` (dune-sea) | [Hilly Terrain 01](https://polyhaven.com/a/hilly_terrain_01_puresky) | Jarod Guest and Sergej Majboroda | 2560 x 512 |
| `sky/frozen.hdr` (frozen-lake) | [Snow Field](https://polyhaven.com/a/snow_field_puresky) | Jarod Guest and Sergej Majboroda | 2048 x 512 |
| `sky/jungle.hdr` (monsoon-trail) | [Overcast Soil](https://polyhaven.com/a/overcast_soil_puresky) | Jarod Guest and Sergej Majboroda | 2560 x 512 |
| `sky/farmland.hdr` (rookie-oval) | [Rustig Koppie](https://polyhaven.com/a/rustig_koppie_puresky) | Greg Zaal and Jarod Guest | 1536 x 384 |
| `sky/vineyards.hdr` (grand-marathon) | [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | Greg Zaal and Jarod Guest | 2048 x 512 |
| `sky/speedway.hdr` (banked-speedway) | [Belfast Sunset](https://polyhaven.com/a/belfast_sunset_puresky) | Dimitrios Savva, Greg Zaal and Jarod Guest | 1536 x 384 |
| `sky/quarry.hdr` (technical-trial) | [Qwantani Noon](https://polyhaven.com/a/qwantani_noon_puresky) | Greg Zaal and Jarod Guest | 1024 x 256 |
| `sky/bay.hdr` (coastal-gp) | [Kloppenheim 06](https://polyhaven.com/a/kloppenheim_06_puresky) | Greg Zaal and Jarod Guest | 2048 x 512 |
| `sky/cliffs.hdr` (lighthouse-bay) | [Table Mountain 1](https://polyhaven.com/a/table_mountain_1_puresky) | Greg Zaal and Jarod Guest | 2048 x 512 |
| `sky/beach.hdr` (seaside-stunts) | [Kloppenheim 05](https://polyhaven.com/a/kloppenheim_05_puresky) | Greg Zaal and Jarod Guest | 2048 x 512 |
| `sky/city.hdr` (night-highway) | [Kloppenheim 02](https://polyhaven.com/a/kloppenheim_02_puresky) | Greg Zaal and Jarod Guest | 1024 x 256 |
| `sky/parkland.hdr` (silverstone) | [Sunflowers](https://polyhaven.com/a/sunflowers_puresky) | Jarod Guest and Sergej Majboroda | 2048 x 512 |
| `sky/styria.hdr` (spielberg) | [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | Greg Zaal and Jarod Guest | 2560 x 512 |
| `sky/sarthe.hdr` (le-mans) | [Wasteland Clouds](https://polyhaven.com/a/wasteland_clouds_puresky) | Sergej Majboroda and Jarod Guest | 1536 x 384 |

Made by `tools/real/sky/make_air.py` from noise, no pictures: `sky/air_noise.png` (mist, cloud shadows, blowing sand, aurora) and
`sky/puffs.png` (dust, computed as small clouds with the light that passes through them from three sides).

Everything else (the haze, mist, rain, snow, leaves, stars, moon and northern lights, tunnel light) is made in the game's own shaders and code.
