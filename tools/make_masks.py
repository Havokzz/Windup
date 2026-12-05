"""Draws the two mask images that cut the cast bar's fill to slanted ends.

    python tools/make_masks.py  ->  Windup/Media/slant-left.tga, slant-right.tga

Each is a 64x64 image, white where the fill stays and clear where it is cut away, split along a
diagonal like "/". In game the mask is laid over the last few pixels of the bar's end and the
game repeats its edge pixels outwards, so the first and last columns are solid: the side facing
the bar is fully kept, the side facing away fully cut.
"""
import os
import struct

SIZE = 64
SAMPLES = 4  # per axis, for a smooth edge
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def coverage(px, py, keep):
    """Share of the pixel that is kept. py counts from the bottom."""
    hits = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            u = (px + (sx + 0.5) / SAMPLES) / SIZE
            t = (py + (sy + 0.5) / SAMPLES) / SIZE
            if keep(u, t):
                hits += 1
    return hits / (SAMPLES * SAMPLES)


def write(name, keep, solid_column):
    rows = bytearray()
    for py in range(SIZE):  # bottom row first, as a TGA stores them
        for px in range(SIZE):
            if px == solid_column:
                value = 255
            elif px == SIZE - 1 - solid_column:
                value = 0
            else:
                value = int(round(coverage(px, py, keep) * 255))
            rows += bytes((value, value, value, value))  # blue, green, red, alpha
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8)
    path = os.path.join(ROOT, 'Windup', 'Media', name)
    with open(path, 'wb') as out:
        out.write(header + bytes(rows))
    print(path)


# left end: the edge runs from the bottom left corner up to the top right, and the fill is kept
# to its right
write('slant-left.tga', lambda u, t: u >= t, SIZE - 1)
# right end: the same diagonal, with the fill kept to its left
write('slant-right.tga', lambda u, t: u <= t, 0)
