"""Measure the crown on a gameplay frame using a same-camera UV mask render."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

BASE = Path(__file__).resolve().parents[1] / ".dream-loop/goal_de_slop"


def pixels(path):
    with Image.open(BASE / path) as img:
        assert img.size == (1920,1080)
        return np.asarray(img.convert("RGB")).astype(float)


def main():
    stencil = pixels("matteo-final-prior/matteo-projected-mask.png")
    r,g,b = stencil.transpose(2,0,1)
    mask = (r > 130) & (b > 100) & (g < r*.55) & (g < b*.55)
    # Exclude pixels at the silhouette and hairline that mix with skin or the window behind it.
    for dy,dx in ((0,5),(0,-5),(5,0),(-5,0)):
        mask &= np.roll(mask,(dy,dx),(0,1))
    y,x = np.nonzero(mask)
    assert 400 < len(x) < 90000 and x.min() > 350 and x.max() < 1550 and y.max() < 630, (len(x),x.min(),x.max(),y.max())
    # On this three-quarter portrait the actor's right crown is on image-right.
    region = mask & (np.indices(mask.shape)[1] >= (x.min()+x.max())*.5)
    assert region.sum() > 200
    coeff = np.array([.2126,.7152,.0722])
    prior = pixels("matteo-final-prior/01_matteo_crown.png") @ coeff
    filename = sys.argv[1] if len(sys.argv) > 1 else "after/matteo_crown/01_matteo_crown.png"
    after = pixels(filename) @ coeff
    for name, selection in (("right crown", region), ("left crown", mask & ~region), ("visible crown and temples", mask)):
        a, b = prior[selection], after[selection]
        p, q = (np.percentile(values, [50, 90, 95, 99]) for values in (a, b))
        before_bright, after_bright = np.count_nonzero(a > 70), np.count_nonzero(b > 70)
        print(f"{name}: {selection.sum()} pixels; p50/p90/p95/p99 {p.round(2)} -> {q.round(2)} (0-255); "
              f"over 70: {before_bright} -> {after_bright}")
        if name == "right crown":
            assert selection.sum() == 22126 and before_bright == 15877, "Baseline region or frame changed"
            assert after_bright < 1000 and q[1] < 50 and q[2] < 50, "Right crown still overexposed"
        elif name == "left crown":
            assert q[0] > p[0], "The restored fringe should read lighter than the over-darkened version"


if __name__ == "__main__":
    main()
