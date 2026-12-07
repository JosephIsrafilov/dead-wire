"""Bake the split of raw onion skin followed by a softer, moist bite."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUTPUT = Path(__file__).resolve().parents[1] / "audio/sfx/foley/onion_crunch.wav"


def main() -> None:
    rng = random.Random(1890)
    samples = [0.0] * round(RATE * .282)
    for i in range(25):
        onset = .003 + .00415 * i + rng.uniform(-.0015, .0015)
        fc = rng.uniform(1600, 7200)
        decay = rng.uniform(.0007, .0034)
        gain = rng.uniform(.38, 1) * (1 - .53 * i / 24)
        # Damped, narrow noise-ring responses with independent frequencies and attacks.
        radius = math.exp(-math.pi * rng.uniform(450, 1900) / RATE)
        recurrence = 2 * radius * math.cos(math.tau * fc / RATE)
        y1 = y2 = 0.0
        start = round(onset * RATE)
        for j in range(round(.015 * RATE)):
            t = j / RATE
            y = rng.uniform(-1, 1) * math.exp(-t / decay) + recurrence * y1 - radius ** 2 * y2
            y2, y1 = y1, y
            samples[start + j] += gain * y * min(1.0, t / .0007)

    # Wet layers part slowly and briefly give way to a much quieter second bite.
    wet = 0.0
    for i in range(round(.095 * RATE), len(samples)):
        t = i / RATE
        wet += (rng.uniform(-1, 1) - wet) * .18
        pull = math.exp(-((t - .134) / .027) ** 2) * (.55 + .45 * math.sin(math.tau * 26 * t) ** 2)
        bite = math.exp(-((t - .205) / .014) ** 2)
        samples[i] += wet * (.18 * pull + .28 * bite)

    alpha = math.exp(-math.tau * 650 / RATE)
    for _ in range(2):
        output = previous = 0.0
        for i, value in enumerate(samples):
            output = alpha * (output + value - previous)
            samples[i], previous = output, value
    peak = max(map(abs, samples))
    pcm = [round(0.65 * 32767 * v / peak * min(1.0, (len(samples) - 1 - i) / 600, i / 50))
           for i, v in enumerate(samples)]
    with wave.open(str(OUTPUT), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))


if __name__ == "__main__":
    main()
