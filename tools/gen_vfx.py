#!/usr/bin/env python3
"""Generate the particle/VFX textures in assets/vfx/ (original, procedural).

Usage:  python3 tools/gen_vfx.py
Outputs white/greyscale RGBA sprites; particle systems tint them with colour ramps.
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vfx")
rng = np.random.default_rng(1234)


def value_noise(size, cells):
    """Smooth tileable-ish value noise in [0, 1]."""
    grid = rng.random((cells + 1, cells + 1))
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    t = np.linspace(0, cells, size, endpoint=False)
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a = grid[i][:, i]
    b = grid[i + 1][:, i]
    c = grid[i][:, i + 1]
    d = grid[i + 1][:, i + 1]
    fy = f[:, None]
    fx = f[None, :]
    return (a * (1 - fy) + b * fy) * (1 - fx) + (c * (1 - fy) + d * fy) * fx


def fbm(size, octaves=5, base=4):
    n = np.zeros((size, size))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        n += value_noise(size, base * 2 ** o) * amp
        total += amp
        amp *= 0.5
    return n / total


def coords(size):
    y, x = np.mgrid[0:size, 0:size].astype(float)
    return (x + 0.5) / size * 2 - 1, (y + 0.5) / size * 2 - 1


def save(name, alpha, rgb=None):
    alpha = np.clip(alpha, 0, 1)
    size = alpha.shape[0]
    if rgb is None:
        rgb = np.ones((size, size, 3))
    img = np.dstack([np.clip(rgb, 0, 1), alpha])
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))
    print("  vfx/" + name)


def smoke(size=128):
    x, y = coords(size)
    r = np.sqrt(x * x + y * y)
    n = fbm(size, 5, 3)
    n2 = fbm(size, 4, 6)
    shape = np.clip(1 - r * (0.7 + 0.9 * n), 0, 1) ** 1.2
    a = shape * np.clip(n * 1.8 - 0.35 + (n2 - 0.5) * 0.6, 0, 1) * 1.3
    shade = 0.7 + 0.3 * n
    save("smoke.png", a, np.dstack([shade] * 3))


def flame(size=128):
    x, y = coords(size)
    n = fbm(size, 4, 4)
    # Teardrop: wide at the bottom, pointed at the top (y = -1 is the top).
    yy = (y + 1) / 2  # 0 top .. 1 bottom
    width = 0.22 + 0.68 * yy ** 0.7
    body = 1 - np.abs(x + (n - 0.5) * 0.7 * (1 - yy)) / width
    body = np.clip(body, 0, 1) * np.clip((yy - 0.05) * 3, 0, 1) * np.clip((1.0 - yy) * 5, 0, 1)
    a = np.clip(body * (0.6 + 0.8 * n), 0, 1) ** 1.2
    core = np.clip(body * 1.6 - 0.6, 0, 1)
    save("flame.png", a, np.dstack([np.ones_like(a), 0.55 + 0.45 * core, 0.2 + 0.8 * core]))


def glow(size=64):
    x, y = coords(size)
    r = np.sqrt(x * x + y * y)
    save("glow.png", np.clip(1 - r, 0, 1) ** 2.2)


def spark(size=64):
    x, y = coords(size)
    r = np.sqrt(x * x + y * y)
    rays = np.maximum(np.clip(1 - np.abs(x) * 14, 0, 1) * np.clip(1 - np.abs(y), 0, 1),
                      np.clip(1 - np.abs(y) * 14, 0, 1) * np.clip(1 - np.abs(x), 0, 1))
    save("spark.png", np.clip(np.clip(1 - r * 2.2, 0, 1) ** 2 + rays * 0.8, 0, 1))


def ember(size=32):
    x, y = coords(size)
    r = np.sqrt(x * x + y * y)
    save("ember.png", np.clip(1 - r * 1.3, 0, 1) ** 1.5)


def rain(w=8, h=64):
    x = (np.arange(w) + 0.5) / w * 2 - 1
    y = (np.arange(h) + 0.5) / h
    a = np.outer(np.clip(y * 1.2, 0, 1) * np.clip((1 - y) * 6, 0, 1), np.clip(1 - np.abs(x) * 1.4, 0, 1))
    img = np.dstack([np.ones((h, w, 3)) * 0.85, a * 0.8])
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "rain.png"))
    print("  vfx/rain.png")


def miasma(size=256):
    """Tileable sickly fog texture for plague clouds and the echo tint."""
    n = fbm(size, 6, 4)
    save("miasma.png", np.clip((n - 0.3) * 1.8, 0, 1))


if __name__ == "__main__":
    for f in (smoke, flame, glow, spark, ember, rain, miasma):
        f()
