#!/usr/bin/env python3
"""Normal maps for pixel-art sprites and tiles, made from the art's own shading
(lighting prototype, 2026-11-30; Laigter is not installed, so this does what its
"emboss from brightness" mode does).

For every frame of a sheet (frames never bleed into each other):
  height = luminance x `brightness` + an edge bevel x `bevel`
           (the bevel rises from 0 at the sprite's outline to 1 `bevel_px` inside it),
  smoothed with a Gaussian of `smoothing` px, then
  normal = normalize(-dh/dx x strength, dh/dy x strength, 1)   (OpenGL / Godot: green up).
See-through pixels and half-transparent ones (drawn shadows) face straight up.
Saved as <name>_n.png next to the picture, same size and layout.

    python3 tools/normal_maps.py                   # every job in tools/normal_maps.json
    python3 tools/normal_maps.py --only wolf       # jobs whose name contains "wolf"
    python3 tools/normal_maps.py --strength 3 ...  # override a setting for this run

Then `godot --headless --path . --import`: the project's import defaults are the pixel-art
ones (lossless, no mipmaps; nearest filtering is the project's texture filter).
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
JOBS = ROOT / "tools/normal_maps.json"
DEFAULTS = {"strength": 2.0, "smoothing": 0.8, "brightness": 1.0, "bevel": 0.6, "bevel_px": 3,
            "alpha_cut": 0.9, "iso_block": False, "top_y": 8}
# Iso blocks (tileset cells, 32 px wide): the three faces' directions before the bumps.
FACE_TOP = np.array([0.0, 0.35, 0.94])
FACE_LEFT = np.array([-0.62, -0.3, 0.72])
FACE_RIGHT = np.array([0.62, -0.3, 0.72])



def gaussian(img: np.ndarray, sigma: float) -> np.ndarray:
    if sigma <= 0:
        return img
    r = max(1, int(round(sigma * 3)))
    x = np.arange(-r, r + 1)
    k = np.exp(-(x * x) / (2 * sigma * sigma))
    k /= k.sum()
    out = np.apply_along_axis(lambda m: np.convolve(m, k, mode="same"), 0, np.pad(img, r, mode="edge"))
    out = np.apply_along_axis(lambda m: np.convolve(m, k, mode="same"), 1, out)
    return out[r:-r, r:-r]


def edge_distance(mask: np.ndarray, limit: int) -> np.ndarray:
    """Steps (4-neighbour) from each solid pixel to the nearest see-through one, capped."""
    dist = np.where(mask, limit, 0).astype(np.float32)
    for _ in range(limit):
        shrunk = dist.copy()
        padded = np.pad(dist, 1, constant_values=0)
        nb = np.minimum.reduce([padded[:-2, 1:-1], padded[2:, 1:-1], padded[1:-1, :-2], padded[1:-1, 2:]])
        shrunk = np.minimum(shrunk, nb + 1)
        shrunk[~mask] = 0
        if np.array_equal(shrunk, dist):
            break
        dist = shrunk
    return dist


def frame_normals(rgba: np.ndarray, s: dict) -> np.ndarray:
    a = rgba[..., 3] / 255.0
    solid = a >= s["alpha_cut"]
    lum = (0.299 * rgba[..., 0] + 0.587 * rgba[..., 1] + 0.114 * rgba[..., 2]) / 255.0
    bevel = edge_distance(solid, int(s["bevel_px"])) / max(1, int(s["bevel_px"]))
    h = np.where(solid, lum * s["brightness"] + bevel * s["bevel"], 0.0)
    h = gaussian(h, s["smoothing"])
    gy, gx = np.gradient(h)
    nx = -gx * s["strength"]
    ny = gy * s["strength"]  # image y runs down; Godot's normal maps have green up
    nz = np.ones_like(nx)
    n = np.stack([nx, ny, nz], axis=-1)
    if s.get("iso_block"):
        # Tilt each face of the block its own way (bumps stay on top of it): the top
        # diamond (centre at top_y + a quarter of the width) faces up, the sides out.
        fh, fw = rgba.shape[:2]
        yy, xx = np.mgrid[0:fh, 0:fw]
        cx, cy = (fw - 1) / 2.0, s["top_y"] + fw / 4.0 - 0.5
        top = np.abs(xx - cx) / (fw / 2.0) + np.abs(yy - cy) / (fw / 4.0) <= 1.0
        base = np.where(top[..., None], FACE_TOP, np.where((xx < fw / 2.0)[..., None], FACE_LEFT, FACE_RIGHT))
        n = base + np.stack([nx, ny, np.zeros_like(nx)], axis=-1) * 0.5
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    flat = np.array([0.0, 0.0, 1.0])
    n[~solid] = flat
    out = np.zeros(rgba.shape, dtype=np.uint8)
    out[..., :3] = np.clip((n * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    out[..., 3] = 255
    return out


def make(path: Path, frame: tuple, s: dict) -> Path:
    img = np.array(Image.open(path).convert("RGBA"), dtype=np.float32)
    H, W = img.shape[:2]
    fw, fh = frame if frame else (W, H)
    out = np.zeros((H, W, 4), dtype=np.uint8)
    for y in range(0, H, fh):
        for x in range(0, W, fw):
            out[y:y + fh, x:x + fw] = frame_normals(img[y:y + fh, x:x + fw], s)
    dest = path.with_name(path.stem + "_n.png")
    Image.fromarray(out, "RGBA").save(dest)
    return dest


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    for k, v in DEFAULTS.items():
        ap.add_argument("--" + k, type=type(v))
    args = ap.parse_args()
    jobs = json.loads(JOBS.read_text())
    for job in jobs["jobs"]:
        if args.only and args.only not in job["name"]:
            continue
        s = {**DEFAULTS, **jobs.get("defaults", {}), **job.get("settings", {})}
        for k in DEFAULTS:
            if getattr(args, k) is not None:
                s[k] = getattr(args, k)
        for f in job["files"]:
            dest = make(ROOT / f, tuple(job["frame"]) if job.get("frame") else None, s)
            print(f"{job['name']}: {dest.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
