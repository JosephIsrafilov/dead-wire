"""Compose Sterling's matched 1920x1080 owner review sheets."""
import json
import sys
from PIL import Image, ImageDraw, ImageOps
from review_interior_craft import BASE, BG, FRAME, GOLD, INK, label, texture

GRIP_FIX = "--grip-fix" in sys.argv
BEFORE = BASE / ("sterling_fix_before" if GRIP_FIX else "sterling_rework_before/matched")
AFTER = BASE / ("sterling_fix_after" if GRIP_FIX else "sterling_rework_after")
REVIEW = BASE / "review"


def compare(draw, canvas, stem, title, at, size, crop=None):
    x, y = at
    w, h = size
    label(draw, x, y, title, 19, INK)
    for i, (folder, legend) in enumerate(((BEFORE, "БЫЛО"), (AFTER, "СТАЛО"))):
        left = x + i * (w + 8)
        im = texture(folder / (stem + ".png"))
        assert im.size == (1920, 1080)
        if crop:
            im = im.crop(crop)
        im = ImageOps.contain(im, (w, h), Image.Resampling.LANCZOS)
        px, py = left + (w - im.width) // 2, y + 25
        canvas.paste(im, (px, py))
        draw.rectangle((px, py, px + im.width, py + im.height), outline=FRAME)
        draw.rectangle((px + 4, py + 4, px + 72, py + 24), fill=BG)
        label(draw, px + 9, py + 5, legend, 13, GOLD)


def layout(subtitle):
    canvas = Image.new("RGB", (1920, 1080), BG)
    draw = ImageDraw.Draw(canvas)
    label(draw, 26, 13, "FORM 19 / BC&W / АРТУР СТЕРЛИНГ", 16, GOLD)
    label(draw, 26, 37, subtitle, 32, INK)
    draw.line((26, 80, 1894, 80), fill=FRAME, width=2)
    return canvas, draw


def main():
    assert json.loads((BEFORE / "sterling_capture.json").read_text("utf8")) == json.loads(
        (AFTER / "sterling_capture.json").read_text("utf8"))
    canvas, d = layout("Голова, кисти и хват гроссбуха")
    for i, (angle, name) in enumerate(((0, "Фронт"), (45, "Три четверти"), (90, "Профиль"), (180, "Затылок"))):
        compare(d, canvas, f"head_{angle:03d}", f"{angle}° · {name}", (26 + i * 472, 94), (224, 310),
                (616, 94, 1304, 974))
    for row, (side, side_ru) in enumerate((("left", "Левая · хват"), ("right", "Правая"))):
        for col, (beat, beat_ru) in enumerate((("idle", "Покой"), ("talk", "Разговор"), ("react", "Реакция"))):
            compare(d, canvas, f"hand_{side}_{beat}", f"{side_ru} / {beat_ru}",
                    (26 + col * 631, 444 + row * 311), (299, 273), (440, 72, 1472, 1008))
    canvas.save(REVIEW / "02c_sterling_head_and_hands_rework.jpg", quality=95, subsampling=0)
    canvas, d = layout("У стола: покой, разговор, реакция")
    for i, (stem, name, crop) in enumerate((
        ("01_bcw_walls_and_sterling", "Общий план BC&W", None),
        ("stance_idle", "Покой · в полный рост", (490, 40, 1460, 1040)),
        ("stance_talk", "Разговор", (490, 40, 1460, 1040)),
        ("stance_react", "Реакция", (490, 40, 1460, 1040)),
    )):
        compare(d, canvas, stem, name, (26 + i % 2 * 949, 96 + i // 2 * 482), (450, 431), crop)
    canvas.save(REVIEW / "02b_sterling_desk_refine.jpg", quality=95, subsampling=0)


if __name__ == "__main__":
    main()
