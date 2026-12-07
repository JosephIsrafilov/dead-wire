"""Marshal's office: original 1890 wanted circular, docket tag and shift log."""
from PIL import ImageDraw

from build_interior_craft_prints import INK, OUT, RED, stamp, stock, text


def wanted(ru):
    im = stock((512, 640), "#9a7b50", "#ead8af")
    d = ImageDraw.Draw(im)
    d.rectangle((24, 23, 487, 616), outline=INK, width=3)
    d.rectangle((32, 31, 479, 608), outline=INK)
    for x in (44, 467):
        for y in (44, 595):
            d.polygon(((x, y-6), (x+6, y), (x, y+6), (x-6, y)), fill=INK)
    text(d, (256, 57), "РОЗЫСК · $250" if ru else "WANTED · $250", 53,
         "bold" if ru else "rye", width=413)
    d.line((55, 124, 457, 124), fill=INK, width=3)
    text(d, (256, 140), "ОКРУЖНОЙ ЦИРКУЛЯР № 14" if ru else "COUNTY CIRCULAR NO. 14", 23, "bold", RED)

    # Cut-paper engraving: a high-crowned hat, turned cheek and silk neckerchief.
    d.ellipse((143, 175, 369, 397), outline=INK, width=3)
    for y in range(185, 393, 5):
        half = 110 * (1 - ((y-286)/110)**2)**.5
        d.line((256-half, y, 256+half, y), fill="#987d57")
    d.polygon(((159, 348), (215, 326), (235, 294), (279, 302), (295, 325), (349, 347),
               (325, 374), (292, 389), (256, 396), (221, 390), (184, 370)), fill=INK)
    d.polygon(((225, 253), (285, 247), (297, 268), (308, 280), (298, 285), (295, 306),
               (280, 312), (262, 308), (255, 327), (236, 313), (240, 291), (229, 279)), fill="#ae9167")
    for j in range(12):
        d.line((237+j, 259+j, 250+j, 282+j), fill="#624f39", width=2)
    d.line(((275, 270), (288, 268), (292, 275)), fill=INK, width=3)
    d.line(((278, 294), (294, 293)), fill=INK, width=2)
    d.polygon(((224, 243), (210, 199), (271, 190), (284, 234)), fill=INK)
    d.polygon(((220, 231), (280, 221), (284, 234), (224, 245)), fill="#665037")
    d.ellipse((190, 233, 315, 258), fill=INK)
    d.line(((199, 249), (247, 247), (307, 239)), fill="#977a54", width=2)
    d.polygon(((236, 312), (270, 326), (284, 316), (272, 343), (253, 338)), fill=RED)
    for x in (191, 203, 215, 286, 297, 309):
        d.line((x, 353, x+9, 369), fill="#806448", width=2)
    text(d, (256, 406), "КАЛЕБ РУРК" if ru else "CALEB ROURKE", 42, "bold", width=415)
    d.line((75, 456, 437, 456), fill=INK, width=2)
    copy = ("Шулерство за столом Фаро", "Поддельная раздаточная коробка", "Денвер — Блэк-Крик") if ru else (
        "Fraud at the faro table", "Tampered dealing box seized", "Denver — Black Creek")
    for j, line in enumerate(copy):
        text(d, (256, 467+25*j), line, 23, "roman" if ru else "fell")
    stamp(d, 411, 565, 29)
    text(d, (233, 551), "ОКРУЖНОЙ МАРШАЛ" if ru else "COUNTY MARSHAL", 22, "bold", RED)
    text(d, (233, 578), "АПРЕЛЬ 1890" if ru else "APRIL 1890", 16, "bold")
    return im


def archive_tag():
    im = stock((256, 128), "#9e865c", "#e5d2a4")
    d = ImageDraw.Draw(im)
    d.rectangle((10, 10, 245, 117), outline=RED, width=2)
    text(d, (128, 19), "ОКРУГ · ДОЗНАНИЕ", 22, "bold")
    text(d, (128, 46), "№ 1885", 40, "bold", RED)
    text(d, (128, 93), "COUNTY INQUEST", 19, "fell")
    return im


def ledger():
    im = stock((1024, 768), "#a18b66", "#e6d8b4")
    d = ImageDraw.Draw(im, "RGBA")
    for x in range(-24, 25):
        d.line((512+x, 6, 512+x, 761), fill=(64, 40, 24, int(132*(1-abs(x)/25)**2)))
    entries = ("Pump: Amos seen at noon", "Coffee; cleared the road", "MJ watch declined",
               "Rounds at the fork", "Parcel retained: see drawer", "String & wrapper kept")
    for page, start in enumerate((34, 541)):
        end = start + 446
        text(d, (end-4, 24), str(18+page), 23, "fell", anchor="rt")
        text(d, (start+223, 50), "Marshal's Desk Log" if not page else "Notes & Returns", 42, "fell")
        text(d, (start+223, 105), "BLACK CREEK · APRIL 1890", 24, "bold", RED)
        d.line((start, 149, end, 149), fill=RED, width=2)
        d.line((start+85, 149, start+85, 698), fill=RED)
        for row in range(12):
            y = 178+43*row
            d.line((start, y+26, end, y+26), fill="#92978c")
            if row in (0, 2, 4):
                text(d, (start+41, y-6), f"Apr {12+row//2}", 23, "script", width=77)
            if row < len(entries):
                text(d, (start+102, y-9), entries[(row+page*3) % len(entries)], 29, "script", anchor="lt", width=330)
        stamp(d, start+125, 663, 31)
        text(d, (end-18, 652), "H. Boone", 43, "script", anchor="rt")
    return im


if __name__ == "__main__":
    for name, image in (("wanted_ru", wanted(True)), ("wanted_en", wanted(False)),
                        ("archive_tag_1885", archive_tag()), ("desk_log_spread", ledger())):
        image.save(OUT / f"sheriff_{name}.png", optimize=True)
