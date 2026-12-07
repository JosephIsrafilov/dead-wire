"""Compare the eye, lens and aim records before composing the P1B review."""
import json
from PIL import Image, ImageDraw
from review_interior_craft import BASE, BG, FRAME, GOLD, INK, label, texture

GROUPS = (
    ("Затылок", "03_sterling_back_head"),
    ("Профиль", "03b_sterling_side_head"),
    ("Папка в покое", "02_sterling_front_grip"),
    ("Жест в разговоре", "04_sterling_talk_react"),
    ("Ответ на возражение", "04b_sterling_react"),
    ("Проход у почты", "05_miller_postal_aisle"),
    ("Повозка · прилавок", "06_flint_wagon_front_wheels"),
    ("Повозка · задний борт", "07_flint_wagon_rear_wheels"),
)


def main():
    before, after = (BASE / f"p1b_p2_{phase}" for phase in ("before", "after"))
    scenes = json.loads((before / "capture.json").read_text("utf8"))
    assert len(scenes) == 9 and scenes == json.loads((after / "capture.json").read_text("utf8"))
    canvas = Image.new("RGB", (1920, 1080), BG)
    draw = ImageDraw.Draw(canvas)
    label(draw, 22, 13, "FORM 19  /  BLACK CREEK  /  1890", 17, GOLD)
    label(draw, 22, 36, "Стерлинг и правки после прогулки", 34, INK)
    label(draw, 1898, 29, "ПАКЕТ 1B  /  СРАВНЕНИЕ", 21, GOLD, "rt")
    # A 4×2 grid of shot pairs; keep the small subjects large by cropping both sides identically.
    for i, (name, stem) in enumerate(GROUPS):
        x = 22 + (i % 4) * 473
        y = 84 + (i // 4) * 493
        label(draw, x, y, name, 18, INK)
        for slot, folder, caption in ((0, before, "ДО"), (1, after, "ПОСЛЕ")):
            frame = texture(folder / f"{stem}.png")
            assert frame.size == (1920, 1080)
            if i <= 4:
                frame = frame.crop((480, 40, 1440, 938))
            else:
                frame = frame.crop((170, 110, 1750, 1010))
            frame.thumbnail((452, 210), Image.Resampling.LANCZOS)
            top = y + 28 + slot * 221
            left = x + (452 - frame.width) // 2
            canvas.paste(frame, (left, top))
            draw.rectangle((left, top, left + frame.width, top + frame.height), outline=FRAME)
            draw.rectangle((left + 6, top + 6, left + 65, top + 26), fill=BG)
            label(draw, left + 11, top + 8, caption, 13, GOLD)
    output = BASE / "review/01b_playtest_hotfixes_and_sterling.jpg"
    canvas.save(output, quality=95, subsampling=0)
    assert texture(output).size == (1920, 1080)
    print("PASS: 9 matched capture records; 8 pairs on the 1920x1080 review sheet")


if __name__ == "__main__":
    main()
