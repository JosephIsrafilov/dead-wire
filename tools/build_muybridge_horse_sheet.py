"""Extract all twelve frames of Muybridge's 1878 card (public domain).

Pass the 1536x952 scan downloaded from:
https://commons.wikimedia.org/wiki/File:The_Horse_in_Motion.jpg
Source holding: Library of Congress, https://hdl.loc.gov/loc.pnp/cph.3a45870
"""
import argparse
from collections import deque
from pathlib import Path

from PIL import Image

FRAME_SIZE = (96, 52)
COLS = ((32, 382), (404, 754), (776, 1127), (1151, 1501))
ROWS = (34, 277, 519)
OUTPUT = Path(__file__).resolve().parents[1] / 'assets/ui/muybridge_horse_1878_strip.png'


def isolate(photo: Image.Image, threshold: int) -> Image.Image:
    """Keep the photographic subject connected to the horse's torso."""
    px = photo.load()
    width, height = photo.size
    x0 = min(range(width // 3, 5 * width // 6), key=lambda x: px[x, 102])
    queue = deque([(x0, 102)])
    subject = Image.new('L', photo.size)
    mask = subject.load()
    seen = set()
    while queue:
        x, y = queue.popleft()
        if (x, y) in seen or not (0 <= x < width and 0 <= y < height):
            continue
        seen.add((x, y))
        value = px[x, y]
        if value >= threshold:
            continue
        mask[x, y] = min(255, (threshold - value) * 16)
        queue.extend(((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))
    bounds = subject.getbbox()
    if bounds is None or any((bounds[0] == 0, bounds[2] >= width, bounds[3] >= height)):
        raise ValueError(f'Subject was clipped or joined to the plate border: {bounds}')
    return subject


def build(source: Path, output: Path = OUTPUT) -> None:
    card = Image.open(source).convert('L')
    if card.size != (1536, 952):
        raise ValueError('Use the full-resolution original scan from the file page')
    strip = Image.new('RGBA', (FRAME_SIZE[0] * 12, FRAME_SIZE[1]))
    for i in range(12):
        left, right = COLS[i % 4]
        top = ROWS[i // 4]
        threshold = 96 if i in (0, 6, 9, 11) else 119
        photo = card.crop((left, top, right, top + 225))
        if i == 11:
            # A scratch connects the plate gutter to the rear hoof; mask the gutter.
            photo.paste(255, (0, 0, 29, photo.height))
        subject = isolate(photo, threshold)
        x1, _, x2, _ = subject.getbbox()
        # Register to a common ground line, keeping the aerial phases above it.
        mid = (x1 + x2) // 2
        subject = subject.crop((mid - 208, 0, mid + 208, 225))
        alpha = subject.resize(FRAME_SIZE, Image.Resampling.LANCZOS)
        silhouette = Image.new('RGBA', alpha.size, (224, 193, 142))
        silhouette.putalpha(alpha)
        strip.alpha_composite(silhouette, (i * FRAME_SIZE[0], 0))
    output.parent.mkdir(parents=True, exist_ok=True)
    strip.save(output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    args = parser.parse_args()
    build(args.source)
