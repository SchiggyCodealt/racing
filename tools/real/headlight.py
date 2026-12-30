"""headlight.py (v8.2): the pattern a headlight throws (SpotLight3D.light_projector, world/car_model.gd): assets/real/tex/headlight/beam.png.

A lamp 0.6 m over the road that shone alike in all directions would burn a white fan onto the ground before the car. Real ones send nearly everything
just under the horizon, less and less the steeper it goes down, little above, and fade to the sides. Across: +-tan(44 deg) both ways."""
import os

import numpy as np
from PIL import Image

W, H, TAN = 128, 512, np.tan(np.radians(44))
u = (np.arange(W) + .5) / W * 2 - 1
v = (np.arange(H) + .5) / H * 2 - 1   # (the light looks at the picture upside down)
u, v = np.meshgrid(u * TAN, v * TAN)
step = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))   # noqa: E731
across = .55 * np.exp(-(u / .15) ** 2) + .45 * np.exp(-(u / .40) ** 2)
v = v + .035     # (the lamp is turned down this much: 0 is the horizon)
down = np.maximum(-v, 0)
high = 1 / (1 + (down / .021) ** 2) ** .95
high *= 1 - .93 * step(.0, .04, v)                       # the edge of the beam ...
high *= 1 - step(.05, .5, v)                                # ... and what strays above it
a = across * high * step(.98, .55, np.hypot(u, v) / TAN)
a = np.clip(a / a.max(), 0, 1)
a = np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055)
Image.fromarray((np.repeat(a[..., None], 3, -1) * 255 + .5).astype(np.uint8)).save(os.path.join(os.path.dirname(__file__), "../../assets/real/tex/headlight/beam.png"))
