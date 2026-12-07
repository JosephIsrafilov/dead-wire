"""Grade Sterling's nape by mesh UV coverage; never re-export the humanoid."""
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import struct
import sys

import numpy as np
from PIL import Image

from finish_matteo_crown_atlas import accessor, smooth, unpack

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "assets/models/npc/arthur_sterling.glb"
ATLAS = MODEL.with_name("arthur_sterling_atlas_256.png")
BASE = ROOT / ".dream-loop/goal_overhaul"
BACKUP = BASE / "sterling-before-atlas-fix.glb"
PRIOR_ATLAS = BACKUP.with_suffix(".png")
SIZE = 256


def coverage(doc, data):
    hair = np.zeros((SIZE, SIZE))
    keep = np.zeros_like(hair, dtype=bool)
    used = np.zeros_like(keep)
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            attr = primitive["attributes"]
            vertices = accessor(doc, data, attr["POSITION"])
            uvs = accessor(doc, data, attr["TEXCOORD_0"]) * SIZE
            for tri in accessor(doc, data, primitive["indices"]).reshape(-1, 3):
                uv = uvs[tri]
                lo = np.maximum(0, np.floor(uv.min(0)).astype(int))
                hi = np.minimum(SIZE, np.ceil(uv.max(0)).astype(int))
                y, x = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
                matrix = np.stack((uv[1] - uv[0], uv[2] - uv[0]), axis=1)
                if not x.size or abs(np.linalg.det(matrix)) < 1e-5:
                    continue
                at = np.stack((x + .5, y + .5), axis=-1)
                v, w = ((at - uv[0]) @ np.linalg.inv(matrix).T).transpose(2, 0, 1)
                inside = (v >= 0) & (w >= 0) & (v + w <= 1)
                positions = vertices[tri]
                px, py, pz = (positions[0] + v[..., None] * (positions[1] - positions[0])
                              + w[..., None] * (positions[2] - positions[0])).transpose(2, 0, 1)
                # Model faces +Z. The light band is on the rear UV chart, behind the ears.
                chart = x >= 94
                back = 1 - smooth(.022, .054, pz)
                ear = smooth(.065, .085, abs(px)) * smooth(-.035, .005, pz)
                hairline = 1.692 + .028 * smooth(-.050, .040, pz)
                weight = chart * back * (1 - ear) * smooth(hairline, hairline + .018, py)
                used[y, x] |= inside
                keep[y, x] |= inside & (~chart | (py < 1.692) | (pz >= .054) | (ear > .65))
                hair[y, x] = np.maximum(hair[y, x], np.where(inside, weight, 0))
    return hair * ~keep, used


def verify(original, output, texture):
    before, geometry = unpack(original)
    after, body = unpack(output)
    assert set(before) == set(after)
    assert {k: v for k, v in after.items() if k not in {"buffers", "bufferViews", "images"}} == {
        k: v for k, v in before.items() if k not in {"buffers", "bufferViews", "images"}}
    assert len(before["skins"][0]["joints"]) == 23
    assert after["bufferViews"][:-1] == before["bufferViews"]
    assert body[:len(geometry)] == geometry
    view = after["bufferViews"][-1]
    assert view == {"buffer": 0, "byteOffset": len(geometry), "byteLength": len(texture)}
    assert body[len(geometry):len(geometry) + len(texture)] == texture
    assert after["images"][0]["bufferView"] == len(before["bufferViews"])
    print(f"PASS: {len(geometry)} original binary bytes, all geometry views and 23 rig joints identical")
    print(f"Sterling SHA-256: {sha256(original).hexdigest()} -> {sha256(output).hexdigest()}")


def main():
    if "--verify" in sys.argv:
        verify(BACKUP.read_bytes(), MODEL.read_bytes(), ATLAS.read_bytes())
        return
    if not BACKUP.exists() and not PRIOR_ATLAS.exists():
        BACKUP.write_bytes(MODEL.read_bytes())
        PRIOR_ATLAS.write_bytes(ATLAS.read_bytes())
    original = BACKUP.read_bytes()
    doc, geometry = unpack(original)
    assert len(doc["images"]) == 1 and doc["images"][0]["uri"] == ATLAS.name
    pixels = np.asarray(Image.open(PRIOR_ATLAS).convert("RGB"), dtype=float)
    assert pixels.shape == (SIZE, SIZE, 3)
    mask, used = coverage(doc, geometry)
    luma = pixels @ np.array([.2126, .7152, .0722])
    amount = mask * smooth(29, 76, luma)
    dark = 25 + 14 * (1 - np.exp(-np.maximum(luma - 25, 0) / 90))
    resin = dark[..., None] + np.array([3, 0, -2])
    graded = pixels * (1 - amount[..., None]) + resin * amount[..., None]
    # Carry the adjacent hair color one texel into unused chart padding, never into skin.
    hair_colors = graded.copy()
    for axis, delta in ((0, -1), (0, 1), (1, -1), (1, 1)):
        bleed = (np.roll(amount, delta, axis) > .28) & ~used
        bleed[[0, -1], :] = False
        bleed[:, [0, -1]] = False
        graded[bleed] = np.roll(hair_colors, delta, axis)[bleed]
    graded = np.uint8(np.rint(graded))
    changed = np.any(graded != pixels, axis=-1)
    assert np.any(changed & used) and not np.any(changed & used & (mask == 0))
    png = BytesIO()
    Image.fromarray(graded).save(png, format="PNG", optimize=True)
    texture = png.getvalue()
    doc["images"][0].pop("uri")
    doc["images"][0]["bufferView"] = len(doc["bufferViews"])
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(geometry), "byteLength": len(texture)})
    doc["buffers"][0]["byteLength"] = len(geometry) + len(texture)
    header = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode("utf8")
    header += b" " * (-len(header) % 4)
    body = geometry + texture + b"\x00" * (-len(texture) % 4)
    output = (struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(body))
              + struct.pack("<I4s", len(header), b"JSON") + header
              + struct.pack("<I4s", len(body), b"BIN\x00") + body)
    verify(original, output, texture)
    MODEL.write_bytes(output)
    ATLAS.write_bytes(texture)
    print(f"PASS: {np.sum(changed & used)} covered hair texels and {np.sum(changed & ~used)} padding texels")


if __name__ == "__main__":
    main()
