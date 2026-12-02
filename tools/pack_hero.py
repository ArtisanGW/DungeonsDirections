#!/usr/bin/env python3
"""Packs the hero's frames into Code/Media/Hero.tga, the sheet Code/Figures.lua (Figures.HERO) reads.

The frames are from "Animated Pixel Adventurer" by rvros (https://rvros.itch.io/animated-pixel-hero),
kept outside the repo: only the frames the addon uses go into the sheet (Code/Media/CREDITS.md).
Each frame is 50x37 pixels; the sheet is 512x128, 10 cells a row:
  row 0: idle 0-3, run 0-5
  row 1: attack1 0-4, items 0-2 (use an item: the drink)

From the repo root:  python3 -I tools/pack_hero.py [assets folder]
"""
import os
import sys

from PIL import Image

def find_wow_folder():
    folder = os.path.dirname(os.path.abspath(__file__))
    while not os.path.isdir(os.path.join(folder, "External")) and folder != "/":
        folder = os.path.dirname(folder)
    return folder


ASSETS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(find_wow_folder(), "Assets/rvros-adventurer/unzipped")
CELL_WIDTH, CELL_HEIGHT, SHEET_WIDTH, SHEET_HEIGHT = 50, 37, 512, 128
ROWS = [
    [("Adventurer/Individual Sprites/adventurer-idle-%02d.png", 4),
     ("Adventurer/Individual Sprites/adventurer-run-%02d.png", 6)],
    [("Adventurer/Individual Sprites/adventurer-attack1-%02d.png", 5),
     ("Adventurer-1.5/Individual Sprites/adventurer-items-%02d.png", 3)],
]

sheet = Image.new("RGBA", (SHEET_WIDTH, SHEET_HEIGHT), (0, 0, 0, 0))
for row, animations in enumerate(ROWS):
    column = 0
    for pattern, count in animations:
        for index in range(count):
            frame = Image.open(os.path.join(ASSETS, pattern % index)).convert("RGBA")
            assert frame.size == (CELL_WIDTH, CELL_HEIGHT), (pattern % index, frame.size)
            sheet.paste(frame, (column * CELL_WIDTH, row * CELL_HEIGHT))
            column += 1
output = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Code", "Media", "Hero.tga")
os.makedirs(os.path.dirname(output), exist_ok=True)
sheet.save(output, compression=None)
print("wrote", os.path.normpath(output), sheet.size)
