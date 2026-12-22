"""Generate the Buzzsaw's spark texture into graphics/first_person_rolling/spark.png.

spark    a white soft dot, a hot core falling off to clear at the edge; the particle's color tints it (gzdoom-rt
         hw_sprites.cpp: ThingColor is the particle's color, and a textured particle draws as a smooth one)

Run: PYTHONPATH=E:/tmp/pylibs python tools/make_sparks.py
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "graphics", "first_person_rolling")
SIZE = 32


def spark():
    axis = (np.arange(SIZE) + 0.5) / SIZE * 2.0 - 1.0
    r = np.hypot(*np.meshgrid(axis, axis))
    glow = np.clip(1.0 - r, 0.0, 1.0) ** 2.2
    core = np.exp(-(r / 0.22) ** 2)
    a = np.clip(0.75 * glow + core, 0.0, 1.0)
    rgba = np.zeros((SIZE, SIZE, 4), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = (a * 255).round().astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "spark.png")
    spark().save(path)
    print("wrote", os.path.normpath(path))
