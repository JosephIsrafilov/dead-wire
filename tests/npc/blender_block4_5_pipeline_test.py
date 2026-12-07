"""Run with Blender --background --python-exit-code 1 --python <this file>."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from build_psx_npc_v3 import _dilate_uv_margins, arm_region, arm_sep_x, scan_arm_gaps


landmarks = {
    "protected_hands": True,
    "height": 1.84,
    "brim_z": 3.68,
    "hands": {"R": {"shoulder": [.20, 0, 1.40]}},
    "arm_gap_samples": [(.90, .25), (1.10, .20)],
}
assert abs(arm_sep_x(1.0, landmarks) - .225) < 1e-6
assert arm_region(.27, 1.0, landmarks)
assert not arm_region(.18, 1.0, landmarks)
assert not arm_region(.3, .2, landmarks)
print("PASS: measured gap separates narrow arm from coat and lower body")

# Top-down scan must keep arm gaps at 0.51..0.63 and ignore thigh gap below arms at 0.39..0.43
mock_pts = []
for f in (0.63, 0.59, 0.55, 0.51):
    z = 1.8 * f
    sep = 0.22 + (0.63 - f) * 0.8
    for sign in (-1.0, 1.0):
        mock_pts.extend([(sign * 0.14, 0.0, z), (sign * (sep + 0.08), 0.0, z)])
for f in (0.43, 0.39):
    z = 1.8 * f
    for sign in (-1.0, 1.0):
        mock_pts.extend([(sign * 0.08, 0.0, z), (sign * 0.16, 0.0, z)])
gaps = scan_arm_gaps(np.array(mock_pts, dtype=np.float32), 1.8)
assert len(gaps) == 4 and gaps[0][0] > 0.88
print("PASS: top-down monotonic gap scan ignores inner-thigh gaps below arms")

diffuse = np.zeros((256, 256, 3), dtype=np.float32)
ao = np.zeros((256, 256, 1), dtype=np.float32)
mask = np.zeros((256, 256), dtype=np.float32)
mask[5, 139] = 1
diffuse[5, 139] = 1
dilated, _ = _dilate_uv_margins(diffuse, ao, mask, iters=20)
assert not np.any(dilated[:31, 140:])
assert np.any(dilated[:31, :140])
print("PASS: UV dilation leaves reserved prop strip untouched")
