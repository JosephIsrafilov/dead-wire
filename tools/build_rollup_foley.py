"""Build roll-up ritual Foley WAVs from registered CC0 recordings in assets/third_party/rollup_audio_cc0/."""

import argparse
from pathlib import Path
import re
import shutil
import subprocess

RATE = 48_000
ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "third_party" / "rollup_audio_cc0"
FOLEY_DIR = ROOT / "audio" / "sfx" / "foley"
OUT = ROOT / "assets" / "audio" / "sfx"
_WINGET_FFMPEG = Path.home() / "AppData/Local/Microsoft/WinGet/Links/ffmpeg.exe"
FFMPEG = str(_WINGET_FFMPEG) if _WINGET_FFMPEG.exists() else (shutil.which("ffmpeg") or "ffmpeg")


def _measure_max_volume(path: Path) -> float:
    res = subprocess.run(
        [FFMPEG, "-hide_banner", "-i", str(path), "-af", "volumedetect", "-f", "null", "NUL"],
        capture_output=True,
        text=True,
        check=True,
    )
    match = re.search(r"max_volume:\s*([-\d.]+)\s*dB", res.stderr)
    if not match:
        raise RuntimeError(f"volumedetect failed for {path}: {res.stderr}")
    return float(match.group(1))


def _normalize_peak(src: Path, dst: Path, target_peak_db: float) -> None:
    peak = _measure_max_volume(src)
    gain = target_peak_db - peak
    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(src),
            "-af", f"volume={gain:.2f}dB",
            "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le",
            str(dst),
        ],
        check=True,
    )


def build_match_strike() -> None:
    tmp = OUT / "_tmp_match.wav"
    dst = OUT / "sfx_match_strike.wav"
    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-ss", "4.23", "-t", "0.58",
            "-i", str(SRC / "bsb_1271.flac"),
            "-af", "highpass=f=120,lowpass=f=9000,afade=t=in:st=0:d=0.004,afade=t=out:st=0.40:d=0.18",
            "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le",
            str(tmp),
        ],
        check=True,
    )
    _normalize_peak(tmp, dst, -9.0)
    tmp.unlink(missing_ok=True)


def build_cig_exhale() -> None:
    tmp = OUT / "_tmp_exhale.wav"
    dst = OUT / "sfx_cig_exhale.wav"
    # Blend gentle dry tobacco/paper ember (bsb_2132) into a soft warm exhale (bsb_1405, after lip plosive).
    filter_complex = (
        "[0:a]atrim=start=0.12:duration=0.62,asetpts=PTS-STARTPTS,"
        "highpass=f=240,lowpass=f=2900,volume=-7.5dB,"
        "afade=t=in:st=0:d=0.06,afade=t=out:st=0.38:d=0.24[ember];"
        "[1:a]atrim=start=2.30:duration=1.18,asetpts=PTS-STARTPTS,"
        "highpass=f=145,lowpass=f=2300,volume=0dB,"
        "afade=t=in:st=0:d=0.20,afade=t=out:st=0.72:d=0.46,"
        "adelay=220|220[breath];"
        "[ember][breath]amix=inputs=2:duration=longest:normalize=0"
    )
    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(SRC / "bsb_2132.flac"),
            "-i", str(SRC / "bsb_1405.flac"),
            "-filter_complex", filter_complex,
            "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le",
            str(tmp),
        ],
        check=True,
    )
    _normalize_peak(tmp, dst, -14.0)
    tmp.unlink(missing_ok=True)


def build_cig_stub_out() -> None:
    tmp = OUT / "_tmp_stub.wav"
    dst = OUT / "sfx_cig_stub_out.wav"
    # Double twist ember crush (bsb_2132 peak window) + heavily damped cast-brass dish tap.
    filter_complex = (
        "[0:a]atrim=start=0.38:duration=0.26,asetpts=PTS-STARTPTS,"
        "highpass=f=300,lowpass=f=3600,afade=t=in:st=0:d=0.014,afade=t=out:st=0.13:d=0.13,"
        "adelay=30|30[crush1];"
        "[0:a]atrim=start=0.66:duration=0.34,asetpts=PTS-STARTPTS,"
        "highpass=f=260,lowpass=f=3100,volume=-1.5dB,"
        "afade=t=in:st=0:d=0.016,afade=t=out:st=0.16:d=0.18,adelay=230|230[crush2];"
        "[1:a]atrim=start=0.0:duration=0.20,asetpts=PTS-STARTPTS,"
        "asetrate=44100*0.56,aresample=48000,highpass=f=150,lowpass=f=2000,"
        "volume=-9.5dB,afade=t=in:st=0:d=0.004,afade=t=out:st=0.05:d=0.15,"
        "adelay=25|25[brass];"
        "[crush1][crush2][brass]amix=inputs=3:duration=longest:normalize=0,"
        "apad=pad_dur=0.10,atrim=0:0.68"
    )
    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(SRC / "bsb_2132.flac"),
            "-i", str(FOLEY_DIR / "cup_clink_2.wav"),
            "-filter_complex", filter_complex,
            "-ac", "1", "-ar", str(RATE), "-c:a", "pcm_s16le",
            str(tmp),
        ],
        check=True,
    )
    _normalize_peak(tmp, dst, -13.0)
    tmp.unlink(missing_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", choices=["all", "stub"], default="all")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if args.only == "all":
        build_match_strike()
        build_cig_exhale()
    build_cig_stub_out()
