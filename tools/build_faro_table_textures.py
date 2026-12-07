"""Draw the Copper Mule's woven runner and the two original Faro card textures."""
from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
PRINT = ROOT / "assets/textures/town_v2/print"
FONT = ROOT / "assets/fonts/oldstandard/OldStandardTT-Bold.ttf"
RANKS = ("A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K")


def weave(size, colors):
    rng = random.Random(1890)
    canvas = Image.new("RGB", size)
    canvas.putdata([
        tuple(max(0, min(255, channel + rng.randrange(-7, 8) - 4 * ((x + y) % 2))) for channel in colors)
        for y in range(size[1]) for x in range(size[0])
    ])
    return canvas


def spade(draw, x, y, scale, ink):
    def p(a, b):
        return x + a * scale, y + b * scale
    draw.polygon([p(0, -1), p(-.77, -.12), p(-.70, .36), p(-.42, .54), p(-.11, .46),
                  p(-.27, .91), p(.27, .91), p(.11, .46), p(.42, .54), p(.70, .36), p(.77, -.12)], fill=ink)


def face(draw, x, y, w, h, rank, suit):
    ink = ("#251d17", "#812d26", "#812d26", "#251d17")[suit]
    draw.rounded_rectangle((x, y, x+w-1, y+h-1), 3, fill="#e7d3a5", outline="#9c7b4e", width=1)
    draw.rectangle((x+3, y+3, x+w-4, y+h-4), outline="#bda77e")
    font = ImageFont.truetype(str(FONT), max(11, round(w * .35)))
    draw.text((x+5, y+4), rank, font=font, fill=ink, anchor="lt")
    draw.text((x+w-5, y+h-4), rank, font=font, fill=ink, anchor="rb")
    cx, cy, s = x + w / 2, y + h / 2, w * .23
    if suit == 0:
        spade(draw, cx, cy, s, ink)
    elif suit == 1:
        draw.ellipse((cx-s, cy-s, cx, cy), fill=ink)
        draw.ellipse((cx, cy-s, cx+s, cy), fill=ink)
        draw.polygon([(cx-s,cy-s/3),(cx+s,cy-s/3),(cx,cy+s)], fill=ink)
    elif suit == 2:
        draw.polygon([(cx,cy-s),(cx+s*.7,cy),(cx,cy+s),(cx-s*.7,cy)], fill=ink)
    else:
        for dx, dy in ((0,-.52),(-.46,.12),(.46,.12)):
            draw.ellipse((cx+(dx-.45)*s,cy+(dy-.45)*s,cx+(dx+.45)*s,cy+(dy+.45)*s), fill=ink)
        draw.polygon([(cx,cy),(cx-s*.25,cy+s),(cx+s*.25,cy+s)], fill=ink)


def main():
    layout = weave((512, 256), (44, 73, 55))
    draw = ImageDraw.Draw(layout)
    draw.rounded_rectangle((8, 8, 503, 247), 12, outline="#9d8050", width=2)
    draw.rounded_rectangle((13, 13, 498, 242), 9, outline="#696043")
    for index, rank in enumerate(RANKS):
        face(draw, 24 + index % 7 * 67, 32 + index // 7 * 100, 57, 85, rank, 0)
    draw.text((452, 172), "FARO", font=ImageFont.truetype(str(FONT), 16), fill="#c3a46d", anchor="mm")
    spade(draw, 452, 196, 8, "#c3a46d")
    layout.save(PRINT / "faro_layout_512.png")

    faces = Image.new("RGB", (52*13, 76*4), "#e7d3a5")
    draw = ImageDraw.Draw(faces)
    for suit in range(4):
        for rank, caption in enumerate(RANKS):
            face(draw, rank*52, suit*76, 52, 76, caption, suit)
    faces.save(PRINT / "faro_card_faces.png")

    runner = weave((192, 640), (105, 43, 45))
    draw = ImageDraw.Draw(runner)
    draw.rectangle((3, 2, 188, 637), outline="#492924", width=4)
    for offset, color in [(8,"#a67848"), (11,"#683630"), (14,"#aa7a4e"), (25,"#382c27"), (30,"#ba8c55")]:
        draw.rectangle((offset, offset, 191-offset, 639-offset), outline=color, width=2)
    for y in range(64, 600, 43):
        for x in (20, 172):
            draw.polygon([(x,y-9),(x+6,y),(x,y+9),(x-6,y)], fill="#ad8050")
    for y in (96, 208, 320, 432, 544):
        for hx, hy, color in ((52,43,"#512e2a"),(44,35,"#a27848"),(38,29,"#713833"),(23,19,"#b08755"),(12,11,"#572f29")):
            draw.polygon([(96,y-hy),(96+hx,y),(96,y+hy),(96-hx,y)], fill=color)
    rng = random.Random(19)
    px = runner.load()
    for y in range(runner.height):
        for x in range(runner.width):
            wear = 11 if abs(x-96) < 26 else 1
            offset = rng.randrange(-12, 9) + wear - 5 * (y % 2)
            px[x,y] = tuple(max(0, min(255, ch+offset)) for ch in px[x,y])
    runner.save(PRINT / "copper_mule_runner.png")


if __name__ == "__main__":
    main()
