"""Lithographed line-battery indicator for the Black Creek telegraph desk."""
import math

from PIL import Image, ImageDraw

from build_interior_craft_prints import OUT, stock, text

SIZE = 512
CENTER = (256, 256)
INK = "#3d3023"
RED = "#843b30"


def point(radius, angle):
    a = math.radians(angle)
    return (256 + radius * math.sin(a), 256 - radius * math.cos(a))


def dial():
    im = stock((SIZE, SIZE), "#bfa47e", "#efe1bb").convert("RGBA")
    draw = ImageDraw.Draw(im)
    for inset, width in ((19, 2), (26, 1), (35, 2)):
        draw.ellipse((inset, inset, 511 - inset, 511 - inset), outline=INK, width=width)
    for unit in range(0, 101, 2):
        angle = -61 + 122 * unit / 100
        long = unit % 10 == 0
        draw.line((point(207, angle), point(180 if long else 195, angle)),
                  fill=RED if unit < 35 else INK, width=3 if long else 1)
        if unit % 20 == 0:
            text(draw, point(156, angle), str(unit), 30, "bold", INK, anchor="mm")
    draw.arc((43, 43, 469, 469), 209, 252, fill=RED, width=7)
    text(draw, (256, 193), "B.C. & W. R.R.", 36, "bold", INK, width=257)
    text(draw, (256, 231), "LINE BATTERY", 27, "fell", INK, width=225)
    draw.line((201, 300, 311, 300), fill="#866649", width=2)
    text(draw, (256, 326), "BLACK CREEK", 24, "fell", INK)
    text(draw, (256, 365), "No. 04", 24, "bold", INK)
    for y in (62, 447):
        draw.ellipse((252, y - 4, 260, y + 4), fill="#5e4d38")
    mask = Image.new("L", (SIZE, SIZE))
    ImageDraw.Draw(mask).ellipse((6, 6, 505, 505), fill=255)
    im.putalpha(mask)
    return im


if __name__ == "__main__":
    dial().save(OUT / "office_galvanometer_dial.png")
