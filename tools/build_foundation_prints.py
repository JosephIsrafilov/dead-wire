"""Draw original period-style 256 px game prints; writes only foundation_* textures."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "assets/textures/town_v2/print"
FONT = ROOT / "assets/fonts/oldstandard/OldStandardTT-Regular.ttf"


def card(name, lines, background="#c8b183", ink="#322818"):
    image = Image.new("RGB", (256, 256), background)
    draw = ImageDraw.Draw(image)
    draw.rectangle((9, 9, 246, 246), outline=ink, width=4)
    draw.rectangle((17, 17, 238, 238), outline=ink, width=1)
    for i, (text, size) in enumerate(lines):
        draw.text((128, (i + 1) * 256 / (len(lines) + 1)), text, anchor="mm",
                  font=ImageFont.truetype(str(FONT), size), fill=ink)
    image.save(DEST / f"foundation_{name}.png", optimize=True)


card("oil", [("PURE OIL", 36), ("35¢", 68), ("PER TIN", 26)])
card("sort", [("LETTER SORT", 30), ("A B C D E F G", 25), ("H I J K L M N", 25),
              ("O P Q R S T U", 25), ("V W X Y Z", 25)])
card("mail", [("U.S.", 55), ("MAIL", 61)], "#a39068", "#362e25")
card("safe", [("HALL'S", 44), ("SAFE & LOCK", 26), ("CINCINNATI", 24)], "#403830", "#c6a46a")
card("samples", [("MJ — No. 4", 31), ("WATER SAMPLE", 24), ("OCT. 1885", 28)])
card("advance", [("B. C. & W. RY.", 27), ("ADVANCE", 34), ("$5.00", 54), ("RECEIVED ______", 20)])

image = Image.new("RGB", (256, 256), "#c8b587")
draw = ImageDraw.Draw(image)
draw.rectangle((7, 7, 249, 249), outline="#403227", width=3)
draw.text((128, 24), "EAST DIVISION · 1885", anchor="mm", font=ImageFont.truetype(str(FONT), 19), fill="#322818")
for i in range(7):
    pts = [(14 + x, 57 + 14 * i + ((x * x + i * 83) // 70) % 15) for x in range(0, 218, 10)]
    draw.line(pts, fill="#a48968", width=1)
draw.line([(32, 211), (80, 176), (118, 180), (151, 114), (217, 84)], fill="#456877", width=8)
draw.line([(19, 165), (98, 152), (147, 151), (231, 138)], fill="#3b332b", width=5)
draw.line([(108, 153), (120, 130), (176, 68)], fill="#923e31", width=6)
draw.ellipse((171, 62, 183, 74), fill="#672c1f")
label = ImageFont.truetype(str(FONT), 18)
for (x, y), text in [((157, 47), "DRIFT 4"), ((52, 94), "MJ SPUR"), ((127, 200), "BLACK CREEK")]:
    draw.text((x, y), text, fill="#3e3025", font=label)
image.save(DEST / "foundation_survey.png", optimize=True)
