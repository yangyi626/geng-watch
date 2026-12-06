#!/usr/bin/env python3
"""Adopt same-camera region edits and twenty diary still lives.

Masks preserve the original geometry outside the explicitly edited objects.
Source downloads are private; generated credentials/URLs never enter assets.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageChops
import argparse, json, hashlib
from adopt_resident_art import alpha_white

ROOT = Path(__file__).resolve().parents[1]
REGIONS = {
    "jing": [
        [[0.04, 0.58], [0.41, 0.58], [0.43, 0.95], [0.03, 0.95]],
        [[0.79, 0.25], [0.95, 0.25], [0.95, 0.6], [0.79, 0.6]],
    ],
    "bridge": [
        [[0.01, 0.1], [0.21, 0.1], [0.21, 0.86], [0.01, 0.86]],
        [[0.73, 0.13], [0.96, 0.13], [0.96, 0.56], [0.73, 0.56]],
    ],
    "quay": [
        [[0, 0.58], [0.25, 0.58], [0.27, 0.98], [0, 0.98]],
        [[0.65, 0.4], [1, 0.4], [1, 0.9], [0.65, 0.9]],
    ],
    "tower": [
        [[0.01, 0.53], [0.24, 0.53], [0.24, 0.96], [0.01, 0.96]],
        [[0.72, 0.45], [1, 0.45], [1, 1], [0.72, 1]],
    ],
    "east": [
        [[0.62, 0.4], [1, 0.4], [1, 1], [0.62, 1]],
        [[0.04, 0.66], [0.36, 0.66], [0.36, 1], [0.04, 1]],
    ],
}
PATCHES = {
    "jing_window_half": (
        "jing",
        "street-jing-window-half-v1",
        [[0.80, 0.26], [0.957, 0.26], [0.957, 0.605], [0.80, 0.605]],
    ),
    "jing_window_closed": (
        "jing",
        "street-jing-window-closed-v1",
        [[0.80, 0.26], [0.957, 0.26], [0.957, 0.605], [0.80, 0.605]],
    ),
    "bridge_window_closed": (
        "bridge",
        "street-bridge-window-closed-v1",
        [[0.745, 0.14], [0.965, 0.14], [0.965, 0.55], [0.745, 0.55]],
    ),
    "quay_stall_closed": (
        "quay",
        "street-quay-stall-closed-v1",
        [[0, 0.58], [0.27, 0.58], [0.28, 0.99], [0, 0.99]],
    ),
}


def source(name):
    path = ROOT / ".local/media/resident-images" / name / "source.png"
    if not path.exists():
        raise RuntimeError("Unfinished generation: " + name)
    return Image.open(path).convert("RGB").resize((1376, 768), Image.Resampling.LANCZOS)


def mask(points, size):
    m = Image.new("L", size)
    ImageDraw.Draw(m).polygon(
        [(round(x * size[0]), round(y * size[1])) for x, y in points], fill=255
    )
    return m.filter(ImageFilter.GaussianBlur(8))


def pharmacy_closed(base):
    """Close the medicine opening with matching shutters from the same plate."""
    base = base.convert("RGBA")
    leaf = base.crop((1093, 126, 1170, 395))
    doors = Image.new("RGBA", base.size)
    doors.paste(leaf.resize((74, 273), Image.Resampling.LANCZOS), (1171, 122))
    doors.paste(leaf.transpose(Image.Transpose.FLIP_LEFT_RIGHT).resize(
        (74, 273), Image.Resampling.LANCZOS), (1245, 122))
    aperture = Image.new("L", base.size)
    draw = ImageDraw.Draw(aperture)
    draw.polygon([(1173, 125), (1318, 122), (1318, 395), (1171, 395)], fill=255)
    # The stone bridge post is in front of the doorway, never part of a shutter.
    draw.polygon([(1188, 377), (1210, 377), (1217, 382),
                  (1215, 395), (1180, 395), (1185, 383)], fill=0)
    doors.putalpha(aperture)
    return Image.alpha_composite(base, doors)


def half_window_aperture(image):
    """One leaf stays shut; the left opening reveals the existing actor."""
    opening = Image.new("L", image.size)
    ImageDraw.Draw(opening).polygon(
        [(1150, 282), (1207, 258), (1207, 430), (1147, 421)], fill=255
    )
    # A narrow antialias on the actual opening, not a fog over the whole actor.
    opening = opening.filter(ImageFilter.GaussianBlur(.45))
    image.putalpha(ImageChops.subtract(image.getchannel("A"), opening))
    return image


def adopt():
    target = ROOT / "assets/art/streets"
    (target / "layers").mkdir(exist_ok=True)
    records = []
    for street, regions in REGIONS.items():
        base = Image.open(target / (street + "_peace.jpg")).convert("RGB")
        edit = source("street-" + street + "-breach-v1")
        composite = base.copy()
        for polygon in regions:
            composite = Image.composite(edit, composite, mask(polygon, base.size))
        # A cold tint changes light, never building geometry.
        composite = Image.blend(
            composite, ImageEnhance.Color(composite).enhance(0.60), 0.35
        )
        composite.save(target / (street + "_breach.jpg"), quality=95)
    for name, (street, job, polygon) in PATCHES.items():
        image = (pharmacy_closed(Image.open(target / "bridge_peace.jpg"))
                 if name == "bridge_window_closed" else source(job).convert("RGBA"))
        image.putalpha(mask(polygon, image.size))
        if name == "jing_window_half":
            image = half_window_aperture(image)
        image.save(target / "layers" / (name + ".png"))
        records.append(
            {"name": name, "street": street, "polygon": polygon, "feather_pixels": 8}
        )
    # Open is already in the plate; an empty RGBA layer is its deliberate state.
    for name in ["jing_window_open", "bridge_window_open", "quay_stall_open"]:
        Image.new("RGBA", (1376, 768)).save(target / "layers" / (name + ".png"))
    plan = json.loads((ROOT / "data/residents/art-production.json").read_text())
    for job in plan["jobs"]:
        if not job["name"].startswith("diary-covers-"):
            continue
        raw = Image.open(
            ROOT / ".local/media/resident-images" / job["name"] / "source.png"
        )
        cw, ch = raw.width // 2, raw.height // 2
        for i, id in enumerate(job["resident_ids"]):
            im = alpha_white(
                raw.crop(
                    ((i % 2) * cw, (i // 2) * ch, (i % 2 + 1) * cw, (i // 2 + 1) * ch)
                )
            )
            box = im.getchannel("A").getbbox()
            if not box:
                raise RuntimeError("Empty diary cover " + id)
            im = im.crop(box)
            im.thumbnail((450, 450), Image.Resampling.LANCZOS)
            out = Image.new("RGBA", (512, 512))
            out.alpha_composite(im, ((512 - im.width) // 2, (512 - im.height) // 2))
            (target / "diary").mkdir(exist_ok=True)
            out.save(target / "diary" / ("diary_" + id + ".png"))
    (ROOT / "data/residents/scene_layers.json").write_text(
        json.dumps(
            {
                "version": 1,
                "canvas": [1376, 768],
                "patches": records,
                "mourning_regions": REGIONS,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n"
    )
    print(
        "adopted five matched mourning scenes, four region edits, twenty diary covers"
    )


if __name__ == "__main__":
    adopt()
