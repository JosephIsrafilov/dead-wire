"""Grade two baked PSX atlases locally without changing geometry, eyes, or weights."""
from pathlib import Path
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
# UV-space ellipses: front fringe/hair panel, then the cassock below the white collar.
# The face and pupil chart is x=3..112; only its outside temple edge is graded.
REGIONS = {
    "father_matteo": [((126, 45, 9, 12), 48, (43, 38, 35), .91),
                      ((20, 13, 17, 12), 76, (62, 56, 51), .87),
                      ((49, 140, 27, 22), 60, (44, 42, 42), .89),
                      ((48, 158, 16, 11), 56, (43, 41, 41), .78)],
    "arthur_sterling": [((127, 40, 9, 12), 61, (56, 50, 48), .95),
                        ((86, 21, 12, 12), 130, (103, 92, 86), .76)],
}


def grade(stem: str, source_dir: Path) -> None:
    name = f"{stem}_atlas_256.png"
    with Image.open(source_dir / name) as original:
        image = original.convert("RGB")
    assert image.size == (256, 256)
    for (cx, cy, rx, ry), threshold, tint, strength in REGIONS[stem]:
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                edge = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if edge >= 1:
                    continue
                pixel = image.getpixel((x, y))
                low, high = min(pixel), max(pixel)
                neutral = max(0., min(1., (54 - high + low) / 30))
                if low <= threshold or neutral == 0:
                    continue
                weight = strength * min(1., (1 - edge) * 3) * neutral
                shade = min(24., (low - threshold) * .17)
                image.putpixel((x, y), tuple(round(a * (1 - weight) + (b + shade) * weight)
                                                for a, b in zip(pixel, tint)))
    output = ROOT / 'assets/models/npc' / name
    image.save(output, optimize=True)
    print(output.name)


if __name__ == "__main__":
    before = Path(sys.argv[1]).resolve()
    for character in REGIONS:
        grade(character, before)
