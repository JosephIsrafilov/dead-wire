"""Grade photographed or existing scan-derived 256px interior PBR sets for Black Creek."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter, ImageOps

from generate_town_v2_textures import read_cc0_1k

ROOT = Path(__file__).resolve().parents[1]
TEXTURES = ROOT / "assets/textures"
OUT = TEXTURES / "town_v2/surfaces"
SIZE = (256, 256)
MAPS = ("albedo", "normal", "roughness")
POLY_MAPS = ("Diffuse", "nor_gl", "Rough")
SCANS = {
    "burlap_cloth": "hessian_230",
    "aged_brass": "metal_plate_02",
    "aged_paper": "decrepit_wallpaper",
    "worn_enamel": "blue_metal_plate",
    "pressed_tin": "floral_jacquard",
}


def image(values):
    return Image.fromarray(np.uint8(np.clip(np.rint(values), 0, 255)))


def array(im):
    return np.asarray(im.resize(SIZE, Image.Resampling.LANCZOS), dtype=float)


def local(prefix):
    return tuple(array(Image.open(TEXTURES / f"{prefix}_{name}.png").convert(mode))
                 for name, mode in zip(MAPS, ("RGB", "RGB", "L")))


def scan(slug):
    return tuple(array(read_cc0_1k(slug, source)) for source in POLY_MAPS)


def gray(rgb):
    return rgb @ np.array([.2126, .7152, .0722])


def shift(values, strength, limit=95):
    return np.clip(values - np.median(values), -limit, limit) * strength


def tint(rgb, color, strength, retain=.08):
    luma = gray(rgb)
    return np.array(color) + shift(luma, strength)[..., None] + (rgb - luma[..., None]) * retain


def grade(name, source):
    albedo, normal, rough = source
    palette = {
        "store_beadboard": ((163, 128, 90), .96, .79), "painted_wood": ((92, 106, 76), .65, .75),
        "cast_iron": ((96, 96, 90), .78, .78), "burlap_cloth": ((163, 133, 90), .91, .90),
        "aged_brass": ((161, 125, 65), .72, .53), "aged_paper": ((203, 183, 143), .53, .88),
        "worn_enamel": ((185, 183, 158), .79, .47), "pressed_tin": ((142, 142, 133), 1.4, .57),
    }
    color, strength, base_rough = palette[name]
    rgb = tint(albedo, color, strength, .32 if name == "cast_iron" else .08)
    normal_strength = .84
    if name == "painted_wood":
        # Exposed wood follows the photographed grain and grooves, not a procedural stripe.
        wear = np.clip((np.abs(shift(gray(albedo), 1)) - 14) / 65, 0, .58)[..., None]
        rgb = rgb * (1 - wear) + tint(albedo, (156, 120, 74), .78) * wear
    elif name == "worn_enamel":
        wear = np.clip((np.abs(shift(gray(albedo), 1)) - 26) / 74, 0, .72)[..., None]
        rgb += wear * np.array([-88, -104, -110])
    elif name == "pressed_tin":
        # The photographed jacquard supplies the embossed motif; corroded metal supplies the grain.
        metal, metal_n, metal_r = scan("metal_plate_02")
        rgb += shift(gray(metal), .40)[..., None]
        normal = normal * .78 + metal_n * .22
        rough = metal_r
    elif name == "aged_paper":
        normal_strength = .28
    flat = np.array([128, 128, 255])
    return rgb, flat + (normal - flat) * normal_strength, 255 * base_rough + shift(rough, .46)


def clinic():
    decor = array(Image.open(TEXTURES / "office_wear/wallpaper_b.png").convert("RGB"))
    paper, normal, rough = scan("decrepit_wallpaper")
    plaster, plaster_normal, _ = local("town_v2/plaster")
    # Keep the period stripe sharp; distressed paper and plaster provide non-periodic damage.
    lum = gray(paper)
    edges = np.clip(1 - np.minimum(np.arange(256), np.arange(255, -1, -1)) / 37, 0, 1)[:, None]
    damp = edges * np.clip((220 - lum) / 145, 0, 1)
    chips = np.clip((np.percentile(lum, 13) - lum) / 37, 0, .77)[..., None]
    rgb = tint(decor, (161, 155, 132), .91, .23) + shift(lum, .27)[..., None]
    rgb = (rgb * (1 - chips) + tint(plaster, (174, 162, 135), .72) * chips)
    rgb -= damp[..., None] * np.array([31, 25, 18])
    flat = np.array([128, 128, 255])
    return rgb, flat + ((normal * (1 - chips) + plaster_normal * chips) - flat) * .68, 224 + shift(rough, .41)


def lime_plaster():
    albedo, normal, rough = scan("beige_wall_001")
    lum = gray(albedo)
    # Filter the broad photographic lighting with wraparound, keeping mineral grain.
    tiled = np.tile(lum, (3, 3))
    blur = np.asarray(image(tiled).filter(ImageFilter.GaussianBlur(8)), dtype=float)[256:512, 256:512]
    grain = np.clip((lum - blur) * .82, -16, 16)
    flat = np.array([128, 128, 255])
    return (np.array([224, 215, 195]) + grain[..., None],
            flat + (normal - flat) * .42, 255 * .90 + shift(rough, .28, 24))


def main():
    materials = {"lime_plaster": lime_plaster()}
    if "--lime-plaster-only" not in sys.argv:
        beadboard = local("office_surfaces/beadboard")
        materials.update({"store_beadboard": grade("store_beadboard", beadboard),
                          "painted_wood": grade("painted_wood", beadboard),
                          "cast_iron": grade("cast_iron", local("town_v2/iron")), "clinic_wallpaper": clinic()})
        materials.update((name, grade(name, scan(slug))) for name, slug in SCANS.items())
    OUT.mkdir(parents=True, exist_ok=True)
    for name, maps in materials.items():
        for map_name, values in zip(MAPS, maps):
            if map_name == "albedo":
                values = 4 * np.rint(values / 4)
            image(values).save(OUT / f"{name}_{map_name}.png", optimize=True)
        print(f"PASS: {name}, three scan-derived maps at 256px", flush=True)


if __name__ == "__main__":
    main()
