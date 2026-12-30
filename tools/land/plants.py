"""plants.py (v8.2): the trees, bushes, dead wood, rocks, stones and grass of invented land, and which of them are solid.

  data/sites/<id>/plants.json   {x0, y0, z0, wide, deep, models: [[id, variant, look], ...], look: {name: tones ...}, rock, snow, grass: [kinds], ...}
  data/sites/<id>/plants.bin    where they stand, packed (world/wild/plants.gd reads both; its header says how)
  .land/<id>.plants.json        the trunks and rocks a car runs into: round [x, z, radius, height, kind]

BIOMES says what grows where: every list below is made of S(species, weight, ...) and a point takes one of them by chance, weighted by how much the
species likes the place (its height, wet or dry ground, the wood's edge, patches of its own). The models and their sizes:
assets/real/models/plants/wild/kit.json (tools/real/plants/wild_*.py)."""
import os
import struct
import zlib

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

import lib
import seen
from lib import fbm, smoothstep

KIT = lib.read(os.path.join(lib.ROOT, "assets/real/models/plants/wild/kit.json"), {})
REACH = lib.LIMIT + 25.0   # solids are only needed as far as a car can get
CLASSES = ["tree", "bush", "low", "rock", "pebble"]          # as world/wild/plants.gd: ORDER, CLASSES.cell
CELL = {"tree": 32.0, "bush": 24.0, "low": 20.0, "rock": 64.0, "pebble": 20.0}
LOW = {"heather", "rushes", "marram", "tall_grass", "tall_dry", "fern", "bracken", "taro", "branch", "log", "stump", "tumbleweed"}
BUSH = {"mugo", "hazel", "maple_bush", "gorse", "sage", "drybush", "jungle_bush", "beech_young", "birch_young", "spruce_young", "spruce_snow_young", "banana"}


def S(id, w=1.0, **o):
    """v: weights of its variants, e: the same at the wood's edge and in the open; s: (from, to) scale; up: (from, to, band) m over the road's lowest point; line: (from, to, band) m over the snow line;
    edge: > 0 likes the wood's edge, < 0 its inside; patch: 0 .. 1 grows in patches of its own, wave m wide; wet: > 0 likes wet ground; look: whose tones"""
    return dict(id=id, w=w, **o)


def linear(h):
    return [round(((c + .055) / 1.055) ** 2.4 if c > .04045 else c / 12.92, 4) for c in ((h >> 16 & 255) / 255, (h >> 8 & 255) / 255, (h & 255) / 255)]


# the pictures of what grows low (layers of wild_leaves.py): layer, the part of it, its mean colour (linear)
TOP, LOW_ = (.0, .008, 1., .497), (.0, .508, 1., .997)
PIC = {"meadow": (26, TOP, (.114, .127, .049)), "tall": (26, LOW_, (.159, .155, .069)), "marram": (27, TOP, (.233, .209, .126)), "moor": (27, LOW_, (.223, .190, .103)),
       "heath": (28, TOP, (.076, .055, .044)), "rushes": (28, LOW_, (.102, .116, .048)), "blue": (30, (.01, .012, .49, .497), (.095, .126, .054)),
       "white": (30, (.51, .012, .99, .497), (.132, .153, .068)), "yellow": (30, (.01, .512, .49, .997), (.102, .127, .037)), "berry": (30, (.51, .512, .99, .997), (.072, .096, .030))}


def G(pic, h, lush, dry, own=.55, wave=16.0, w=.95, lean=1.0):
    """a kind of grass: its picture, size (m), its own colours on damp and on dry ground and how much it keeps of them (the rest is the ground's
    colour, from the ground's own look); wave: how wide its patches are (m)"""
    layer, uv, mean = PIC[pic]
    return dict(layer=layer, uv=uv, w=w, h=h, a=linear(lush), b=linear(dry), mean=list(mean), own=own, wave=wave, lean=lean)


def F(pic, h=.38, own=.8, wave=9.0, w=.5):
    m = PIC[pic][2]
    c = [round(v, 4) for v in m]
    return dict(G(pic, h, 0, 0, own, wave, w, .8), a=c, b=c)


# mean colours (linear) of the leaves' pictures, as wild_leaves.py prints them
LEAF = {"beech": (.297, .148, .029), "maple": (.411, .147, .026), "oak": (.201, .119, .030), "birch": (.398, .257, .032), "leafy": (.117, .181, .035), "dark": (.065, .111, .026), "scrub": (.219, .214, .133), "juniper": (.057, .067, .030), "gorse": (.282, .207, .024), "fern": (.168, .143, .039)}


def leaf(of, a, m, b):
    """tones that give the picture `of` these three colours (sRGB): green .. turning .. turned"""
    return {k: [round(u / v, 3) for u, v in zip(linear(h), LEAF[of])] for k, h in (("a", a), ("m", m), ("b", b))}


# How a species' leaves are toned (a .. b by hue: lush .. dry, green .. gold) and how it moves; "leaf": the colour of the leaves a car tears off it
LOOK = {
    "": dict(a=[1, 1, 1], b=[1.15, 1.05, .85], sway=.7, glow=.4),
    "spruce": dict(a=[.82, .80, .95], b=[1.20, .98, .85], sway=.45, glow=.15, leaf=[.05, .08, .03]),
    "spruce_snow": dict(a=[.95, .97, 1.0], b=[1.05, 1.03, 1.0], sway=.3, glow=.12, snow=.35, leaf=[.8, .85, .9]),
    "larch": dict(a=[1.05, .92, .55], b=[1.75, 1.05, .40], sway=.55, glow=.45),
    "stone_pine": dict(a=[.80, .92, .95], b=[1.10, 1.05, .85], sway=.4, glow=.15),
    "scots_pine": dict(a=[.80, .92, 1.0], b=[1.15, 1.08, .85], bark=[.52, .72, .95], bark_top=[1.05, .98, .92], bark_at=[.28, .62], sway=.5, glow=.2),
    "mugo": dict(a=[.80, .92, .90], b=[1.15, 1.10, .85], sway=.35, glow=.15, leaf=[.05, .09, .03]),
    "beech": dict(leaf("beech", 0x6f762e, 0xab7c33, 0x85502a), vary=.55, vout=.30, sway=.7, glow=.7, leaf=[.42, .20, .03]),
    "beech_green": dict(leaf("beech", 0x4c5f28, 0x6d752d, 0xa88a34), vary=.45, vout=.30, sway=.7, glow=.6, leaf=[.20, .22, .03]),
    "maple": dict(leaf("maple", 0x808030, 0xc08a30, 0xa24a24), vary=.55, vout=.35, sway=.7, glow=.8, leaf=[.60, .15, .02]),
    "oak": dict(leaf("oak", 0x55632a, 0x837331, 0x7c572d), vary=.45, vout=.25, sway=.6, glow=.5, leaf=[.30, .18, .04]),
    "birch": dict(leaf("birch", 0x72803a, 0xb39a3c, 0xb0883a), vary=.45, vout=.20, sway=.95, glow=.8, leaf=[.60, .42, .03]),
    "birch_green": dict(leaf("birch", 0x47602c, 0x587034, 0x73833a), vary=.30, vout=.15, sway=.95, glow=.7, leaf=[.16, .26, .04]),
    "bare": dict(a=[1, 1, 1], b=[1.2, 1.1, 1.0], sway=.6, glow=0., snow=.75),
    "hazel": dict(leaf("leafy", 0x55632f, 0x7b7a36, 0x96793a), vary=.45, vout=.25, sway=.8, glow=.6, leaf=[.25, .28, .04]),
    "hazel_green": dict(leaf("leafy", 0x3f522b, 0x506030, 0x667036), sway=.8, glow=.6, leaf=[.12, .22, .03]),
    "gorse": dict(leaf("gorse", 0x525a2c, 0x7c7430, 0xa08a2c), vary=.6, vout=.5, sway=.4, glow=.3, leaf=[.6, .45, .02]),
    "juniper": dict(leaf("juniper", 0x3a4a30, 0x4b5636, 0x62653e), vary=.4, sway=.35, glow=.15, leaf=[.07, .10, .04]),
    "sage": dict(leaf("scrub", 0x656e58, 0x7f7f62, 0x92835f), vary=.35, sway=.4, glow=.2, leaf=[.28, .28, .18]),
    "sage_gold": dict(leaf("scrub", 0x7b7746, 0x9a8850, 0x8a6f48), vary=.4, sway=.4, glow=.2, leaf=[.30, .25, .12]),
    "drybush": dict(a=[1, 1, 1], b=[1.25, 1.05, .8], sway=.45, glow=.1, leaf=[.35, .27, .16]),
    "tamarisk": dict(leaf("scrub", 0x5a6b48, 0x707b52, 0x8a8458), vary=.35, sway=1.0, glow=.35, leaf=[.25, .28, .16]),
    "acacia": dict(a=[.85, .95, .9], b=[1.2, 1.1, .8], sway=.6, glow=.4),
    "saguaro": dict(a=[.90, 1.0, .85], b=[1.15, 1.1, .85], sway=0., glow=0.),
    "joshua": dict(a=[.9, 1.0, .9], b=[1.25, 1.1, .8], sway=.1, glow=.1),
    "date_palm": dict(a=[.9, 1.0, .95], b=[1.2, 1.08, .8], sway=1.0, glow=.35),
    "jungle_light": dict(leaf("leafy", 0x35502a, 0x48632f, 0x60733a), vary=.4, sway=.6, glow=.45, leaf=[.05, .12, .02]),
    "jungle": dict(leaf("dark", 0x27401f, 0x35502a, 0x4a5c2f), vary=.4, sway=.6, glow=.45, leaf=[.05, .12, .02]),
    "fern": dict(a=[.80, .95, .9], b=[1.1, 1.05, .8], sway=.8, glow=.5, leaf=[.12, .20, .04]),
    "bracken": dict(a=[.75, .85, .9], b=[1.05, 1.0, .9], sway=.8, glow=.4, leaf=[.35, .18, .06]),
    "bracken_green": dict(leaf("fern", 0x44572c, 0x56652f, 0x7a7436), sway=.8, glow=.4, leaf=[.12, .20, .04]),
    "heather": dict(a=[1.0, .95, 1.0], b=[1.05, 1.0, .85], sway=.5, glow=.2, leaf=[.30, .10, .22]),
    "heather_brown": dict(a=[.85, 1.05, .80], b=[1.15, 1.10, .80], sway=.5, glow=.15, leaf=[.25, .15, .10]),
    "marram": dict(a=[.95, 1.0, .85], b=[1.15, 1.05, .85], sway=1.2, glow=.4),
    "snag": dict(a=[1, 1, 1], b=[1, 1, 1], bark=[1.05, 1.05, 1.08], sway=.1, glow=0.),
}
SAME = {"spruce_tall": "spruce", "spruce_young": "spruce", "spruce_snow_young": "spruce_snow", "scots_pine_low": "scots_pine", "beech_young": "beech", "maple_bush": "maple",
        "birch_young": "birch", "beech_bare": "bare", "birch_bare": "bare", "jungle_giant": "jungle", "jungle_tree": "jungle", "jungle_bush": "jungle", "bamboo": "jungle",
        "banana": "jungle", "taro": "jungle", "tree_fern": "fern", "rushes": "marram", "tall_grass": "marram", "tall_dry": "marram", "tumbleweed": "drybush",
        "branch": "snag", "log": "snag", "stump": "snag"}

# rock: a layer of wild_rocks.py and its tones; cover: what lies on top of it, earth: at its foot (linear colours)
GREY = dict(layer=0, tile=2.4, tone_a=[.80, .82, .86], tone_b=[1.12, 1.08, 1.02], cover=[.075, .080, .040], covered=.30, earth=[.10, .085, .060])
DARK = dict(layer=3, tile=2.0, tone_a=[.75, .78, .75], tone_b=[1.10, 1.08, 1.0], cover=[.045, .065, .018], covered=.55, earth=[.055, .045, .028])
RED = dict(layer=1, tile=2.6, tone_a=[.88, .82, .78], tone_b=[1.15, 1.08, 1.0], cover=[.36, .20, .115], covered=.40, earth=[.33, .19, .11], strata=.12)
PALE = dict(layer=2, tile=2.6, tone_a=[.80, .72, .62], tone_b=[1.02, .92, .80], cover=[.50, .37, .23], covered=.55, earth=[.46, .34, .21], strata=.10)

FIRST, NEXT, REST = (10.5, 120.0), (120.0, 300.0), (300.0, 690.0)
DEAD = [S("log", 1.0, v=[1, .8]), S("stump", .8), S("branch", 1.2)]
# woods: the trees where cover.png has woods, spacing m in the three zones above; open: trees standing on their own or in groups, how many a hectare;
# bank: beside water; under: bushes and young trees in the woods and at their edge; scrub: bushes in the open; low: ferns, heath ...; dead: dead wood a hectare;
# stones: how rich the land is in rocks (1 = usual); grass: the kinds (the first grows everywhere, the second in its own places, the others flowers),
# thick: how thick it is in the open and in the woods, second: its share there, flowers: theirs
BIOMES = {
    "alpine": dict(
        woods=[S("larch", 1.5, v=[1, .8], s=(.75, 1.15), patch=.6), S("spruce", 1.3, v=[1, 1, .8], s=(.7, 1.12), patch=.6), S("stone_pine", .5, s=(.7, 1.1), line=(-15, 200, 25)),
               S("snag", .035)],
        spacing=(6.2, 8.2, 11.0), open=[S("larch", 1.0, s=(.7, 1.15)), S("spruce", .8, v=[1, .8, .3], s=(.6, 1.1)), S("stone_pine", .5, s=(.7, 1.1), line=(-15, 200, 25))], lone=2.2,
        bank=[S("birch", 1, s=(.6, .9)), S("spruce", .5, v=[0, 1, 0])],
        under=[S("spruce_young", 1.0, s=(.5, 1.2)), S("mugo", .5, s=(.6, 1.1)), S("juniper", .5, v=[0, 0, 1], s=(.6, 1.2))], under_=.7,
        scrub=[S("mugo", 1.0, s=(.5, 1.2), line=(-30, 200, 25), patch=.7), S("juniper", .8, v=[0, 0, 1], s=(.5, 1.3), patch=.5), S("spruce_young", .35, s=(.4, 1.1))], scrub_=.5,
        low=[S("heather", .7, look="heather_brown", s=(.6, 1.1), patch=.9), S("tall_dry", .6, s=(.5, .9))], low_=.35, dead=7, stones=1.2, rock=GREY,
        grass=[G("meadow", .40, 0x4f5a30, 0x8a7c50), G("moor", .52, 0x6a6640, 0x9a875a, .5, 24), F("yellow"), F("white", .42)], thick=(.80, .35), second=(.45, .1), flowers=.12),
    "pass": dict(
        woods=[S("spruce", 1.5, v=[1, .8, 1], s=(.75, 1.15), line=(-900, 5, 40)), S("spruce_tall", .8, s=(.8, 1.1), edge=-1, line=(-900, -30, 30)), S("larch", .35, s=(.7, 1.05), patch=.8),
               S("stone_pine", 1.2, s=(.6, 1.05), line=(-45, 200, 30)), S("snag", .05)],
        spacing=(5.6, 7.6, 10.5), open=[S("spruce", 1.0, v=[.6, 1, .2], s=(.55, 1.05)), S("stone_pine", .8, s=(.6, 1.05), line=(-45, 200, 30)), S("larch", .4, s=(.6, 1.05))], lone=2.0,
        bank=[S("birch", 1, s=(.6, .9)), S("spruce", 1, v=[0, 1, 0])],
        under=[S("spruce_young", 1.0, s=(.5, 1.2)), S("juniper", .4, v=[0, 0, 1], s=(.6, 1.1)), S("mugo", .3, s=(.6, 1.1))], under_=.7,
        scrub=[S("mugo", 1.0, s=(.5, 1.2), line=(-45, 200, 30), patch=.7), S("juniper", .8, v=[0, 0, 1], s=(.5, 1.3), patch=.5), S("spruce_young", .4, s=(.4, 1.1), line=(-900, -10, 30))], scrub_=.5,
        low=[S("heather", .7, look="heather_brown", s=(.6, 1.1), patch=.9), S("fern", .5, s=(.8, 1.2), edge=-.5, line=(-900, -40, 30)), S("tall_dry", .6, s=(.5, .9))], low_=.35, dead=9, stones=2.0, rock=GREY,
        grass=[G("meadow", .40, 0x4c5630, 0x82764e), G("moor", .50, 0x66623e, 0x93825a, .5, 24), F("yellow"), F("blue")], thick=(.68, .35), second=(.45, .1), flowers=.10),
    "highland": dict(
        woods=[S("scots_pine", 1.3, v=[.8, 1, .4], e=[.4, 1, .1], s=(.7, 1.0), patch=.7), S("spruce", 1.0, v=[1, .7, .8], s=(.75, 1.05), patch=1.0, edge=-.5), S("birch", .55, look="birch", s=(.65, .95), edge=1),
               S("scots_pine_low", .3, s=(.8, 1.15), edge=1), S("snag", .04)],
        spacing=(6.0, 8.0, 11.0), open=[S("scots_pine_low", 1.0, s=(.7, 1.15)), S("birch", .7, s=(.55, .9)), S("scots_pine", .5, v=[0, 1, 0], s=(.7, 1.0)), S("oak", .25, v=[1, 0], s=(.6, .85), look="beech_green", line=(-900, -60, 20))], lone=1.3,
        bank=[S("birch", 1, s=(.5, .9))],
        under=[S("spruce_young", .6, s=(.5, 1.2)), S("birch_young", .8, s=(.6, 1.2)), S("gorse", .5, s=(.6, 1.3), edge=1)], under_=.6,
        scrub=[S("gorse", 1.0, s=(.5, 1.4), patch=1.0, line=(-900, -35, 30)), S("juniper", .6, v=[0, 0, 1], s=(.5, 1.2), patch=.6), S("birch_young", .25, s=(.5, 1.1))], scrub_=.7,
        low=[S("heather", 1.2, s=(.7, 1.3), patch=1.0), S("bracken", .9, s=(.7, 1.15), patch=.9, line=(-900, -30, 30)), S("rushes", .5, s=(.7, 1.1), wet=1), S("tall_dry", .5, s=(.5, 1.0))], low_=.75, dead=5, stones=1.5, rock=DARK,
        grass=[G("moor", .46, 0x55602f, 0x8c7c4c, .45), G("heath", .46, 0x4c3a38, 0x4d3d33, .85, 15, .85, .4), F("yellow"), F("white", .40)], thick=(.92, .40), second=(.42, .15), flowers=.08),
    "arctic": dict(
        woods=[S("spruce_snow", 1.6, v=[1, 1, .7], s=(.6, 1.05), patch=.5), S("birch_bare", .9, s=(.6, 1.05), patch=.9, edge=1), S("spruce_snow_young", .35, s=(.7, 1.3)), S("snag", .05)],
        spacing=(6.0, 8.2, 11.5), open=[S("birch_bare", 1.0, v=[.6, 1], s=(.6, 1.0)), S("spruce_snow", 1.0, v=[.3, 1, .1], s=(.45, 1.0))], lone=3.0,
        bank=[S("birch_bare", 1, v=[.3, 1], s=(.6, .95))],
        under=[S("spruce_snow_young", 1.0, s=(.5, 1.25)), S("birch_bare", .4, v=[0, 1], s=(.3, .5))], under_=.55,
        scrub=[S("spruce_snow_young", 1.0, s=(.4, 1.1), patch=.6), S("drybush", .6, s=(.6, 1.2), look="bare")], scrub_=.28,
        low=[S("tall_dry", 1.0, s=(.5, .9), patch=.5)], low_=.18, dead=2, stones=.9, rock=GREY,
        grass=[G("moor", .55, 0x857857, 0x9d8d68, 1.0), G("marram", .45, 0x7f7250, 0x978661, 1.0)], thick=(.16, .10), second=(.4, .4), flowers=0),
    "frozen": dict(
        woods=[S("spruce_snow", 1.6, v=[1, 1, .8], s=(.65, 1.1), patch=.5), S("birch_bare", .6, s=(.7, 1.1), patch=.9, edge=1), S("scots_pine", .5, v=[1, .8, .5], s=(.7, 1.0), patch=.9), S("spruce_snow_young", .3, s=(.7, 1.3)), S("snag", .04)],
        spacing=(5.8, 7.8, 10.8), open=[S("spruce_snow", 1.0, v=[.6, 1, .2], s=(.5, 1.0)), S("birch_bare", .8, s=(.6, 1.05)), S("scots_pine_low", .4, s=(.8, 1.1))], lone=3.0,
        bank=[S("birch_bare", 1, v=[.6, 1], s=(.6, 1.0)), S("spruce_snow", .7, v=[0, 1, 0], s=(.5, .9))],
        under=[S("spruce_snow_young", 1.0, s=(.5, 1.25)), S("birch_bare", .4, v=[0, 1], s=(.3, .5))], under_=.6,
        scrub=[S("spruce_snow_young", 1.0, s=(.4, 1.1), patch=.6), S("drybush", .7, s=(.6, 1.2), look="bare")], scrub_=.3,
        low=[S("rushes", 1.0, s=(.8, 1.3), wet=1), S("tall_dry", .5, s=(.6, 1.0), patch=.5)], low_=.3, dead=3, stones=1.2, rock=GREY,
        grass=[G("moor", .55, 0x857857, 0x9d8d68, 1.0), G("rushes", .95, 0x9a8660, 0xab9468, 1.0)], thick=(.16, .10), second=(.3, .1), flowers=0),
    "autumn": dict(
        woods=[S("beech", 1.6, v=[1, .1, 1], e=[.35, 1, .05], s=(.75, 1.12), patch=.8), S("beech", .7, v=[1, .1, 1], e=[.35, 1, .05], s=(.75, 1.1), look="beech_green", patch=1.0),
               S("maple", .7, v=[1, .2], e=[.3, 1], s=(.75, 1.12), patch=.9, edge=.5), S("oak", .55, v=[.2, 1], e=[1, .4], s=(.7, 1.05), patch=.8), S("birch", .45, s=(.75, 1.05), edge=.8, patch=.8),
               S("spruce", .22, v=[1, .7, .6], s=(.8, 1.05), patch=1.0), S("beech_bare", .10, v=[1, .2], s=(.8, 1.0)), S("snag", .03)],
        spacing=(6.8, 8.8, 11.5), open=[S("oak", 1.0, v=[1, .1], s=(.75, 1.15)), S("beech", .5, v=[0, 1, 0], s=(.8, 1.1)), S("maple", .7, v=[.1, 1], s=(.75, 1.1)), S("birch", .5, s=(.7, 1.05))], lone=1.6,
        bank=[S("birch", 1, s=(.7, 1.0)), S("maple", .5, v=[0, 1], s=(.6, .9)), S("beech", .4, look="beech_green", v=[0, 1, 0], s=(.6, .8))],
        under=[S("beech_young", 1.3, s=(.5, 1.25)), S("beech_young", .6, s=(.5, 1.2), look="beech_green"), S("hazel", 1.0, s=(.6, 1.15), edge=1), S("maple_bush", .45, s=(.6, 1.3), edge=.5), S("spruce_young", .2, s=(.6, 1.1))], under_=1.0,
        scrub=[S("hazel", 1.0, s=(.5, 1.1), patch=.8), S("maple_bush", .25, s=(.6, 1.2), patch=.6), S("birch_young", .3, s=(.6, 1.1))], scrub_=.4,
        low=[S("bracken", 1.2, s=(.7, 1.2), patch=.8, edge=-.3), S("fern", .8, s=(.8, 1.3), patch=.6, edge=-.5, wet=.5), S("tall_dry", .4, s=(.6, 1.0), edge=1)], low_=.75, dead=14, stones=.8, rock=DARK,
        grass=[G("meadow", .42, 0x505c2e, 0x7f7748), G("tall", .66, 0x5a6236, 0x9a8857, .5, 20), F("white", .42), F("yellow")], thick=(.95, .26), second=(.42, .15), flowers=.12),
    "jungle": dict(leaf("dark", 0x27401f, 0x35502a, 0x4a5c2f), vary=.4, sway=.6, glow=.45, leaf=[.05, .12, .02]),
    "fern": dict(a=[.80, .95, .9], b=[1.1, 1.05, .8], sway=.8, glow=.5, leaf=[.12, .20, .04]),
    "bracken": dict(a=[.75, .85, .9], b=[1.05, 1.0, .9], sway=.8, glow=.4, leaf=[.35, .18, .06]),
    "bracken_green": dict(leaf("fern", 0x44572c, 0x56652f, 0x7a7436), sway=.8, glow=.4, leaf=[.12, .20, .04]),
    "heather": dict(a=[1.0, .95, 1.0], b=[1.05, 1.0, .85], sway=.5, glow=.2, leaf=[.30, .10, .22]),
    "heather_brown": dict(a=[.85, 1.05, .80], b=[1.15, 1.10, .80], sway=.5, glow=.15, leaf=[.25, .15, .10]),
    "marram": dict(a=[.95, 1.0, .85], b=[1.15, 1.05, .85], sway=1.2, glow=.4),
    "snag": dict(a=[1, 1, 1], b=[1, 1, 1], bark=[1.05, 1.05, 1.08], sway=.1, glow=0.),
}
SAME = {"spruce_tall": "spruce", "spruce_young": "spruce", "spruce_snow_young": "spruce_snow", "scots_pine_low": "scots_pine", "beech_young": "beech", "maple_bush": "maple",
        "birch_young": "birch", "beech_bare": "bare", "birch_bare": "bare", "jungle_giant": "jungle", "jungle_tree": "jungle", "jungle_bush": "jungle", "bamboo": "jungle",
        "banana": "jungle", "taro": "jungle", "tree_fern": "fern", "rushes": "marram", "tall_grass": "marram", "tall_dry": "marram", "tumbleweed": "drybush",
        "branch": "snag", "log": "snag", "stump": "snag"}

# rock: a layer of wild_rocks.py and its tones; cover: what lies on top of it, earth: at its foot (linear colours)
GREY = dict(layer=0, tile=2.4, tone_a=[.80, .82, .86], tone_b=[1.12, 1.08, 1.02], cover=[.075, .080, .040], covered=.30, earth=[.10, .085, .060])
DARK = dict(layer=3, tile=2.0, tone_a=[.75, .78, .75], tone_b=[1.10, 1.08, 1.0], cover=[.045, .065, .018], covered=.55, earth=[.055, .045, .028])
RED = dict(layer=1, tile=2.6, tone_a=[.88, .82, .78], tone_b=[1.15, 1.08, 1.0], cover=[.36, .20, .115], covered=.40, earth=[.33, .19, .11], strata=.12)
PALE = dict(layer=2, tile=2.6, tone_a=[.80, .72, .62], tone_b=[1.02, .92, .80], cover=[.50, .37, .23], covered=.55, earth=[.46, .34, .21], strata=.10)

FIRST, NEXT, REST = (10.5, 120.0), (120.0, 300.0), (300.0, 690.0)
DEAD = [S("log", 1.0, v=[1, .8]), S("stump", .8), S("branch", 1.2)]
# woods: the trees where cover.png has woods, spacing m in the three zones above; open: trees standing on their own or in groups, how many a hectare;
# bank: beside water; under: bushes and young trees in the woods and at their edge; scrub: bushes in the open; low: ferns, heath ...; dead: dead wood a hectare;
# stones: how rich the land is in rocks (1 = usual); grass: the kinds (the first grows everywhere, the second in its own places, the others flowers),
# thick: how thick it is in the open and in the woods, second: its share there, flowers: theirs
BIOMES = {
    "alpine": dict(
        woods=[S("larch", 1.5, v=[1, .8], s=(.75, 1.15), patch=.6), S("spruce", 1.3, v=[1, 1, .8], s=(.7, 1.12), patch=.6), S("stone_pine", .5, s=(.7, 1.1), line=(-15, 200, 25)),
               S("snag", .035)],
        spacing=(6.2, 8.2, 11.0), open=[S("larch", 1.0, s=(.7, 1.15)), S("spruce", .8, v=[1, .8, .3], s=(.6, 1.1)), S("stone_pine", .5, s=(.7, 1.1), line=(-15, 200, 25))], lone=2.2,
        bank=[S("birch", 1, s=(.6, .9)), S("spruce", .5, v=[0, 1, 0])],
        under=[S("spruce_young", 1.0, s=(.5, 1.2)), S("mugo", .5, s=(.6, 1.1)), S("juniper", .5, v=[0, 0, 1], s=(.6, 1.2))], under_=.7,
        scrub=[S("mugo", 1.0, s=(.5, 1.2), line=(-30, 200, 25), patch=.7), S("juniper", .8, v=[0, 0, 1], s=(.5, 1.3), patch=.5), S("spruce_young", .35, s=(.4, 1.1))], scrub_=.5,
        low=[S("heather", .7, look="heather_brown", s=(.6, 1.1), patch=.9), S("tall_dry", .6, s=(.5, .9))], low_=.35, dead=7, stones=1.2, rock=GREY,
        grass=[G("meadow", .40, 0x4f5a30, 0x8a7c50), G("moor", .52, 0x6a6640, 0x9a875a, .5, 24), F("yellow"), F("white", .42)], thick=(.80, .35), second=(.45, .1), flowers=.12),
    "pass": dict(
        woods=[S("spruce", 1.5, v=[1, .8, 1], s=(.75, 1.15), line=(-900, 5, 40)), S("spruce_tall", .8, s=(.8, 1.1), edge=-1, line=(-900, -30, 30)), S("larch", .35, s=(.7, 1.05), patch=.8),
               S("stone_pine", 1.2, s=(.6, 1.05), line=(-45, 200, 30)), S("snag", .05)],
        spacing=(5.6, 7.6, 10.5), open=[S("spruce", 1.0, v=[.6, 1, .2], s=(.55, 1.05)), S("stone_pine", .8, s=(.6, 1.05), line=(-45, 200, 30)), S("larch", .4, s=(.6, 1.05))], lone=2.0,
        bank=[S("birch", 1, s=(.6, .9)), S("spruce", 1, v=[0, 1, 0])],
        under=[S("spruce_young", 1.0, s=(.5, 1.2)), S("juniper", .4, v=[0, 0, 1], s=(.6, 1.1)), S("mugo", .3, s=(.6, 1.1))], under_=.7,
        scrub=[S("mugo", 1.0, s=(.5, 1.2), line=(-45, 200, 30), patch=.7), S("juniper", .8, v=[0, 0, 1], s=(.5, 1.3), patch=.5), S("spruce_young", .4, s=(.4, 1.1), line=(-900, -10, 30))], scrub_=.5,
        low=[S("heather", .7, look="heather_brown", s=(.6, 1.1), patch=.9), S("fern", .5, s=(.8, 1.2), edge=-.5, line=(-900, -40, 30)), S("tall_dry", .6, s=(.5, .9))], low_=.35, dead=9, stones=2.0, rock=GREY,
        grass=[G("meadow", .40, 0x4c5630, 0x82764e), G("moor", .50, 0x66623e, 0x93825a, .5, 24), F("yellow"), F("blue")], thick=(.68, .35), second=(.45, .1), flowers=.10),
    "highland": dict(
        woods=[S("scots_pine", 1.3, v=[.8, 1, .4], e=[.4, 1, .1], s=(.7, 1.0), patch=.7), S("spruce", 1.0, v=[1, .7, .8], s=(.75, 1.05), patch=1.0, edge=-.5), S("birch", .55, look="birch", s=(.65, .95), edge=1),
               S("scots_pine_low", .3, s=(.8, 1.15), edge=1), S("snag", .04)],
        spacing=(6.0, 8.0, 11.0), open=[S("scots_pine_low", 1.0, s=(.7, 1.15)), S("birch", .7, s=(.55, .9)), S("scots_pine", .5, v=[0, 1, 0], s=(.7, 1.0)), S("oak", .25, v=[1, 0], s=(.6, .85), look="beech_green", line=(-900, -60, 20))], lone=1.3,
        bank=[S("birch", 1, s=(.5, .9))],
        under=[S("spruce_young", .6, s=(.5, 1.2)), S("birch_young", .8, s=(.6, 1.2)), S("gorse", .5, s=(.6, 1.3), edge=1)], under_=.6,
        scrub=[S("gorse", 1.0, s=(.5, 1.4), patch=1.0, line=(-900, -35, 30)), S("juniper", .6, v=[0, 0, 1], s=(.5, 1.2), patch=.6), S("birch_young", .25, s=(.5, 1.1))], scrub_=.7,
        low=[S("heather", 1.2, s=(.7, 1.3), patch=1.0), S("bracken", .9, s=(.7, 1.15), patch=.9, line=(-900, -30, 30)), S("rushes", .5, s=(.7, 1.1), wet=1), S("tall_dry", .5, s=(.5, 1.0))], low_=.75, dead=5, stones=1.5, rock=DARK,
        grass=[G("moor", .46, 0x55602f, 0x8c7c4c, .45), G("heath", .46, 0x4c3a38, 0x4d3d33, .85, 15, .85, .4), F("yellow"), F("white", .40)], thick=(.92, .40), second=(.42, .15), flowers=.08),
    "arctic": dict(
        woods=[S("spruce_snow", 1.6, v=[1, 1, .7], s=(.6, 1.05), patch=.5), S("birch_bare", .9, s=(.6, 1.05), patch=.9, edge=1), S("spruce_snow_young", .35, s=(.7, 1.3)), S("snag", .05)],
        spacing=(6.0, 8.2, 11.5), open=[S("birch_bare", 1.0, v=[.6, 1], s=(.6, 1.0)), S("spruce_snow", 1.0, v=[.3, 1, .1], s=(.45, 1.0))], lone=3.0,
        bank=[S("birch_bare", 1, v=[.3, 1], s=(.6, .95))],
        under=[S("spruce_snow_young", 1.0, s=(.5, 1.25)), S("birch_bare", .4, v=[0, 1], s=(.3, .5))], under_=.55,
        scrub=[S("spruce_snow_young", 1.0, s=(.4, 1.1), patch=.6), S("drybush", .6, s=(.6, 1.2), look="bare")], scrub_=.28,
        low=[S("tall_dry", 1.0, s=(.5, .9), patch=.5)], low_=.18, dead=2, stones=.9, rock=GREY,
        grass=[G("moor", .55, 0x857857, 0x9d8d68, 1.0), G("marram", .45, 0x7f7250, 0x978661, 1.0)], thick=(.16, .10), second=(.4, .4), flowers=0),
    "frozen": dict(
        woods=[S("spruce_snow", 1.6, v=[1, 1, .8], s=(.65, 1.1), patch=.5), S("birch_bare", .6, s=(.7, 1.1), patch=.9, edge=1), S("scots_pine", .5, v=[1, .8, .5], s=(.7, 1.0), patch=.9), S("spruce_snow_young", .3, s=(.7, 1.3)), S("snag", .04)],
        spacing=(5.8, 7.8, 10.8), open=[S("spruce_snow", 1.0, v=[.6, 1, .2], s=(.5, 1.0)), S("birch_bare", .8, s=(.6, 1.05)), S("scots_pine_low", .4, s=(.8, 1.1))], lone=3.0,
        bank=[S("birch_bare", 1, v=[.6, 1], s=(.6, 1.0)), S("spruce_snow", .7, v=[0, 1, 0], s=(.5, .9))],
        under=[S("spruce_snow_young", 1.0, s=(.5, 1.25)), S("birch_bare", .4, v=[0, 1], s=(.3, .5))], under_=.6,
        scrub=[S("spruce_snow_young", 1.0, s=(.4, 1.1), patch=.6), S("drybush", .7, s=(.6, 1.2), look="bare")], scrub_=.3,
        low=[S("rushes", 1.0, s=(.8, 1.3), wet=1), S("tall_dry", .5, s=(.6, 1.0), patch=.5)], low_=.3, dead=3, stones=1.2, rock=GREY,
        grass=[G("moor", .55, 0x857857, 0x9d8d68, 1.0), G("rushes", .95, 0x9a8660, 0xab9468, 1.0)], thick=(.16, .10), second=(.3, .1), flowers=0),
    "autumn": dict(
        woods=[S("beech", 1.6, v=[1, .1, 1], e=[.35, 1, .05], s=(.75, 1.12), patch=.8), S("beech", .7, v=[1, .1, 1], e=[.35, 1, .05], s=(.75, 1.1), look="beech_green", patch=1.0),
               S("maple", .7, v=[1, .2], e=[.3, 1], s=(.75, 1.12), patch=.9, edge=.5), S("oak", .55, v=[.2, 1], e=[1, .4], s=(.7, 1.05), patch=.8), S("birch", .45, s=(.75, 1.05), edge=.8, patch=.8),
               S("spruce", .22, v=[1, .7, .6], s=(.8, 1.05), patch=1.0), S("beech_bare", .10, v=[1, .2], s=(.8, 1.0)), S("snag", .03)],
        spacing=(6.8, 8.8, 11.5), open=[S("oak", 1.0, v=[1, .1], s=(.75, 1.15)), S("beech", .5, v=[0, 1, 0], s=(.8, 1.1)), S("maple", .7, v=[.1, 1], s=(.75, 1.1)), S("birch", .5, s=(.7, 1.05))], lone=1.6,
        bank=[S("birch", 1, s=(.7, 1.0)), S("maple", .5, v=[0, 1], s=(.6, .9)), S("beech", .4, look="beech_green", v=[0, 1, 0], s=(.6, .8))],
        under=[S("beech_young", 1.3, s=(.5, 1.25)), S("beech_young", .6, s=(.5, 1.2), look="beech_green"), S("hazel", 1.0, s=(.6, 1.15), edge=1), S("maple_bush", .45, s=(.6, 1.3), edge=.5), S("spruce_young", .2, s=(.6, 1.1))], under_=1.0,
        scrub=[S("hazel", 1.0, s=(.5, 1.1), patch=.8), S("maple_bush", .25, s=(.6, 1.2), patch=.6), S("birch_young", .3, s=(.6, 1.1))], scrub_=.4,
        low=[S("bracken", 1.2, s=(.7, 1.2), patch=.8, edge=-.3), S("fern", .8, s=(.8, 1.3), patch=.6, edge=-.5, wet=.5), S("tall_dry", .4, s=(.6, 1.0), edge=1)], low_=.75, dead=14, stones=.8, rock=DARK,
        grass=[G("meadow", .42, 0x505c2e, 0x7f7748), G("tall", .66, 0x5a6236, 0x9a8857, .5, 20), F("white", .42), F("yellow")], thick=(.95, .26), second=(.42, .15), flowers=.12),
    "pinewood": dict(
        woods=[S("scots_pine", 2.2, v=[1, .35, .9], e=[.6, 1, .2], s=(.82, 1.12)), S("birch", .30, look="birch_green", s=(.75, 1.05), edge=1, patch=.8), S("spruce", .25, s=(.55, .95), patch=1.0),
               S("scots_pine_low", .12, s=(.8, 1.2), edge=1), S("snag", .05)],
        spacing=(5.6, 7.6, 10.5), open=[S("scots_pine_low", 1.0, s=(.8, 1.25)), S("birch", .7, look="birch_green", s=(.7, 1.0)), S("scots_pine", .6, v=[0, 1, 0], s=(.75, 1.05))], lone=2.0,
        bank=[S("birch", 1, look="birch_green", s=(.6, 1.0)), S("scots_pine_low", .5, s=(.7, 1.0))],
        under=[S("spruce_young", 1.0, s=(.4, 1.2), patch=.5), S("birch_young", .6, look="birch_green", s=(.6, 1.2), edge=.8), S("juniper", .4, v=[.5, 0, 1], s=(.45, .9)), S("scots_pine_low", .10, s=(.4, .6), edge=1)], under_=.6,
        scrub=[S("juniper", .7, v=[.3, 0, 1], s=(.45, 1.0), patch=.5), S("birch_young", .6, look="birch_green", s=(.5, 1.2), patch=.6), S("spruce_young", .5, s=(.35, 1.0))], scrub_=.4,
        low=[S("fern", 1.0, s=(.8, 1.4), patch=.9, edge=-.3), S("bracken", .8, look="bracken_green", s=(.7, 1.1), patch=.9), S("heather", .35, look="heather_brown", s=(.5, 1.0), patch=1.0), S("tall_dry", .4, s=(.5, .9), edge=.6)], low_=.6, dead=16,
        stones=.7, rock=GREY,
        grass=[G("meadow", .40, 0x525c32, 0x8c8056), G("berry", .30, 0x37482a, 0x4c5630, .9, 11, .55, .3), F("white", .42), F("yellow"), G("tall", .62, 0x5a6238, 0x9c8c60, .5, 26)], thick=(.80, .50), second=(.10, .75), flowers=.13),
    "jungle": dict(
        woods=[S("jungle_giant", .28, s=(.8, 1.12)), S("jungle_tree", 1.5, v=[1, .3], e=[.6, 1], s=(.75, 1.35)), S("tree_fern", .45, s=(.8, 1.25), edge=-.3, wet=.3), S("bamboo", .50, s=(.8, 1.3), patch=1.0, edge=.4), S("date_palm", .16, v=[.3, 1, 0], s=(.8, 1.15))],
        spacing=(5.4, 7.6, 11.0), open=[S("jungle_tree", 1.0, v=[.6, 1], s=(.7, 1.2)), S("date_palm", .8, v=[.5, 1, .3], s=(.8, 1.15)), S("jungle_giant", .12, s=(.7, 1.0)), S("bamboo", .5, s=(.7, 1.1))], lone=3.5,
        bank=[S("bamboo", 1, s=(.8, 1.2)), S("tree_fern", .6), S("jungle_tree", .6, s=(.7, 1.0))],
        under=[S("jungle_bush", 1.2, s=(.6, 1.35)), S("banana", .9, s=(.7, 1.2), patch=.7, edge=.6), S("tree_fern", .4, v=[0, 1], s=(.7, 1.1))], under_=1.6,
        scrub=[S("jungle_bush", 1.0, s=(.5, 1.2), patch=.6), S("banana", .8, s=(.7, 1.15), patch=.8)], scrub_=.9,
        low=[S("taro", 1.0, s=(.7, 1.3), patch=.6), S("fern", 1.2, s=(.9, 1.6), patch=.3), S("tall_grass", .5, s=(.8, 1.4), edge=1)], low_=1.7, dead=8, stones=1.0, rock=DARK,
        grass=[G("tall", .72, 0x3c5428, 0x566638, .55), G("meadow", .55, 0x48602a, 0x5f6f3a, .5, 18), F("white", .42), F("berry", .55)], thick=(1.0, .60), second=(.30, .30), flowers=.10),
    "desert": dict(
        woods=[S("acacia", 1.0, s=(.55, 1.0)), S("saguaro", .8, s=(.7, 1.15))], spacing=(9, 13, 18),
        open=[S("saguaro", 1.4, v=[1, 1.2, .5], s=(.5, 1.2), patch=.8), S("acacia", .6, s=(.45, 1.0), patch=.5), S("joshua", .35, s=(.7, 1.5), patch=.9)], lone=4.5,
        bank=[S("tamarisk", 1, s=(.6, 1.2)), S("acacia", 1, s=(.6, 1.1))],
        under=[S("sage", 1, s=(.6, 1.4)), S("drybush", 1, s=(.6, 1.4))], under_=.5,
        scrub=[S("sage", 1.0, s=(.45, 1.5), patch=.6), S("sage", .5, s=(.4, 1.1), look="sage_gold", patch=.8), S("drybush", .8, s=(.45, 1.5), patch=.5), S("juniper", .10, v=[0, 0, 1], s=(.5, 1.0)), S("tamarisk", .05, s=(.4, .8))], scrub_=.80,
        low=[S("marram", .9, s=(.45, 1.1), patch=.6), S("tumbleweed", .2, s=(.7, 1.3)), S("sage", .6, v=[0, 1], s=(.35, .8), look="sage_gold"), S("drybush", .4, v=[0, 1], s=(.4, .8))], low_=.50, dead=1.0, stones=1.7, rock=RED,
        grass=[G("marram", .36, 0x8a7650, 0xa89068, .75, 16, .70), G("moor", .46, 0x8c7850, 0xab946a, .75, 20)], thick=(.20, .22), second=(.4, .4), flowers=0),
    "canyon": dict(
        woods=[S("juniper", 1.0, v=[1, .8, 0], s=(.6, 1.2)), S("snag", .06, v=[0, 1], s=(.5, .9))], spacing=(9, 13, 18),
        open=[S("juniper", 1.4, v=[1, .8, .2], s=(.5, 1.2), patch=.6), S("joshua", .30, s=(.7, 1.5), patch=1.0), S("snag", .10, v=[0, 1], s=(.45, .8))], lone=6.5,
        bank=[S("tamarisk", 1, s=(.6, 1.2)), S("juniper", .6, v=[1, 1, 0], s=(.6, 1.0))],
        under=[S("sage", 1, s=(.6, 1.4)), S("drybush", 1, s=(.6, 1.3)), S("juniper", .5, v=[0, 0, 1], s=(.6, 1.1))], under_=.6,
        scrub=[S("sage", 1.0, s=(.45, 1.5), patch=.6), S("sage", .5, s=(.4, 1.1), look="sage_gold", patch=.8), S("drybush", .8, s=(.45, 1.5), patch=.5), S("juniper", .35, v=[0, 0, 1], s=(.5, 1.1))], scrub_=.80,
        low=[S("marram", .9, s=(.45, 1.1), patch=.6), S("tumbleweed", .2, s=(.7, 1.3)), S("sage", .6, v=[0, 1], s=(.35, .8), look="sage_gold"), S("drybush", .4, v=[0, 1], s=(.4, .8))], low_=.50, dead=2.0, stones=2.0, rock=RED,
        grass=[G("marram", .36, 0x857252, 0xa18b66, .75, 16, .70), G("moor", .46, 0x887450, 0xa38d66, .75, 20)], thick=(.22, .24), second=(.4, .4), flowers=0),
    # (dunes: things grow in the hollows only; palms in the oasis only)
    "dunes": dict(
        woods=[], spacing=(9, 13, 18), open=[S("tamarisk", 1.0, s=(.5, 1.1)), S("acacia", .25, v=[0, 1], s=(.5, .9))], lone=.35, hollow=1,
        bank=[], under=[], under_=0, scrub=[S("tamarisk", .4, s=(.3, .7), patch=.8), S("drybush", 1.0, s=(.5, 1.2), patch=.8)], scrub_=.13,
        low=[S("marram", 1.6, s=(.6, 1.3), patch=1.0), S("tumbleweed", .10, s=(.7, 1.3))], low_=.42, dead=.2, stones=.30, rock=PALE,
        grass=[G("marram", .56, 0x7d7a4a, 0xa89064, .85, 16, .85, 1.3), G("tall", .80, 0x54643a, 0x7f7c48, .9, 12)], thick=(.16, .16), second=(0, 0), flowers=0,
        groves=[dict(spot="mark:oasis", r=(20, 58), spacing=5.5, of=[S("date_palm", 1.0, v=[1, 1, .25], s=(.75, 1.15)), S("tamarisk", .15, s=(.7, 1.1))], lush=.9)]),
}
# in and round every village and farm: old trees between the houses
GARDENS = {"alpine": [S("maple", 1, v=[0, 1], look="oak", s=(.6, .9)), S("birch", .6, s=(.6, .9)), S("spruce", .4, s=(.6, .9))],
           "pass": [S("maple", 1, v=[0, 1], look="beech_green", s=(.6, .9)), S("birch", .6, s=(.6, .9)), S("spruce", .6, s=(.6, .9))],
           "highland": [S("oak", 1, look="beech_green", s=(.55, .85)), S("birch", 1, s=(.6, .9)), S("scots_pine_low", .5)],
           "autumn": [S("oak", 1, v=[1, 0], s=(.7, 1.0)), S("maple", 1, v=[0, 1], s=(.7, 1.0)), S("birch", .5, s=(.7, 1.0))],
           "pinewood": [S("birch", 1, look="birch_green", s=(.7, 1.0)), S("scots_pine_low", .6), S("scots_pine", .5, s=(.7, .95))],
           "arctic": [S("birch_bare", 1, s=(.6, 1.0)), S("spruce_snow", .8, v=[.3, 1, 0], s=(.5, .9))],
           "frozen": [S("birch_bare", 1, s=(.6, 1.0)), S("spruce_snow", .8, v=[.3, 1, 0], s=(.5, .9))],
           "jungle": [S("date_palm", 1, v=[1, 1, .2], s=(.8, 1.1)), S("banana", 1.2, s=(.8, 1.2)), S("bamboo", .5)],
           "desert": [S("acacia", 1, s=(.6, 1.0)), S("saguaro", .4, s=(.6, 1.0))], "canyon": [S("juniper", 1, v=[1, 1, 0], s=(.7, 1.1)), S("acacia", .5, s=(.6, 1.0))]}


class Scene:
    """Everything the rules look at: the ground, the road, the cover, and what stands there already."""

    def __init__(s, tid):
        s.tid = tid
        s.g = g = lib.Ground.load(tid)
        s.road = road = lib.Road(tid)
        s.info = lib.read(lib.site(tid, "site.json"))
        s.biome = s.info["biome"] if s.info["biome"] in BIOMES else "alpine"
        s.b = BIOMES[s.biome]
        s.sd = lib.seed(tid, "plants")
        s.rng = np.random.default_rng(s.sd)
        c = np.asarray(Image.open(lib.site(tid, "cover.png")).convert("RGBA"), dtype=np.float32) / 255.0
        s.woods, s.rock, s.water = c[..., 0], c[..., 1], c[..., 2]
        s.y0 = float(road.py.min())
        x, z = g.mesh()
        s.d = road.near(x, z)["d"]
        s.steep = ndimage.gaussian_filter(g.steep(), .6)
        # woods as they would be without the strip kept free along the road, for what grows at the edge
        wide = ndimage.grey_dilation(np.where(s.d > 14, s.woods, 0), size=9)
        s.wild = ndimage.gaussian_filter(np.where(s.d < 24, np.maximum(wide, s.woods), s.woods), 1.5)
        gz, gx = np.gradient(s.woods)
        s.rim = np.clip(ndimage.gaussian_filter(np.hypot(gx, gz), 1.5) * 9, 0, 1)
        # the foot of slopes: ground that levels out below something steep; hollows
        lap = ndimage.gaussian_filter(g.h, 5) - ndimage.gaussian_filter(g.h, 1.5)
        s.foot = smoothstep(.10, .9, lap) * smoothstep(.25, .8, ndimage.maximum_filter(s.steep, size=11))
        s.hollow = smoothstep(.2, 1.4, ndimage.gaussian_filter(g.h, 9) - ndimage.gaussian_filter(g.h, 1.5))
        s.noise = {}
        s.line = snow_line(s)
        s.spots = lib.read(lib.site(tid, "spots.json"))
        p = lib.read(lib.work(tid, "places.json"), dict(round=[], box=[]))
        s.stands = [(q[0], q[1], q[2]) for q in p["round"]] + [(q[0], q[1], float(np.hypot(q[2], q[3]))) for q in p["box"]]
        s.boxes = p["box"]
        s.out = {k: [] for k in CLASSES}   # class: [(model, x, z, y, scale, turn, tint, hue, gx, gz), ...arrays]
        s.models, s.of = [], {}
        s.solid = []
        s.trunks = [np.zeros((0, 3))]      # x, z, radius of what stands so far

    def at(s, a, x, z):
        return s.g.height(x, z, a)

    def patch(s, name, wave):
        if name not in s.noise:
            s.noise[name] = fbm(s.g, wave, 3, .5, lib.seed(s.tid, "patch" + name))
        return s.noise[name]

    def model(s, id, v, look):
        k = (id, v, look)
        if k not in s.of:
            s.of[k] = len(s.models)
            s.models.append([id, v, look])
        return s.of[k]


def snow_line(s):
    """[m, band m, how much]: from here up everything is white. Where the road turns to snow, unless site.json says so."""
    if s.biome in ("arctic", "frozen"):
        return [-1000.0, 1.0, .9 if s.biome == "arctic" else .8]
    if "snow" in s.info:
        return [float(s.info["snow"]), 24.0, 1.0]
    r = s.road
    white = r.surface == "snow"
    if s.biome not in ("alpine", "pass", "highland") or not white.any():
        return [1e6, 20.0, 0.0]
    turn = np.nonzero(white != np.roll(white, 1))[0]
    return [round(float(np.median(r.py[turn])), 1), 22.0, 1.0]


def free(s, x, z, r, room=3.0):
    """away from buildings and from the places where people stand"""
    ok = np.ones(x.size, bool)
    for a, b, q in s.stands:
        ok &= np.hypot(x - a, z - b) > q + r + room
    for p in s.spots:
        if p["kind"] in ("start", "finish", "lookout") or p["kind"].startswith("mark"):
            ok &= np.hypot(x - p["x"], z - p["z"]) > p["r"] * .92 + r
        if p["kind"] == "lookout":   # (they look at the road)
            i = int(np.argmin(np.hypot(s.road.px - p["x"], s.road.pz - p["z"])))
            ok &= np.hypot(x - (p["x"] + s.road.px[i]) / 2, z - (p["z"] + s.road.pz[i]) / 2) > p["r"] * 1.1
    return ok


def prune(x, z, r, first):
    """leaves out what comes nearer to another than both radii; `first` (small = wins)"""
    if x.size < 2:
        return np.ones(x.size, bool)
    keep = np.ones(x.size, bool)
    P = np.stack([x, z], 1)
    pairs = cKDTree(P).query_pairs(2 * float(r.max()), output_type="ndarray")
    if not len(pairs):
        return keep
    q = np.hypot(*(P[pairs[:, 0]] - P[pairs[:, 1]]).T) < r[pairs[:, 0]] + r[pairs[:, 1]]
    pairs = pairs[q]
    a, b = first[pairs[:, 0]], first[pairs[:, 1]]
    win, lose = np.where(a <= b, pairs[:, 0], pairs[:, 1]), np.where(a <= b, pairs[:, 1], pairs[:, 0])
    for i in np.argsort(np.minimum(a, b), kind="stable"):
        if keep[win[i]]:
            keep[lose[i]] = False
    return keep


def apart(s, x, z, r):
    """away from the trunks and rocks that stand there already"""
    t = np.concatenate(s.trunks)
    if not len(t) or not x.size:
        return np.ones(x.size, bool)
    d, i = cKDTree(t[:, :2]).query(np.stack([x, z], 1), k=min(4, len(t)))
    d, i = (d[:, None], i[:, None]) if d.ndim == 1 else (d, i)
    return (d > t[i, 2] + r[:, None]).all(1)


def edge_of(s, x, z):
    """0 deep in the wood .. 1 at its edge, by the road, or in the open"""
    return np.clip(np.maximum.reduce([s.at(s.rim, x, z), smoothstep(30, 15, s.at(s.d, x, z)), smoothstep(.5, .15, s.at(s.wild, x, z))]), 0, 1)


def choose(s, x, z, of):
    """which species (index in `of`) stands at each point, by weight and taste"""
    y = s.at(s.g.h, x, z)
    rim = s.at(s.rim, x, z)
    d = s.at(s.d, x, z)
    edge = np.clip(np.maximum(rim, smoothstep(26, 12, d)), 0, 1)
    wet = smoothstep(.12, .45, s.at(s.water, x, z))
    W = np.zeros((len(of), x.size))
    for k, p in enumerate(of):
        w = np.full(x.size, float(p["w"]))
        if "patch" in p:
            n = s.at(s.patch(p["id"] + p.get("look", ""), p.get("wave", 90)), x, z)
            w *= (1 - p["patch"]) + p["patch"] * 3.2 * smoothstep(-.1, .55, n) + .02
        if "edge" in p:
            w *= np.clip(1 + p["edge"] * (edge * 2.2 - .9), .05, 4)
        if "wet" in p:
            w *= .08 + 3 * wet * p["wet"] if p["wet"] > .6 else 1 + 2 * wet * p["wet"]
        for key, base in (("up", s.y0), ("line", s.line[0])):
            if key in p and base < 1e5:
                lo, hi, band = p[key]
                w *= smoothstep(lo - band / 2, lo + band / 2, y - base) * smoothstep(hi + band / 2, hi - band / 2, y - base)
        W[k] = w
    c = np.cumsum(W, 0)
    r = s.rng.random(x.size) * np.maximum(c[-1], 1e-9)
    return np.where(c[-1] > 1e-6, (r[None] > c).sum(0), -1)


def add(s, x, z, of, k=None, scale=1.0, solid=True, tilt=None, sink=0.0, room=None, gap=1.0, first=None):
    """Puts plants there: of = the list of species, k = which one at each point (chosen here if not given)."""
    if not x.size or not of:
        return 0
    k = choose(s, x, z, of) if k is None else k
    rng = s.rng
    n = x.size
    u = rng.random(n)
    size = np.ones(n)
    model, cls, height, girth, rad = np.zeros(n, int), np.zeros(n, int), np.zeros(n), np.zeros(n), np.zeros(n)
    for j, p in enumerate(of):
        q = np.nonzero(k == j)[0]
        if not q.size:
            continue
        kit = KIT[p["id"]]
        vw = np.array((list(p.get("v", [])) or [1.0] * len(kit)) + [0.0] * 9, float)[:len(kit)]
        v = rng.choice(len(kit), q.size, p=vw / vw.sum())
        if "e" in p:
            ew = np.array(list(p["e"]) + [0.0] * 9, float)[:len(kit)]
            v = np.where(rng.random(q.size) < edge_of(s, x[q], z[q]), rng.choice(len(kit), q.size, p=ew / ew.sum()), v)
        lo, hi = p.get("s", (.8, 1.15))
        size[q] = lo + (hi - lo) * u[q] ** (1.8 if p["id"] in BUSH or p["id"] in LOW else 1.1)   # (more small ones than big ones)
        look = p.get("look") or SAME.get(p["id"], p["id"])
        for a in range(len(kit)):
            t = q[v == a]
            if t.size:
                model[t] = s.model(p["id"], a, "jungle_light" if look == "jungle" and kit[a].get("leaf") == "leafy" else look)
                height[t] = kit[a]["h"]
                rad[t] = kit[a]["r"]
                girth[t] = kit[0].get("girth", 0) * (kit[a]["h"] / max(kit[0]["h"], .1)) ** .7
        cls[q] = CLASSES.index("low" if p["id"] in LOW else "bush" if p["id"] in BUSH else "tree")
    size = np.clip(size * scale, .06, 2.5)
    H, R = height * size, rad * size
    d = s.at(s.d, x, z)
    hard = H > 3.0
    # nothing solid near the road; what hangs over it keeps clear of the cars, too
    ok = (k >= 0) & np.where(hard, d > lib.CLEAR + .6 + girth * size * 1.4, d > 1.6 + R * .75)
    ok &= free(s, x, z, np.where(hard, np.minimum(R * .5, 2.5), R * .8), 2.0 if room is None else room)
    ok &= s.at(s.water, x, z) < .66
    # room between the crowns, and for a car between the trunks where it can get
    need = np.where(hard, np.maximum(R * .52, np.where(d < 75, 2.75, 2.2)), R * .55) * gap
    if hard.any():
        ok &= apart(s, x, z, np.where(hard, np.where(d < 75, 4.2, 2.5), .5 + R * .3))
    else:
        ok &= apart(s, x, z, .35 + R * .35)
    i = np.nonzero(ok)[0]
    i = i[prune(x[i], z[i], need[i], rng.random(i.size) - (H[i] > 24) if first is None else first[i])]
    if not i.size:
        return 0
    x, z, size, model, cls, H, R, girth, hard, d = [a[i] for a in (x, z, size, model, cls, H, R, girth, hard, d)]
    gx, gz = slope(s, x, z)
    st = np.hypot(gx, gz)
    y = s.at(s.g.h, x, z) - .03 - sink * size - np.where(cls == 0, girth * size * st * 1.3 + .02, 0)
    if tilt is None:
        tilt = np.where(cls == 0, 0, np.where(H > 1.2, .45, 1.0))
    # small ones stand square to the slope, big ones upright; none quite straight
    m = np.where(cls == 0, .012, .03)
    lx, lz = gx * tilt + rng.normal(0, 1, i.size) * m, gz * tilt + rng.normal(0, 1, i.size) * m
    blot = s.at(s.patch("tint", 110), x, z)
    tint = np.clip(.5 + .22 * blot + rng.normal(0, .17, i.size), 0, 1)
    hue = np.clip(.45 + .45 * s.at(s.patch("hue", 170), x, z) + rng.normal(0, .24, i.size), 0, 1)
    put(s, cls, model, x, z, y, size, rng.random(i.size), tint, hue, lx, lz)
    s.trunks.append(np.stack([x, z, np.where(hard, girth * size, R * .3)], 1)[hard | (cls == 1)])
    if solid:
        for a in np.nonzero(hard & (d < REACH))[0]:
            s.solid.append([round(float(x[a]), 2), round(float(z[a]), 2), round(max(.10, float(girth[a] * size[a]) * 1.12), 2), round(float(min(H[a], 30)), 1), "tree"])
    return i.size


def put(s, cls, model, x, z, y, size, turn, tint, hue, gx, gz):
    for c in np.unique(cls):
        q = cls == c
        s.out[CLASSES[c]].append(np.stack([a[q].astype(float) for a in (model, x, z, y, size, turn, tint, hue, gx, gz)], 1))


def slope(s, x, z, e=1.5):
    h = s.g.h
    return (s.at(h, x + e, z) - s.at(h, x - e, z)) / (2 * e), (s.at(h, x, z + e) - s.at(h, x, z - e)) / (2 * e)


def field(s, spacing, lo, hi, density, soft=0.0):
    """points about `spacing` m apart, lo .. hi m from the road, kept with the chance density(x, z)"""
    g = s.g
    x, z = lib.scatter(s.rng, g.x0 + 12, g.z0 + 12, g.x0 + (g.nx - 1) * g.step - 12, g.z0 + (g.nz - 1) * g.step - 12, spacing)
    d = s.at(s.d, x, z) + (s.rng.random(x.size) - .5) * soft
    q = (d > lo) & (d <= hi)
    x, z = x[q], z[q]
    q = s.rng.random(x.size) < density(x, z)
    return x[q], z[q]


def hollow(s, x, z):
    """among dunes things only grow where the sand rests and water is near: in the hollows, never on a crest"""
    return 2.2 * smoothstep(.35, .8, s.at(s.hollow, x, z)) if s.b.get("hollow") else 1.0


# ---- the steps ----------------------------------------------------------------------
def forest(s):
    b = s.b
    soil = lambda x, z: 1 - smoothstep(.75, 1.05, s.at(s.steep, x, z))   # noqa: E731
    full = lambda x, z: smoothstep(.18, .62, s.at(np.maximum(s.woods, np.where(s.d < 17, s.wild * smoothstep(9.5, 11, s.d), 0)), x, z)) * soil(x, z)   # noqa: E731
    n = 0
    # old trees on their own and small groups in the open
    many = b["lone"] / 10000
    groups = fbm(s.g, 130, 3, .55, s.sd + 5)
    for lo, hi, k in ((11, 160, 1.0), (160, 690, .6)):
        sp = 9.0
        den = lambda x, z: many * k * sp * sp * (.25 + 3.4 * smoothstep(.15, .7, s.at(groups, x, z))) * (1 - full(x, z)) * soil(x, z) * hollow(s, x, z)   # noqa: B023, E731
        x, z = field(s, sp, lo, hi, den)
        n += add(s, x, z, b["open"], gap=1.1)
    # beside water
    if b["bank"]:
        den = lambda x, z: .55 * smoothstep(.10, .3, s.at(s.water, x, z)) * smoothstep(.62, .5, s.at(s.water, x, z)) * soil(x, z) * smoothstep(-.35, .3, s.at(groups, x, z))   # noqa: E731
        x, z = field(s, 7.0, 11, 420, den)
        n += add(s, x, z, b["bank"])
    # the woods
    for zone, (lo, hi) in enumerate((FIRST, NEXT, REST)):
        if b["woods"]:
            x, z = field(s, b["spacing"][zone], lo, hi, full, 30.0)
            n += add(s, x, z, b["woods"], scale=(1.0, 1.05, 1.18)[zone], gap=(1.0, .95, .8)[zone])
    # gardens
    for p in s.spots:
        if p["kind"] in ("village", "farm") and s.biome in GARDENS:
            r = p["r"] * 1.15
            m = int((26 if p["kind"] == "village" else 9))
            a, q = s.rng.random(m * 3) * 6.283, r * np.sqrt(s.rng.uniform(.06 if p["kind"] == "village" else .4, 1.0, m * 3))
            n += add(s, p["x"] + np.cos(a) * q, p["z"] + np.sin(a) * q, GARDENS[s.biome], gap=2.2, room=3.5)
    for v in b.get("groves", []):
        for p in s.spots:
            if p["kind"] == v["spot"]:
                x, z = lib.scatter(s.rng, p["x"] - v["r"][1], p["z"] - v["r"][1], p["x"] + v["r"][1], p["z"] + v["r"][1], v["spacing"])
                q = np.hypot(x - p["x"], z - p["z"])
                keep = (q > v["r"][0]) & (q < v["r"][1]) & (s.rng.random(x.size) < .9 - .6 * smoothstep(v["r"][1] * .6, v["r"][1], q))
                spots, s.spots = s.spots, [o for o in s.spots if o is not p]   # (palms stand in the oasis itself)
                n += add(s, x[keep], z[keep], v["of"], gap=.75, room=3.0)
                s.spots = spots
    return n


def bushes(s):
    b = s.b
    n = 0
    groups = fbm(s.g, 60, 3, .6, s.sd + 7) + .55 * fbm(s.g, 17, 2, .6, s.sd + 8)   # (thickets, and groups of a few in them)
    soil = lambda x, z: 1 - smoothstep(.85, 1.2, s.at(s.steep, x, z))   # noqa: E731
    for lo, hi, sp in ((2.0, 60, 3.6), (60, 150, 5.5), (150, 360, 9.5)):
        # in the woods, thickest at their edge and along the road
        if b["under"]:
            def den(x, z):
                w = s.at(s.wild, x, z)
                d = s.at(s.d, x, z)
                e = np.maximum(s.at(s.rim, x, z), smoothstep(22, 8, d))
                return b["under_"] * smoothstep(.12, .45, w) * (.16 + .55 * e) * (.06 + 2.3 * smoothstep(-.05, .75, s.at(groups, x, z))) * soil(x, z) * smoothstep(1.5, 6, d)
            x, z = field(s, sp, lo, hi, den)
            n += add(s, x, z, b["under"], sink=.07)
        if b["scrub"]:
            def den(x, z):   # noqa: F811
                w = smoothstep(.15, .5, s.at(s.wild, x, z))
                return b["scrub_"] * .30 * (1 - w) * (.05 + 2.5 * smoothstep(.05, .85, s.at(groups, x, z))) * soil(x, z) * smoothstep(1.5, 9, s.at(s.d, x, z)) * hollow(s, x, z)
            x, z = field(s, sp, lo, hi, den)
            n += add(s, x, z, b["scrub"], sink=.07)
    return n


def low(s):
    b = s.b
    n = 0
    groups = fbm(s.g, 42, 3, .6, s.sd + 9) + .5 * fbm(s.g, 13, 2, .6, s.sd + 10)
    steep = lambda x, z: 1 - smoothstep(.9, 1.3, s.at(s.steep, x, z))   # noqa: E731
    for lo, hi, sp in ((1.7, 32, 2.5), (32, 78, 3.6), (78, 135, 5.5)):
        den = lambda x, z: b["low_"] * .42 * (.06 + 2.2 * smoothstep(.0, .7, s.at(groups, x, z))) * steep(x, z) * smoothstep(1.2, 5, s.at(s.d, x, z)) * hollow(s, x, z)   # noqa: E731
        x, z = field(s, sp, lo, hi, den)
        n += add(s, x, z, b["low"])
    return n


def dead(s):
    """logs, stumps and branches in the woods; logs and stumps are solid"""
    many = s.b["dead"] / 10000 * 36
    if s.biome in ("desert", "canyon", "dunes"):
        den = lambda x, z: np.full(x.size, many)   # noqa: E731
        of = [S("branch", 1), S("log", .35, v=[1, 0], s=(.6, 1.0))]
    else:
        den = lambda x, z: many * smoothstep(.15, .5, s.at(s.wild, x, z))   # noqa: E731
        of = DEAD
    x, z = field(s, 6.0, 5, 120, den)
    k = s.rng.choice(len(of), x.size, p=np.array([p["w"] for p in of]) / sum(p["w"] for p in of))
    rng, d = s.rng, s.at(s.d, x, z)
    n = 0
    for j, p in enumerate(of):
        kit = KIT[p["id"]]
        vw = np.array(p.get("v", [1.0] * len(kit)), float)
        v = rng.choice(len(kit), x.size, p=vw / vw.sum())
        size = rng.uniform(*p.get("s", (.8, 1.35)), x.size)
        for a in range(len(kit)):
            q = (k == j) & (v == a)
            hard = "solid" in kit[a]
            R = kit[a]["r"] * size
            q &= (d > (lib.CLEAR + .4 + R if hard else 2.5 + R)) & free(s, x, z, R) & (s.at(s.water, x, z) < .3) & (s.at(s.steep, x, z) < .55)
            q &= apart(s, x, z, R * .8 + .2)
            i = np.nonzero(q)[0]
            i = i[prune(x[i], z[i], R[i], rng.random(i.size))]
            if i.size:
                n += lay(s, "low", s.model(p["id"], a, "snag"), kit[a], x[i], z[i], size[i], rng.random(i.size), .04, hard, "log" if p["id"] == "log" else "stump")
    return n


def lay(s, cls, model, kit, x, z, size, turn, sink, hard, kind):
    """things that lie on the ground, square to its slope, and their circles for a car to run into"""
    gx, gz = slope(s, x, z, np.maximum(.6, .5 * float(kit["r"])))
    rng = s.rng
    n = x.size
    y = s.at(s.g.h, x, z) - sink * size
    # where the ground bends under it, it is sunk a little more, so that no end hangs in the air
    e = kit["r"] * size * .6
    bend = np.min([s.at(s.g.h, x + e * a, z + e * b) - (s.at(s.g.h, x, z) + e * (a * gx + b * gz)) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))], 0)
    y += np.minimum(bend, 0) * .7
    put(s, np.full(n, CLASSES.index(cls)), np.full(n, model), x, z, y, size, turn, np.clip(rng.normal(.5, .22, n), 0, 1), np.clip(rng.normal(.5, .28, n), 0, 1), gx, gz)
    s.trunks.append(np.stack([x, z, kit["r"] * size * .8], 1))
    if hard:
        d = s.at(s.d, x, z)
        a = np.round(turn * 256) % 256 / 256 * 2 * np.pi   # (as plants.bin keeps it)
        for i in np.nonzero(d < REACH)[0]:
            c, q = np.cos(a[i]), np.sin(a[i])
            for u, w, r in kit["solid"]:
                h = float(kit["h"] * size[i])
                s.solid.append([round(float(x[i] + (c * u + q * w) * size[i]), 2), round(float(z[i] + (-q * u + c * w) * size[i]), 2), round(float(r * size[i]) * .95, 2), round(h, 2), kind])
    return n


def rocks(s):
    """Boulders where the cover says rock, most of them at the foot of slopes, each with a train of smaller ones; single ones in the open."""
    b, rng = s.b, s.rng
    n = 0
    groups = fbm(s.g, 70, 3, .6, s.sd + 11)
    kit = KIT["rock"]
    stones = b["stones"]

    def den(x, z):
        r, f = s.at(s.rock, x, z), s.at(s.foot, x, z)
        near = 1 + 1.2 * smoothstep(75, 12, s.at(s.d, x, z))
        return stones * near * (.0045 + .085 * r + .16 * f) * (.15 + 1.9 * smoothstep(-.1, .7, s.at(groups, x, z))) * (1 - smoothstep(1.0, 1.4, s.at(s.steep, x, z)))
    P = []
    for lo, hi, sp, big in ((10.5, 130, 6.5, 1.0), (130, 420, 10.0, 1.5)):
        x, z = field(s, sp, lo, hi, den)
        size = np.clip(.30 * rng.random(x.size) ** -.52, .3, 2.3) * big
        P.append(np.stack([x, z, np.minimum(size, 2.45)], 1))
    P = np.concatenate(P)
    # the train: broken off, rolled a little farther down
    gx, gz = slope(s, P[:, 0], P[:, 1])
    k = np.minimum((P[:, 2] * 2.6 + rng.random(len(P))).astype(int), 5)
    i = np.repeat(np.arange(len(P)), k)
    a = rng.random(i.size) * 6.283
    q = P[i, 2] * 1.2 * rng.uniform(1.0, 2.6, i.size) + .5
    small = np.stack([P[i, 0] + np.cos(a) * q - gx[i] * q * 1.2, P[i, 1] + np.sin(a) * q - gz[i] * q * 1.2, np.clip(P[i, 2] * rng.uniform(.18, .55, i.size), .22, 1.2)], 1)
    P = np.concatenate([P, small])
    x, z, size = P.T
    d = s.at(s.d, x, z)
    R = 1.25 * size
    ok = (d > lib.CLEAR + .4 + 1.6 * size) & free(s, x, z, R, 1.5) & ((s.at(s.water, x, z) < .75) | (size > .9) & (s.at(s.water, x, z) < .97) & (s.biome not in ("frozen", "arctic"))) & apart(s, x, z, R * .8)
    x, z, size, R, d = [a[ok] for a in (x, z, size, R, d)]
    ok = prune(x, z, R * .72, -size)
    # a car gets between them or stays out: no gaps it would get stuck in
    x, z, size = [a[ok] for a in (x, z, size)]
    v = rng.integers(0, len(kit), x.size)
    v = np.where((size > 1.3) & np.isin(v, (4, 7)), 2, v)
    for a in range(len(kit)):
        i = np.nonzero(v == a)[0]
        if i.size:
            n += lay(s, "rock", s.model("rock", a, ""), kit[a], x[i], z[i], size[i], rng.random(i.size), .10, True, "rock")
    # stones: round the boulders, on stony ground, and scattered along the road
    i = rng.integers(0, max(1, x.size), int(x.size * 1.6)) if x.size else np.zeros(0, int)
    a = rng.random(i.size) * 6.283
    q = size[i] * 1.3 + rng.exponential(1.4, i.size)
    X, Z = [x[i] + np.cos(a) * q], [z[i] + np.sin(a) * q]
    for lo, hi, sp in ((2.2, 26, 3.4), (26, 95, 5.0)):
        def few(x, z):
            r, f = s.at(s.rock, x, z), s.at(s.foot, x, z)
            return stones * .55 * (.05 + .75 * r + .7 * f) * (.25 + 1.4 * smoothstep(-.2, .6, s.at(groups, x, z)))
        u, w = field(s, sp, lo, hi, few)
        X.append(u)
        Z.append(w)
    x, z = np.concatenate(X), np.concatenate(Z)
    d = s.at(s.d, x, z)
    ok = (d > 2.0) & (d < 110) & (s.at(s.water, x, z) < .7) & free(s, x, z, np.full(x.size, .5), .5) & (s.at(s.steep, x, z) < 1.2)
    x, z, d = x[ok], z[ok], d[ok]
    heap = rng.random(x.size) < .42
    size = np.where(heap, rng.uniform(.7, 1.5, x.size), np.clip(.75 * rng.random(x.size) ** -.35, .6, 2.0))
    size *= np.where(d < 12, .55 + .3 * smoothstep(2, 12, d), 1.0)   # (what lies near the road is small: cars drive over it)
    for id, q in (("stones", heap), ("stone", ~heap)):
        v = rng.integers(0, len(KIT[id]), x.size)
        for a in range(len(KIT[id])):
            i = np.nonzero(q & (v == a))[0]
            if i.size:
                t = len(s.trunks)
                n += lay(s, "pebble", s.model(id, a, ""), KIT[id][a], x[i], z[i], size[i], rng.random(i.size), .03, False, "")
                del s.trunks[t:]
    return n


def grass(s):
    """RGBA a grid point: how thick it grows, the share of the second kind, of flowers, m from the road (a quarter metre a step, from -4)"""
    b, g = s.b, s.g
    w = smoothstep(.25, .7, s.woods)
    thick = b["thick"][0] * (1 - w) + b["thick"][1] * w
    thick = thick * hollow(s, *g.mesh()) if b.get("hollow") else thick * (1 + .25 * s.hollow)   # (lusher where water gathers)
    thick = thick * (1 - .85 * smoothstep(.25, .8, s.rock)) * (1 - smoothstep(.9, 1.3, s.steep))
    wet = smoothstep(.12, .4, s.water)
    thick = np.where(s.water > .72, 0, np.maximum(thick, (.9 if b["thick"][0] > .3 else .30) * wet * (b["thick"][0] > .11)))
    n = fbm(g, 95, 4, .55, s.sd + 21)
    second = (b["second"][0] * (1 - w) + b["second"][1] * w) * smoothstep(-.35, .6, n + .25 * smoothstep(0, 60, g.h - s.y0) * (s.biome == "highland"))
    second = np.maximum(second, wet * (s.biome in ("jungle", "frozen")))
    x, z = g.mesh()
    for v in b.get("groves", []):
        for p in s.spots:
            if p["kind"] == v["spot"]:
                q = v["lush"] * smoothstep(v["r"][1] * .75, v["r"][0], np.hypot(x - p["x"], z - p["z"])) * (s.water < .9)
                thick = np.maximum(thick, q)
                second = np.maximum(second, smoothstep(0, .3, q))
    for p in s.spots:   # trodden down where people are
        q = np.hypot(x - p["x"], z - p["z"])
        k = {"village": .55, "farm": .6}.get(p["kind"], .25)
        if p["kind"] != "mark:oasis":
            thick = thick * (k + (1 - k) * smoothstep(p["r"] * .8, p["r"] * 1.15, q))
    for a, c, r in s.stands:
        thick = thick * smoothstep(r * .7, r * .7 + 3, np.hypot(x - a, z - c))
    white = s.line[2] * smoothstep(s.line[0] - s.line[1] / 2, s.line[0] + s.line[1] / 2, g.h) * (s.line[0] > -500)
    thick = thick * (1 - .80 * white)
    second = np.maximum(second, white * (b["grass"][1]["layer"] == 27))
    flowers = b["flowers"] * (1 - w) * (1 - white) * smoothstep(-.2, .5, fbm(g, 70, 3, .5, s.sd + 23)) * (1 + 1.2 * smoothstep(14, 4, s.d))
    far = np.clip((s.d + 4) / 63.75, 0, 1)
    return (np.clip(np.stack([thick, second, flowers, far], -1), 0, 1) * 255 + .5).astype(np.uint8)


def pack(s, carpet):
    g = s.g
    wide, deep = (g.nx - 1) * g.step, (g.nz - 1) * g.step
    y0 = float(np.floor(g.h.min() - 5))
    runs, rows = [], []
    for c, name in enumerate(CLASSES):
        if not s.out[name]:
            continue
        a = np.concatenate(s.out[name])
        cx, cz = np.floor(a[:, 1] / CELL[name]).astype(int), np.floor(a[:, 2] / CELL[name]).astype(int)
        o = np.lexsort((s.rng.random(len(a)), a[:, 0], cz, cx))
        a, cx, cz = a[o], cx[o], cz[o]
        key = np.stack([cx, cz, a[:, 0].astype(int)], 1)
        cut = np.r_[0, np.nonzero((np.diff(key, axis=0) != 0).any(1))[0] + 1, len(a)]
        for i, e in zip(cut[:-1], cut[1:]):
            runs.append([c, *key[i], e - i])
        rows.append(a)
    a = np.concatenate(rows)
    u = lambda v, k, top: np.clip(np.rint(v * k), 0, top).astype(np.uint32)   # noqa: E731
    p = u(a[:, 1] - g.x0, 65535 / wide, 65535) | u(a[:, 2] - g.z0, 65535 / deep, 65535) << 16
    q = u(a[:, 3] - y0, 100, 65535) | u(a[:, 4], 100, 255) << 16 | (np.rint(a[:, 5] * 256).astype(np.uint32) % 256) << 24
    r = u(a[:, 6], 255, 255) | u(a[:, 7], 255, 255) << 8 | u(a[:, 8] / .0125 + 128, 1, 255) << 16 | u(a[:, 9] / .0125 + 128, 1, 255) << 24
    head = 16 + len(runs) * 20 + len(a) * 12
    raw = struct.pack("<4I", len(runs), len(a), head, 0) + np.array(runs, "<i4").tobytes() + b"".join(v.astype("<u4").tobytes() for v in (p, q, r)) + carpet.tobytes()
    packed = zlib.compress(raw, 9)
    with open(lib.site(s.tid, "plants.bin"), "wb") as f:
        f.write(struct.pack("<I", len(raw)) + packed)
    looks = {}
    for m in s.models:
        looks[m[2]] = LOOK.get(m[2], LOOK[""])
    lib.write(lib.site(s.tid, "plants.json"), dict(note="made by tools/land/plants.py", x0=g.x0, y0=y0, z0=g.z0, wide=wide, deep=deep, models=s.models, look=looks,
                                                   rock=s.b["rock"], snow=s.line, grass=s.b["grass"], grass_edge=1.3))
    return len(a), len(packed)


def build(tid):
    s = Scene(tid)
    counts = [forest(s), rocks(s), dead(s), bushes(s), low(s)]
    carpet = grass(s)
    was, now = seen.prune(s)
    n, size = pack(s, carpet)
    lib.write(lib.work(tid, "plants.json"), dict(round=s.solid, box=[]))
    return "%d trees, %d rocks, %d dead, %d bushes, %d low; %d of %d trees and bushes can be seen; %d models, %d solid, %.0f KB" % (
        *counts, now, was, len(s.models), len(s.solid), size / 1024)
