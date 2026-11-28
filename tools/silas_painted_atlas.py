"""Build Silas Vance's 256x256 crunchy Mouthwashing x 1890 Frontier PSX atlas.

Assembles hand-painted gouache UV sheets (face, waistcoat, rumpled shirt, stained
striped linen, chunky salt-and-pepper hair, and bruised/veined working hands)
with dedicated graphic collar/ear/brass/glass/whiskey swatches, then applies an
ordered 2x2 Bayer dither + 6-bit frontier palette crunch so every surface shares
one unmistakable Wrong Organ / FORM 19 low-fi pixel identity at 256x256.
"""
from pathlib import Path
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
TEX_DIR = ROOT / ".dream-loop/npc_sources/silas_tex"

# Bottom-up pixel coordinates (x, y, w, h) in a 256x256 PSX nearest-neighbor atlas.
ISLANDS = {
    "face": (0, 128, 128, 128),
    "waistcoat": (128, 192, 64, 64),
    "shirt": (192, 192, 64, 64),
    "apron_towel": (128, 128, 64, 64),
    "hair": (192, 128, 64, 64),
    "skin_body": (0, 64, 64, 64),
    "trousers": (64, 64, 64, 64),
    "necktie": (128, 64, 64, 64),
    "collar": (192, 64, 64, 64),
    "brass": (0, 0, 64, 64),
    "glass": (64, 0, 64, 64),
    "whisky": (128, 0, 64, 64),
    "ear": (192, 0, 32, 64),
    "boots": (224, 0, 32, 64),
}


def _load_scaled_array(path: Path, width: int, height: int, crop=None) -> np.ndarray:
    """Load an image via Blender, optionally crop bottom-up box (x0,y0,w,h), and scale."""
    src = bpy.data.images.load(str(path.resolve()))
    sw, sh = src.size
    arr = np.array(src.pixels[:], dtype=np.float32).reshape(sh, sw, 4)
    bpy.data.images.remove(src)
    if crop is not None:
        cx, cy, cw, ch = crop
        arr = arr[cy : cy + ch, cx : cx + cw, :]
        tmp = bpy.data.images.new("_tmp_crop", width=cw, height=ch)
        tmp.pixels = arr.ravel()
    else:
        tmp = bpy.data.images.new("_tmp_full", width=sw, height=sh)
        tmp.pixels = arr.ravel()
    tmp.scale(width, height)
    scaled = np.array(tmp.pixels[:], dtype=np.float32).reshape(height, width, 4)
    bpy.data.images.remove(tmp)
    return np.clip(scaled, 0.0, 1.0)


def _grid(width: int, height: int):
    v, u = np.mgrid[0:height, 0:width].astype(np.float32)
    return u / max(width - 1, 1), v / max(height - 1, 1)


def _fill_swatch(atlas: np.ndarray, name: str, rgb: np.ndarray) -> None:
    x, y, w, h = ISLANDS[name]
    atlas[y : y + h, x : x + w, :3] = np.clip(rgb, 0.0, 1.0)
    atlas[y : y + h, x : x + w, 3] = 1.0


def _psx_bayer_crunch(rgb: np.ndarray, levels: float = 36.0, strength: float = 0.55) -> np.ndarray:
    """Subtle ordered 4x4 Bayer dither + posterize for authentic PS1 Mouthwashing grit."""
    bayer4 = (
        np.array(
            [
                [0, 8, 2, 10],
                [12, 4, 14, 6],
                [3, 11, 1, 9],
                [15, 7, 13, 5],
            ],
            dtype=np.float32,
        )
        / 16.0
        - 0.5
    )
    h, w, _ = rgb.shape
    tiled = np.tile(bayer4, (h // 4 + 1, w // 4 + 1))[:h, :w, None]
    dithered = rgb + tiled * (strength / levels)
    return np.clip(np.round(dithered * levels) / levels, 0.0, 1.0)


def paint_atlas(out_path: Path) -> bpy.types.Image:
    face_path = TEX_DIR / "mw_face_uv.png"
    garments_path = TEX_DIR / "mw_garments_uv.png"
    cloth_path = TEX_DIR / "silas_cloth_sheet.png"
    hands_path = TEX_DIR / "mw_hands_uv.png"
    for req in (face_path, garments_path, cloth_path, hands_path):
        if not req.exists():
            raise FileNotFoundError(f"Missing Silas UV texture: {req}")

    atlas = np.zeros((256, 256, 4), dtype=np.float32)
    atlas[:, :, :3] = (0.12, 0.09, 0.07)
    atlas[:, :, 3] = 1.0

    # 1. Stylized Mouthwashing gouache face UV (128x128 top-left)
    face_rgb = _load_scaled_array(face_path, 128, 128)[:, :, :3]
    # Balance saturated orange slightly toward weathered 1890 frontier sepia-tan
    luma = (0.299 * face_rgb[:, :, 0] + 0.587 * face_rgb[:, :, 1] + 0.114 * face_rgb[:, :, 2])[..., None]
    face_rgb = np.clip((face_rgb * 0.85 + luma * 0.15) * np.array([0.97, 0.95, 0.93]), 0.0, 1.0)
    _fill_swatch(atlas, "face", face_rgb)

    # Extract median cheek tone to harmonize hands & ears seamlessly with the face
    cheek_sample = face_rgb[54:74, 16:32, :]
    cheek_med = np.median(cheek_sample.reshape(-1, 3), axis=0)

    # 2. Clean 1890s garments & hair quadrants (each 64x64)
    # Waistcoat & hair keep painterly Mouthwashing gouache structure (lifted slightly so pinstripes never crush).
    vest_rgb = _load_scaled_array(garments_path, 64, 64, (0, 512, 512, 512))[:, :, :3]
    vest_rgb = np.clip(vest_rgb * 1.24 + np.array([0.025, 0.020, 0.016], dtype=np.float32), 0.0, 1.0)
    hair_rgb = _load_scaled_array(garments_path, 64, 64, (512, 0, 512, 512))[:, :, :3]
    hair_rgb = np.clip(hair_rgb * 0.95, 0.0, 1.0)

    # Shirt uses clean woven cream cotton from silas_cloth_sheet (zero noisy diagonal zebra ink slashes!).
    shirt_raw = _load_scaled_array(cloth_path, 64, 64, (512, 512, 512, 512))[:, :, :3]
    s_gy, s_gx = np.mgrid[0:64, 0:64].astype(np.float32) / 63.0
    shirt_folds = 0.94 + 0.05 * np.sin(s_gx * np.pi * 6.0 + s_gy * 2.0) + 0.04 * (s_gy - 0.5)
    shirt_rgb = np.clip(
        shirt_raw * np.array([1.06, 1.03, 0.96], dtype=np.float32) * shirt_folds[..., None],
        0.0,
        1.0,
    )

    # Apron & bar towel use clean off-white woven linen from silas_cloth_sheet with crisp burgundy hem stripes.
    linen_raw = _load_scaled_array(cloth_path, 64, 64, (0, 0, 512, 512))[:, :, :3]
    l_gy, l_gx = np.mgrid[0:64, 0:64].astype(np.float32) / 63.0
    linen_rgb = np.clip(linen_raw * np.array([1.22, 1.21, 1.16], dtype=np.float32) + 0.04, 0.0, 1.0)
    # Soft vertical drape modulation while keeping the cloth visibly bright, clean frontier linen
    linen_rgb *= (0.95 + 0.06 * np.sin(l_gx * np.pi * 6.0))[..., None]
    stripe_band = (np.abs(l_gy - 0.14) < 0.022) | (np.abs(l_gy - 0.21) < 0.016)
    linen_rgb[stripe_band] = (
        linen_rgb[stripe_band] * 0.44 + np.array([0.50, 0.16, 0.13], dtype=np.float32) * 0.56
    )

    _fill_swatch(atlas, "waistcoat", vest_rgb)
    _fill_swatch(atlas, "shirt", shirt_rgb)
    _fill_swatch(atlas, "apron_towel", linen_rgb)
    _fill_swatch(atlas, "hair", hair_rgb)

    # 3. Clean weathered gouache forearms, palms & natural knuckles harmonized with cheek tone
    gy, gx = np.mgrid[0:64, 0:64].astype(np.float32) / 63.0
    luma_wave = (
        0.92
        + 0.08 * np.exp(-((gy - 0.62) / 0.28) ** 2)
        + 0.03 * np.sin(gx * np.pi * 4.0) * np.exp(-((gy - 0.34) / 0.22) ** 2)
        - 0.06 * np.exp(-((np.abs(gx - 0.5) - 0.44) / 0.14) ** 2)
    )
    brush = np.sin(gx * 97.3 + gy * 53.7) * np.cos(gx * 41.1 - gy * 79.9) * 0.020
    hands_rgb = cheek_med[None, None, :] * (luma_wave + brush)[..., None]
    knuckle_band = np.exp(-((gy - 0.69) / 0.08) ** 2) * (np.cos(gx * np.pi * 6.0) ** 2)
    finger_groove = np.exp(-((gy - 0.84) / 0.12) ** 2) * (np.sin(gx * np.pi * 4.0) ** 6)
    dorsal_warm = np.exp(-((gy - 0.56) / 0.14) ** 2) * 0.045
    hands_rgb += dorsal_warm[..., None]
    hands_rgb += knuckle_band[..., None] * np.array([0.055, 0.022, -0.004], dtype=np.float32)
    hands_rgb -= finger_groove[..., None] * np.array([0.115, 0.095, 0.075], dtype=np.float32)
    hands_rgb = np.clip(hands_rgb, 0.0, 1.0)
    _fill_swatch(atlas, "skin_body", hands_rgb)

    u, v = _grid(64, 64)
    rng = np.random.default_rng(18900419)

    # 4. Dedicated graphic collar swatch: aged parchment with bold sepia drop-shadow & stitch line
    collar_base = np.median(shirt_rgb.reshape(-1, 3), axis=0) * 1.06
    collar_rgb = np.broadcast_to(collar_base, (64, 64, 3)).copy()
    fold_brush = 0.92 + 0.09 * np.sin(u * 15.0 + v * 4.0) + rng.normal(0.0, 0.018, (64, 64))
    collar_rgb *= fold_brush[..., None]
    under_shadow = np.clip((0.24 - v) / 0.24, 0.0, 1.0)
    stitch = ((v > 0.25) & (v < 0.30) & (np.mod(u * 64, 4) < 2)).astype(np.float32) * 0.28
    collar_rgb = collar_rgb * (1.0 - 0.55 * under_shadow[..., None] - stitch[..., None])
    _fill_swatch(atlas, "collar", collar_rgb)

    # 5. Graphic ear swatch (32x64) + Worn 1890s leather work boots swatch (32x64)
    eu, ev = _grid(32, 64)
    ear_rgb = np.broadcast_to(cheek_med * 0.92, (64, 32, 3)).copy()
    concha = np.exp(-(((eu - 0.52) / 0.24) ** 2 + ((ev - 0.48) / 0.28) ** 2))
    helix_hi = np.exp(-(((eu - 0.22) / 0.14) ** 2)) * 0.12
    ear_rgb = ear_rgb * (1.0 - 0.52 * concha[..., None]) + helix_hi[..., None]
    _fill_swatch(atlas, "ear", ear_rgb)

    boot_base = np.array([0.16, 0.105, 0.075], dtype=np.float32)
    boot_rgb = np.broadcast_to(boot_base, (64, 32, 3)).copy()
    toe_burnish = np.exp(-(((ev - 0.34) / 0.16) ** 2)) * np.exp(-(((eu - 0.5) / 0.38) ** 2))
    vamp_creases = 0.88 + 0.16 * np.sin(ev * 26.0 + eu * 3.0)
    sole_welt = (ev < 0.15).astype(np.float32)
    welt_stitch = ((ev >= 0.15) & (ev < 0.19) & (np.mod(eu * 32, 3) < 1.5)).astype(np.float32)
    boot_rgb = boot_rgb * vamp_creases[..., None] + np.array([0.15, 0.09, 0.045]) * toe_burnish[..., None]
    boot_rgb = boot_rgb * (1.0 - 0.52 * sole_welt[..., None]) + np.array([0.28, 0.20, 0.11]) * welt_stitch[..., None]
    _fill_swatch(atlas, "boots", boot_rgb)

    # 6. Gritty dark trousers/garter wool & hand-painted black silk necktie
    tr_base = np.array([0.15, 0.12, 0.095], dtype=np.float32)
    tr_folds = 0.84 + 0.22 * np.abs(np.sin(u * np.pi * 4.0 + 0.3 * v)) + rng.normal(0.0, 0.015, (64, 64))
    _fill_swatch(atlas, "trousers", tr_base[None, None, :] * tr_folds[..., None])

    tie_base = np.array([0.10, 0.09, 0.085], dtype=np.float32)
    tie_slash = 0.85 + 0.32 * np.exp(-(((u - 0.42 + 0.12 * v) / 0.14) ** 2))
    knot_shadow = 1.0 - 0.40 * np.clip((v - 0.78) / 0.22, 0.0, 1.0)
    _fill_swatch(atlas, "necktie", tie_base[None, None, :] * (tie_slash * knot_shadow)[..., None])

    # 7. Tarnished antique frontier brass, faceted saloon tumbler & glowing rye whiskey
    brass_base = np.array([0.68, 0.48, 0.20], dtype=np.float32)
    br_patina = 0.80 + 0.28 * np.cos(u * 22.0) + rng.normal(0.0, 0.025, (64, 64))
    _fill_swatch(atlas, "brass", brass_base[None, None, :] * br_patina[..., None])

    glass_rgb = np.broadcast_to(np.array([0.90, 0.93, 0.91], dtype=np.float32), (64, 64, 3)).copy()
    facet = 0.92 + 0.08 * np.cos(u * np.pi * 8.0)
    rim = np.clip((v - 0.84) / 0.16, 0.0, 1.0)
    base_thick = np.clip((0.18 - v) / 0.18, 0.0, 1.0)
    glass_rgb *= facet[..., None]
    glass_rgb = glass_rgb * (1.0 - rim[..., None]) + np.array([0.98, 0.98, 0.96]) * rim[..., None]
    glass_rgb = glass_rgb * (1.0 - base_thick[..., None]) + np.array([0.84, 0.89, 0.87]) * base_thick[..., None]
    _fill_swatch(atlas, "glass", glass_rgb)

    r_dist = np.hypot(u - 0.5, v - 0.5) * 2.0
    whisky_rgb = np.array([0.78, 0.43, 0.12]) * (1.0 - 0.36 * np.clip(r_dist, 0.0, 1.0))[..., None]
    whisky_rgb += np.array([0.14, 0.09, 0.02]) * np.exp(-(r_dist ** 2) * 3.0)[..., None]
    _fill_swatch(atlas, "whisky", whisky_rgb)

    # Unified FORM 19 x Mouthwashing 256x256 Bayer pixel crunch across the whole atlas
    atlas[:, :, :3] = _psx_bayer_crunch(atlas[:, :, :3], levels=38.0, strength=0.55)

    img = bpy.data.images.new("SilasVanceMouthwashingAtlas256", width=256, height=256)
    img.pixels = atlas.ravel()
    img.filepath_raw = str(out_path.resolve())
    img.file_format = "PNG"
    img.save()
    return img
