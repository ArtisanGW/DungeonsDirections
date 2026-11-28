#!/usr/bin/env python3
"""Makes the gallery GIFs of the You are here figures that move: the hero and the running stick figure.

A small scene like the drawing of the window: parchment, a stretch of the way with two turns, the
guess span in teal, and the figure at its default size. It runs along the way (mirrored where the way
goes left), stops and breathes, swings its sword, then drinks. The frames and their timings are read
from the addon: tools/dump_figures.lua prints Code/Figures.lua, and the hero comes from
Code/Media/Hero.tga.

From the repo root:  python3 -I tools/figure_gifs.py
Writes Data/screenshots/<number>_hero-animated.gif and <number>_stick-figure-animated.gif: over the
file of that name whatever its gallery number, else without a number (the gallery tool numbers it).
"""
import json
import math
import os
import subprocess

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
figures = json.loads(subprocess.run(["luajit", "tools/dump_figures.lua"], cwd=ROOT, capture_output=True,
                                    text=True, check=True).stdout)
heroSheet = Image.open(os.path.join(ROOT, "Code", "Media", "Hero.tga")).convert("RGBA")

WIDTH, HEIGHT, ZOOM = 220, 132, 3      # the scene in the game's pixels, and how much larger the GIF is
SMOOTH = 4                             # lines are drawn this much larger and shrunk: smooth edges
FRAME_SECONDS = 0.05
ICON_SIZE = 32                         # You are here size, by default
PARCHMENT = (226, 205, 165)
ROUTE, START, GUESS = (0x3D, 0x38, 0x33), (0x8C, 0x59, 0x0D), (0x00, 0x61, 0x5C)  # Sketch.COLOR_DEFAULTS
CLASS_COLOR = (255, 125, 10)           # druid
WAY = [(36, 112), (176, 112), (176, 52), (52, 52)]  # right, up, then left
RUN_PIXELS_A_SECOND = 55
SPAN_PIXELS = 26                       # the guess span reaches this far each side of the figure
# what the figure does after its run, and for how long
AFTER_RUN = [("idle", 1.5), ("fight", 1.6), ("drink", 2.4), ("idle", 1.0)]


def blend(color, alpha):
    """The color drawn at this alpha on the parchment."""
    return tuple(round(part * alpha + back * (1 - alpha)) for part, back in zip(color, PARCHMENT))


def way_length():
    return sum(math.dist(WAY[i], WAY[i + 1]) for i in range(len(WAY) - 1))


def point_at(pixels):
    """The point this far along the way, and the way it goes across there (1 right, -1 left, 0 up or down)."""
    for i in range(len(WAY) - 1):
        (fromX, fromY), (toX, toY) = WAY[i], WAY[i + 1]
        piece = math.dist(WAY[i], WAY[i + 1])
        if pixels <= piece or i == len(WAY) - 2:
            share = max(0, min(1, pixels / piece))
            across = (toX > fromX) - (toX < fromX)
            return fromX + (toX - fromX) * share, fromY + (toY - fromY) * share, across
        pixels -= piece


def way_points(first, last):
    """The corners of the way between two distances along it."""
    points, walked = [point_at(first)[:2]], 0
    for i in range(1, len(WAY) - 1):
        walked += math.dist(WAY[i - 1], WAY[i])
        if first < walked < last:
            points.append(WAY[i])
    points.append(point_at(last)[:2])
    return points


def draw_scene(walked):
    """The parchment, the way (its walked part faded), its start and the guess span, SMOOTH times larger."""
    scene = Image.new("RGB", (WIDTH * SMOOTH, HEIGHT * SMOOTH), PARCHMENT)
    draw = ImageDraw.Draw(scene)

    def stroke(points, color, thickness):
        draw.line([(x * SMOOTH, y * SMOOTH) for x, y in points], fill=color, width=round(thickness * SMOOTH), joint="curve")

    length = way_length()
    low, high = max(0, walked - SPAN_PIXELS), min(length, walked + SPAN_PIXELS)
    stroke(way_points(low, high), blend(GUESS, 0.35), 5)
    if low > 0:
        stroke(way_points(0, low), blend(ROUTE, 0.3 * 0.85), 2)
    stroke(way_points(low, length), blend(ROUTE, 0.85), 2)
    startX, startY = WAY[0]
    draw.ellipse([(startX - 5) * SMOOTH, (startY - 5) * SMOOTH, (startX + 5) * SMOOTH, (startY + 5) * SMOOTH],
                 outline=START, width=2 * SMOOTH)
    endX, endY = WAY[-1]
    draw.rectangle([(endX - 4) * SMOOTH, (endY - 4) * SMOOTH, (endX + 4) * SMOOTH, (endY + 4) * SMOOTH], fill=blend(ROUTE, 0.85))
    return scene, draw


def draw_stick(draw, frame, feetX, feetY, facing):
    """The stick figure in a frame of Figures.STICK, standing on feetX, feetY, on the SMOOTH scene."""
    unit = ICON_SIZE / figures["stickHeight"]

    def place(x, y):
        return (feetX + x * unit * facing) * SMOOTH, (feetY - (y + figures["stickFeet"]) * unit) * SMOOTH

    far_color = tuple(round(part * figures["farShade"]) for part in CLASS_COLOR)
    strokes = frame["strokes"]["list"]
    for far_first in (True, False):  # the far limbs first, behind the near ones
        for stroke in strokes:
            if bool(stroke.get("far")) != far_first:
                continue
            points = stroke["list"]
            thickness = figures["itemThickness"] if stroke.get("item") else figures["thickness"]
            draw.line([place(points[0], points[1]), place(points[2], points[3])],
                      fill=far_color if stroke.get("far") else CLASS_COLOR, width=round(thickness * unit * SMOOTH))
    headX, headY = place(frame["headX"], frame["headY"])
    radius = figures["headRadius"] * unit * SMOOTH
    draw.ellipse([headX - radius, headY - radius, headX + radius, headY + radius], outline=CLASS_COLOR,
                 width=round(figures["thickness"] * unit * SMOOTH))


def paste_hero(image, cell, feetX, feetY, facing):
    """The hero in a cell of its sheet, standing on feetX, feetY, on the finished ZOOM image: sharp pixels."""
    hero = figures["hero"]
    column, row = cell["list"]
    sprite = heroSheet.crop((column * hero["cellWidth"], row * hero["cellHeight"],
                             (column + 1) * hero["cellWidth"], (row + 1) * hero["cellHeight"]))
    if facing < 0:
        sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
    pixel = ICON_SIZE / hero["figureHeight"] * ZOOM
    sprite = sprite.resize((round(hero["cellWidth"] * pixel), round(hero["cellHeight"] * pixel)), Image.NEAREST)
    image.paste(sprite, (round(feetX * ZOOM - sprite.width / 2), round(feetY * ZOOM - sprite.height)), sprite)


def timeline():
    """Each frame of the GIF: (pixels along the way, state, seconds in that state)."""
    length = way_length()
    moments, seconds = [], 0
    while seconds * RUN_PIXELS_A_SECOND < length:
        moments.append((seconds * RUN_PIXELS_A_SECOND, "run", seconds))
        seconds += FRAME_SECONDS
    for state, lasts in AFTER_RUN:
        for tick in range(round(lasts / FRAME_SECONDS)):
            moments.append((length, state, tick * FRAME_SECONDS))
    return moments


def make_gif(kind, path):
    animations = figures[kind]
    frames, facing = [], 1
    for walked, state, seconds in timeline():
        animation = animations[state]
        frame = animation["list"][int(seconds / animation["seconds"] + 1e-6) % len(animation["list"])]
        feetX, feetY, across = point_at(walked)
        facing = across or facing
        scene, draw = draw_scene(walked)
        if kind == "stick":
            draw_stick(draw, frame, feetX, feetY, facing)
        image = scene.resize((WIDTH, HEIGHT), Image.LANCZOS).resize((WIDTH * ZOOM, HEIGHT * ZOOM), Image.NEAREST)
        if kind == "hero":
            paste_hero(image, frame, feetX, feetY, facing)
        frames.append(image.quantize(colors=64, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=round(FRAME_SECONDS * 1000), loop=0,
                   optimize=True, disposal=1)
    print(os.path.relpath(path, ROOT), len(frames), "frames", os.path.getsize(path) // 1024, "KB")


def gallery_path(name):
    """The gallery file of this name, whatever number it has; without a number when there is none yet."""
    folder = os.path.join(ROOT, "Data", "screenshots")
    for existing in sorted(os.listdir(folder)):
        if existing == name or existing.split("_", 1)[-1] == name:
            return os.path.join(folder, existing)
    return os.path.join(folder, name)


make_gif("hero", gallery_path("hero-animated.gif"))
make_gif("stick", gallery_path("stick-figure-animated.gif"))
