"""Lay out verified 1920×1080 gameplay frames without stretching them."""
from pathlib import Path
import argparse

from PIL import Image, ImageDraw, ImageFont

SIZE = (1920, 1080)
FONT = Path(__file__).resolve().parents[1] / "assets/fonts/oldstandard/OldStandardTT-Regular.ttf"


def compose(source, output, title, pair_last=False, compare_with=None, cols=None):
    paths = sorted(source.glob("[0-9][0-9]_*.png"))
    if not paths or pair_last and len(paths) != 7:
        raise ValueError(f"Unexpected number of frames in {source}: {len(paths)}")
    groups = [[p] for p in paths]
    if pair_last:
        groups = groups[:5] + [paths[5:]]
    if compare_with:
        groups = [[compare_with / frame.name, frame] for frame in paths if (compare_with / frame.name).is_file()]
        if not groups:
            raise ValueError("No matching before and after frames")
    columns = cols or (3 if len(groups) <= 9 else 4)
    rows = (len(groups) + columns - 1) // columns
    width = min((SIZE[0] - 96 - (columns - 1) * 20) // columns, (970 // rows - 27) * 16 // 9)
    height = width * 9 // 16
    left = (SIZE[0] - columns * width - (columns - 1) * 20) // 2
    top = (SIZE[1] - (height + 27) * rows) // 2 + 28
    sheet = Image.new("RGB", SIZE, "#201913")
    draw = ImageDraw.Draw(sheet)
    draw.text((left, top - 42), title, fill="#eee0c4", font=ImageFont.truetype(str(FONT), 28))
    caption = ImageFont.truetype(str(FONT), 19)
    for i, group in enumerate(groups):
        x = left + (i % columns) * (width + 20)
        y = top + (i // columns) * (height + 27)
        for j, path in enumerate(group):
            tw = width if len(group) == 1 else (width - 10) // 2
            th = tw * 9 // 16
            with Image.open(path) as frame:
                if frame.size != SIZE:
                    raise ValueError(f"{path} is {frame.size}, expected {SIZE}")
                sheet.paste(frame.convert("RGB").resize((tw, th), Image.Resampling.LANCZOS),
                            (x + j * (tw + 10), y + (height - th) // 2))
        label = group[0].stem.replace("_", " ")
        if compare_with:
            label += "  ·  before / after"
        elif len(group) > 1:
            label = "06–07  ·  Saloon frontage: day / dusk"
        draw.text((x, y + height + 3), label, fill="#ebcf9e", font=caption)
    output.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output, quality=94, subsampling=0)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("title")
    parser.add_argument("--pair-last", action="store_true")
    parser.add_argument("--compare-with", type=Path)
    parser.add_argument("--columns", type=int)
    args = parser.parse_args()
    compose(args.source, args.output, args.title, args.pair_last, args.compare_with, args.columns)
