#!/usr/bin/env python3
"""Texturas procedurais cartoon do cenario v6 (PIL + numpy, sem assets externos).
Gera albedo + normal map (Sobel do relevo) em assets/textures/."""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(42)


def save(img, name):
    img.save(os.path.join(OUT, name + ".png"))
    print(name, img.size)


def normal_from_height(height, strength=2.0, name=None):
    h = np.asarray(height, dtype=np.float32) / 255.0
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    img = Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB")
    if name:
        save(img, name)
    return img


def noise(size, octaves=(4, 8, 16, 32, 64), seed=1):
    r = np.random.default_rng(seed)
    total = np.zeros((size, size), np.float32)
    amp = 1.0
    for o in octaves:
        small = r.random((o, o)).astype(np.float32)
        # tileavel: interpola com wrap via resize de imagem dobrada
        im = Image.fromarray((small * 255).astype(np.uint8)).resize(
            (size, size), Image.BICUBIC)
        total += np.asarray(im, np.float32) / 255.0 * amp
        amp *= 0.55
    total /= total.max()
    return total


def wood_floor(size=1024):
    """Tabuas quentes com veios, nos e juntas; relevo nas juntas."""
    img = Image.new("RGB", (size, size))
    d = ImageDraw.Draw(img)
    height = Image.new("L", (size, size), 200)
    hd = ImageDraw.Draw(height)
    planks = 6
    ph = size // planks
    n = noise(size, (8, 32, 128), seed=3)
    arr = np.zeros((size, size, 3), np.float32)
    dark = np.array([146, 96, 58], np.float32)
    light = np.array([196, 140, 92], np.float32)
    for p in range(planks):
        tone = 0.88 + rng.random() * 0.24
        for y in range(p * ph, (p + 1) * ph):
            grain = 0.5 + 0.5 * np.sin(
                (y + n[y] * 14.0) * 0.55 + n[y] * 4.0)
            t = np.clip(grain * 0.35 + n[y] * 0.75, 0, 1)
            arr[y] = (dark[None, :] + (light - dark)[None, :] * t[:, None]) * tone
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for p in range(planks + 1):
        y = p * ph
        d.line([(0, y), (size, y)], fill=(96, 60, 36), width=4)
        hd.line([(0, y), (size, y)], fill=60, width=5)
    for p in range(planks):
        jx = int(rng.random() * size)
        d.line([(jx, p * ph), (jx, (p + 1) * ph)], fill=(96, 60, 36), width=4)
        hd.line([(jx, p * ph), (jx, (p + 1) * ph)], fill=60, width=5)
        # no da madeira
        kx, ky = int(rng.random() * size), p * ph + ph // 2
        for r in range(16, 2, -3):
            d.ellipse([kx - r * 1.6, ky - r, kx + r * 1.6, ky + r],
                      outline=(120, 76, 44), width=2)
    save(img, "wood")
    normal_from_height(height.filter(ImageFilter.GaussianBlur(1.2)), 1.6, "wood_n")


def wallpaper(size=512):
    base = np.array([247, 232, 204], np.float32)
    n = noise(size, (16, 64), seed=9)
    arr = np.ones((size, size, 3), np.float32) * base
    xs = np.arange(size)[None, :]
    stripe = 0.5 + 0.5 * np.sin(xs / size * math.pi * 2 * 6)
    arr *= (0.965 + stripe[:, :, None] * 0.045)
    arr *= (0.985 + n[:, :, None] * 0.03)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    # raminhos/diamantes discretos
    step = 64
    for gy in range(-1, size // step + 1):
        for gx in range(-1, size // step + 1):
            cx = gx * step + (step // 2 if gy % 2 else 0)
            cy = gy * step + step // 2
            d.polygon([(cx, cy - 13), (cx + 9, cy), (cx, cy + 13), (cx - 9, cy)],
                      outline=(222, 190, 148), width=2)
            d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(214, 172, 128))
            for sx in (-1, 1):
                d.arc([cx + sx * 10 - 8, cy - 8, cx + sx * 10 + 8, cy + 8],
                      200 if sx < 0 else -20, 340 if sx < 0 else 160,
                      fill=(226, 198, 158), width=2)
    save(img, "wall")


def brick(size=512):
    img = Image.new("RGB", (size, size), (216, 196, 178))
    d = ImageDraw.Draw(img)
    height = Image.new("L", (size, size), 40)
    hd = ImageDraw.Draw(height)
    bh, bw, gap = 42, 118, 9
    palette = [(178, 92, 70), (190, 102, 76), (166, 84, 66),
               (198, 112, 82), (172, 96, 78)]
    row = 0
    y = 0
    while y < size:
        off = -bw // 2 if row % 2 else 0
        x = off
        while x < size:
            c = palette[rng.integers(len(palette))]
            tone = 0.9 + rng.random() * 0.2
            c = tuple(int(v * tone) for v in c)
            d.rounded_rectangle([x + gap // 2, y + gap // 2, x + bw - gap // 2,
                                 y + bh - gap // 2], radius=7, fill=c)
            hd.rounded_rectangle([x + gap // 2, y + gap // 2, x + bw - gap // 2,
                                  y + bh - gap // 2], radius=7, fill=210)
            x += bw
        y += bh
        row += 1
    n = noise(size, (32, 128), seed=5)
    arr = np.asarray(img, np.float32) * (0.92 + n[:, :, None] * 0.16)
    save(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)), "brick")
    normal_from_height(height.filter(ImageFilter.GaussianBlur(2)), 2.2, "brick_n")


def grass(size=512):
    n = noise(size, (8, 32, 128), seed=7)
    dark = np.array([74, 140, 62], np.float32)
    light = np.array([128, 190, 86], np.float32)
    arr = dark[None, None, :] + (light - dark)[None, None, :] * n[:, :, None]
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for _ in range(2600):
        x, y = rng.random() * size, rng.random() * size
        ln = 5 + rng.random() * 8
        lean = (rng.random() - 0.5) * 6
        c = (int(90 + rng.random() * 70), int(160 + rng.random() * 60),
             int(70 + rng.random() * 40))
        d.line([(x, y), (x + lean, y - ln)], fill=c, width=2)
    save(img, "grass")


def siding(size=512):
    img = Image.new("RGB", (size, size), (168, 190, 164))
    d = ImageDraw.Draw(img)
    height = Image.new("L", (size, size), 190)
    hd = ImageDraw.Draw(height)
    bh = 64
    for y in range(0, size, bh):
        tone = 0.94 + rng.random() * 0.1
        c = tuple(int(v * tone) for v in (168, 190, 164))
        d.rectangle([0, y, size, y + bh], fill=c)
        d.line([(0, y + bh - 3), (size, y + bh - 3)], fill=(118, 140, 116), width=5)
        d.line([(0, y + 2), (size, y + 2)], fill=(196, 214, 190), width=3)
        hd.line([(0, y + bh - 3), (size, y + bh - 3)], fill=50, width=6)
    save(img, "siding")
    normal_from_height(height.filter(ImageFilter.GaussianBlur(1.5)), 1.8, "siding_n")


def shingle(size=512):
    img = Image.new("RGB", (size, size), (150, 84, 66))
    d = ImageDraw.Draw(img)
    height = Image.new("L", (size, size), 60)
    hd = ImageDraw.Draw(height)
    bh, bw = 64, 86
    palette = [(186, 98, 74), (172, 88, 68), (198, 110, 80), (160, 82, 64)]
    row = 0
    y = 0
    while y < size:
        off = -bw // 2 if row % 2 else 0
        x = off
        while x < size:
            c = palette[rng.integers(len(palette))]
            d.rounded_rectangle([x + 3, y + 3, x + bw - 3, y + bh + 14],
                                radius=16, fill=c)
            hd.rounded_rectangle([x + 3, y + 3, x + bw - 3, y + bh + 14],
                                 radius=16, fill=205)
            x += bw
        y += bh
        row += 1
    save(img, "shingle")
    normal_from_height(height.filter(ImageFilter.GaussianBlur(2)), 2.0, "shingle_n")


def stone(size=512):
    n = noise(size, (8, 32, 128), seed=11)
    dark = np.array([150, 148, 146], np.float32)
    light = np.array([206, 202, 194], np.float32)
    arr = dark[None, None, :] + (light - dark)[None, None, :] * n[:, :, None]
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x, y = rng.random() * size, rng.random() * size
        r = 1 + rng.random() * 3
        v = int(130 + rng.random() * 90)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(v, v, v - 4))
    save(img, "stone")


def paw(size=128):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (70, 86, 96, 150)
    d.ellipse([34, 58, 94, 112], fill=c)
    for cx, cy, r in [(24, 44, 15), (50, 26, 16), (80, 26, 16), (105, 46, 15)]:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)
    save(img, "paw")


def caustics(size=256):
    n1 = noise(size, (16, 32), seed=21)
    n2 = noise(size, (16, 32), seed=33)
    v = np.abs(n1 - n2)
    glow = np.clip(1.0 - v * 6.0, 0, 1) ** 2
    arr = np.zeros((size, size, 4), np.uint8)
    arr[:, :, 0] = 190
    arr[:, :, 1] = 235
    arr[:, :, 2] = 255
    arr[:, :, 3] = (glow * 170).astype(np.uint8)
    save(Image.fromarray(arr, "RGBA"), "caustics")


if __name__ == "__main__":
    wood_floor()
    wallpaper()
    brick()
    grass()
    siding()
    shingle()
    stone()
    paw()
    caustics()
