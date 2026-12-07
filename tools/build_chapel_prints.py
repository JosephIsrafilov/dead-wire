"""Generate the chapel's letterpress slips and two hand-written parish documents."""
import math

from PIL import ImageDraw

from build_interior_craft_prints import OUT, RED, stock, text


def hymns(ru):
    im = stock((512, 1024), "#161715", "#252621", "painted_wood")
    d = ImageDraw.Draw(im)
    for pad, color in ((18, "#988054"), (25, "#5f4d37")):
        d.rectangle((pad, pad, 511-pad, 1023-pad), outline=color, width=2)
    text(d, (256, 58), "ПСАЛМЫ" if ru else "HYMNS", 84, "bold", "#f2da9f")
    d.line((66, 158, 446, 158), fill="#92774c", width=3)
    card = stock((328, 141), "#dbcba8", "#f4e6c6")
    for i, numbers in enumerate(("2 · 3", "5 · 7", "11 · 13", "17 · 19")):
        y = 191 + 198*i
        d.rectangle((67, y-8, 445, y+149), fill="#1c1b15", outline="#554333", width=3)
        im.paste(card, (92, y))
        d.line((94, y+136, 417, y+136), fill="#8d724b", width=3)
        text(d, (256, y+70), numbers, 106, "bold", "#171310", anchor="mm", width=310)
    return im


def altar_frontal():
    im = stock((1024, 256), "#bbae91", "#f3e9d2")
    d = ImageDraw.Draw(im, "RGBA")
    for x in range(1024):
        wave = math.cos(x * math.tau / 133 + .55 * math.sin(x * math.tau / 362))
        d.line((x, 0, x, 255), fill=(88, 62, 32, round(48 * max(0., wave)**3)))
    gold, glint, seam = "#a38147", "#d1ad6b", "#806237"
    for y in (12, 241):
        for dy in (0, 8):
            d.line((0, y+dy, 1023, y+dy), fill=seam, width=1)
        for x in range(2, 1024, 8):
            d.line((x, y+6, x+5, y+2), fill=gold, width=2)
    # Satin stitches follow the cut of the Latin cross, with a darker outline.
    cross = [(503, 46), (521, 46), (521, 89), (550, 89), (550, 109), (521, 109),
             (521, 204), (503, 204), (503, 109), (474, 109), (474, 89), (503, 89)]
    d.polygon(cross, fill=gold, outline=seam, width=1)
    for y in range(49, 203, 3):
        left, right = (476, 548) if 91 <= y <= 106 else (505, 519)
        d.line((left, y, right, y-1), fill=glint if y % 9 else seam)
    return im


def register():
    im = stock((1024, 768), "#a38d64", "#e9dfc2")
    d = ImageDraw.Draw(im, "RGBA")
    for i in range(-25, 26):
        d.line((512+i, 9, 512+i, 755), fill=(52, 32, 17, int(125*(1-abs(i)/26)**2)))
    for page, x in enumerate((32, 547)):
        text(d, (x+222, 55), "St. Jude's Chapel · Burial Register" if not page else "Parish Memoranda",
             37, "fell", width=430)
        text(d, (x+222, 105), "October 1885 · Folio 22" if not page else "October 1885 · Black Creek",
             24, "bold", RED)
        d.line((x, 142, x+444, 142), fill=RED, width=2)
        for row in range(12):
            y = 175 + 43*row
            d.line((x, y+27, x+444, y+27), fill="#9f9a83")
    d.line((127, 146, 127, 675), fill=RED)
    names = ("Thomas Vance", "Eli Brooks", "Michael Keane", "Patrick Dunn", "Josef Weber", "William Shaw",
             "Henry Price", "Samuel Ward", "Edward Hale", "Daniel Reed", "Peter Kelly")
    for row, name in enumerate(names):
        y = 175 + 43*row
        text(d, (142, y-4), name, 34, "script", anchor="lt")
        if row in (0, 3, 8):
            text(d, (78, y-1), f"{ {0:14, 3:15, 8:16}[row] } Oct.", 22, "script")
    text(d, (566, 203), "Eleven buried in all — No. 4 drift", 32, "script", anchor="lt", width=418)
    text(d, (573, 257), "Received after the fall.", 31, "script", anchor="lt")
    text(d, (570, 612), "29 Oct. BC&W Railway Co. — $200.00", 29, "script", "#685c4b", "lt", 413)
    text(d, (586, 656), "For repairs to the roof.", 29, "script", "#685c4b", "lt")
    return im


def note():
    im = stock((512, 640), "#a58e66", "#f0e3c2")
    d = ImageDraw.Draw(im)
    d.line((48, 49, 477, 49), fill=RED, width=2)
    text(d, (262, 70), "St. Jude's Chapel", 42, "fell")
    for i, line in enumerate(("Sister Agnes is still at the cistern.", "I have returned for the service.",
                              "Eleven candles burn for the miners.", "Please leave them burning.",
                              "The door is not locked. If you need", "some quiet, stay as long as you need.")):
        text(d, (48+(i % 2)*4, 144+i*46), line, 31, "script", anchor="lt", width=426)
    text(d, (471, 461), "Fr. Matteo Valenti", 43, "script", anchor="rt")
    d.line((48, 538, 476, 538), fill="#8a6d55")
    text(d, (55, 555), "2 · 3 · 5 · 7 · 11 · 13 · 17 · 19", 28, "script", RED, "lt")
    return im


if __name__ == "__main__":
    for name, image in (("hymn_ru", hymns(True)), ("hymn_en", hymns(False)),
                        ("register_spread", register()), ("matteo_note_card", note()), ("altar_frontal", altar_frontal())):
        image.save(OUT / f"chapel_{name}.png", optimize=True)
