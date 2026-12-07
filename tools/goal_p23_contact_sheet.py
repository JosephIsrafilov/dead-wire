"""Compose a 1920x1080 contact sheet from numbered windowed capture frames."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def main():
    source, output, heading = sys.argv[1:4]
    frames = sorted(Path(source).glob("0*.png"))
    if len(frames) not in (2, 4, 5, 6):
        raise SystemExit(f"expected 2 or 4–6 numbered proof frames, got {len(frames)}")
    cols = 3 if len(frames) >= 5 else 2
    width = 600 if cols == 3 else 850
    height = round(width * 9 / 16)
    x0 = (1920 - (cols * width + (cols - 1) * 21)) // 2
    rows = (len(frames) + cols - 1) // cols
    y0 = (1080 - rows * (height + 36)) // 2 + 18
    sheet = Image.new("RGB", (1920, 1080), "#181511")
    draw = ImageDraw.Draw(sheet)
    draw.text((x0, max(12, y0 - 30)), heading, fill="#ebe2ce")
    for i, frame in enumerate(frames):
        x, y = x0 + (i % cols) * (width + 21), y0 + (i // cols) * (height + 36)
        with Image.open(frame) as image:
            if image.size != (1920, 1080):
                raise SystemExit(f"bad capture dimensions: {frame}: {image.size}")
            sheet.paste(image.resize((width, height), Image.Resampling.LANCZOS), (x, y))
        draw.text((x, y + height + 7), frame.stem.replace("_", " "), fill="#e5c788")
    sheet.save(output, quality=95)


if __name__ == "__main__":
    main()
