"""Compose reproducible review sheets after validating every matched camera and PNG."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / ".dream-loop/goal_de_slop"
SIZE = (1920, 1080)
FONT = ROOT / "assets/fonts/oldstandard/OldStandardTT-Regular.ttf"
GOLD = (213, 174, 111)
INK = (226, 213, 186)


def frame(phase, group, name):
    with Image.open(BASE / phase / group / (name + ".png")) as im:
        assert im.size == SIZE
        im.load()
        return im.convert("RGB")


def sheet(name, number, title, subtitle, rows):
    canvas = Image.new("RGB", SIZE, (27, 23, 20))
    painter = ImageDraw.Draw(canvas)
    painter.text((30, 18), f"FORM 19  /  DE-SLOP ART POLISH  /  {number}", font=ImageFont.truetype(str(FONT), 18), fill=GOLD)
    painter.text((30, 45), title, font=ImageFont.truetype(str(FONT), 36), fill=INK)
    painter.text((1890, 58), subtitle, anchor="ra", font=ImageFont.truetype(str(FONT), 21), fill=GOLD)
    painter.line((30, 93, 1890, 93), fill=(115, 88, 53), width=2)
    width = len(rows[0])
    w = (1860 - (width - 1)*18) // width
    h = (945 - (len(rows) - 1)*15) // len(rows)
    for r, entries in enumerate(rows):
        assert len(entries) == width
        for c, (label, phase, group, target, crop) in enumerate(entries):
            x,y = 30+c*(w+18), 113+r*(h+15)
            painter.rectangle((x, y, x+w, y+h), fill=(20, 17, 15), outline=(96, 75, 48), width=1)
            pic = frame(phase, group, target)
            if crop is not None:
                pic = pic.crop(crop)
            pic = ImageOps.contain(pic, (w-4,h-30), Image.Resampling.LANCZOS)
            canvas.paste(pic, (x+(w-pic.width)//2,y+(h-29-pic.height)//2+2))
            painter.text((x+10, y+h-25), label, fill=INK, font=ImageFont.truetype(str(FONT), 20))
    path = BASE / "review" / name
    path.parent.mkdir(exist_ok=True)
    canvas.save(path, quality=94, subsampling=0)
    with Image.open(path) as im:
        im.load()
        assert im.size == SIZE
    print(path.name)


def a(label, group, target, crop=None):
    return label, "after", group, target, crop


def pair(label, group, target, crop=None):
    return [(f"ДО · {label}", "before", group, target, crop), a(f"ПОСЛЕ · {label}", group, target, crop)]


def main():
    before = json.loads((BASE / "before/capture.json").read_text("utf8"))
    after = json.loads((BASE / "after/capture.json").read_text("utf8"))
    indexed = {(record["group"],record["frame"]): record for record in after}
    assert len(before) == 21 and all(indexed[(r["group"],r["frame"])] == r for r in before)
    for phase, count in [("before",21), ("after",25)]:
        files = sorted((BASE / phase).rglob("*.png"))
        assert len(files) == count
        for f in files:
            frame(phase, f.parent.name, f.stem)
    print("21 identical cameras, 46 decoded PNGs, 1920x1080")
    sheet("01_hero_props_blender.jpg", "01", "Реквизит Блэк-Крика", "Blender 5.2 · Cycles Vertex AO", [
        [a("Мешки · складки и пеньковая перевязь", "miller", "02_miller_us_post_office", (910, 498, 1820, 1030)),
         a("Чугунная печь Миллера", "miller", "04_miller_front_stove_sacks", (550, 197, 1490, 1040)),
         a("Латунные весы и дубовая касса", "miller", "05_miller_scales_and_till", (470, 360, 1430, 960))],
        [a("Сейф Холла · диск и петли", "assay", "07_assay_hall_safe", (450, 250, 1530, 1030)),
         a("Аналитические весы под стеклом", "assay", "05_assay_balance_and_samples", (530, 290, 1460, 970)),
         a("Станок Chronicle · станина и маховик", "chronicle", "02_chronicle_press_and_board")],
    ])
    sheet("02_miller_and_assay_before_after.jpg", "02", "Лавка Миллера и контора BC&W", "Те же камеры · 1920×1080", [
        pair("Торговый зал", "miller", "01_miller_general_store") + pair("Контора с порога", "assay", "04_assay_company_office"),
        pair("Витрина и печь", "miller", "04_miller_front_stove_sacks") + pair("Арочные окна", "assay", "04_assay_front_windows"),
    ])
    sheet("03_chronicle_and_clinic_before_after.jpg", "03", "Типография и врачебница", "Те же камеры · 1920×1080", [
        pair("Пресс с рабочей стороны", "chronicle", "02_chronicle_press_and_board") + pair("Кушетка и ставни", "clinic", "04_clinic_couch_and_shutters"),
        pair("Кассы и пробные оттиски", "chronicle", "03_chronicle_type_cases_and_proofs") + pair("Аптека и медкнига", "clinic", "05_clinic_apothecary_and_casebook"),
    ])
    sheet("04_lighting_windows_and_hud.jpg", "04", "Свет, окна и плашка тетради", "Холодный дневной ключ · тёплые практические источники", [
        [a("Лавка с порога · RU", "miller", "01_miller_general_store"), a("Контора с порога", "assay", "04_assay_company_office"),
         a("Типография с порога", "chronicle", "04_chronicle_doorway"), a("Врачебница с порога", "clinic", "06_clinic_doorway")],
        [a("Лавка · северная сторона улицы", "miller", "04_miller_front_stove_sacks"),
         a("Контора · южная сторона улицы", "assay", "04_assay_front_windows"),
         a("Типография · южная сторона улицы", "chronicle", "05_chronicle_front_windows"),
         a("Purse + Notebook · EN", "miller", "06_miller_hud_en", (0,0,1050,590))],
    ])
    matteo_sheet()


def matteo_sheet():
    sheet("05_matteo_crown_dialogue_and_saloon.jpg", "05", "Маттео, Стерлинг и «Медный мул»", "День 1 · локальная ретушь и фактура", [
        pair("Макушка Маттео", "matteo_crown", "01_matteo_crown", (420,100,1500,920)) +
        [a("Стерлинг · «Мистер Крейн»", "assay", "08_sterling_dialogue")],
        [a("Серебряная Шпора · окрашенное дерево", "saloon_detail", "01_silver_spur"),
         a("Chuck-a-Luck · потёртая кость", "saloon_detail", "02_chuck_a_luck"),
         a("Big Six · матовые сектора", "saloon_detail", "03_gaming_alcove")],
    ])


if __name__ == "__main__":
    if sys.argv[1:] == ["--only-matteo"]:
        matteo_sheet()
    else:
        main()
