"""Pair the seven matched chapel and Matteo captures on one review sheet."""
import json
from PIL import Image, ImageDraw
from review_interior_craft import BASE, BG, FRAME, GOLD, INK, label, texture

TITLES = ("Неф и алтарь", "Алтарь и псалмы · RU", "Гимны и 12-я свеча · EN", "Аналой и рукописи",
          "Маттео · покой", "Маттео · разговор", "Маттео · счёт")


def main():
    before, after = (BASE / f"phase6_{side}" for side in ("before", "after"))
    shots = json.loads((before / "capture.json").read_text("utf8"))
    assert shots == json.loads((after / "capture.json").read_text("utf8")) and len(shots) == 7
    assert shots[2]["language"] == "en" and all(s["psx"] == s["day"] == 1 for s in shots)
    canvas = Image.new("RGB", (1920, 1080), BG)
    draw = ImageDraw.Draw(canvas)
    label(draw, 28, 15, "FORM 19   /   BLACK CREEK   /   1890", 15, GOLD)
    label(draw, 28, 35, "Часовня Св. Иуды и Отец Маттео", 34, INK)
    label(draw, 1890, 43, "PHASE 6   /   ДЕНЬ 1   /   PSX 1", 18, GOLD, "rt")
    draw.line((28, 79, 1892, 79), fill=FRAME, width=2)
    for i, (shot, title) in enumerate(zip(shots, TITLES, strict=True)):
        x = 28 + (i % 2) * 943
        y = 92 + (i // 2) * 235
        label(draw, x, y, f"{i+1:02}  {title}", 23, INK)
        for j, (folder, caption) in enumerate(((before, "ДО"), (after, "ПОСЛЕ"))):
            left, top = x + j * 372, y + 29
            source = texture(folder / f"{shot['frame']}.png")
            assert source.size == (1920, 1080)
            canvas.paste(source.resize((352, 198), Image.Resampling.LANCZOS), (left, top))
            draw.rectangle((left, top, left+351, top+197), outline=FRAME)
            draw.rectangle((left+7, top+7, left+72, top+29), fill=BG)
            label(draw, left+14, top+10, caption, 14, GOLD)
    hands = texture(after / "08_matteo_hands_closeup.png")
    assert hands.size == (1920, 1080)
    label(draw, 971, 797, "08  Кисти и требник · контрольный кадр", 23, INK)
    canvas.paste(hands.resize((352, 198), Image.Resampling.LANCZOS), (971, 826))
    draw.rectangle((971, 826, 1322, 1023), outline=FRAME)
    label(draw, 1890, 1048, "Те же семь камер · отдельные исходники 1920×1080", 15, GOLD, "rt")
    canvas.save(BASE / "review/06_chapel_and_matteo_polish.jpg", quality=95, subsampling=0)
    print("PASS: seven matching camera/pose manifests, fifteen full-size frames, 1920x1080 sheet")


if __name__ == "__main__":
    main()
