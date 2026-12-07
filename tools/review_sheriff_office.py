"""Compose the six matched, windowed Phase 5 captures at 1920x1080."""
import json

from PIL import Image, ImageDraw

from review_interior_craft import BASE, BG, FRAME, GOLD, INK, label, texture

TITLES = (
    "01  С порога · контора Буна",
    "02  Дверь, окна и Главная улица",
    "03  Журнал и ориентировка · RU",
    "04  Ориентировка · EN",
    "05  Печь и архив дознания 1885 г.",
    "06  Каземат · день 2",
)


def main():
    before, after = (BASE / f"phase5_{side}" for side in ("before", "after"))
    shots = json.loads((before / "capture.json").read_text("utf8"))
    assert shots == json.loads((after / "capture.json").read_text("utf8")) and len(shots) == len(TITLES)
    assert len({shot["frame"] for shot in shots}) == len(TITLES)
    assert [shot["language"] for shot in shots] == ["ru", "ru", "ru", "en", "ru", "ru"]
    canvas = Image.new("RGB", (1920, 1080), BG)
    draw = ImageDraw.Draw(canvas)
    label(draw, 28, 15, "FORM 19   /   BLACK CREEK   /   1890", 15, GOLD)
    label(draw, 28, 34, "Контора маршала и каменный каземат", 34, INK)
    label(draw, 1889, 43, "PHASE 5   /   ДЕНЬ 2   /   PSX 1", 18, GOLD, "rt")
    draw.line((28, 77, 1892, 77), fill=FRAME, width=2)
    for i, (shot, title) in enumerate(zip(shots, TITLES, strict=True)):
        x = 28 + (i % 2) * 947
        y = 90 + (i // 2) * 319
        label(draw, x, y, title, 24, INK)
        for j, (folder, caption) in enumerate(((before, "ДО"), (after, "ПОСЛЕ"))):
            left, top = x + j * 463, y + 38
            source = texture(folder / f"{shot['frame']}.png")
            assert source.size == (1920, 1080)
            assert shot["psx"] == 1 and shot["day"] == 2
            canvas.paste(source.resize((448, 252), Image.Resampling.LANCZOS), (left, top))
            draw.rectangle((left, top, left+447, top+251), outline=FRAME)
            draw.rectangle((left+9, top+9, left+90, top+35), fill=BG)
            label(draw, left+17, top+12, caption, 17, GOLD)
    label(draw, 1890, 1048, "6 пар · одинаковые камеры и FOV · оригиналы 1920×1080", 15, GOLD, "rt")
    out = BASE / "review/05_sheriff_office_polish.jpg"
    out.parent.mkdir(exist_ok=True)
    canvas.save(out, quality=95, subsampling=0)
    print("PASS: 6 matching cameras, 12 source frames and a 1920x1080 review sheet")


if __name__ == "__main__":
    main()
