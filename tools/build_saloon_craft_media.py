"""Build the Copper Mule's own print stock and comb-and-disc waltz."""
from array import array
from math import exp, pi, sin
from pathlib import Path
import random
import wave

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
PRINT = ROOT / "assets/textures/town_v2/print"
FONT = ROOT / "assets/fonts/oldstandard/OldStandardTT-Bold.ttf"


def font(size):
    return ImageFont.truetype(str(FONT), size)


def paper(name, color, draw_content):
    rng = random.Random(1890)
    image = Image.new("RGB", (256, 256))
    image.putdata([tuple(max(0, component + rng.randrange(-9, 8)) for component in color)
                   for _ in range(256 * 256)])
    draw_content(ImageDraw.Draw(image))
    image.save(PRINT / f"{name}.png")


def chuck(draw):
    draw.rounded_rectangle((14, 71, 242, 183), radius=8, outline="#bea66e", width=4)
    draw.text((128, 101), "CHUCK-A-LUCK", anchor="mm", font=font(23), fill="#d0b781")
    for i in range(6):
        x = 39 + i * 36
        draw.rectangle((x - 16, 126, x + 16, 164), outline="#a38e58", width=2)
        draw.text((x, 148), str(i + 1), anchor="mm", font=font(24), fill="#dfc78e")


def score(draw):
    ink = "#392a22"
    draw.rectangle((23, 18, 232, 237), outline="#796448", width=2)
    draw.text((128, 43), "A CREEK WALTZ", anchor="mm", font=font(22), fill=ink)
    draw.text((128, 64), "TEMPO DI VALSE", anchor="mm", font=font(12), fill=ink)
    for row in range(4):
        y = 85 + row * 35
        for staff_line in range(5):
            draw.line((36, y + staff_line * 4, 219, y + staff_line * 4), fill=ink)
        for measure in range(3):
            x = 49 + measure * 56
            for note in range(4):
                px = x + 11 * note
                py = y + 4 + (note * (row + 1) + measure) % 14
                draw.ellipse((px, py, px + 6, py + 4), fill=ink)
                draw.line((px + 6, py, px + 6, py - 10), fill=ink)
            draw.line((x + 43, y, x + 43, y + 16), fill=ink)


def waltz():
    # Original twelve-bar phrase: melody, alternating bass, two brushed chords.
    bar_notes = [(76, 79, 84), (83, 79, 76), (74, 77, 81), (79, 77, 74),
                 (72, 76, 79), (81, 79, 76), (74, 77, 83), (84, 79, 76),
                 (77, 81, 84), (83, 77, 74), (76, 79, 74), (72, 76, 72)]
    harmony = [(48, 55, 60), (48, 55, 64), (50, 57, 62), (43, 55, 62),
               (48, 55, 60), (45, 57, 60), (43, 55, 59), (48, 55, 64),
               (41, 53, 60), (43, 55, 62), (43, 55, 59), (48, 55, 60)]
    rate = 22050
    beat = 0.49
    samples = [0.0] * round(len(bar_notes) * 3 * beat * rate)

    def strike(note, moment, volume):
        frequency = 440.0 * 2 ** ((note - 69) / 12)
        start = round(moment * rate)
        for i in range(round(rate * 1.16)):
            age = i / rate
            phase = 2 * pi * frequency * age
            tone = sin(phase) + 0.30 * sin(2.005 * phase) * exp(-5 * age) + 0.13 * sin(4.17 * phase) * exp(-10 * age)
            samples[(start + i) % len(samples)] += volume * min(1.0, age * 430) * exp(-5.1 * age) * tone

    for m, notes in enumerate(bar_notes):
        bass, low, high = harmony[m]
        for i, note in enumerate(notes):
            time = (m * 3 + i) * beat
            strike(note, time, 0.29 if i == 0 else 0.23)
            if i == 0:
                strike(bass, time + 0.008, 0.24)
            else:
                strike(low, time + 0.012, 0.10)
                strike(high, time + 0.029, 0.08)
    path = ROOT / "audio/sfx/town/symphonion_waltz.wav"
    with wave.open(str(path), "wb") as output:
        output.setparams((1, 2, rate, 0, "NONE", ""))
        output.writeframes(array("h", (int(max(-1, min(1, s)) * 30000) for s in samples)).tobytes())


if __name__ == "__main__":
    paper("saloon_chuck_layout", (58, 69, 51), chuck)
    paper("saloon_piano_score", (188, 166, 120), score)
    waltz()
