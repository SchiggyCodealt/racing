"""Makes the real circuits' lettering: python3 tools/real/wild_road/textures_circuit.py      -> assets/real/tex/wr_circuit/albedo.jpg (+ .import)
Everything is made here (PIL, the font of tools/real/road/textures.py). 8 x 8 cells of 256 x 128 px, as wr_names: rows 0..2 the circuits' names for the
gantry over the line (16 : 1); below them, 4 a row and 2 rows a cell, the names of the corners (NAMES: the order world/wild/trackside_circuit.gd knows)."""
import os, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from textures_race import text, age, put, W, K, R, Y, B, G
GANTRY = [("SILVERSTONE", (16, 34, 78), W, (70, 130, 210)), ("SPIELBERG", (150, 24, 26), W, W), ("CIRCUIT DE LA SARTHE", (14, 40, 96), W, Y)]
NAMES = [
    ["Abbey", "Farm", "Village", "The Loop", "Aintree", "Brooklands", "Luffield", "Woodcote", "Copse", "Maggotts", "Becketts", "Chapel", "Stowe", "Vale", "Club"],
    ["Turn 1", "Turn 2", "Remus", "Schlossgold", "Turn 5", "Turn 6", "Turn 7", "Turn 8", "Rindt", "Turn 10"],
    ["La Passerelle", "Chicane de la Passerelle", "La Chapelle", "Esses de la Forêt", "Tertre Rouge", "Première chicane", "Deuxième chicane", "Mulsanne", "Indianapolis", "Arnage",
     "Virage du Pont", "Virage du Karting", "Les Hunières", "Maison Blanche", "Chicanes des Stands"]]
STYLE = [((18, 40, 92), W, (196, 28, 32)), (W, (24, 26, 30), (190, 28, 30)), ((22, 62, 140), W, W)]


def main():
    im = Image.new("RGB", (2048, 1024), (30, 32, 36)); d = ImageDraw.Draw(im)
    for q, (s, bg, fg, ac) in enumerate(GANTRY):
        y = q * 128; d.rectangle([0, y, 2048, y + 128], fill=bg)
        for x in range(0, 190, 48):
            d.polygon([(x + 60, y), (x + 80, y), (x + 36, y + 128), (x + 16, y + 128)], fill=ac); d.polygon([(2048 - x - 60, y), (2048 - x - 80, y), (2048 - x - 124, y + 128), (2048 - x - 104, y + 128)], fill=ac)
        text(im, (1024, y + 64), s, 104, fg, slant=.10)
    n = 0
    for c, names in enumerate(NAMES):
        bg, fg, ac = STYLE[c]
        for s in names:
            x = n % 4 * 512; y = 384 + n // 4 * 64; d.rectangle([x, y, x + 511, y + 63], fill=bg); d.rectangle([x + 5, y + 5, x + 506, y + 58], outline=ac, width=3)
            text(im, (x + 256, y + 32), s.upper() if c < 2 else s, 46 if len(s) < 16 else 38, fg); n += 1
    put(age(im, 77, .5), "wr_circuit")


main()
