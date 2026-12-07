"""Build Block 3 period signage prints and 3D prop GLBs (town_well, flint_wagon).

Run from repo root:
  .venv-tools/Scripts/python.exe tools/build_block3_props.py
"""
from __future__ import annotations

import argparse
import io
import json
import math
import random
import struct
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

from PIL import Image, ImageColor, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
MODEL_DIR = ROOT / "assets" / "models" / "town"
TEX_DIR = ROOT / "assets" / "textures" / "town_v2"
PRINT_DIR = TEX_DIR / "print"
FONT_DIR = ROOT / "assets" / "fonts"

Vec3 = Tuple[float, float, float]
Color = Tuple[float, float, float, float]
RNG = random.Random(18900414)

# Material definitions: name -> (color_rgba, roughness, metallic, tex_family, alpha_mode)
MATERIALS: Dict[str, Tuple[Color, float, float, str | None, str]] = {
    "wood": ((0.54, 0.42, 0.30, 1.0), 0.90, 0.0, "plank", "OPAQUE"),
    "wood_light": ((0.76, 0.62, 0.44, 1.0), 0.88, 0.0, "plank", "OPAQUE"),
    "wood_dark": ((0.30, 0.22, 0.16, 1.0), 0.94, 0.0, "plank", "OPAQUE"),
    "wood_red": ((0.54, 0.22, 0.17, 1.0), 0.90, 0.0, "plank", "OPAQUE"),
    "paint_green": ((0.21, 0.36, 0.28, 1.0), 0.86, 0.0, "plank", "OPAQUE"),
    "paint_red": ((0.50, 0.20, 0.15, 1.0), 0.86, 0.0, "plank", "OPAQUE"),
    "stone": ((0.56, 0.54, 0.50, 1.0), 0.95, 0.0, "stone", "OPAQUE"),
    "stone_dark": ((0.38, 0.37, 0.34, 1.0), 0.96, 0.0, "stone", "OPAQUE"),
    "roof": ((0.32, 0.32, 0.31, 1.0), 0.94, 0.0, "roof", "OPAQUE"),
    "iron": ((0.18, 0.17, 0.16, 1.0), 0.68, 0.68, "iron", "OPAQUE"),
    "worn_steel": ((0.32, 0.33, 0.34, 1.0), 0.24, 0.85, None, "OPAQUE"),
    "tin": ((0.48, 0.51, 0.52, 1.0), 0.46, 0.62, None, "OPAQUE"),
    "brass": ((0.72, 0.55, 0.27, 1.0), 0.34, 0.78, None, "OPAQUE"),
    "ochre": ((0.40, 0.20, 0.08, 1.0), 0.66, 0.0, None, "OPAQUE"),
    "water_well": ((0.08, 0.13, 0.14, 1.0), 0.14, 0.04, None, "OPAQUE"),
    "wet_mud": ((0.22, 0.17, 0.12, 1.0), 0.52, 0.0, None, "OPAQUE"),
    "hemp": ((0.44, 0.35, 0.23, 1.0), 0.95, 0.0, "plank", "OPAQUE"),
    "canvas": ((0.56, 0.49, 0.37, 1.0), 0.94, 0.0, None, "OPAQUE"),
    "cloth_red": ((0.15, 0.045, 0.048, 1.0), 0.96, 0.0, None, "OPAQUE"),
    "parchment": ((0.84, 0.78, 0.62, 1.0), 0.90, 0.0, None, "OPAQUE"),
    "cobalt_glass": ((0.08, 0.14, 0.28, 0.88), 0.16, 0.08, None, "BLEND"),
    "wagon_tilt": ((0.26, 0.13, 0.14, 1.0), 0.97, 0.0, None, "OPAQUE"),
    "wagon_binding": ((0.20, 0.095, 0.11, 1.0), 0.97, 0.0, None, "OPAQUE"),
}


def _load_font(stem: str, size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = {
        "display": FONT_DIR / "rye" / "Rye-Regular.ttf",
        "bold": FONT_DIR / "oldstandard" / "OldStandardTT-Bold.ttf",
        "body": FONT_DIR / "imfell" / "IMFeENrm28P.ttf",
        "reg": FONT_DIR / "oldstandard" / "OldStandardTT-Regular.ttf",
    }
    for key in (stem, "bold", "reg"):
        p = candidates.get(key)
        if p and p.exists():
            try:
                return ImageFont.truetype(str(p), size)
            except OSError:
                continue
    return ImageFont.load_default()


def _fit_text(
    draw: ImageDraw.ImageDraw,
    x: float,
    y: float,
    text: str,
    size: int,
    max_w: float,
    fill: str | Tuple[int, int, int],
    face: str = "bold",
    shadow: str | None = None,
) -> None:
    f = _load_font(face, size)
    cur = size
    while draw.textlength(text, font=f) > max_w and cur > 7:
        cur -= 1
        f = _load_font(face, cur)
    if shadow:
        draw.text((x + 2, y + 2), text, font=f, fill=shadow, anchor="mm")
    draw.text((x, y), text, font=f, fill=fill, anchor="mm")


def _weather(img: Image.Image, rng_seed: int, wood: bool = False) -> Image.Image:
    r = random.Random(rng_seed)
    w, h = img.size
    px = img.load()
    clouds = Image.new("L", (max(4, w // 24), max(4, h // 24)))
    clouds.putdata([r.randrange(256) for _ in range(clouds.width * clouds.height)])
    cloud = clouds.resize((w, h), Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(1.2)).load()
    for y in range(h):
        for x in range(w):
            edge = max(0.0, abs(x * 2.0 / w - 1.0) ** 6 + abs(y * 2.0 / h - 1.0) ** 6 - 0.36)
            delta = r.randrange(-5, 6) + (cloud[x, y] - 128) * 0.11 - edge * (13 if wood else 22)
            if wood and r.random() < 0.012:
                delta -= 18
            px[x, y] = tuple(max(0, min(255, int(c + delta))) for c in px[x, y])
    return img


def _board_bg(size: Tuple[int, int], hex_col: str, seed: int) -> Image.Image:
    r = random.Random(seed)
    w, h = size
    img = Image.new("RGB", size, hex_col)
    draw = ImageDraw.Draw(img)
    rgb = ImageColor.getrgb(hex_col)
    for y in range(0, h, 26):
        off = r.randrange(-9, 10)
        draw.rectangle((0, y, w, y + 24), fill=tuple(max(0, min(255, c + off)) for c in rgb))
        draw.line((0, y + 25, w, y + 25), fill=tuple(max(0, c - 15) for c in rgb))
        for _ in range(w // 4):
            xx = r.randrange(w)
            yy = y + r.randrange(24)
            draw.line((xx, yy, xx + r.randrange(6, 48), yy), fill=tuple(max(0, c + off - 8) for c in rgb))
    return img


def generate_block3_prints() -> None:
    PRINT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. well_notice.png (256x128)
    w, h = 256, 128
    well_im = _board_bg((w, h), "#8a6d49", 1882)
    d = ImageDraw.Draw(well_im)
    d.rounded_rectangle((6, 6, w - 7, h - 7), radius=4, outline="#302116", width=2)
    d.rounded_rectangle((11, 11, w - 12, h - 12), radius=3, outline="#4c3522", width=1)
    for nx in (18, w - 19):
        for ny in (18, h - 19):
            d.ellipse((nx - 3, ny - 3, nx + 3, ny + 3), fill="#261b12")
    _fit_text(d, w / 2, 46, "TOWN WELL · PUBLIC WATER", 20, w * 0.84, "#24180f", "bold", "#a98c63")
    d.line((32, 68, w - 32, 68), fill="#3d2b1c", width=2)
    _fit_text(d, w / 2, 90, "BLACK CREEK · EST. 1882", 16, w * 0.78, "#332216", "bold")
    _weather(well_im, 1882, wood=True).save(PRINT_DIR / "well_notice.png", optimize=True)

    # 2. flint_wagon_sign.png (512x160)
    w, h = 512, 160
    sign_im = _board_bg((w, h), "#1f392c", 18901)
    d = ImageDraw.Draw(sign_im)
    d.rectangle((4, 4, w - 5, h - 5), outline="#6d2a22", width=6)
    d.rounded_rectangle((12, 12, w - 13, h - 13), radius=6, outline="#d3a85b", width=2)
    for cx, cy in ((26, 26), (w - 27, 26), (26, h - 27), (w - 27, h - 27)):
        d.polygon([(cx - 8, cy), (cx, cy - 5), (cx + 8, cy), (cx, cy + 5)], fill="#d3a85b")
    _fit_text(d, w / 2, 48, "PROF. BARNABY FLINT'S", 32, w * 0.86, "#e3bc6e", "display", "#5a1d17")
    d.line((44, 80, w - 44, 80), fill="#b88e47", width=2)
    _fit_text(
        d,
        w / 2,
        112,
        "GOLDEN MOUNTAIN ELIXIR · 25¢ · CURES TREMORS & FEVER",
        20,
        w * 0.88,
        "#e6d3a7",
        "bold",
        "#1b120c",
    )
    _weather(sign_im, 18901, wood=True).save(PRINT_DIR / "flint_wagon_sign.png", optimize=True)

    # 3. flint_elixir_bill.png (256x256)
    w, h = 256, 256
    bill = Image.new("RGB", (w, h), "#cbb88f")
    d = ImageDraw.Draw(bill)
    d.rectangle((10, 10, w - 11, h - 11), outline="#332318", width=3)
    d.rectangle((16, 16, w - 17, h - 17), outline="#7a2c22", width=1)
    _fit_text(d, w / 2, 38, "PURE COPPER-SPRING", 20, w * 0.82, "#291c12", "display")
    _fit_text(d, w / 2, 64, "TONIC · 25¢", 23, w * 0.82, "#7a2c22", "display")
    # Engraved bottle vignette
    bx, by = w // 2, 128
    d.rounded_rectangle((bx - 22, by - 28, bx + 22, by + 34), radius=6, fill="#244f8c", outline="#192842", width=2)
    d.rectangle((bx - 9, by - 46, bx + 9, by - 26), fill="#29599c", outline="#192842", width=2)
    d.rectangle((bx - 15, by - 12, bx + 15, by + 20), fill="#d9c9a2", outline="#3a291a", width=1)
    d.line((bx - 10, by - 2, bx + 10, by - 2), fill="#3a291a", width=2)
    d.line((bx - 10, by + 8, bx + 10, by + 8), fill="#3a291a", width=2)
    _fit_text(d, w / 2, 182, "FOR NIGHT TREMORS", 16, w * 0.82, "#291c12", "bold")
    _fit_text(d, w / 2, 203, "& MOUNTAIN CHILLS", 16, w * 0.82, "#291c12", "bold")
    d.rectangle((34, 218, w - 34, 238), outline="#5e432a", width=1)
    _fit_text(d, w / 2, 228, "STAND PERMIT - BC&W LOT", 11, w * 0.72, "#4a3320", "bold")
    _weather(bill, 18902, wood=False).save(PRINT_DIR / "flint_elixir_bill.png", optimize=True)

    # 4. saloon_interior_glimpse.png (256x256)
    # Warm perspective glimpse of dark mahogany hall, ceiling beams, two amber chandelier halos,
    # lit bottle shelves & mirrored backbar for exterior saloon glazing depth.
    w, h = 256, 256
    glimpse = Image.new("RGB", (w, h), "#1e120d")
    d = ImageDraw.Draw(glimpse)
    # Ceiling perspective
    d.polygon([(0, 0), (w, 0), (192, 68), (64, 68)], fill="#3d281c")
    for by in (16, 36, 54):
        d.line((by, by, w - by, by), fill="#23140d", width=4)
    # Burgundy-gold walls left & right
    d.polygon([(0, 0), (64, 68), (64, 178), (0, 226)], fill="#3a1915")
    d.polygon([(w, 0), (192, 68), (192, 178), (w, 226)], fill="#351612")
    # Dark wood wainscot lower wall
    d.polygon([(0, 170), (64, 152), (64, 178), (0, 226)], fill="#24130c")
    d.polygon([(w, 170), (192, 152), (192, 178), (w, 226)], fill="#24130c")
    # Pine floor bottom
    d.polygon([(0, 226), (64, 178), (192, 178), (w, 226), (w, h), (0, h)], fill="#4a2e1d")
    # Recessed back wall & mirror/shelf bar silhouette
    d.rectangle((64, 68, 192, 178), fill="#2d1712")
    # Warm mahogany backbar cabinet + lit bottle mirror alcoves
    d.rectangle((76, 86, 180, 156), fill="#4a2818", outline="#24120a", width=2)
    for mx0, mx1 in ((84, 112), (116, 144), (148, 174)):
        d.rectangle((mx0, 96, mx1, 138), fill="#8e5a2c", outline="#c08a42", width=1)
        for sy in (110, 124, 136):
            d.line((mx0, sy, mx1, sy), fill="#33180c", width=2)
            for bx in range(mx0 + 4, mx1 - 3, 6):
                d.rectangle((bx, sy - 9, bx + 3, sy - 1), fill="#53321e")
    # Mahogany front bar counter + brass rail highlight
    d.rectangle((72, 154, 184, 180), fill="#3d1e12", outline="#1d0d07", width=2)
    d.line((72, 154, 184, 154), fill="#7c4727", width=3)
    d.line((74, 176, 182, 176), fill="#b38842", width=2)
    # Soft warm amber chandelier glow halos (front & rear)
    glow = Image.new("RGB", (w, h), (0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for gx, gy, rad, col in (
        (128, 38, 44, (195, 126, 48)),
        (128, 88, 38, (220, 146, 56)),
        (128, 124, 48, (170, 98, 36)),
    ):
        gd.ellipse((gx - rad, gy - rad, gx + rad, gy + rad), fill=col)
    glow = glow.filter(ImageFilter.GaussianBlur(18))
    gpx = glow.load()
    mpx = glimpse.load()
    for y in range(h):
        for x in range(w):
            r0, g0, b0 = mpx[x, y]
            rg, gg, bg = gpx[x, y]
            mpx[x, y] = (min(255, r0 + rg // 2), min(255, g0 + gg // 2), min(255, b0 + bg // 3))
    # Chandelier milk-glass globes crisp points
    for gx, gy, rad in ((104, 46, 5), (128, 52, 6), (152, 46, 5), (114, 78, 4), (128, 82, 4), (142, 78, 4)):
        d.ellipse((gx - rad, gy - rad, gx + rad, gy + rad), fill="#ffe4b0")
    glimpse = glimpse.filter(ImageFilter.GaussianBlur(0.4))
    glimpse.save(PRINT_DIR / "saloon_interior_glimpse.png", optimize=True)

    # 5. saloon_street_sky.png (512x256)
    # High-altitude April Colorado noon sky + faceted snowy peaks + dark spruce ridge
    w, h = 512, 256
    sky = Image.new("RGB", (w, h), "#123c7e")
    spx = sky.load()
    for y in range(h):
        t = min(1.0, max(0.0, y / 190.0))
        r = int(18 * (1 - t) + 156 * t)
        g = int(60 * (1 - t) + 186 * t)
        b = int(126 * (1 - t) + 210 * t)
        for x in range(w):
            spx[x, y] = (r, g, b)
    d = ImageDraw.Draw(sky)
    # Distant misty blue-grey ridge
    d.polygon([(0, 178), (74, 140), (146, 162), (230, 126), (324, 158), (412, 132), (512, 168), (512, 256), (0, 256)],
              fill="#7c92a4")
    # Closer snow-capped Colorado peaks
    peaks = [
        (36, 118, 92),
        (170, 96, 118),
        (348, 88, 126),
        (468, 114, 96),
    ]
    for px0, py0, half_w in peaks:
        d.polygon([(px0 - half_w, 206), (px0, py0), (px0, 206)], fill="#7b8f9f")
        d.polygon([(px0, py0), (px0 + half_w, 206), (px0, 206)], fill="#607384")
        # Snow cap facets
        cap_h = int((206 - py0) * 0.42)
        cap_w = int(half_w * 0.42)
        d.polygon([(px0 - cap_w, py0 + cap_h), (px0, py0), (px0, py0 + int(cap_h * 0.72))], fill="#e0e7ea")
        d.polygon([(px0, py0), (px0 + cap_w, py0 + cap_h), (px0, py0 + int(cap_h * 0.72))], fill="#bac8d2")
    # Timberline pines along lower edge
    d.rectangle((0, 202, w, h), fill="#293d31")
    r_pine = random.Random(18905)
    for tx in range(8, w, 14):
        th = r_pine.randrange(20, 44)
        tw = r_pine.randrange(7, 13)
        base_y = 210 + r_pine.randrange(-4, 8)
        d.polygon([(tx - tw, base_y), (tx, base_y - th), (tx + tw, base_y)], fill=r_pine.choice(["#253c2f", "#2e4736", "#1e3227"]))
    sky.save(PRINT_DIR / "saloon_street_sky.png", optimize=True)


class MeshPart:
    def __init__(self, name: str, material: str):
        self.name = name
        self.material = material
        self.vertices: List[Vec3] = []
        self.normals: List[Vec3] = []
        self.uvs: List[Tuple[float, float]] = []
        self.indices: List[int] = []

    def add_face(self, points: Sequence[Vec3], normal: Vec3, uv: Sequence[Tuple[float, float]] = ()) -> None:
        base = len(self.vertices)
        self.vertices.extend(points)
        u = tuple(b - a for a, b in zip(points[0], points[1]))
        v = tuple(b - a for a, b in zip(points[0], points[2]))
        cross = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        length = math.sqrt(sum(q * q for q in cross))
        reverse = sum(a * b for a, b in zip(normal, cross)) < 0
        geom = tuple(q / length * (-1 if reverse else 1) for q in cross) if length else normal
        self.normals.extend([geom] * len(points))
        dom = max(range(3), key=lambda i: abs(geom[i]))
        axes = [(2, 1), (0, 2), (0, 1)][dom]
        self.uvs.extend(uv or [(p[axes[0]] * 0.54, -p[axes[1]] * 0.54) for p in points])
        for i in range(1, len(points) - 1):
            self.indices.extend([base, base + i + 1, base + i] if reverse else [base, base + i, base + i + 1])


class Asset:
    def __init__(self, name: str):
        self.name = name
        self.parts: List[MeshPart] = []

    def part(self, name: str, material: str) -> MeshPart:
        p = MeshPart(name, material)
        self.parts.append(p)
        return p


def add_box(asset: Asset, name: str, center: Vec3, size: Vec3, material: str) -> None:
    p = asset.part(name, material)
    cx, cy, cz = center
    sx, sy, sz = (v * 0.5 for v in size)
    c = [
        (cx - sx, cy - sy, cz - sz), (cx + sx, cy - sy, cz - sz),
        (cx + sx, cy + sy, cz - sz), (cx - sx, cy + sy, cz - sz),
        (cx - sx, cy - sy, cz + sz), (cx + sx, cy - sy, cz + sz),
        (cx + sx, cy + sy, cz + sz), (cx - sx, cy + sy, cz + sz),
    ]
    for ids, normal in (
        ((0, 1, 2, 3), (0, 0, -1)), ((4, 7, 6, 5), (0, 0, 1)),
        ((0, 4, 5, 1), (0, -1, 0)), ((3, 2, 6, 7), (0, 1, 0)),
        ((1, 5, 6, 2), (1, 0, 0)), ((0, 3, 7, 4), (-1, 0, 0)),
    ):
        p.add_face([c[i] for i in ids], normal)


def add_beam(asset: Asset, name: str, a: Vec3, b: Vec3, width: float, material: str, depth: float | None = None) -> None:
    p = asset.part(name, material)
    d = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    length = math.sqrt(sum(q * q for q in d))
    if length < 1e-5:
        return
    d = tuple(q / length for q in d)
    ref = (0.0, 1.0, 0.0) if abs(d[1]) < 0.92 else (1.0, 0.0, 0.0)
    u = (d[1] * ref[2] - d[2] * ref[1], d[2] * ref[0] - d[0] * ref[2], d[0] * ref[1] - d[1] * ref[0])
    un = math.sqrt(sum(q * q for q in u))
    u = tuple(q / un for q in u)
    v = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
    hw, hd = width * 0.5, (depth or width) * 0.5
    c = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5)

    def pt(su: float, sv: float, sd: float) -> Vec3:
        return (
            c[0] + u[0] * su + v[0] * sv + d[0] * sd,
            c[1] + u[1] * su + v[1] * sv + d[1] * sd,
            c[2] + u[2] * su + v[2] * sv + d[2] * sd,
        )

    for pts, nrm in (
        ([pt(-hw, -hd, -length * 0.5), pt(hw, -hd, -length * 0.5), pt(hw, hd, -length * 0.5), pt(-hw, hd, -length * 0.5)], tuple(-q for q in d)),
        ([pt(-hw, -hd, length * 0.5), pt(-hw, hd, length * 0.5), pt(hw, hd, length * 0.5), pt(hw, -hd, length * 0.5)], d),
        ([pt(-hw, -hd, -length * 0.5), pt(-hw, -hd, length * 0.5), pt(hw, -hd, length * 0.5), pt(hw, -hd, -length * 0.5)], tuple(-q for q in v)),
        ([pt(-hw, hd, -length * 0.5), pt(hw, hd, -length * 0.5), pt(hw, hd, length * 0.5), pt(-hw, hd, length * 0.5)], v),
        ([pt(hw, -hd, -length * 0.5), pt(hw, -hd, length * 0.5), pt(hw, hd, length * 0.5), pt(hw, hd, -length * 0.5)], u),
        ([pt(-hw, -hd, -length * 0.5), pt(-hw, hd, -length * 0.5), pt(-hw, hd, length * 0.5), pt(-hw, -hd, length * 0.5)], tuple(-q for q in u)),
    ):
        p.add_face(pts, nrm)


def add_cylinder(
    asset: Asset,
    name: str,
    center: Vec3,
    radius: float,
    height: float,
    material: str,
    sides: int = 12,
    top_radius: float | None = None,
    axis: str = "y",
) -> None:
    p = asset.part(name, material)
    top_r = radius if top_radius is None else top_radius
    cx, cy, cz = center
    hh = height * 0.5

    def ring_pt(ang: float, rad: float, axial: float) -> Tuple[Vec3, Vec3]:
        ca, sa = math.cos(ang), math.sin(ang)
        if axis == "y":
            return (cx + ca * rad, cy + axial, cz + sa * rad), (ca, 0.0, sa)
        if axis == "x":
            return (cx + axial, cy + ca * rad, cz + sa * rad), (0.0, ca, sa)
        return (cx + ca * rad, cy + sa * rad, cz + axial), (ca, sa, 0.0)

    cap0_pts, cap1_pts = [], []
    for i in range(sides):
        a0 = math.tau * i / sides
        a1 = math.tau * (i + 1) / sides
        p0, n0 = ring_pt(a0, radius, -hh)
        p1, n1 = ring_pt(a1, radius, -hh)
        p2, _ = ring_pt(a1, top_r, hh)
        p3, _ = ring_pt(a0, top_r, hh)
        mid = ((n0[0] + n1[0]) * 0.5, (n0[1] + n1[1]) * 0.5, (n0[2] + n1[2]) * 0.5)
        p.add_face([p0, p1, p2, p3], mid)
        cap0_pts.append(p0)
        cap1_pts.append(p3)
    n_neg = {"y": (0, -1, 0), "x": (-1, 0, 0), "z": (0, 0, -1)}[axis]
    n_pos = {"y": (0, 1, 0), "x": (1, 0, 0), "z": (0, 0, 1)}[axis]
    p.add_face(list(reversed(cap0_pts)), n_neg)
    p.add_face(cap1_pts, n_pos)


def add_poster(asset: Asset, name: str, center: Vec3, size: Tuple[float, float], material: str, face: str = "+z") -> None:
    w, h = size
    cx, cy, cz = center
    p = asset.part(name, material)
    if face == "+z":
        pts = [(cx - w * 0.5, cy - h * 0.5, cz), (cx + w * 0.5, cy - h * 0.5, cz),
               (cx + w * 0.5, cy + h * 0.5, cz), (cx - w * 0.5, cy + h * 0.5, cz)]
        nrm = (0, 0, 1)
    elif face == "-z":
        pts = [(cx + w * 0.5, cy - h * 0.5, cz), (cx - w * 0.5, cy - h * 0.5, cz),
               (cx - w * 0.5, cy + h * 0.5, cz), (cx + w * 0.5, cy + h * 0.5, cz)]
        nrm = (0, 0, -1)
    else:
        raise ValueError(f"Unsupported poster face: {face}")
    p.add_face(pts, nrm, [(0, 1), (1, 1), (1, 0), (0, 0)])


def build_town_well() -> Asset:
    a = Asset("town_well")
    # Irregular stone apron & wet splash pad (grounded min_y = 0.0)
    add_cylinder(a, "CobbleApron", (0.0, 0.03, 0.0), 1.18, 0.06, "stone_dark", sides=10)
    r_cob = random.Random(18904)
    for i in range(10):
        ang = math.tau * i / 10.0 + 0.12
        dist = 0.96 + (i % 3) * 0.08
        sx, sz = math.cos(ang) * dist, math.sin(ang) * dist
        add_box(a, f"ApronStone{i}", (sx, 0.025, sz),
                (r_cob.uniform(0.28, 0.42), 0.05, r_cob.uniform(0.24, 0.36)),
                "stone" if i % 2 == 0 else "stone_dark")
    # Wet mud pad & subtle Yellow Boy ochre trace beside south apron
    add_box(a, "SouthWetPad", (0.0, 0.015, 0.96), (1.15, 0.03, 0.55), "wet_mud")
    add_cylinder(a, "YellowBoySeep", (0.28, 0.02, 0.98), 0.22, 0.025, "ochre", sides=8)

    # Hollow square stone plinth (y = 0.0..0.36, wall thickness 0.21)
    for tag, pos, sz in (
        ("PlinthS", (0.0, 0.18, 0.625), (1.46, 0.36, 0.21)),
        ("PlinthN", (0.0, 0.18, -0.625), (1.46, 0.36, 0.21)),
        ("PlinthW", (-0.625, 0.18, 0.0), (0.21, 0.36, 1.04)),
        ("PlinthE", (0.625, 0.18, 0.0), (0.21, 0.36, 1.04)),
    ):
        add_box(a, tag, pos, sz, "stone")

    # Deep water disc visible inside hollow shaft
    add_box(a, "ShaftDarkWater", (0.0, 0.15, 0.0), (1.06, 0.04, 1.06), "water_well")

    # Square timber well curb walls (y = 0.36..0.94, wall thickness 0.18)
    for course, y_c in enumerate((0.46, 0.65, 0.84)):
        mat_name = "wood_dark" if course == 0 else "wood"
        over = 0.06 if course % 2 == 0 else 0.0
        add_box(a, f"CurbS{course}", (0.0, y_c, 0.62), (1.42 + over, 0.19, 0.18), mat_name)
        add_box(a, f"CurbN{course}", (0.0, y_c, -0.62), (1.42 + over, 0.19, 0.18), mat_name)
        over_z = 0.06 if course % 2 == 1 else 0.0
        add_box(a, f"CurbW{course}", (-0.62, y_c, 0.0), (0.18, 0.19, 1.06 + over_z), mat_name)
        add_box(a, f"CurbE{course}", (0.62, y_c, 0.0), (0.18, 0.19, 1.06 + over_z), mat_name)

    # Top oak curb cap rail (y = 0.94..0.98)
    for tag, pos, sz in (
        ("CapS", (0.0, 0.96, 0.62), (1.50, 0.05, 0.24)),
        ("CapN", (0.0, 0.96, -0.62), (1.50, 0.05, 0.24)),
        ("CapW", (-0.62, 0.96, 0.0), (0.24, 0.05, 1.02)),
        ("CapE", (0.62, 0.96, 0.0), (0.24, 0.05, 1.02)),
    ):
        add_box(a, tag, pos, sz, "wood_light")

    # Subtle Yellow Boy mineral stain along inner lip + short damp splash mark under bucket
    add_box(a, "RimStainInnerS", (0.0, 0.925, 0.515), (0.96, 0.05, 0.025), "ochre")
    add_box(a, "RimStainInnerW", (-0.515, 0.925, 0.0), (0.025, 0.05, 0.94), "ochre")
    add_box(a, "CurbDripA", (0.09, 0.85, 0.715), (0.05, 0.16, 0.014), "ochre")

    # Two canopy support posts with chamfer braces
    for side, px in (("W", -0.74), ("E", 0.74)):
        add_box(a, f"WellPost{side}", (px, 1.37, 0.0), (0.15, 2.02, 0.15), "wood_dark")
        add_beam(a, f"WellKneeL{side}", (px, 1.94, 0.0), (px, 2.26, -0.34), 0.09, "wood")
        add_beam(a, f"WellKneeR{side}", (px, 1.94, 0.0), (px, 2.26, 0.34), 0.09, "wood")
    # Eave plates, tie beams & ridge beam
    add_box(a, "PlateW", (-0.76, 2.34, 0.0), (0.12, 0.12, 1.76), "wood")
    add_box(a, "PlateE", (0.76, 2.34, 0.0), (0.12, 0.12, 1.76), "wood")
    add_box(a, "CrossTieS", (0.0, 2.30, 0.74), (1.66, 0.14, 0.12), "wood")
    add_box(a, "CrossTieN", (0.0, 2.30, -0.74), (1.66, 0.14, 0.12), "wood")
    add_box(a, "RidgeBeam", (0.0, 3.04, 0.0), (0.12, 0.14, 1.88), "wood_dark")

    # Steep pitched split-shingle gable roof
    eave_y, peak_y = 2.24, 3.08
    eave_x, roof_d = 1.06, 0.96
    slope_len = math.hypot(eave_x, peak_y - eave_y)
    roof_ang = math.atan2(peak_y - eave_y, eave_x)
    for side in (-1.0, 1.0):
        # Build explicit sloped slab vertices
        p = a.part("WellRoof_" + ("L" if side < 0 else "R"), "roof")
        bx, by = side * eave_x, eave_y
        tx, ty = 0.0, peak_y
        # Perpendicular upward normal & thickness 0.08
        nx = side * math.sin(roof_ang)
        ny = math.cos(roof_ang)
        t = 0.075
        v = [
            (bx, by, -roof_d), (tx, ty, -roof_d), (tx, ty, roof_d), (bx, by, roof_d),
            (bx + nx * t, by + ny * t, -roof_d), (tx + nx * t, ty + ny * t, -roof_d),
            (tx + nx * t, ty + ny * t, roof_d), (bx + nx * t, by + ny * t, roof_d),
        ]
        # Top, bottom, edges
        p.add_face([v[4], v[7], v[6], v[5]] if side < 0 else [v[4], v[5], v[6], v[7]], (nx, ny, 0))
        p.add_face([v[0], v[1], v[2], v[3]] if side < 0 else [v[0], v[3], v[2], v[1]], (-nx, -ny, 0))
        p.add_face([v[3], v[2], v[6], v[7]] if side < 0 else [v[3], v[7], v[6], v[2]], (0, 0, 1))
        p.add_face([v[0], v[4], v[5], v[1]] if side < 0 else [v[0], v[1], v[5], v[4]], (0, 0, -1))
        p.add_face([v[0], v[3], v[7], v[4]] if side < 0 else [v[0], v[4], v[7], v[3]], (side, 0, 0))
    # Gable triangle infills under eaves (z = ±0.74)
    for g_name, gz, gn in (("GableS", 0.74, (0, 0, 1)), ("GableN", -0.74, (0, 0, -1))):
        gp = a.part(g_name, "wood_dark")
        tri = [(-0.76, 2.34, gz), (0.76, 2.34, gz), (0.0, 2.98, gz)]
        gp.add_face(tri if gn[2] > 0 else list(reversed(tri)), gn)
    # Trim fascia along gable edges
    for gz in (-0.94, 0.94):
        add_beam(a, f"BargeL{gz}", (-1.06, 2.24, gz), (0.0, 3.12, gz), 0.08, "wood_light")
        add_beam(a, f"BargeR{gz}", (1.06, 2.24, gz), (0.0, 3.12, gz), 0.08, "wood_light")

    # Windlass barrel, hemp rope coils, forged crank handle
    add_cylinder(a, "WindlassAxle", (0.0, 1.68, 0.0), 0.032, 1.72, "iron", sides=8, axis="x")
    add_cylinder(a, "WindlassDrum", (0.0, 1.68, 0.0), 0.105, 1.12, "wood_light", sides=12, axis="x")
    add_cylinder(a, "RopeCoils", (0.08, 1.68, 0.0), 0.122, 0.44, "hemp", sides=12, axis="x")
    for sx in (-0.65, 0.65):
        add_box(a, f"WindlassBracket{sx}", (sx, 1.68, 0.0), (0.04, 0.14, 0.14), "iron")
    # Crank arm + wooden grip on +X side
    add_beam(a, "CrankArm", (0.86, 1.68, 0.0), (0.94, 1.44, 0.0), 0.04, "iron")
    add_cylinder(a, "CrankGrip", (1.04, 1.44, 0.0), 0.028, 0.18, "wood_light", sides=8, axis="x")
    # Taut rope line down to bucket on south curb
    add_beam(a, "WellRope", (0.08, 1.68, 0.10), (0.08, 1.38, 0.56), 0.028, "hemp")

    # Hooped oak water bucket resting cleanly on south curb cap rail (z = 0.58, base y = 0.985)
    bx, bz = 0.08, 0.58
    add_cylinder(a, "WellBucketBody", (bx, 1.135, bz), 0.145, 0.30, "wood_light", sides=12, top_radius=0.165)
    add_cylinder(a, "WellBucketHoopLo", (bx, 1.03, bz), 0.152, 0.028, "iron", sides=12)
    add_cylinder(a, "WellBucketHoopHi", (bx, 1.23, bz), 0.166, 0.028, "iron", sides=12)
    add_cylinder(a, "WellBucketWater", (bx, 1.24, bz), 0.145, 0.02, "water_well", sides=10)
    add_cylinder(a, "WellBucketRimStain", (bx, 1.265, bz), 0.155, 0.015, "ochre", sides=10)
    add_beam(a, "BucketBailL", (bx - 0.16, 1.26, bz), (bx, 1.39, bz), 0.02, "iron")
    add_beam(a, "BucketBailR", (bx + 0.16, 1.26, bz), (bx, 1.39, bz), 0.02, "iron")

    # Hanging tin drinking dipper on west post
    dx, dy, dz = -0.64, 1.42, 0.12
    add_box(a, "DipperNail", (dx, dy + 0.07, dz - 0.05), (0.025, 0.025, 0.06), "iron")
    add_cylinder(a, "TinDipperCup", (dx, dy - 0.08, dz), 0.055, 0.09, "tin", sides=10, top_radius=0.062)
    add_cylinder(a, "TinDipperOchre", (dx, dy - 0.035, dz), 0.054, 0.014, "ochre", sides=10)
    add_beam(a, "TinDipperHandle", (dx, dy - 0.04, dz + 0.05), (dx, dy + 0.08, dz - 0.02), 0.016, "iron")

    # Weathered public water notice mounted proud on south cross-tie beam
    add_box(a, "WellNoticeBacking", (0.0, 2.30, 0.81), (0.90, 0.36, 0.03), "wood_dark")
    add_poster(a, "Print_well_notice", (0.0, 2.30, 0.828), (0.86, 0.32), "print_well_notice", face="+z")
    return a


def _add_spoked_wheel(a: Asset, prefix: str, center: Vec3, outer_r: float) -> None:
    cx, cy, cz = center
    add_cylinder(a, f"{prefix}Hub", (cx, cy, cz), 0.105, 0.19, "wood_dark", sides=10, axis="z")
    add_cylinder(a, f"{prefix}HubBand", (cx, cy, cz), 0.112, 0.06, "iron", sides=10, axis="z")
    spokes = 10
    for i in range(spokes):
        ang = math.tau * i / spokes
        sx = cx + math.cos(ang) * (outer_r - 0.055)
        sy = cy + math.sin(ang) * (outer_r - 0.055)
        hx = cx + math.cos(ang) * 0.08
        hy = cy + math.sin(ang) * 0.08
        add_beam(a, f"{prefix}Spoke{i}", (hx, hy, cz), (sx, sy, cz), 0.036, "wood_light", depth=0.042)
    # Annular faces, not rectangular beams: the outer band touches the ground exactly.
    for label, outside, inside, depth, material in (
        ("Felloe", outer_r - .012, outer_r - .065, .064, "paint_red"),
        ("Tire", outer_r, outer_r - .012, .068, "iron"),
    ):
        part = a.part(prefix + label, material)
        for i in range(16):
            a0, a1 = (math.tau * j / 16 for j in (i, i + 1))

            def point(radius, angle, sign):
                return (cx + radius * math.cos(angle), cy + radius * math.sin(angle), cz + sign * depth * .5)

            for sign in (-1, 1):
                part.add_face([point(r, ang, sign) for r, ang in
                               ((outside, a0), (outside, a1), (inside, a1), (inside, a0))], (0, 0, sign))
            for radius, sign in ((inside, -1), (outside, 1)):
                angle = (a0 + a1) * .5
                part.add_face([point(radius, ang, side) for ang, side in ((a0, -1), (a1, -1), (a1, 1), (a0, 1))],
                              (math.cos(angle) * sign, math.sin(angle) * sign, 0))


def flint_bottle_label() -> bytes:
    label = Image.new('RGB', (96, 128), '#d3ba87')
    draw = ImageDraw.Draw(label)
    ink = '#392822'
    draw.rectangle((3, 4, 92, 123), outline=ink, width=2)
    for y, title, size in [(41, "FLINT'S", 23), (76, 'ELIXIR', 25)]:
        draw.text((48, y), title, fill=ink, font=_load_font('oldstandard', size), anchor='mm')
    draw.line((22, 104, 74, 104), fill=ink, width=2)
    encoded = io.BytesIO()
    _weather(label, 18903, wood=False).save(encoded, format='PNG')
    return encoded.getvalue()


def build_flint_wagon() -> Asset:
    a = Asset("flint_wagon")
    # Separate axle heights and a common track, as on a sprung business wagon.
    wheels = (
        ("RearL", -1.16, -0.88, 0.54),
        ("RearR", -1.16, 0.88, 0.54),
        ("FrontL", 1.14, -0.88, 0.44),
        ("FrontR", 1.14, 0.88, 0.44),
    )
    for tag, x, z, r in wheels:
        _add_spoked_wheel(a, f"Wheel{tag}", (x, r, z), r)

    # Axles, springs & chassis frame supporting bed at y = 0.92
    add_cylinder(a, "RearAxle", (-1.16, 0.54, 0.0), 0.042, 1.86, "iron", sides=8, axis="z")
    add_cylinder(a, "FrontAxle", (1.14, 0.44, 0.0), 0.038, 1.86, "iron", sides=8, axis="z")
    for sx, ax_y in ((-1.16, 0.54), (1.14, 0.44)):
        for sz in (-0.64, 0.64):
            add_box(a, f"Bolster{sx}_{sz}", (sx, (ax_y + 0.87) * 0.5, sz), (0.16, 0.87 - ax_y, 0.14), "wood_dark")
    for sz in (-0.66, 0.66):
        add_box(a, f"ReachRail{sz}", (0.0, 0.83, sz), (3.18, 0.09, 0.10), "wood_dark")

    # Wooden wagon shafts forward (+X), resting naturally on propped end chocks (y >= 0.0)
    for sz in (-0.54, 0.54):
        add_beam(a, f"WagonShaft{sz}", (1.42, 0.66, sz), (2.78, 0.06, sz), 0.065, "wood_dark", depth=0.065)
    add_box(a, "ShaftCrossbar", (1.88, 0.45, 0.0), (0.08, 0.07, 1.18), "wood")

    # Wagon bed & driver cab extensions
    add_box(a, "WagonBed", (0.0, 0.92, 0.0), (3.14, 0.10, 1.44), "wood_dark")
    # Interior counter backdrop & bottle display shelf inside sales bay
    add_box(a, "InteriorBackShelf", (-0.10, 1.48, 0.46), (1.92, 0.06, 0.34), "wood_light")
    # Back wall (+Z) painted bottle-green with oxblood frame rails
    add_box(a, "BackWallPanel", (-0.16, 1.47, 0.685), (2.78, 1.00, 0.06), "paint_green")
    for y in (0.98, 1.93):
        add_box(a, f"BackWallRail{y}", (-0.16, y, 0.682), (2.82, 0.08, 0.07), "paint_red")
    # West rear wall (-X)
    add_box(a, "RearWallPanel", (-1.53, 1.47, 0.0), (0.06, 1.00, 1.44), "paint_green")
    for z in (-0.67, 0.67):
        add_box(a, f"CornerPostR{z}", (-1.53, 1.47, z), (0.10, 1.06, 0.10), "paint_red")
    # East partition behind driver bench (x = +1.22)
    add_box(a, "CabPartition", (1.22, 1.47, 0.0), (0.06, 1.00, 1.44), "paint_green")
    add_box(a, "DriverBench", (1.39, 1.24, 0.0), (0.32, 0.08, 1.44), "wood")
    add_box(a, "DriverFootboard", (1.60, 1.04, 0.0), (0.08, 0.24, 1.44), "paint_red")
    add_beam(a, "BrakeLever", (1.34, 0.96, -0.74), (1.34, 1.58, -0.74), 0.04, "iron")

    # Sales wall (-Z): framed pillars, lower apron and open serving window
    add_box(a, "SalesWallLeft", (-1.29, 1.47, -0.685), (0.54, 1.00, 0.06), "paint_green")
    add_box(a, "SalesWallRight", (1.03, 1.47, -0.685), (0.38, 1.00, 0.06), "paint_green")
    add_box(a, "SalesLowerApron", (-0.09, 1.045, -0.685), (1.88, 0.15, 0.06), "paint_green")
    add_box(a, "SalesTopRail", (-0.16, 1.93, -0.682), (2.82, 0.08, 0.07), "paint_red")
    add_box(a, "SalesBottomRail", (-0.16, 0.98, -0.682), (2.82, 0.08, 0.07), "paint_red")

    # Folding drop-leaf counter above the tires, with both struts between the axles
    add_box(a, "FoldingCounter", (0.04, 1.14, -0.95), (1.20, 0.06, 0.49), "wood_light")
    add_box(a, "CounterRunnerCloth", (0.04, 1.174, -0.95), (1.15, 0.010, 0.46), "cloth_red")
    for sx in (-0.50, 0.58):
        add_beam(a, f"CounterStrut{sx}", (sx, 0.97, -0.71), (sx, 1.11, -1.16), 0.035, "iron")

    # Hand-painted elixir placard mounted on wide green left panel beside counter
    add_box(a, "ElixirBillBacking", (-1.28, 1.44, -0.76), (0.45, 0.55, 0.03), "wood_dark")
    add_poster(a, "Print_flint_elixir_bill", (-1.28, 1.44, -0.778), (0.41, 0.51), "print_flint_elixir_bill", face="-z")

    # Arched canvas tilt roof (5 bows across x = -1.56..+1.26)
    arch_x0, arch_x1 = -1.56, 1.26
    arch_w = 0.82  # half width in Z
    arch_base_y, arch_peak_y = 1.96, 2.62
    segs = 8
    arc_pts = [
        (arch_w * math.cos(math.pi * (1.0 - i / segs)),
         arch_base_y + (arch_peak_y - arch_base_y) * math.sin(math.pi * i / segs))
        for i in range(segs + 1)
    ]
    canopy = a.part("CanvasCanopy", "wagon_tilt")
    for i in range(segs):
        z0, y0 = arc_pts[i]
        z1, y1 = arc_pts[i + 1]
        nz, ny = (y1 - y0), -(z1 - z0)  # outward approx; invert if pointing inward
        # Ensure normal points upward/outward (+Y for top)
        if ny < 0 and abs(z0) < 0.7:
            nz, ny = -nz, -ny
        canopy.add_face([(arch_x0, y0, z0), (arch_x1, y0, z0), (arch_x1, y1, z1), (arch_x0, y1, z1)], (0, 1, 0))
    # Rear & cab arched canvas gable curtains
    for end_name, ex, en in (("CurtainRear", arch_x0, (-1, 0, 0)), ("CurtainCab", arch_x1, (1, 0, 0))):
        cp = a.part(end_name, "wagon_tilt")
        for i in range(segs):
            z0, y0 = arc_pts[i]
            z1, y1 = arc_pts[i + 1]
            tri = [(ex, arch_base_y, 0.0), (ex, y0, z0), (ex, y1, z1)]
            cp.add_face(tri if en[0] < 0 else list(reversed(tri)), en)
    # 5 dark hardwood roof ribs peeking below canvas eave
    for bx in (-1.54, -0.84, -0.14, 0.56, 1.24):
        for i in range(segs):
            z0, y0 = arc_pts[i]
            z1, y1 = arc_pts[i + 1]
            add_beam(a, f"TiltBow{bx}_{i}", (bx, y0 - 0.02, z0), (bx, y1 - 0.02, z1), 0.045, "wood_dark")
    # Scalloped valance strip along -Z and +Z eaves
    for vz in (-0.82, 0.82):
        add_box(a, f"Valance{vz}", (-0.15, 1.92, vz), (2.82, 0.09, 0.03), "wagon_binding")

    # Hand-painted roof signboard fascia on -Z and +Z eaves with upright UVs both sides
    for s_tag, sz, s_face in (("Front", -0.87, "-z"), ("Back", 0.87, "+z")):
        add_box(a, f"SignboardBacking{s_tag}", (-0.15, 2.34, sz), (2.74, 0.58, 0.05), "wood_dark")
        for bx in (-1.30, -0.15, 1.00):
            add_beam(a, f"SignBracket{s_tag}{bx}", (bx, 1.96, sz * 0.92), (bx, 2.34, sz * 0.98), 0.04, "iron")
        p_z = sz - 0.03 if s_face == "-z" else sz + 0.03
        add_poster(a, f"Print_flint_wagon_sign_{s_tag}", (-0.15, 2.34, p_z), (2.66, 0.52), "print_flint_wagon_sign", face=s_face)

    # 10 Cobalt-blue glass elixir bottles (6 on counter, 4 on interior shelf)
    counter_spots = [
        (-0.48, 1.179, -1.03), (-0.34, 1.179, -0.92), (-0.21, 1.179, -1.06),
        (-0.07, 1.179, -0.95), (0.07, 1.179, -1.04), (0.21, 1.179, -0.96),
    ]
    shelf_spots = [
        (-0.70, 1.51, 0.44), (-0.45, 1.51, 0.48), (0.20, 1.51, 0.44), (0.50, 1.51, 0.47),
    ]
    for idx, (bx, by, bz) in enumerate(counter_spots + shelf_spots):
        h_var = 0.17 + 0.025 * (idx % 3)
        add_cylinder(a, f"ElixirBottle{idx}", (bx, by + h_var * 0.5, bz), 0.044, h_var, "cobalt_glass", sides=8)
        add_cylinder(a, f"ElixirNeck{idx}", (bx, by + h_var + 0.025, bz), 0.019, 0.05, "cobalt_glass", sides=8)
        add_cylinder(a, f"ElixirCork{idx}", (bx, by + h_var + 0.058, bz), 0.016, 0.024, "wood_light", sides=6)
        add_poster(a, f"ElixirLabel{idx}", (bx, by + h_var * 0.5, bz - 0.046),
                   (0.052, h_var * 0.52), "print_flint_bottle_label", face="-z")

    # Brass handbell on right corner of folding counter
    hx, hy, hz = 0.53, 1.179, -1.03
    add_cylinder(a, "BrassBellCone", (hx, hy + 0.055, hz), 0.056, 0.11, "brass", sides=10, top_radius=0.022)
    add_cylinder(a, "BrassBellHandle", (hx, hy + 0.15, hz), 0.018, 0.09, "wood_dark", sides=8)

    add_box(a, "ParchmentOffcut", (.36, 1.181, -1.075), (.096, .004, .087), "parchment")
    center, radius = (.36, 1.209, -1.075), .026
    ball = a.part("SteelBearing", "worn_steel")
    for row in range(8):
        for col in range(12):
            points = []
            for i, j in ((row, col), (row + 1, col), (row + 1, col + 1), (row, col + 1)):
                lat, az = math.pi * (i / 8 - .5), math.tau * j / 12
                unit = (math.cos(lat) * math.cos(az), math.sin(lat), math.cos(lat) * math.sin(az))
                points.append(tuple(c + radius * n for c, n in zip(center, unit)))
            if row in (0, 7):
                points.pop(3 if row == 0 else 2)
            normal = tuple(sum(p[i] - center[i] for p in points) for i in range(3))
            ball.add_face(points, normal)
            # Smooth normals on the small metal sphere, not a faceted stone.
            ball.normals[-len(points):] = [tuple((v - c) / radius for v, c in zip(p, center)) for p in points]

    # Pitchman's wooden supply crate & low step box resting cleanly on dirt (y = 0.0)
    add_box(a, "PitchCrateBody", (-1.46, 0.21, -1.36), (0.56, 0.42, 0.44), "wood_light")
    add_box(a, "PitchCrateBatten", (-1.46, 0.36, -1.36), (0.58, 0.06, 0.46), "wood_dark")
    add_box(a, "PitchStepBox", (0.02, 0.14, -1.46), (0.72, 0.28, 0.38), "wood")
    _verify_wagon(a, wheels)
    return a


def _verify_wagon(asset, wheels):
    def bounds(vertices):
        axes = tuple(zip(*vertices))
        return tuple(map(min, axes)), tuple(map(max, axes))

    lowest = min((v[1], part.name) for part in asset.parts for v in part.vertices)
    assert abs(lowest[0]) <= .005, lowest
    for left, right in zip(wheels[::2], wheels[1::2]):
        assert abs(left[2] + right[2]) < 1e-4 and left[3] == right[3]
    fixtures = ("WagonBed", "Sales", "BackWall", "RearWall", "FoldingCounter", "CounterStrut",
                "CounterRunner", "PitchCrate", "PitchStep", "BrakeLever", "Elixir")
    for tag, *_ in wheels:
        low, high = bounds(v for part in asset.parts if part.name.startswith(f"Wheel{tag}")
                           for v in part.vertices)
        assert abs(low[1]) <= .005, (tag, low[1])
        for part in asset.parts:
            if not part.name.startswith(fixtures):
                continue
            pmin, pmax = bounds(part.vertices)
            assert any(l >= b or h <= a for l, h, a, b in zip(low, high, pmin, pmax)), (tag, part.name)
    print("PASS: both axles symmetric; wagon and all four wheels grounded; no wheel/fixture AABB overlap")


def _align4(data: bytes, fill: bytes = b"\x00") -> bytes:
    return data + fill * ((4 - len(data) % 4) % 4)


def make_glb(asset: Asset, out_path: Path) -> None:
    buffer = bytearray()
    buffer_views: List[dict] = []
    accessors: List[dict] = []
    meshes: List[dict] = []
    nodes: List[dict] = []
    mat_names = sorted({part.material for part in asset.parts})
    materials: List[dict] = []
    textures: List[dict] = []
    images: List[dict] = []
    samplers = [{"magFilter": 9728, "minFilter": 9728, "wrapS": 10497, "wrapT": 10497}]
    tex_ids: Dict[str, int] = {}

    def append_bytes(data: bytes, target: int | None = None) -> int:
        start = len(buffer)
        buffer.extend(data)
        while len(buffer) % 4:
            buffer.extend(b"\x00")
        view = {"buffer": 0, "byteOffset": start, "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        buffer_views.append(view)
        return len(buffer_views) - 1

    def tex(path: Path, roughness: bool = False, png: bytes | None = None) -> dict:
        key = path.stem + ("_r" if roughness else "")
        if key not in tex_ids:
            if png is not None:
                data = png
            elif roughness:
                g = Image.open(path).convert("L")
                white = Image.new("L", g.size, 255)
                enc = io.BytesIO()
                Image.merge("RGB", (white, g, white)).save(enc, format="PNG")
                data = enc.getvalue()
            else:
                data = path.read_bytes()
            tex_ids[key] = len(textures)
            images.append({"name": key, "bufferView": append_bytes(data), "mimeType": "image/png"})
            textures.append({"sampler": 0, "source": len(images) - 1})
        return {"index": tex_ids[key]}

    for name in mat_names:
        if name.startswith("print_"):
            pbr = {
                "metallicFactor": 0.0,
                "roughnessFactor": 0.94,
                "baseColorTexture": tex(PRINT_DIR / (name[6:] + ".png"),
                                        png=flint_bottle_label() if name == "print_flint_bottle_label" else None),
            }
            materials.append({"name": name, "pbrMetallicRoughness": pbr})
            continue
        col, rough, metal, family, alpha_mode = MATERIALS[name]
        pbr = {"baseColorFactor": list(col), "metallicFactor": metal, "roughnessFactor": rough}
        mat = {"name": name, "pbrMetallicRoughness": pbr}
        if alpha_mode != "OPAQUE":
            mat["alphaMode"] = alpha_mode
            mat["doubleSided"] = True
        if family:
            pbr["baseColorTexture"] = tex(TEX_DIR / f"{family}_albedo.png")
            pbr["metallicRoughnessTexture"] = tex(TEX_DIR / f"{family}_roughness.png", roughness=True)
            pbr["roughnessFactor"] = 1.0
            mat["normalTexture"] = {**tex(TEX_DIR / f"{family}_normal.png"), "scale": 0.62}
            pbr["baseColorFactor"] = [min(1.0, 0.30 + v * 1.25) for v in col[:3]] + [col[3]]
        materials.append(mat)

    mat_index = {n: i for i, n in enumerate(mat_names)}
    for part in asset.parts:
        if not part.vertices or not part.indices:
            continue
        pos_flat = [q for pt in part.vertices for q in pt]
        norm_flat = [q for n in part.normals for q in n]
        uv_flat = [q for uv in part.uvs for q in uv]
        pos_v = append_bytes(struct.pack("<" + "f" * len(pos_flat), *pos_flat), 34962)
        nrm_v = append_bytes(struct.pack("<" + "f" * len(norm_flat), *norm_flat), 34962)
        uv_v = append_bytes(struct.pack("<" + "f" * len(uv_flat), *uv_flat), 34962)
        idx_v = append_bytes(struct.pack("<" + "H" * len(part.indices), *part.indices), 34963)
        min_v = [min(pt[k] for pt in part.vertices) for k in range(3)]
        max_v = [max(pt[k] for pt in part.vertices) for k in range(3)]
        pos_a = len(accessors)
        accessors.append({"bufferView": pos_v, "componentType": 5126, "count": len(part.vertices), "type": "VEC3", "min": min_v, "max": max_v})
        nrm_a = len(accessors)
        accessors.append({"bufferView": nrm_v, "componentType": 5126, "count": len(part.normals), "type": "VEC3"})
        uv_a = len(accessors)
        accessors.append({"bufferView": uv_v, "componentType": 5126, "count": len(part.uvs), "type": "VEC2"})
        idx_a = len(accessors)
        accessors.append({"bufferView": idx_v, "componentType": 5123, "count": len(part.indices), "type": "SCALAR", "min": [min(part.indices)], "max": [max(part.indices)]})
        mi = len(meshes)
        meshes.append({
            "name": part.name,
            "primitives": [{"attributes": {"POSITION": pos_a, "NORMAL": nrm_a, "TEXCOORD_0": uv_a}, "indices": idx_a, "material": mat_index[part.material]}],
        })
        nodes.append({"name": part.name, "mesh": mi})

    gltf = {
        "asset": {"version": "2.0", "generator": "dead-wire block3 props builder"},
        "scene": 0,
        "scenes": [{"name": asset.name, "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "textures": textures,
        "images": images,
        "samplers": samplers,
        "bufferViews": buffer_views,
        "accessors": accessors,
        "buffers": [{"byteLength": len(buffer)}],
    }
    jb = _align4(json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8"), b" ")
    bn = _align4(bytes(buffer))
    total = 12 + 8 + len(jb) + 8 + len(bn)
    out = bytearray()
    out.extend(struct.pack("<III", 0x46546C67, 2, total))
    out.extend(struct.pack("<II", len(jb), 0x4E4F534A))
    out.extend(jb)
    out.extend(struct.pack("<II", len(bn), 0x004E4942))
    out.extend(bn)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_bytes(out)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wagon-only", action="store_true")
    if parser.parse_args().wagon_only:
        make_glb(build_flint_wagon(), MODEL_DIR / "flint_wagon.glb")
        return
    generate_block3_prints()
    print("Generated Block 3 print textures in", PRINT_DIR)
    make_glb(build_town_well(), MODEL_DIR / "town_well.glb")
    print("Wrote", MODEL_DIR / "town_well.glb")
    make_glb(build_flint_wagon(), MODEL_DIR / "flint_wagon.glb")
    print("Wrote", MODEL_DIR / "flint_wagon.glb")


if __name__ == "__main__":
    main()
