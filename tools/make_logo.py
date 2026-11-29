"""Draws Windup's logo as 40x40 pixel art, in the same style as the Vendor Sniper logo.

  python make_logo.py concepts   -> media/concepts.png, every concept side by side to choose from
  python make_logo.py <A|B|C>    -> media/logo.png (400x400, for CurseForge) and
                                    Windup/Media/logo.tga (64x64, for the minimap button)
"""
import math
import os
import sys

from PIL import Image, ImageDraw

G = 40
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

OUTLINE = "#14100c"
STEEL = ["#5b6672", "#9aa7b4", "#dfe7ee", "#ffffff"]
GOLD = ["#8a5a0c", "#d99a17", "#ffc93a", "#fff0a6"]
LEATHER = ["#4a2312", "#7a4320", "#a9652f"]
ORB = ["#4a9be8", "#8fd0ff", "#e2f4ff"]  # the staff's crystal: a light blue, so it shows when small
BAR_BACK = "#241c14"
BLUE = ["#1b4f9c", "#2f86e6", "#8cc8ff"]


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


class Canvas:
    def __init__(self):
        self.px = {}

    def put(self, shape, color_of, outline=OUTLINE):
        """shape: set of (x, y). A 1px outline goes round it, then the shape itself."""
        if outline:
            for x, y in shape:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    p = (x + dx, y + dy)
                    if p not in shape:
                        self.px[p] = rgb(outline)
        for x, y in shape:
            c = color_of(x, y) if callable(color_of) else color_of
            self.px[(x, y)] = rgb(c)

    def image(self):
        img = Image.new("RGBA", (G, G), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            if 0 <= x < G and 0 <= y < G:
                img.putpixel((x, y), c)
        return img


def cells():
    return ((x, y) for x in range(-2, G + 2) for y in range(-2, G + 2))


def seg_dist(x, y, a, b):
    """Distance from the cell's centre to segment a-b, and which side of it the cell is on."""
    px, py = x + 0.5, y + 0.5
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    cx, cy = ax + t * dx, ay + t * dy
    side = (px - ax) * dy - (py - ay) * dx
    return math.hypot(px - cx, py - cy), side, t


def stroke(a, b, width):
    return {(x, y) for x, y in cells() if seg_dist(x, y, a, b)[0] <= width / 2}


def disc(cx, cy, r):
    return {(x, y) for x, y in cells() if math.hypot(x + 0.5 - cx, y + 0.5 - cy) <= r}


def ring(cx, cy, r_out, r_in, start=None, end=None):
    """A ring; with start/end (degrees, clockwise from 12 o'clock) only that part of it."""
    out = set()
    for x, y in cells():
        d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
        if r_in <= d <= r_out:
            if start is not None:
                ang = math.degrees(math.atan2(x + 0.5 - cx, -(y + 0.5 - cy))) % 360
                if not (start <= ang <= end):
                    continue
            out.add((x, y))
    return out


def rect(x0, y0, x1, y1):
    return {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}


def sword(c, tip, pommel, blade_w=4.0, guard_w=11.0, grip=0.24):
    """A sword from pommel to tip: steel blade lit along one edge, gold guard, leather grip."""
    tx, ty = tip
    px, py = pommel
    length = math.hypot(tx - px, ty - py)
    ux, uy = (tx - px) / length, (ty - py) / length
    nx, ny = -uy, ux
    grip_end = (px + ux * length * grip, py + uy * length * grip)

    blade = stroke(grip_end, (tx - ux * 2, ty - uy * 2), blade_w)
    # taper to a point
    blade |= stroke((tx - ux * 3, ty - uy * 3), tip, blade_w * 0.45)

    def steel(x, y):
        d, side, _ = seg_dist(x, y, grip_end, tip)
        if side > 0:
            return STEEL[1] if d > blade_w * 0.3 else STEEL[2]
        return STEEL[0] if d > blade_w * 0.3 else STEEL[1]

    c.put(blade, steel)
    # a white glint along the lit edge
    for x, y in blade:
        d, side, t = seg_dist(x, y, grip_end, tip)
        if side > 0 and 0.15 < t < 0.8 and abs(d - blade_w * 0.22) < 0.5:
            c.px[(x, y)] = rgb(STEEL[3])

    grip = stroke(pommel, grip_end, 2.4)
    c.put(grip, lambda x, y: LEATHER[(x + y) % 2 + 1] if (x + 2 * y) % 3 else LEATHER[0])
    g0 = (grip_end[0] + nx * guard_w / 2, grip_end[1] + ny * guard_w / 2)
    g1 = (grip_end[0] - nx * guard_w / 2, grip_end[1] - ny * guard_w / 2)
    guard = stroke(g0, g1, 2.6)
    c.put(guard, lambda x, y: GOLD[2] if seg_dist(x, y, g0, g1)[1] > 0 else GOLD[1])
    c.put(disc(px, py, 1.9), GOLD[2])
    c.px[(int(px - 0.6), int(py - 0.6))] = rgb(GOLD[3])


def staff(c, top, bottom):
    """A caster's staff: a wooden shaft with gold fittings, and at the top a pale blue crystal
    held in a gold crescent. `top` is the centre of the crystal."""
    tx, ty = top
    bx, by = bottom
    length = math.hypot(tx - bx, ty - by)
    ux, uy = (tx - bx) / length, (ty - by) / length  # along the shaft, towards the crystal
    neck = (tx - ux * 4.4, ty - uy * 4.4)            # where the shaft meets the crescent

    shaft = stroke(neck, bottom, 2.4)
    c.put(shaft, lambda x, y: LEATHER[2] if seg_dist(x, y, neck, bottom)[1] > 0 else LEATHER[1])
    # gold fittings: a cap on the butt and a band under the head
    c.put(disc(bx, by, 1.7), GOLD[1])
    band = (neck[0] - ux * 2.6, neck[1] - uy * 2.6)
    c.put(stroke(neck, band, 3.4), lambda x, y: GOLD[2] if seg_dist(x, y, neck, band)[1] > 0 else GOLD[1])

    # the crescent: the half of a ring that faces the shaft, its horns reaching round the crystal
    horns = set()
    for x, y in cells():
        dx, dy = x + 0.5 - tx, y + 0.5 - ty
        d = math.hypot(dx, dy)
        if 3.5 <= d <= 5.3 and (dx * -ux + dy * -uy) / d > -0.45:
            horns.add((x, y))
    c.put(horns, lambda x, y: GOLD[3] if math.hypot(x + 0.5 - tx, y + 0.5 - ty) > 4.6 else GOLD[2])

    # the crystal: a diamond, longer along the shaft, lit from the upper left
    gem = set()
    for x, y in cells():
        dx, dy = x + 0.5 - tx, y + 0.5 - ty
        along, across = dx * ux + dy * uy, dx * -uy + dy * ux
        if abs(along) / 4.3 + abs(across) / 2.7 <= 1:
            gem.add((x, y))

    def facet(x, y):
        dx, dy = x + 0.5 - tx, y + 0.5 - ty
        light = -(dx + dy)
        return ORB[2] if light > 1.0 else ORB[1] if light > -1.5 else ORB[0]

    c.put(gem, facet)
    c.px[(int(tx - 1.0), int(ty - 1.0))] = rgb("#ffffff")


def bar(c, x0, y0, x1, y1, fill, tones):
    """A framed progress bar filled from the left."""
    c.put(rect(x0, y0, x1, y1), BAR_BACK)
    edge = x0 + round((x1 - x0 + 1) * fill) - 1
    h = y1 - y0 + 1

    def tone(x, y):
        row = y - y0
        if row == 0:
            return tones[-1]
        if row >= h - 1 and h > 2:
            return tones[0]
        return tones[-2] if row < h / 2 else tones[1 if len(tones) > 3 else 0]

    c.put(rect(x0, y0, edge, y1), tone, outline=None)
    # the bright leading edge ("spark")
    for y in range(y0, y1 + 1):
        c.px[(edge, y)] = rgb("#ffffff")


# The concepts -------------------------------------------------------------------------------------

def concept_a():
    """Blade over bars: a sword lying across a gold cast bar with the thin swing bar under it."""
    c = Canvas()
    bar(c, 3, 22, 36, 29, 0.68, GOLD)
    bar(c, 3, 33, 36, 34, 0.45, ["#8d99a6", "#dfe7ee", "#ffffff"])
    sword(c, tip=(35.0, 3.0), pommel=(6.5, 19.5), blade_w=4.2, guard_w=10)
    return c.image()


def concept_b(dial=True):
    """Swing dial (the chosen logo): a sword and staff crossed inside a gold ring that fills like a
    timer. dial=False leaves the ring and backing out, for the minimap button, which has its own."""
    c = Canvas()
    cx = cy = 20.0
    if dial:
        c.put(disc(cx, cy, 18.6), "#1d2530")
        c.put(ring(cx, cy, 18.6, 14.6), "#3a4656", outline=None)
        arc = ring(cx, cy, 18.6, 14.6, 0, 250)

        def gold(x, y):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            return GOLD[3] if d > 17.6 else GOLD[2] if d > 16.0 else GOLD[1]

        c.put(arc, gold, outline=None)
        for x, y in ring(cx, cy, 18.6, 14.6, 244, 250):
            c.px[(x, y)] = rgb("#ffffff")
        for x, y in ring(cx, cy, 19.6, 18.6):
            c.px[(x, y)] = rgb(OUTLINE)
    staff(c, top=(11.0, 11.0), bottom=(31.5, 31.5))
    sword(c, tip=(31.0, 7.0), pommel=(7.5, 32.5), blade_w=4.4, guard_w=11, grip=0.3)
    return c.image()


def concept_c():
    """Wind-up: a sword drawn back, with a blue swing trail curving behind it and a bar beneath."""
    c = Canvas()
    cx, cy = 16.0, 22.0
    trail = ring(cx, cy, 20.5, 16.0, 300, 360) | ring(cx, cy, 20.5, 16.0, 0, 62)

    def blue(x, y):
        ang = math.degrees(math.atan2(x + 0.5 - cx, -(y + 0.5 - cy))) % 360
        along = ((ang - 300) % 360) / 122
        return BLUE[0] if along < 0.3 else BLUE[1] if along < 0.7 else BLUE[2]

    c.put(trail, blue)
    sword(c, tip=(34.5, 12.5), pommel=(8.0, 27.5), blade_w=4.2, guard_w=10)
    bar(c, 5, 33, 34, 36, 0.6, GOLD)
    return c.image()


CONCEPTS = {"A": concept_a, "B": concept_b, "C": concept_c}
NAMES = {"A": "A  Blade over bars", "B": "B  Swing dial", "C": "C  Wind-up"}


def minimap_preview(art):
    """Roughly how the art looks inside the minimap button, at twice life size."""
    size = 62
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((2, 2, size - 3, size - 3), fill=(20, 20, 20, 255), outline=(196, 160, 82, 255), width=4)
    small = art.resize((36, 36), Image.LANCZOS)
    img.alpha_composite(small, ((size - 36) // 2, (size - 36) // 2))
    return img


def concepts_sheet():
    pad, big = 30, 320
    sheet = Image.new("RGBA", (pad + (big + pad) * 3, big + 150), (58, 46, 36, 255))
    d = ImageDraw.Draw(sheet)
    for i, key in enumerate("ABC"):
        art = CONCEPTS[key]()
        x = pad + i * (big + pad)
        sheet.alpha_composite(art.resize((big, big), Image.NEAREST), (x, 20))
        d.text((x, big + 30), NAMES[key], fill=(255, 230, 170, 255))
        sheet.alpha_composite(minimap_preview(art), (x, big + 55))
        d.text((x + 75, big + 78), "on the minimap (2x size)", fill=(200, 190, 175, 255))
    out = os.path.join(ROOT, "media", "concepts.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sheet.save(out)
    print("saved", out)


def final(key):
    art = CONCEPTS[key]()
    out = os.path.join(ROOT, "media", "logo.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    art.resize((400, 400), Image.NEAREST).save(out)
    print("saved", out)
    game = os.path.join(ROOT, "Windup", "Media", "logo.tga")
    os.makedirs(os.path.dirname(game), exist_ok=True)
    # The minimap button draws its own gold border and dark backing, so its texture is only the
    # crossed sword and staff: the middle 32px of the art at exactly 4x = 128x128 (a power of two,
    # as the game needs), so the pixels stay crisp. Uncompressed 32-bit.
    plain = CONCEPTS[key](dial=False) if key == "B" else art
    # centred on the drawing itself, so it sits in the middle of the button
    x0, y0, x1, y1 = plain.getbbox()
    left, top = round((x0 + x1) / 2) - 16, round((y0 + y1) / 2) - 16
    print("minimap art", x1 - x0, "x", y1 - y0, "px, cropped from", (left, top))
    tile = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    tile.alpha_composite(plain, (-left, -top)) if left >= 0 and top >= 0 else tile.paste(plain, (-left, -top))
    tile.resize((128, 128), Image.NEAREST).save(game, compression=None)
    print("saved", game)


if __name__ == "__main__":
    arg = sys.argv[1] if len(sys.argv) > 1 else "concepts"
    if arg == "concepts":
        concepts_sheet()
    else:
        final(arg.upper())
