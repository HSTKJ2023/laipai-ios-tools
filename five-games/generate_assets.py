#!/usr/bin/env python3
"""Generate original AppIcons, scene art, and stereo WAV audio for the five games.

All assets are produced procedurally with Pillow + NumPy so the repository stays
small. Each game loads these files from its WKWebView bundle at runtime.
"""
from __future__ import annotations

import math
import os
import struct
import wave
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
SR = 44100
TARGET_MIN_MB = 46.0
TARGET_MAX_MB = 54.0
TARGET_MID_MB = 50.0

GAMES = {
    "ShadowBlade": {
        "title": "影刃破阵",
        "theme": "blade",
        "art": [
            ("title", 1920, 1080, "title"),
            ("stage_bamboo", 1920, 1080, "bamboo"),
            ("stage_temple", 1920, 1080, "temple"),
            ("stage_peak", 1920, 1080, "peak"),
            ("boss_warlord", 1280, 1280, "boss_blade"),
            ("hero_portrait", 1024, 1024, "hero_blade"),
        ],
        "scale": "minor",
        "bpm": 128,
        "keys": (50, 53, 57, 62),
    },
    "StarStrike": {
        "title": "星海突击",
        "theme": "space",
        "art": [
            ("title", 1920, 1080, "title"),
            ("sector_nebula", 1920, 1080, "nebula"),
            ("sector_asteroid", 1920, 1080, "asteroid"),
            ("sector_core", 1920, 1080, "core"),
            ("boss_dreadnought", 1280, 1280, "boss_ship"),
            ("boss_hive", 1280, 1280, "boss_hive"),
            ("boss_core", 1280, 1280, "boss_core"),
            ("fighter", 768, 768, "fighter"),
        ],
        "scale": "phrygian",
        "bpm": 140,
        "keys": (48, 51, 55, 60),
    },
    "QingyunRPG": {
        "title": "青云问道录",
        "theme": "xianxia",
        "art": [
            ("title", 1920, 1080, "title"),
            ("world_qingyun", 1920, 1080, "qingyun"),
            ("battle_valley", 1920, 1080, "valley"),
            ("npc_elder", 1024, 1024, "elder"),
            ("npc_herbalist", 1024, 1024, "herbalist"),
            ("demon_boss", 1280, 1280, "boss_demon"),
            ("tileset", 1024, 1024, "tiles"),
        ],
        "scale": "penta",
        "bpm": 92,
        "keys": (55, 57, 60, 62),
    },
    "IronBastion": {
        "title": "铁壁防线",
        "theme": "fortress",
        "art": [
            ("title", 1920, 1080, "title"),
            ("map_pass", 1920, 1080, "pass"),
            ("map_river", 1920, 1080, "river"),
            ("map_citadel", 1920, 1080, "citadel"),
            ("commander", 1024, 1024, "commander"),
            ("tower_sheet", 1024, 1024, "towers"),
        ],
        "scale": "dorian",
        "bpm": 110,
        "keys": (46, 49, 53, 58),
    },
    "MistManor": {
        "title": "迷雾古宅",
        "theme": "manor",
        "art": [
            ("title", 1920, 1080, "title"),
            ("room_hall", 1920, 1080, "hall"),
            ("room_study", 1920, 1080, "study"),
            ("room_bedroom", 1920, 1080, "bedroom"),
            ("room_cellar", 1920, 1080, "cellar"),
            ("room_attic", 1920, 1080, "attic"),
            ("room_garden", 1920, 1080, "garden"),
            ("room_lab", 1920, 1080, "lab"),
            ("ending_dawn", 1920, 1080, "dawn"),
            ("ending_curse", 1920, 1080, "curse"),
        ],
        "scale": "minor",
        "bpm": 72,
        "keys": (45, 48, 52, 57),
    },
}

SCALES = {
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "penta": [0, 2, 4, 7, 9],
}


def midi_hz(n: float) -> float:
    return 440.0 * (2.0 ** ((n - 69.0) / 12.0))


def font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Light.ttc",
        "/System/Library/Fonts/Supplemental/Songti.ttc",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size, index=0)
            except OSError:
                continue
    return ImageFont.load_default()


def fbm(h: int, w: int, seed: int, octaves: int = 5) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    total = 0.0
    for i in range(octaves):
        gh = max(2, h // (2 ** (octaves - i)))
        gw = max(2, w // (2 ** (octaves - i)))
        grid = rng.random((gh, gw), dtype=np.float32)
        layer = np.array(
            Image.fromarray((grid * 255).astype(np.uint8), mode="L").resize((w, h), Image.BICUBIC),
            dtype=np.float32,
        ) / 255.0
        acc += layer * amp
        total += amp
        amp *= 0.55
    acc /= total
    return acc


def lerp_color(a, b, t):
    t = np.clip(t, 0.0, 1.0)[..., None]
    return (np.array(a, dtype=np.float32) * (1 - t) + np.array(b, dtype=np.float32) * t).astype(np.uint8)


def paint_sky(h, w, top, bot, seed):
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    noise = fbm(h, w, seed, 4)
    t = np.clip(y + (noise - 0.5) * 0.18, 0, 1)
    rgb = lerp_color(top, bot, t)
    return rgb


def add_grain(img: Image.Image, seed: int, amount: float = 10.0) -> Image.Image:
    arr = np.array(img).astype(np.int16)
    rng = np.random.default_rng(seed)
    noise = rng.integers(-int(amount), int(amount) + 1, size=arr.shape[:2], dtype=np.int16)
    arr[..., 0] = np.clip(arr[..., 0] + noise, 0, 255)
    arr[..., 1] = np.clip(arr[..., 1] + noise, 0, 255)
    arr[..., 2] = np.clip(arr[..., 2] + noise, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGB")


def vignette(img: Image.Image, strength: float = 0.55) -> Image.Image:
    w, h = img.size
    y, x = np.ogrid[:h, :w]
    cy, cx = h / 2.0, w / 2.0
    ny = (y - cy) / cy
    nx = (x - cx) / cx
    r = np.sqrt(nx * nx + ny * ny)
    mask = np.clip(1.0 - strength * np.clip(r - 0.25, 0, 1) ** 1.4, 0.25, 1.0)
    arr = np.array(img).astype(np.float32)
    arr *= mask[..., None]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")


def draw_mountains(draw: ImageDraw.ImageDraw, w, h, base_y, color, seed, peaks=7):
    rng = np.random.default_rng(seed)
    pts = [(0, h)]
    for i in range(peaks + 1):
        x = int(i * w / peaks)
        y = int(base_y - rng.integers(40, 220))
        pts.append((x, y))
    pts += [(w, h)]
    draw.polygon(pts, fill=color)


def draw_title_banner(img: Image.Image, title: str, subtitle: str, fill=(255, 236, 196)):
    draw = ImageDraw.Draw(img)
    w, h = img.size
    fnt = font(max(48, w // 16))
    sub = font(max(22, w // 42))
    bbox = draw.textbbox((0, 0), title, font=fnt)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = (w - tw) // 2
    y = int(h * 0.38)
    draw.rectangle((x - 36, y - 24, x + tw + 36, y + th + 28), fill=(8, 8, 12, ))
    draw.text((x + 3, y + 3), title, font=fnt, fill=(0, 0, 0))
    draw.text((x, y), title, font=fnt, fill=fill)
    sb = draw.textbbox((0, 0), subtitle, font=sub)
    sw = sb[2] - sb[0]
    draw.text(((w - sw) // 2, y + th + 40), subtitle, font=sub, fill=(230, 230, 230))


def render_scene(kind: str, w: int, h: int, seed: int, title: str) -> Image.Image:
    palettes = {
        "title": ((12, 10, 28), (48, 22, 36)),
        "bamboo": ((18, 42, 28), (86, 120, 62)),
        "temple": ((28, 18, 22), (120, 64, 42)),
        "peak": ((16, 22, 48), (180, 196, 220)),
        "nebula": ((6, 8, 28), (62, 18, 92)),
        "asteroid": ((8, 10, 18), (48, 42, 38)),
        "core": ((18, 4, 8), (180, 48, 22)),
        "qingyun": ((92, 150, 186), (46, 92, 64)),
        "valley": ((36, 48, 72), (28, 64, 48)),
        "pass": ((70, 86, 78), (48, 52, 40)),
        "river": ((64, 110, 140), (42, 78, 58)),
        "citadel": ((42, 38, 48), (92, 70, 48)),
        "hall": ((28, 22, 20), (78, 58, 42)),
        "study": ((32, 24, 18), (92, 68, 40)),
        "bedroom": ((26, 18, 28), (78, 48, 62)),
        "cellar": ((12, 12, 14), (42, 36, 30)),
        "attic": ((22, 18, 16), (70, 54, 36)),
        "garden": ((18, 28, 36), (48, 72, 52)),
        "lab": ((16, 22, 24), (48, 72, 68)),
        "dawn": ((48, 72, 110), (230, 170, 110)),
        "curse": ((18, 6, 10), (92, 16, 28)),
    }
    top, bot = palettes.get(kind, ((20, 20, 30), (60, 60, 70)))
    rgb = paint_sky(h, w, top, bot, seed)
    img = Image.fromarray(rgb, mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")
    rng = np.random.default_rng(seed)

    if kind in {"bamboo", "qingyun", "garden", "valley"}:
        draw_mountains(draw, w, h, int(h * 0.62), (28, 48, 36, 255), seed + 1, 8)
        for i in range(28):
            x = int(rng.integers(0, w))
            bh = int(rng.integers(h // 4, h // 2))
            draw.rectangle((x, h - bh, x + 10, h), fill=(24, 70, 36, 230))
            draw.ellipse((x - 18, h - bh - 10, x + 28, h - bh + 40), fill=(46, 120, 58, 200))
    elif kind in {"temple", "peak", "pass", "citadel"}:
        draw_mountains(draw, w, h, int(h * 0.58), (36, 32, 40, 255), seed + 2, 6)
        draw.polygon(
            [(w * 0.38, h * 0.62), (w * 0.50, h * 0.34), (w * 0.62, h * 0.62)],
            fill=(92, 48, 36, 255),
        )
        draw.rectangle((w * 0.42, h * 0.50, w * 0.58, h * 0.72), fill=(70, 38, 30, 255))
        draw.polygon(
            [(w * 0.40, h * 0.50), (w * 0.50, h * 0.40), (w * 0.60, h * 0.50)],
            fill=(140, 48, 36, 255),
        )
    elif kind in {"nebula", "asteroid", "core"}:
        stars = rng.random((h, w))
        arr = np.array(img)
        arr[stars > 0.996] = (255, 255, 240)
        arr[stars > 0.9985] = (180, 220, 255)
        img = Image.fromarray(arr, mode="RGB")
        draw = ImageDraw.Draw(img, "RGBA")
        for i in range(18):
            x = int(rng.integers(0, w))
            y = int(rng.integers(0, h))
            r = int(rng.integers(18, 90))
            col = (int(rng.integers(80, 220)), int(rng.integers(40, 120)), int(rng.integers(120, 255)), 70)
            draw.ellipse((x - r, y - r, x + r, y + r), fill=col)
        if kind == "asteroid":
            for i in range(22):
                x = int(rng.integers(0, w))
                y = int(rng.integers(0, h))
                r = int(rng.integers(12, 48))
                draw.ellipse((x, y, x + r, y + r), fill=(90, 82, 74, 230))
        if kind == "core":
            draw.ellipse((w * 0.35, h * 0.22, w * 0.65, h * 0.78), fill=(220, 70, 30, 90))
    elif kind in {"hall", "study", "bedroom", "cellar", "attic", "lab"}:
        draw.rectangle((0, int(h * 0.62), w, h), fill=(48, 34, 26, 255))
        draw.polygon([(0, int(h * 0.62)), (w, int(h * 0.62)), (int(w * 0.82), int(h * 0.48)), (int(w * 0.18), int(h * 0.48))], fill=(62, 46, 36, 255))
        draw.rectangle((int(w * 0.08), int(h * 0.18), int(w * 0.28), int(h * 0.58)), fill=(18, 16, 20, 255))
        draw.rectangle((int(w * 0.72), int(h * 0.18), int(w * 0.92), int(h * 0.58)), fill=(18, 16, 20, 255))
        if kind == "study":
            for i in range(6):
                x0 = int(w * 0.34) + i * 40
                draw.rectangle((x0, int(h * 0.28), x0 + 28, int(h * 0.58)), fill=(90, 40, 28, 255))
        if kind == "lab":
            draw.ellipse((int(w * 0.42), int(h * 0.30), int(w * 0.58), int(h * 0.52)), fill=(80, 180, 160, 120))
        if kind == "cellar":
            draw.rectangle((int(w * 0.44), int(h * 0.40), int(w * 0.56), int(h * 0.62)), fill=(20, 16, 14, 255))
        # moon / window light
        draw.ellipse((int(w * 0.12), int(h * 0.22), int(w * 0.24), int(h * 0.40)), fill=(180, 190, 210, 80))
    elif kind == "river":
        draw.rectangle((0, int(h * 0.55), w, h), fill=(36, 86, 110, 255))
        draw.polygon([(0, int(h * 0.55)), (w, int(h * 0.50)), (w, int(h * 0.62)), (0, int(h * 0.68))], fill=(48, 110, 130, 255))
        draw.rectangle((int(w * 0.46), int(h * 0.42), int(w * 0.54), int(h * 0.70)), fill=(90, 70, 48, 255))
    elif kind in {"dawn", "curse"}:
        draw_mountains(draw, w, h, int(h * 0.70), (24, 18, 22, 255), seed + 4, 5)
        draw.rectangle((int(w * 0.40), int(h * 0.48), int(w * 0.60), int(h * 0.78)), fill=(40, 28, 24, 255))

    if kind == "title":
        draw_title_banner(img, title, "点击开始")
    img = add_grain(img, seed + 9, 12)
    img = vignette(img, 0.5)
    return img.filter(ImageFilter.SMOOTH)


def render_portrait(kind: str, w: int, h: int, seed: int, title: str) -> Image.Image:
    pal = {
        "boss_blade": ((40, 8, 12), (180, 40, 36), (220, 200, 160)),
        "hero_blade": ((10, 16, 28), (40, 80, 120), (230, 230, 240)),
        "boss_ship": ((8, 10, 28), (40, 80, 160), (180, 220, 255)),
        "boss_hive": ((18, 8, 28), (120, 40, 140), (230, 180, 255)),
        "boss_core": ((28, 6, 6), (200, 50, 20), (255, 200, 80)),
        "fighter": ((6, 10, 24), (30, 90, 160), (200, 230, 255)),
        "elder": ((24, 36, 28), (80, 120, 70), (230, 220, 180)),
        "herbalist": ((20, 40, 28), (60, 130, 80), (210, 230, 180)),
        "boss_demon": ((28, 4, 8), (140, 16, 24), (255, 80, 60)),
        "commander": ((24, 28, 22), (70, 80, 50), (220, 210, 170)),
        "tiles": ((30, 50, 36), (70, 110, 60), (180, 200, 140)),
        "towers": ((28, 30, 26), (80, 70, 48), (200, 180, 120)),
    }
    bg, accent, light = pal.get(kind, ((20, 20, 24), (80, 80, 90), (220, 220, 220)))
    rgb = paint_sky(h, w, bg, accent, seed)
    img = Image.fromarray(rgb, mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")
    cx, cy = w // 2, int(h * 0.52)

    if kind == "tiles":
        tile = 64
        colors = [(46, 92, 52), (58, 110, 64), (92, 78, 48), (48, 78, 110), (70, 70, 74), (36, 64, 40)]
        for y in range(0, h, tile):
            for x in range(0, w, tile):
                c = colors[((x // tile) + (y // tile) + seed) % len(colors)]
                draw.rectangle((x, y, x + tile - 2, y + tile - 2), fill=c + (255,))
                if (x + y) % 128 == 0:
                    draw.ellipse((x + 16, y + 16, x + 40, y + 40), fill=(30, 70, 36, 180))
    elif kind == "towers":
        names = [(80, 90, 70), (120, 70, 40), (50, 90, 130), (110, 90, 40)]
        for i, col in enumerate(names):
            x = 80 + (i % 2) * 460
            y = 80 + (i // 2) * 460
            draw.rectangle((x, y + 80, x + 280, y + 360), fill=col + (255,))
            draw.polygon([(x - 20, y + 80), (x + 140, y), (x + 300, y + 80)], fill=(40, 36, 30, 255))
            draw.rectangle((x + 110, y + 180, x + 170, y + 360), fill=(30, 24, 20, 255))
    elif kind == "fighter":
        draw.polygon([(cx, cy - 220), (cx + 70, cy + 40), (cx + 240, cy + 80), (cx + 40, cy + 90), (cx, cy + 210), (cx - 40, cy + 90), (cx - 240, cy + 80), (cx - 70, cy + 40)], fill=accent + (255,))
        draw.polygon([(cx, cy - 160), (cx + 28, cy + 20), (cx, cy + 80), (cx - 28, cy + 20)], fill=light + (255,))
        draw.ellipse((cx - 18, cy - 40, cx + 18, cy + 10), fill=(80, 200, 255, 220))
    else:
        # stylized character / boss bust
        draw.ellipse((cx - 210, cy - 40, cx + 210, cy + 280), fill=accent + (230,))
        draw.ellipse((cx - 120, cy - 220, cx + 120, cy + 20), fill=light + (255,))
        draw.ellipse((cx - 70, cy - 150, cx - 20, cy - 100), fill=(20, 16, 16, 255))
        draw.ellipse((cx + 20, cy - 150, cx + 70, cy - 100), fill=(20, 16, 16, 255))
        if "boss" in kind or "demon" in kind:
            draw.polygon([(cx - 130, cy - 180), (cx - 180, cy - 300), (cx - 70, cy - 200)], fill=(40, 10, 10, 255))
            draw.polygon([(cx + 130, cy - 180), (cx + 180, cy - 300), (cx + 70, cy - 200)], fill=(40, 10, 10, 255))
            draw.line((cx - 78, cy - 168, cx - 18, cy - 148), fill=(40, 10, 10, 255), width=8)
            draw.line((cx + 78, cy - 168, cx + 18, cy - 148), fill=(40, 10, 10, 255), width=8)
            draw.arc((cx - 50, cy - 70, cx + 50, cy - 10), 200, 340, fill=(80, 10, 10, 255), width=6)
        else:
            draw.arc((cx - 40, cy - 80, cx + 40, cy - 30), 20, 160, fill=(80, 40, 40, 255), width=5)
        if kind == "hero_blade":
            draw.polygon([(cx + 90, cy - 40), (cx + 250, cy - 260), (cx + 270, cy - 240), (cx + 120, cy - 10)], fill=(200, 210, 230, 255))
        if kind == "commander":
            draw.rectangle((cx - 140, cy - 230, cx + 140, cy - 180), fill=(50, 56, 36, 255))

    img = add_grain(img, seed + 3, 11)
    img = vignette(img, 0.45)
    return img


def render_icon(theme: str, title: str, seed: int) -> Image.Image:
    size = 1024
    themes = {
        "blade": ((18, 8, 12), (160, 28, 36), (240, 220, 180)),
        "space": ((6, 10, 28), (30, 90, 180), (180, 230, 255)),
        "xianxia": ((16, 36, 28), (50, 120, 80), (230, 220, 160)),
        "fortress": ((22, 24, 20), (90, 78, 48), (220, 200, 150)),
        "manor": ((16, 12, 18), (70, 40, 70), (210, 190, 210)),
    }
    bg, accent, light = themes[theme]
    rgb = paint_sky(size, size, bg, accent, seed)
    img = Image.fromarray(rgb, mode="RGB")
    draw = ImageDraw.Draw(img, "RGBA")
    draw.rounded_rectangle((48, 48, 976, 976), radius=180, outline=light + (255,), width=18)
    cx = cy = 512
    if theme == "blade":
        draw.polygon([(cx, 180), (cx + 46, 620), (cx, 860), (cx - 46, 620)], fill=light + (255,))
        draw.polygon([(cx - 160, 600), (cx + 160, 600), (cx + 120, 660), (cx - 120, 660)], fill=accent + (255,))
        draw.ellipse((cx - 40, 820, cx + 40, 900), fill=(90, 30, 30, 255))
    elif theme == "space":
        draw.polygon([(cx, 180), (cx + 80, 560), (cx + 280, 640), (cx + 50, 660), (cx, 860), (cx - 50, 660), (cx - 280, 640), (cx - 80, 560)], fill=light + (255,))
        draw.ellipse((cx - 36, 500, cx + 36, 572), fill=(40, 180, 255, 255))
    elif theme == "xianxia":
        draw.ellipse((cx - 220, 260, cx + 220, 700), outline=light + (255,), width=16)
        draw.polygon([(cx, 220), (cx + 40, 520), (cx, 780), (cx - 40, 520)], fill=accent + (255,))
        draw.ellipse((cx - 50, 470, cx + 50, 570), fill=light + (255,))
    elif theme == "fortress":
        draw.rectangle((280, 420, 744, 820), fill=accent + (255,))
        for x in (280, 400, 520, 640):
            draw.rectangle((x, 340, x + 90, 430), fill=light + (255,))
        draw.rectangle((470, 620, 554, 820), fill=(30, 24, 18, 255))
    else:
        draw.polygon([(220, 500), (512, 220), (804, 500)], fill=accent + (255,))
        draw.rectangle((280, 500, 744, 840), fill=(40, 30, 36, 255))
        draw.rectangle((470, 640, 554, 840), fill=(16, 12, 14, 255))
        draw.ellipse((470, 300, 554, 384), fill=(200, 210, 230, 180))
    fnt = font(72)
    draw = ImageDraw.Draw(img)
    bbox = draw.textbbox((0, 0), title, font=fnt)
    tw = bbox[2] - bbox[0]
    draw.text(((size - tw) // 2 + 2, 900), title, font=fnt, fill=(0, 0, 0))
    draw.text(((size - tw) // 2, 898), title, font=fnt, fill=light)
    img = add_grain(img, seed, 8)
    return img.convert("RGB")


def write_wav(path: Path, stereo: np.ndarray) -> None:
    stereo = np.clip(stereo, -1.0, 1.0)
    pcm = (stereo * 32767.0).astype(np.int16)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def env_curve(n: int, attack: float, release: float) -> np.ndarray:
    e = np.ones(n, dtype=np.float32)
    a = min(n, max(1, int(attack * SR)))
    r = min(n, max(1, int(release * SR)))
    e[:a] = np.linspace(0, 1, a, dtype=np.float32)
    e[-r:] *= np.linspace(1, 0, r, dtype=np.float32)
    return e


def osc(freq: np.ndarray | float, n: int, kind: str = "sine") -> np.ndarray:
    t = np.arange(n, dtype=np.float32) / SR
    if np.isscalar(freq):
        phase = 2 * np.pi * float(freq) * t
    else:
        freq = np.asarray(freq, dtype=np.float32)
        phase = 2 * np.pi * np.cumsum(freq) / SR
    if kind == "sine":
        return np.sin(phase).astype(np.float32)
    if kind == "square":
        return np.sign(np.sin(phase)).astype(np.float32) * 0.6
    if kind == "saw":
        return (2.0 * ((phase / (2 * np.pi)) % 1.0) - 1.0).astype(np.float32) * 0.5
    if kind == "triangle":
        return (2.0 * np.abs(2.0 * ((phase / (2 * np.pi)) % 1.0) - 1.0) - 1.0).astype(np.float32)
    return np.sin(phase).astype(np.float32)


def pan_stereo(mono: np.ndarray, pan: float) -> np.ndarray:
    pan = float(np.clip(pan, -1, 1))
    left = math.cos((pan + 1) * math.pi / 4)
    right = math.sin((pan + 1) * math.pi / 4)
    out = np.stack([mono * left, mono * right], axis=1)
    return out.astype(np.float32)


def soft_clip(x: np.ndarray) -> np.ndarray:
    return np.tanh(x * 1.15).astype(np.float32)


def synth_bgm(seconds: float, bpm: int, scale_name: str, root: int, seed: int, mood: str) -> np.ndarray:
    n = int(seconds * SR)
    rng = np.random.default_rng(seed)
    scale = SCALES[scale_name]
    t = np.arange(n, dtype=np.float32) / SR
    beat = 60.0 / bpm
    mix = np.zeros((n, 2), dtype=np.float32)

    # evolving pad
    pad = np.zeros(n, dtype=np.float32)
    for i, deg in enumerate(scale[:4]):
        freq = midi_hz(root + deg + (12 if i > 1 else 0))
        wobble = freq * (1.0 + 0.003 * np.sin(2 * np.pi * (0.07 + i * 0.02) * t))
        pad += osc(wobble, n, "sine") * (0.10 - i * 0.015)
        pad += osc(wobble * 0.5, n, "triangle") * 0.04
    pad *= 0.55 + 0.45 * np.sin(2 * np.pi * t / max(8.0, seconds / 3))
    mix += pan_stereo(pad, -0.15)

    # bass pulses
    bass = np.zeros(n, dtype=np.float32)
    step = int(beat * SR)
    pos = 0
    deg_i = 0
    while pos < n:
        length = min(step, n - pos)
        deg = scale[deg_i % len(scale)]
        freq = midi_hz(root - 12 + deg)
        tone = osc(freq, length, "saw" if mood != "manor" else "triangle")
        tone *= env_curve(length, 0.01, min(0.18, length / SR * 0.6))
        bass[pos : pos + length] += tone * 0.28
        pos += step
        deg_i += 1 if rng.random() > 0.35 else 2
    mix += pan_stereo(bass, 0.0)

    # lead melody
    lead = np.zeros(n, dtype=np.float32)
    note_len = int(beat * SR * (0.5 if mood in {"blade", "space"} else 1.0))
    pos = int(beat * SR * 2)
    idx = 0
    while pos < n - note_len:
        if rng.random() > 0.18:
            deg = scale[int(rng.integers(0, len(scale)))]
            octv = 12 if rng.random() > 0.4 else 0
            freq = midi_hz(root + 12 + deg + octv)
            tone = osc(freq, note_len, "triangle" if mood == "xianxia" else "square")
            tone *= env_curve(note_len, 0.01, 0.12) * (0.16 if mood != "manor" else 0.10)
            lead[pos : pos + note_len] += tone
        pos += note_len
        idx += 1
    mix += pan_stereo(lead, 0.22)

    # drums / pulse
    drums = np.zeros(n, dtype=np.float32)
    pos = 0
    beat_i = 0
    noise = rng.standard_normal(n).astype(np.float32)
    while pos < n:
        # kick
        klen = min(int(0.18 * SR), n - pos)
        kt = np.arange(klen, dtype=np.float32) / SR
        kick = np.sin(2 * np.pi * (90 - 50 * kt) * kt) * np.exp(-kt * 18)
        drums[pos : pos + klen] += kick.astype(np.float32) * (0.55 if mood != "manor" else 0.28)
        # hat
        if beat_i % 1 == 0:
            hpos = pos + step // 2
            hlen = min(int(0.05 * SR), n - hpos) if hpos < n else 0
            if hlen > 0:
                hat = noise[hpos : hpos + hlen] * np.linspace(1, 0, hlen, dtype=np.float32)
                drums[hpos : hpos + hlen] += hat * (0.08 if mood != "manor" else 0.03)
        # snare on 2 and 4
        if beat_i % 4 in (1, 3) and mood != "manor":
            slen = min(int(0.12 * SR), n - pos)
            sn = noise[pos : pos + slen] * np.linspace(1, 0, slen, dtype=np.float32)
            drums[pos : pos + slen] += sn * 0.16
        pos += step
        beat_i += 1
    mix += pan_stereo(drums, 0.05)

    # stereo air / room
    air = fbm(1, n, seed + 21, 3).reshape(-1).astype(np.float32)
    air = (air - 0.5) * (0.03 if mood != "manor" else 0.05)
    mix[:, 0] += air
    mix[:, 1] += np.roll(air, 400)

    # simple delay
    delay = int(0.27 * SR)
    wet = np.zeros_like(mix)
    wet[delay:] = mix[:-delay] * 0.22
    mix = mix + wet
    fade = env_curve(n, 0.4, 0.8)
    mix *= fade[:, None]
    peak = np.max(np.abs(mix)) + 1e-6
    mix = mix / peak * 0.86
    return soft_clip(mix)


def synth_sfx(kind: str, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    specs = {
        "sfx_ui": 0.12,
        "sfx_hit": 0.18,
        "sfx_shoot": 0.16,
        "sfx_boom": 0.55,
        "sfx_pickup": 0.28,
        "sfx_dash": 0.22,
        "sfx_hurt": 0.30,
        "sfx_skill": 0.70,
        "sfx_win": 1.10,
        "sfx_lose": 0.90,
        "sfx_place": 0.20,
        "sfx_unlock": 0.45,
    }
    seconds = specs.get(kind, 0.25)
    n = int(seconds * SR)
    t = np.arange(n, dtype=np.float32) / SR
    noise = rng.standard_normal(n).astype(np.float32)
    if kind == "sfx_ui":
        mono = np.sin(2 * np.pi * 880 * t) * np.exp(-t * 28)
    elif kind == "sfx_hit":
        mono = noise * np.exp(-t * 22) * 0.6 + np.sin(2 * np.pi * 180 * t) * np.exp(-t * 16)
    elif kind == "sfx_shoot":
        freq = 920 - 640 * t / seconds
        mono = np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 14)
    elif kind == "sfx_boom":
        mono = noise * np.exp(-t * 6) * 0.7 + np.sin(2 * np.pi * 60 * t) * np.exp(-t * 5)
    elif kind == "sfx_pickup":
        mono = np.sin(2 * np.pi * 520 * t) * np.exp(-t * 8) + np.sin(2 * np.pi * 780 * t) * np.exp(-t * 10)
    elif kind == "sfx_dash":
        mono = noise * np.exp(-t * 10) * 0.35 + np.sin(2 * np.pi * 240 * t) * np.exp(-t * 9)
    elif kind == "sfx_hurt":
        mono = np.sin(2 * np.pi * (220 - 80 * t) * t) * np.exp(-t * 7)
    elif kind == "sfx_skill":
        mono = np.sin(2 * np.pi * 330 * t) * np.exp(-t * 2.4) + np.sin(2 * np.pi * 495 * t) * np.exp(-t * 3)
        mono += noise * np.exp(-t * 4) * 0.15
    elif kind == "sfx_win":
        mono = np.zeros(n, dtype=np.float32)
        for i, f in enumerate((523, 659, 784, 1046)):
            start = int(i * 0.18 * SR)
            sl = min(int(0.28 * SR), n - start)
            tt = np.arange(sl, dtype=np.float32) / SR
            mono[start : start + sl] += np.sin(2 * np.pi * f * tt) * np.exp(-tt * 4)
    elif kind == "sfx_lose":
        mono = np.sin(2 * np.pi * (300 - 140 * t) * t) * np.exp(-t * 2.2)
    elif kind == "sfx_place":
        mono = np.sin(2 * np.pi * 200 * t) * np.exp(-t * 16) + noise * np.exp(-t * 20) * 0.2
    else:
        mono = np.sin(2 * np.pi * 660 * t) * np.exp(-t * 6) + np.sin(2 * np.pi * 990 * t) * np.exp(-t * 8)
    mono = mono.astype(np.float32)
    peak = np.max(np.abs(mono)) + 1e-6
    mono = mono / peak * 0.9
    pan = 0.1 if seed % 2 == 0 else -0.1
    return pan_stereo(mono, pan)


def zip_size_mb(paths: list[Path], arc_prefix: str) -> float:
    tmp = ROOT / ".size_probe.zip"
    if tmp.exists():
        tmp.unlink()
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        for p in paths:
            zf.write(p, arcname=f"{arc_prefix}/{p.relative_to(p.parents[2] if 'Game' in p.parts else p.parent)}")
    size = tmp.stat().st_size / (1024 * 1024)
    tmp.unlink()
    return size


def collect_game_files(game: str) -> list[Path]:
    base = ROOT / game / game
    files = []
    icon = base / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    if icon.exists():
        files.append(icon)
    game_dir = base / "Game"
    for p in game_dir.rglob("*"):
        if p.is_file():
            files.append(p)
    return files


def estimate_ipa_mb(game: str) -> float:
    files = collect_game_files(game)
    tmp = ROOT / f".probe_{game}.zip"
    if tmp.exists():
        tmp.unlink()
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
        # Approximate Payload layout; binary overhead ~0.4 MB added later.
        for p in files:
            if p.name == "AppIcon.png":
                zf.write(p, arcname=f"Payload/{game}.app/AppIcon.png")
            else:
                rel = p.relative_to(ROOT / game / game / "Game")
                zf.write(p, arcname=f"Payload/{game}.app/Game/{rel.as_posix()}")
        # dummy binary
        zf.writestr(f"Payload/{game}.app/{game}", b"\0" * 350_000)
        zf.writestr(f"Payload/{game}.app/Info.plist", b"plist")
    size = tmp.stat().st_size / (1024 * 1024)
    tmp.unlink()
    return size


def generate_game(name: str, spec: dict, bgm_seconds: dict[str, float]) -> None:
    print(f"== generating {name} ==")
    base = ROOT / name / name
    art_dir = base / "Game" / "art"
    audio_dir = base / "Game" / "audio"
    icon_path = base / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    art_dir.mkdir(parents=True, exist_ok=True)
    audio_dir.mkdir(parents=True, exist_ok=True)
    icon_path.parent.mkdir(parents=True, exist_ok=True)

    seed0 = sum((i + 1) * ord(ch) for i, ch in enumerate(name)) % 10_000
    icon = render_icon(spec["theme"], spec["title"], seed0)
    icon.save(icon_path, format="PNG", optimize=True)

    for i, (fname, w, h, kind) in enumerate(spec["art"]):
        seed = seed0 + 17 * (i + 1)
        if kind in {"title", "bamboo", "temple", "peak", "nebula", "asteroid", "core", "qingyun", "valley", "pass", "river", "citadel", "hall", "study", "bedroom", "cellar", "attic", "garden", "lab", "dawn", "curse"}:
            img = render_scene(kind, w, h, seed, spec["title"])
        else:
            img = render_portrait(kind, w, h, seed, spec["title"])
        img.save(art_dir / f"{fname}.png", format="PNG", optimize=True)
        print(f"  art {fname}.png {w}x{h}")

    root = spec["keys"][0]
    tracks = {
        "menu.wav": ("menu", bgm_seconds["menu"], spec["bpm"] - 16, root),
        "battle.wav": ("battle", bgm_seconds["battle"], spec["bpm"], root + 2),
        "boss.wav": ("boss", bgm_seconds["boss"], spec["bpm"] + 8, root - 2),
        "victory.wav": ("victory", bgm_seconds["victory"], spec["bpm"] - 8, root + 4),
    }
    for i, (fname, (mood, seconds, bpm, key)) in enumerate(tracks.items()):
        audio = synth_bgm(seconds, max(60, bpm), spec["scale"], key, seed0 + 100 + i, spec["theme"])
        write_wav(audio_dir / fname, audio)
        print(f"  audio {fname} {seconds:.1f}s")

    sfx_names = [
        "sfx_ui",
        "sfx_hit",
        "sfx_shoot",
        "sfx_boom",
        "sfx_pickup",
        "sfx_dash",
        "sfx_hurt",
        "sfx_skill",
        "sfx_win",
        "sfx_lose",
        "sfx_place",
        "sfx_unlock",
    ]
    for i, sfx in enumerate(sfx_names):
        write_wav(audio_dir / f"{sfx}.wav", synth_sfx(sfx, seed0 + 200 + i))
    print(f"  sfx bank: {len(sfx_names)} files")


def tune_and_generate() -> None:
    # Start with durations that typically land near 50 MB after zip.
    defaults = {
        "ShadowBlade": {"menu": 78.0, "battle": 92.0, "boss": 92.0, "victory": 16.0},
        "StarStrike": {"menu": 76.0, "battle": 94.0, "boss": 94.0, "victory": 16.0},
        "QingyunRPG": {"menu": 80.0, "battle": 90.0, "boss": 90.0, "victory": 18.0},
        "IronBastion": {"menu": 78.0, "battle": 92.0, "boss": 90.0, "victory": 16.0},
        "MistManor": {"menu": 86.0, "battle": 88.0, "boss": 86.0, "victory": 18.0},
    }
    for name, spec in GAMES.items():
        seconds = dict(defaults[name])
        generate_game(name, spec, seconds)
        est = estimate_ipa_mb(name)
        print(f"  estimate {name}: {est:.2f} MB")
        # One corrective pass on real BGM length if needed.
        if est < TARGET_MIN_MB or est > TARGET_MAX_MB:
            # Stereo 16-bit 44.1kHz is ~0.168 MB/s uncompressed; zip keeps most of it.
            delta_mb = TARGET_MID_MB - est
            delta_sec = delta_mb / 0.155
            for key in ("menu", "battle", "boss"):
                seconds[key] = float(np.clip(seconds[key] + delta_sec / 3.0, 40.0, 160.0))
            print(f"  retune {name} -> {seconds}")
            generate_game(name, spec, seconds)
            est = estimate_ipa_mb(name)
            print(f"  estimate after retune {name}: {est:.2f} MB")


def main() -> None:
    tune_and_generate()
    print("Asset generation complete.")
    for name in GAMES:
        print(f"  {name}: ~{estimate_ipa_mb(name):.2f} MB estimated IPA payload")


if __name__ == "__main__":
    main()
