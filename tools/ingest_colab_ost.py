"""Verify and master the eight supplied ACE-Step WAVs without extracting the ZIP.

Run with .venv-tools/Scripts/python.exe tools/ingest_colab_ost.py.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
from pathlib import Path
import zipfile

import numpy as np
from scipy import signal
from scipy.io import wavfile

RATE = 44_100
OVERLAP = 3 * RATE
TRACKS = (
    "sbr_black_creek_day_quiet", "sbr_black_creek_day_full", "sbr_frontier_ride_theme",
    "nier_dawn_vocalise", "saloon_parlor_waltz_nier", "chapel_harmonium_choir",
    "night2_nier_wire_quiet", "night3_nier_elegy_pressure",
)
GRID = ((92, 4), (92, 4), (108, 4), (72, 3), (84, 3), (64, 4), (60, 4), (60, 4))


def db(value: float) -> float:
    return float(20 * np.log10(max(value, 1e-12)))


def rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(x * x)))


def read_pack(source: Path):
    def validate(read):
        manifest = json.loads(read("manifest.json"))
        if (manifest["model_id"], manifest["license"].lower(), manifest["harmonic_key"]) != (
                "ACE-Step/acestep-v15-xl-turbo-diffusers", "mit", "D minor"):
            raise ValueError("Unexpected source provenance")
        rows = {row["filename"]: row for row in manifest["tracks"]}
        for i, (name, (bpm, beats)) in enumerate(zip(TRACKS, GRID)):
            filename = name + ".wav"
            row = rows[filename]
            raw = read(filename)
            if (row["seed"], row["bpm"], row["timesignature"], row["keyscale"],
                hashlib.sha256(raw).hexdigest()) != (18911 + i, bpm, f"{beats}/4", "D minor", row["sha256"]):
                raise ValueError(f"Source metadata or SHA-256 mismatch: {filename}")
            rate, pcm = wavfile.read(io.BytesIO(raw))
            if rate != 48_000 or pcm.ndim != 2 or pcm.shape[1] != 2 or pcm.dtype != np.int16:
                raise ValueError(f"Expected 48 kHz PCM16 stereo: {filename}")
            yield row, signal.resample_poly(pcm.astype(np.float64) / 32768, 147, 160, axis=0)
    archive = source if source.is_file() else source / "form19_music_pack.zip"
    if archive.is_file():
        with zipfile.ZipFile(archive) as pack:
            return list(validate(pack.read))
    return list(validate(lambda name: (source / name).read_bytes()))


def period_for(track_sizes, indexes, bpm, beats):
    available = min(track_sizes[i] for i in indexes) - OVERLAP
    bar = RATE * 60 * beats / bpm
    return round(math.floor(available / bar) * bar)


def loop_clip(x, period):
    if period < OVERLAP or len(x) < period + OVERLAP:
        raise ValueError("Track is too short for the requested overlap")
    angle = np.linspace(0, np.pi / 2, OVERLAP)[:, None]
    # Tail continues naturally from the last sample of the output. At the end
    # of the overlap the head continues into the unprocessed middle section.
    blend = x[period:period + OVERLAP] * np.cos(angle) + x[:OVERLAP] * np.sin(angle)
    return np.concatenate((blend, x[OVERLAP:period]))


def night_cut(x):
    freq = np.fft.rfftfreq(len(x), 1 / RATE)
    low = np.clip((freq - 800) / 300, 0, 1)
    high = np.clip((5600 - freq) / 800, 0, 1)
    gain = 10 ** (-16 / 20 * (0.5 - 0.5 * np.cos(np.pi * low * high)))
    # Periodic filtering avoids imposing a new edge at the loop boundary.
    return np.fft.irfft(np.fft.rfft(x, axis=0) * gain[:, None], n=len(x), axis=0)


def master(x, target, ceiling):
    gain = 10 ** (target / 20) / rms(x)
    peak = 10 ** (ceiling / 20)
    y = x * gain
    if np.max(np.abs(y)) <= peak:
        return y
    # Monotonic soft limiting. Solve for RMS after the limiter, not before it.
    lo, hi = gain, gain * 4
    for _ in range(25):
        trial = (lo + hi) / 2
        y = peak * np.tanh(x * trial / peak)
        if db(rms(y)) < target:
            lo = trial
        else:
            hi = trial
    return y


def ingest(source: Path, output: Path, report: Path, ride_loop: bool = False):
    pack = read_pack(source)
    sizes = [len(x) for _, x in pack]
    output.mkdir(parents=True, exist_ok=True)
    report.parent.mkdir(parents=True, exist_ok=True)
    notes = []
    for i, (row, x) in enumerate(pack):
        bpm, beats = GRID[i]
        looping = i != 2 or ride_loop
        b, a = signal.iirnotch(60, 8, RATE)
        x = signal.filtfilt(b, a, x, axis=0)
        x = signal.sosfiltfilt(signal.butter(2, 42, 'highpass', fs=RATE, output='sos'), x, axis=0)
        if looping:
            family = (0, 1) if i < 2 else (6, 7) if i >= 6 else (i,)
            period = period_for(sizes, family, bpm, beats)
            x = loop_clip(x, period)
        else:
            ramp = (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, OVERLAP)))[:, None]
            x[:OVERLAP] *= ramp
            x[-OVERLAP:] *= ramp[::-1]
        night = i >= 6
        # Night gain is strictly linear after the band cut so that a
        # nonlinear limiter cannot add harmonics back into the wire band.
        if night:
            x = night_cut(x)
            x *= min(10 ** (-24.5 / 20) / rms(x), 10 ** (-6.0 / 20) / np.max(np.abs(x)))
        else:
            x = master(x, -20.25, -2.5)
        pcm = np.rint(x * 32767).astype('<i2')
        filename = row['filename']
        wavfile.write(output / filename, RATE, pcm)
        p = pcm.astype(np.float64) / 32768
        notes.append(dict(filename=filename, seed=row['seed'], bpm=bpm, meter=row['timesignature'],
                          source_sha256=row['sha256'], mastered_sha256=hashlib.sha256((output / filename).read_bytes()).hexdigest(),
                          loop=looping, frames=len(pcm), seconds=len(pcm) / RATE,
                          rms_dbfs=db(rms(p)), peak_dbfs=db(np.max(np.abs(p))),
                          seam_dbfs=db(np.max(np.abs(p[0] - p[-1])))))
    report.write_text(json.dumps(notes, indent=2) + '\n', encoding='utf-8', newline='\n')
    for row in notes:
        print(f"{row['filename']}: {row['frames']} frames, RMS {row['rms_dbfs']:.2f}, peak {row['peak_dbfs']:.2f}, seam {row['seam_dbfs']:.1f} dBFS")


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=Path('.dream-loop/music_sources'))
    parser.add_argument('--output', type=Path, default=Path('audio/music'))
    parser.add_argument('--report', type=Path, default=Path('.dream-loop/phase4_audio/ingest.json'))
    parser.add_argument('--ride-loop', action='store_true')
    args = parser.parse_args()
    ingest(args.source, args.output, args.report, args.ride_loop)
