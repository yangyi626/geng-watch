#!/usr/bin/env python3
"""Bake AI-drawn source cells into registered 4x4 RGBA atlases.

No local pose warping. Only boundary matte, uniform scaling and translation.
"""
from pathlib import Path
from collections import deque
from PIL import Image, ImageOps, ImageFilter
import argparse, json, hashlib
import numpy as np

ROOT = Path(__file__).resolve().parents[1]


def alpha_white(im):
    rgb = np.asarray(im.convert("RGB"))
    bg = (rgb.min(axis=2) > 218) & (rgb.max(axis=2) - rgb.min(axis=2) < 28)
    # Connected white background only, not the interior pale cuffs or hair.
    h, w = bg.shape
    visited = np.zeros((h, w), bool)
    q = deque()
    for y, x in (
        [(0, x) for x in range(w)]
        + [(h - 1, x) for x in range(w)]
        + [(y, 0) for y in range(h)]
        + [(y, w - 1) for y in range(h)]
    ):
        if bg[y, x] and not visited[y, x]:
            q.append((y, x))
            visited[y, x] = True
    while q:
        y, x = q.popleft()
        for ny, nx in [(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)]:
            if 0 <= ny < h and 0 <= nx < w and bg[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))
    # Background holes between limbs/tools are also screen, but isolated pale
    # cloth highlights remain opaque because saturation/luma guards apply.
    remove = visited | (
        (rgb.min(axis=2) > 246) & (rgb.max(axis=2) - rgb.min(axis=2) < 9)
    )
    a = np.where(remove, 0, 255).astype(np.uint8)
    a = np.asarray(Image.fromarray(a).filter(ImageFilter.GaussianBlur(0.35))).copy()
    rgba = im.convert("RGBA")
    rgba.putalpha(Image.fromarray(a))
    return rgba


def clean_registered_matte(frame, resident_id):
    """Remove paper holes and white spill without altering registered poses."""
    if resident_id not in {"qiu", "deng", "granny", "yue", "a-qing", "bao", "zhou"}:
        return frame
    rgba = np.array(frame.convert("RGBA"), dtype=np.float32)
    rgb, alpha = rgba[:, :, :3], rgba[:, :, 3] / 255.0
    neutral_paper = (rgb.min(axis=2) > 221) & (np.ptp(rgb, axis=2) < 24)
    if resident_id == "qiu":
        # The warp is genuinely pale thread, not screen. Its loom stays in
        # the upper-right region of the uniformly registered source cells.
        neutral_paper[:128, 145:240] = False
    alpha[neutral_paper] = 0.0
    # Source antialias pixels contain a mixture with white backing. Remove
    # that white contribution using the retained matte, rather than painting
    # a dark outline or relying on the street shader to guess it at runtime.
    edge = (alpha > 0.0) & (alpha < 1.0)
    unbacked = (rgb - 255.0 * (1.0 - alpha[:, :, None])) / np.maximum(alpha[:, :, None], .01)
    rgb[edge] = np.clip(unbacked[edge], 0, 255)
    rgba[:, :, :3] = rgb
    rgba[:, :, 3] = alpha * 255
    rgba[alpha == 0, :3] = 0
    return Image.fromarray(rgba.astype(np.uint8), "RGBA")


def registered_frames(im, resident_id="sample"):
    """Keep one scale for the whole performance. Tools changing height must
    never cause the actor to inflate or shrink between source cells."""
    cw, ch = im.width // 4, im.height // 4
    cells = []
    metrics = []
    for i in range(16):
        cell = alpha_white(im.crop(((i % 4) * cw, (i // 4) * ch,
                                    (i % 4 + 1) * cw, (i // 4 + 1) * ch)))
        alpha = np.asarray(cell.getchannel("A"))
        yy, xx = np.where(alpha > 128)
        if len(yy) < 80:
            raise ValueError((resident_id, i, "empty cell"))
        foot_y = float(np.quantile(yy, .998))
        bottom = (alpha > 128) & (np.indices(alpha.shape)[0] >= foot_y - 3)
        _, bx = np.where(bottom)
        foot_x = (np.quantile(bx, .05) + np.quantile(bx, .95)) / 2
        metrics.append({"width":int(xx.max()-xx.min()+1),
                        "height":int(yy.max()-yy.min()+1),
                        "foot_x":float(foot_x), "foot_y":foot_y})
        cells.append(cell)
    scale = min(220 / float(np.median([m["height"] for m in metrics])),
                230 / max(m["width"] for m in metrics),
                232 / max(m["height"] for m in metrics))
    frames, entries = [], []
    for i, (cell, m) in enumerate(zip(cells, metrics)):
        resized = cell.resize((round(cw*scale), round(ch*scale)), Image.Resampling.LANCZOS)
        tx, ty = round(128-m["foot_x"]*scale), round(238-m["foot_y"]*scale)
        frame=Image.new("RGBA",(256,256)); frame.alpha_composite(resized,(tx,ty))
        frames.append(clean_registered_matte(frame, resident_id))
        entries.append({"cell":i,"original_box":[(i%4)*cw,(i//4)*ch,cw,ch],
                        "scale":scale,"translation":[tx,ty]})
    return frames, entries


def people(names=None):
    data = json.loads((ROOT / "data/residents/profiles.json").read_text())
    records = []
    for p in data["people"]:
        id = p["id"]
        if names and id not in names:
            continue
        jobs = json.loads((ROOT / "data/residents/art-production.json").read_text())[
            "jobs"
        ]
        candidates = [
            j["name"]
            for j in jobs
            if j.get("resident_id") == id
            and (
                ROOT / ".local/media/resident-images" / j["name"] / "source.png"
            ).exists()
        ]
        raw = (
            ROOT
            / ".local/media/resident-images"
            / (candidates[-1] if candidates else "person-" + id + "-motion-v1")
            / "source.png"
        )
        if not raw.exists():
            continue
        im = Image.open(raw)
        cw, ch = im.width // 4, im.height // 4
        frames, entries = registered_frames(im, id)
        sheet = Image.new("RGBA", (1024, 1024))
        for i, f in enumerate(frames):
            sheet.alpha_composite(f, ((i % 4) * 256, (i // 4) * 256))
        dest = ROOT / "assets/art/streets/people" / (id + "_sheet.png")
        dest.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(dest)
        frames[0].save(dest.with_name(id + "_A.png"))
        frames[8].save(dest.with_name(id + "_B.png"))
        # Keep a genuine generated pose for watchful demeanor too.
        frames[6].save(dest.with_name(id + "_C.png"))
        records.append(
            {
                "id": id,
                "source_sha256": hashlib.file_digest(
                    raw.open("rb"), "sha256"
                ).hexdigest(),
                "target": str(dest.relative_to(ROOT)),
                "frame_size": [256, 256],
                "frames": entries,
                "method": "AI-drawn source poses; alpha matte, uniform scale and translation only",
            }
        )
    out = ROOT / ".local/review/abcd-r2-20261206"
    out.mkdir(parents=True, exist_ok=True)
    old = (
        json.loads((out / "art-adoption.json").read_text())
        if (out / "art-adoption.json").exists()
        else []
    )
    by = {x["id"]: x for x in old}
    for r in records:
        by[r["id"]] = r
    (out / "art-adoption.json").write_text(
        json.dumps(list(by.values()), ensure_ascii=False, indent=2) + "\n"
    )
    print("adopted people", len(records))


def props():
    raw = ROOT / ".local/media/resident-images/shared-props-v1/source.png"
    if not raw.exists():
        return
    im = Image.open(raw)
    cw, ch = im.width // 4, im.height // 2
    for i, id in enumerate(
        [
            "medicine",
            "charcoal",
            "bowl_warm",
            "bowl_cold",
            "fish",
            "note",
            "flower",
            "wedge",
        ]
    ):
        cell = alpha_white(
            im.crop(((i % 4) * cw, (i // 4) * ch, (i % 4 + 1) * cw, (i // 4 + 1) * ch))
        )
        box = cell.getchannel("A").getbbox()
        cell = cell.crop(box)
        cell.thumbnail((78, 78), Image.Resampling.LANCZOS)
        target = Image.new("RGBA", (80, 80))
        target.alpha_composite(cell, ((80 - cell.width) // 2, (80 - cell.height) // 2))
        dest = ROOT / "assets/art/streets/props" / ("prop_" + id + ".png")
        dest.parent.mkdir(parents=True, exist_ok=True)
        target.save(dest)
    print("adopted eight props")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--people", nargs="*")
    a = p.parse_args()
    people(a.people)
    props()
