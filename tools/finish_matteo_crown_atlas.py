"""Grade the crown and temples from the actual mesh's UV triangles, without a re-export."""
from io import BytesIO
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "assets/models/npc/father_matteo.glb"
ATLAS = MODEL.with_name("father_matteo_atlas_256.png")
BASE = ROOT / ".dream-loop/goal_de_slop"


def unpack(raw):
    assert raw[:8] == b"glTF\x02\x00\x00\x00"
    size, tag = struct.unpack_from("<I4s", raw, 12)
    assert tag == b"JSON"
    length, tag = struct.unpack_from("<I4s", raw, size + 20)
    assert tag == b"BIN\x00"
    data = raw[size + 28:]
    assert len(data) == length
    return json.loads(raw[20:size + 20]), data


def accessor(doc, data, index):
    spec = doc["accessors"][index]
    view = doc["bufferViews"][spec["bufferView"]]
    dims = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[spec["type"]]
    dtype = np.dtype({5123: "<u2", 5125: "<u4", 5126: "<f4"}[spec["componentType"]])
    offset = view.get("byteOffset", 0) + spec.get("byteOffset", 0)
    return np.ndarray((spec["count"], dims), dtype=dtype, buffer=data, offset=offset,
                      strides=(view.get("byteStride", dims*dtype.itemsize), dtype.itemsize))


def smooth(lo, hi, value):
    t = np.clip((value-lo)/(hi-lo), 0, 1)
    return t*t*(3-2*t)


def coverage(doc, data, size):
    """Rasterize texel centers in the crown chart and the hair crossing the face chart."""
    hair = np.zeros((size,size))
    keep = np.zeros_like(hair)
    for primitive in doc["meshes"][0]["primitives"]:
        attr = primitive["attributes"]
        vertices = accessor(doc, data, attr["POSITION"])
        uvs = accessor(doc, data, attr["TEXCOORD_0"])*size
        tris = accessor(doc, data, primitive["indices"]).reshape(-1,3)
        for tri in tris:
            points = vertices[tri]
            uv = uvs[tri]
            if points[:,1].max() < 1.66 or uv[:,1].min() > 103:
                continue
            lo = np.maximum(0,np.floor(uv.min(0)).astype(int))
            hi = np.minimum(size,np.ceil(uv.max(0)).astype(int))
            grid_y, grid_x = np.mgrid[lo[1]:hi[1],lo[0]:hi[0]]
            if not grid_x.size:
                continue
            transform = np.stack((uv[1]-uv[0],uv[2]-uv[0]),axis=1)
            if abs(np.linalg.det(transform)) < 0.0001:
                continue
            at = np.stack((grid_x+.5,grid_y+.5),axis=-1)
            v, w = ((at-uv[0]) @ np.linalg.inv(transform).T).transpose(2,0,1)
            inside = (v >= 0) & (w >= 0) & (v+w <= 1)
            x, y, z = (points[0] + v[...,None]*(points[1]-points[0])
                       + w[...,None]*(points[2]-points[0])).transpose(2,0,1)
            if uv[:,0].mean() > 115:
                # Hair chart. Stop above the ears, with a feather down the nape/temple edge.
                weight = smooth(1.680,1.707,y)
            else:
                # Sideburn/temple polygons share the face chart. Keep the ear, brow and forehead.
                side = smooth(.062,.079,abs(x)) * (1-smooth(.104,.133,z))
                temple = side * smooth(1.716,1.742,y)
                # The fringe belongs to hair even where its UV island is in the face chart.
                fringe = smooth(1.749,1.770,y) * (1-smooth(.138,.160,z))
                weight = np.maximum(temple,fringe)
                old = keep[grid_y,grid_x]
                keep[grid_y,grid_x] = np.maximum(old,np.where(inside,1-weight,0))
            old = hair[grid_y,grid_x]
            hair[grid_y,grid_x] = np.maximum(old,np.where(inside,weight,0))
    # One-texel bleed only into unused UVs, not onto the neighboring skin chart.
    mask = hair * (1-keep)
    grown = np.maximum.reduce([mask, np.roll(mask,1,0), np.roll(mask,-1,0), np.roll(mask,1,1), np.roll(mask,-1,1)])
    return np.maximum(mask, grown*.48*(1-keep))


def main():
    prior = BASE / "matteo-before-owner-fix-atlas.png"
    if not prior.exists():
        prior.write_bytes(ATLAS.read_bytes())
        (BASE/"matteo-before-owner-fix.glb").write_bytes(MODEL.read_bytes())
    old_doc, old_data = unpack((BASE/"matteo-before-owner-fix.glb").read_bytes())
    # Pack from the original model, preserving every original view and its binary bytes.
    original = (BASE/"matteo-before.glb").read_bytes()
    doc, geometry = unpack(original)
    assert old_data[:len(geometry)] == geometry
    old_pixels = np.asarray(Image.open(prior).convert("RGB")).astype(float)
    assert old_pixels.shape == (256,256,3)
    mask = coverage(doc,geometry,256)
    luma = old_pixels @ np.array([.2126,.7152,.0722])
    # Restore the earlier fringe. Only soften the brightest neutral remnants in the hair mask.
    # The additive sunlight is corrected in the chapel, not counterpainted into the atlas.
    target = 36.0 + 9.0 * (1.0 - np.exp(-np.maximum(luma - 36.0, 0) / 43.0))
    color = target[..., None] + np.array([5., 0., -5.])
    amount = mask * smooth(38, 84, luma) * .65
    graded = np.rint(old_pixels * (1 - amount[..., None]) + color * amount[..., None]).astype(np.uint8)
    changed = np.any(graded != old_pixels, axis=-1)
    assert not np.any(changed[mask == 0])
    png = BytesIO()
    Image.fromarray(graded).save(png,format="PNG",optimize=True)
    texture = png.getvalue()
    doc["images"][0].pop("uri")
    doc["images"][0]["bufferView"] = len(doc["bufferViews"])
    doc["bufferViews"].append({"buffer":0,"byteOffset":len(geometry),"byteLength":len(texture)})
    doc["buffers"][0]["byteLength"] = len(geometry)+len(texture)
    header = json.dumps(doc,ensure_ascii=False,separators=(",",":")).encode("utf8")
    header += b" "*(-len(header)%4)
    body = geometry+texture+b"\x00"*(-len(texture)%4)
    output = (struct.pack("<4sII",b"glTF",2,28+len(header)+len(body))
              +struct.pack("<I4s",len(header),b"JSON")+header
              +struct.pack("<I4s",len(body),b"BIN\x00")+body)
    latest, latest_data = unpack(output)
    assert latest_data[:len(geometry)] == old_data[:len(geometry)]
    for key in set(latest)-{"buffers","bufferViews","images"}:
        assert latest[key] == old_doc[key], key
    assert latest["bufferViews"][:-1] == old_doc["bufferViews"][:-1]
    MODEL.write_bytes(output)
    ATLAS.write_bytes(texture)
    # This diagnostic texture is camera-projected in the capture tool, never loaded by gameplay.
    Image.fromarray(np.uint8(mask*255)).save(BASE/"matteo-hair-mask.png")
    print(f"PASS: {changed.sum()} hair/temple texels; {len(geometry)} original mesh and skin bytes identical")


if __name__ == "__main__":
    main()
