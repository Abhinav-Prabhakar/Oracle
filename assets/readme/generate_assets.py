#!/usr/bin/env python3
"""Generate Oracle visual assets: app icon (iconset), banner, orb GIF, architecture diagram.

Palette (locked): ink #101216, ember amber #F59E0B / copper #EA580C,
teal #2DD4BF, slate #94A3B8, off-white #F5F1E8. No violet/purple anywhere.

Run from anywhere:  python3 assets/readme/generate_assets.py
Outputs:
  Resources/banner.png + assets/readme/banner.png (1600x900)
  assets/readme/oracle-orb.gif (480x480, 24 frames)
  assets/readme/architecture.png (1600x700)
  assets/readme/app-icon-1024.png (1024x1024 master)
  Sources/Oracle/Assets.xcassets/AppIcon.appiconset/** (macOS iconset)
"""

import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]

# ---------------------------------------------------------------- palette
INK = (16, 18, 22)
INK_TOP = (23, 26, 32)
INK_BOTTOM = (10, 12, 15)
EMBER = (245, 158, 11)
COPPER = (234, 88, 12)
AMBER_HI = (251, 191, 36)
TEAL = (45, 212, 191)
SLATE = (148, 163, 184)
SLATE_DIM = (100, 116, 139)
OFFWHITE = (245, 241, 232)
CARD = (22, 26, 32)
BOX_FILL = (27, 32, 39)
BOX_LINE = (42, 48, 56)

EMBER_RAMP = [
    (0.00, (122, 44, 17)),
    (0.30, COPPER),
    (0.58, EMBER),
    (0.84, AMBER_HI),
    (1.00, (254, 243, 199)),
]
TEAL_RAMP = [
    (0.00, (17, 75, 69)),
    (0.30, (15, 118, 110)),
    (0.58, (20, 184, 166)),
    (0.84, TEAL),
    (1.00, (204, 251, 241)),
]

FONT_CANDIDATES_BOLD = [
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/System/Library/Fonts/Supplemental/Arial Black.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]
FONT_CANDIDATES_REG = [
    "/System/Library/Fonts/Supplemental/Arial.ttf",
    "/System/Library/Fonts/Supplemental/Arial Narrow.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]


def font(size, bold=False):
    for path in FONT_CANDIDATES_BOLD if bold else FONT_CANDIDATES_REG:
        if Path(path).exists():
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                continue
    return ImageFont.load_default()


# ---------------------------------------------------------------- gradient orb
def _ramp_lookup(t, ramp):
    xs = np.array([s[0] for s in ramp], dtype=np.float32)
    out = np.empty(t.shape + (3,), dtype=np.float32)
    flat = t.ravel()
    for c in range(3):
        ys = np.array([s[1][c] for s in ramp], dtype=np.float32)
        out[..., c] = np.interp(flat, xs, ys).reshape(t.shape)
    return out


def sphere_rgba(size, ramp, rim_color=(255, 190, 100)):
    """Shaded sphere (RGBA numpy->PIL) with a light from upper-left and a rim."""
    axis = np.linspace(-1.0, 1.0, size, dtype=np.float32)
    dy = axis[:, None]
    dx = axis[None, :]
    r2 = dx * dx + dy * dy
    mask = r2 <= 1.0
    nz = np.sqrt(np.clip(1.0 - r2, 0.0, 1.0))
    # light direction (upper-left, toward viewer)
    lx, ly, lz = -0.42, -0.50, 0.76
    diffuse = np.clip(dx * lx + dy * ly + nz * lz, 0.0, 1.0)
    t = np.clip(0.12 + 0.88 * diffuse, 0.0, 1.0)
    t = t * (1.0 - 0.10 * np.clip(dy, 0.0, 1.0))  # gentle darkening at the base
    col = _ramp_lookup(t, ramp)
    # fresnel rim light
    fresnel = np.clip(1.0 - nz, 0.0, 1.0) ** 2.5
    rim = np.array(rim_color, dtype=np.float32)
    col = col + fresnel[..., None] * rim * 0.30
    col = np.clip(col, 0, 255)
    r = np.sqrt(r2)
    radius_px = size / 2.0
    alpha = np.clip((1.0 - r) * radius_px + 0.5, 0.0, 1.0) * 255.0
    alpha = np.where(mask, alpha, 0.0)
    rgba = np.dstack([col, alpha]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def halo_rgba(size, color, strength=0.30, sigma=0.42):
    axis = np.linspace(-1.0, 1.0, size, dtype=np.float32)
    dy = axis[:, None]
    dx = axis[None, :]
    r2 = dx * dx + dy * dy
    glow = np.exp(-r2 / (2.0 * sigma * sigma))
    # taper to zero at the square boundary so the halo has no visible edge
    edge = np.maximum(np.abs(dx), np.abs(dy))
    taper = np.clip((1.0 - edge) / 0.25, 0.0, 1.0)
    taper = taper * taper * (3.0 - 2.0 * taper)  # smoothstep
    alpha = (glow * taper * strength * 255.0).astype(np.uint8)
    rgb = np.tile(np.array(color, dtype=np.uint8), (size, size, 1))
    rgba = np.dstack([rgb, alpha])
    return Image.fromarray(rgba, "RGBA")


def draw_bars(draw, cx, cy, orb_d, heights, bar_w_ratio=0.085, gap_ratio=0.082,
              fill=INK):
    bar_w = orb_d * bar_w_ratio
    gap = orb_d * gap_ratio
    total = bar_w * len(heights) + gap * (len(heights) - 1)
    x = cx - total / 2.0
    for h in heights:
        bh = orb_d * 0.52 * h
        draw.rounded_rectangle(
            [x, cy - bh / 2.0, x + bar_w, cy + bh / 2.0],
            radius=bar_w / 2.0,
            fill=fill,
        )
        x += bar_w + gap


def ink_background(w, h, glow_spots=()):
    """Vertical ink gradient + soft radial glows. glow_spots: (fx, fy, sigma, rgb, strength)."""
    yy = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    top = np.array(INK_TOP, dtype=np.float32)
    bot = np.array(INK_BOTTOM, dtype=np.float32)
    img = top[None, None, :] * (1.0 - yy[..., None]) + bot[None, None, :] * yy[..., None]
    img = np.repeat(img, w, axis=1)
    xx = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]
    yy2 = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    for fx, fy, sigma, rgb, strength in glow_spots:
        d2 = (xx - fx) ** 2 + (yy2 - fy) ** 2
        glow = np.exp(-d2 / (2.0 * sigma * sigma)) * strength
        img += glow[..., None] * np.array(rgb, dtype=np.float32)[None, None, :]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


def tracked_text(draw, xy, text, fnt, fill, tracking=6):
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=fnt, fill=fill)
        x += draw.textlength(ch, font=fnt) + tracking
    return x


# ---------------------------------------------------------------- app icon
def make_icon_master():
    ss = 2048  # supersample, downscaled to 1024 for clean edges
    base = ink_background(ss, ss, glow_spots=[(0.5, 0.46, 0.34, (70, 38, 10), 0.9)])
    base = base.convert("RGBA")
    orb_d = int(ss * 0.66)
    cx = cy = ss // 2
    halo = halo_rgba(orb_d + ss // 4, EMBER, strength=0.34, sigma=0.55).resize(
        (orb_d + ss // 3, orb_d + ss // 3), Image.LANCZOS)
    base.alpha_composite(halo, (cx - halo.width // 2, cy - halo.height // 2))
    orb = sphere_rgba(orb_d, EMBER_RAMP)
    base.alpha_composite(orb, (cx - orb_d // 2, cy - orb_d // 2))
    overlay = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    draw_bars(od, cx, cy, orb_d, [0.42, 0.78, 1.0, 0.78, 0.42], fill=INK + (255,))
    base.alpha_composite(overlay)
    return base.convert("RGB").resize((1024, 1024), Image.LANCZOS)


ICON_SPECS = [  # (points, scale, filename)
    (16, 1, "Icon-16.png"), (16, 2, "Icon-16@2x.png"),
    (32, 1, "Icon-32.png"), (32, 2, "Icon-32@2x.png"),
    (128, 1, "Icon-128.png"), (128, 2, "Icon-128@2x.png"),
    (256, 1, "Icon-256.png"), (256, 2, "Icon-256@2x.png"),
    (512, 1, "Icon-512.png"), (512, 2, "Icon-512@2x.png"),
]


def export_iconset(master):
    iconset = ROOT / "Sources/Oracle/Assets.xcassets/AppIcon.appiconset"
    iconset.mkdir(parents=True, exist_ok=True)
    images = []
    for points, scale, name in ICON_SPECS:
        px = points * scale
        master.resize((px, px), Image.LANCZOS).save(iconset / name)
        images.append({
            "filename": name,
            "idiom": "macos",
            "scale": f"{scale}x",
            "size": f"{points}x{points}",
        })
    contents = {"images": images, "info": {"author": "xcode", "version": 1}}
    (iconset / "Contents.json").write_text(
        json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    (ROOT / "assets/readme/app-icon-1024.png").parent.mkdir(parents=True, exist_ok=True)
    master.save(ROOT / "assets/readme/app-icon-1024.png")


# ---------------------------------------------------------------- banner
def make_banner():
    w, h = 1600, 900
    img = ink_background(w, h, glow_spots=[
        (0.76, 0.48, 0.30, (80, 42, 10), 0.95),   # ember behind orb
        (0.10, 0.95, 0.38, (8, 42, 38), 0.55),    # teal wash bottom-left
        (0.05, 0.05, 0.30, (30, 30, 34), 0.5),
    ]).convert("RGBA")
    d = ImageDraw.Draw(img)

    # orb, right side
    orb_d = 540
    cx, cy = 1225, 445
    halo = halo_rgba(orb_d + 260, EMBER, strength=0.36, sigma=0.55)
    img.alpha_composite(halo, (cx - halo.width // 2, cy - halo.height // 2))
    orb = sphere_rgba(orb_d, EMBER_RAMP)
    img.alpha_composite(orb, (cx - orb_d // 2, cy - orb_d // 2))
    draw_bars(d, cx, cy, orb_d, [0.42, 0.78, 1.0, 0.78, 0.42], fill=INK)

    # faint dot grid, top-right corner
    for gx in range(1330, 1560, 34):
        for gy in range(60, 210, 34):
            d.ellipse([gx, gy, gx + 4, gy + 4], fill=(52, 58, 68, 160))

    # wordmark + copy, left
    x = 115
    # eyebrow with mini waveform
    for i, hh in enumerate([10, 20, 14]):
        d.rounded_rectangle([x + i * 13, 268 - hh // 2 + 12, x + i * 13 + 6, 268 + hh // 2 + 12],
                            radius=3, fill=TEAL)
    tracked_text(d, (x + 52, 256), "MACOS VOICE ASSISTANT", font(25, bold=True), SLATE, tracking=7)

    d.text((x - 4, 300), "Oracle", font=font(168, bold=True), fill=OFFWHITE)
    # ember accent bar under wordmark
    d.rounded_rectangle([x, 512, x + 190, 524], radius=6, fill=EMBER)
    d.rounded_rectangle([x + 202, 512, x + 252, 524], radius=6, fill=(60, 66, 76))

    d.text((x, 552), "What Siri should've been.", font=font(56, bold=True), fill=AMBER_HI)
    d.text((x, 632), "macOS voice assistant · menu bar · your models, your voice",
           font=font(30), fill=SLATE)

    # hotkey pill
    pill_y = 730
    label = "Cmd + Shift + Space"
    tw = d.textlength(label, font=font(28, bold=True))
    d.rounded_rectangle([x, pill_y, x + tw + 48, pill_y + 54], radius=27,
                        outline=(72, 80, 94), width=2)
    d.text((x + 24, pill_y + 11), label, font=font(28, bold=True), fill=SLATE)
    d.text((x + tw + 72, pill_y + 14), "to talk", font=font(26), fill=SLATE_DIM)

    return img.convert("RGB")


# ---------------------------------------------------------------- orb gif
GIF_SIZE = 480
GIF_FRAMES = 24
GIF_MS = 90


def make_orb_gif():
    base_n = 640
    ember = sphere_rgba(base_n, EMBER_RAMP)
    teal_orb = sphere_rgba(base_n, TEAL_RAMP, rim_color=(140, 255, 235))
    halo_ember = halo_rgba(base_n + 200, EMBER, strength=0.30, sigma=0.55)
    halo_teal = halo_rgba(base_n + 200, TEAL, strength=0.30, sigma=0.55)
    ss = GIF_SIZE * 2  # draw big, shrink for AA
    frames = []

    def bars_for(state, frame):
        env = [0.50, 0.85, 1.0, 0.85, 0.50]
        if state == 0:  # idle: calm, static-ish
            return [e * (0.42 + 0.06 * math.sin(frame * 0.8 + i)) for i, e in enumerate(env)]
        if state == 1:  # listening: lively sine + jitter
            return [e * (0.55 + 0.38 * math.sin(frame * 1.9 + i * 1.35)
                         + 0.14 * math.sin(frame * 3.7 + i * 2.9)) for i, e in enumerate(env)]
        if state == 2:  # thinking: low, flat
            return [0.16 + 0.03 * math.sin(frame * 1.2 + i) for i in range(5)]
        # speaking: strong pulse
        return [e * (0.62 + 0.34 * math.sin(frame * 2.6 + i * 1.1)
                     + 0.12 * math.sin(frame * 5.3 + i * 3.1)) for i, e in enumerate(env)]

    for f in range(GIF_FRAMES):
        state = f // 6
        phase = (f % 6) / 6.0 * 2.0 * math.pi
        canvas = ink_background(ss, ss, glow_spots=[(0.5, 0.5, 0.42, (26, 20, 12), 0.6)]).convert("RGBA")
        d = ImageDraw.Draw(canvas)
        cx = cy = ss // 2

        if state == 0:      # idle ember breathing
            orb_d = int(ss * 0.66 * (0.94 + 0.06 * math.sin(phase)))
            orb, halo = ember, halo_ember
        elif state == 1:    # listening teal
            orb_d = int(ss * 0.68 * (0.97 + 0.03 * math.sin(phase * 2)))
            orb, halo = teal_orb, halo_teal
        elif state == 2:    # thinking amber + rotating arc
            orb_d = int(ss * 0.64 * (0.98 + 0.02 * math.sin(phase)))
            orb, halo = ember, halo_ember
        else:               # speaking ember<->teal pulse
            t = 0.5 + 0.5 * math.sin(phase)
            orb = Image.blend(ember, teal_orb, 0.35 + 0.3 * t)
            halo = Image.blend(halo_ember, halo_teal, 0.35 + 0.3 * t)
            orb_d = int(ss * 0.67 * (0.96 + 0.05 * math.sin(phase * 2)))

        halo_r = halo.resize((orb_d + ss // 5, orb_d + ss // 5), Image.LANCZOS)
        canvas.alpha_composite(halo_r, (cx - halo_r.width // 2, cy - halo_r.height // 2))
        orb_r = orb.resize((orb_d, orb_d), Image.LANCZOS)
        canvas.alpha_composite(orb_r, (cx - orb_d // 2, cy - orb_d // 2))
        draw_bars(d, cx, cy, orb_d, bars_for(state, f), fill=INK)

        if state == 2:  # rotating arc segment outside the orb
            r = orb_d // 2 + ss * 0.045
            start = (f * 42) % 360
            d.arc([cx - r, cy - r, cx + r, cy + r], start=start, end=start + 75,
                  fill=AMBER_HI, width=max(6, ss // 90))

        frame = canvas.convert("RGB").resize((GIF_SIZE, GIF_SIZE), Image.LANCZOS)
        frames.append(frame.convert("P", palette=Image.ADAPTIVE, colors=192))

    out = ROOT / "assets/readme/oracle-orb.gif"
    frames[0].save(
        out, save_all=True, append_images=frames[1:], duration=GIF_MS,
        loop=0, disposal=2, optimize=True,
    )
    return out


# ---------------------------------------------------------------- feature strip
def _tool_glyph(d, kind, cx, cy, color):
    """Simple consistent stroke glyphs for the 13 tool tiles."""
    lw = 7
    if kind == "search":
        d.ellipse([cx - 30, cy - 30, cx + 30, cy + 30], outline=color, width=lw)
        d.line([(cx + 21, cy + 21), (cx + 44, cy + 44)], fill=color, width=9)
    elif kind == "fetch":  # globe
        d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], outline=color, width=lw)
        d.ellipse([cx - 14, cy - 32, cx + 14, cy + 32], outline=color, width=5)
        d.line([(cx - 32, cy), (cx + 32, cy)], fill=color, width=5)
    elif kind == "weather":  # sun + filled cloud
        d.ellipse([cx + 12, cy - 42, cx + 40, cy - 14], outline=color, width=6)
        d.line([(cx + 26, cy - 51), (cx + 26, cy - 44)], fill=color, width=5)
        d.line([(cx + 41, cy - 44), (cx + 36, cy - 39)], fill=color, width=5)
        d.line([(cx + 49, cy - 28), (cx + 42, cy - 28)], fill=color, width=5)
        d.ellipse([cx - 40, cy - 4, cx + 4, cy + 26], fill=color)
        d.ellipse([cx - 18, cy - 20, cx + 28, cy + 24], fill=color)
        d.rectangle([cx - 40, cy + 4, cx + 40, cy + 26], fill=color)
    elif kind == "time":
        d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], outline=color, width=lw)
        d.line([(cx, cy), (cx, cy - 20)], fill=color, width=lw)
        d.line([(cx, cy), (cx + 15, cy + 11)], fill=color, width=lw)
    elif kind == "apps":
        for ox, oy, filled in [(-32, -32, True), (6, -32, False), (-32, 6, False), (6, 6, True)]:
            if filled:
                d.rounded_rectangle([cx + ox, cy + oy, cx + ox + 26, cy + oy + 26], radius=7, fill=color)
            else:
                d.rounded_rectangle([cx + ox, cy + oy, cx + ox + 26, cy + oy + 26], radius=7,
                                    outline=color, width=6)
    elif kind == "script":  # app window + play
        d.rounded_rectangle([cx - 38, cy - 28, cx + 38, cy + 32], radius=8, outline=color, width=lw)
        d.line([(cx - 38, cy - 12), (cx + 38, cy - 12)], fill=color, width=6)
        d.ellipse([cx - 30, cy - 9, cx - 22, cy - 1], fill=color)
        d.polygon([(cx - 7, cy + 2), (cx - 7, cy + 19), (cx + 10, cy + 10)], fill=color)
    elif kind in ("paste", "copy"):
        d.rounded_rectangle([cx - 26, cy - 32, cx + 26, cy + 38], radius=7, outline=color, width=lw)
        d.rounded_rectangle([cx - 12, cy - 42, cx + 12, cy - 26], radius=4, outline=color, width=6)
        if kind == "paste":  # arrow down into clipboard
            d.line([(cx, cy - 12), (cx, cy + 14)], fill=color, width=6)
            d.polygon([(cx - 9, cy + 6), (cx + 9, cy + 6), (cx, cy + 22)], fill=color)
        else:  # arrow up out of clipboard
            d.line([(cx, cy + 18), (cx, cy - 8)], fill=color, width=6)
            d.polygon([(cx - 9, cy), (cx + 9, cy), (cx, cy - 16)], fill=color)
    elif kind == "system":  # cpu chip
        d.rounded_rectangle([cx - 24, cy - 24, cx + 24, cy + 24], radius=7, outline=color, width=lw)
        d.rounded_rectangle([cx - 10, cy - 10, cx + 10, cy + 10], radius=4, outline=color, width=5)
        for off in (-12, 12):
            d.line([(cx + off, cy - 24), (cx + off, cy - 38)], fill=color, width=5)
            d.line([(cx + off, cy + 24), (cx + off, cy + 38)], fill=color, width=5)
            d.line([(cx - 24, cy + off), (cx - 38, cy + off)], fill=color, width=5)
            d.line([(cx + 24, cy + off), (cx + 38, cy + off)], fill=color, width=5)
    elif kind == "folder":
        pts = [(cx - 38, cy - 26), (cx - 14, cy - 26), (cx - 5, cy - 13),
               (cx + 38, cy - 13), (cx + 38, cy + 30), (cx - 38, cy + 30)]
        d.polygon(pts, outline=color, width=lw)
        d.line([(cx - 38, cy + 4), (cx + 38, cy + 4)], fill=color, width=5)
    elif kind == "read":
        d.rounded_rectangle([cx - 26, cy - 36, cx + 26, cy + 38], radius=5, outline=color, width=lw)
        d.line([(cx + 11, cy - 36), (cx + 11, cy - 21), (cx + 26, cy - 21)], fill=color, width=5)
        for yy in (-6, 8, 22):
            d.line([(cx - 14, cy + yy), (cx + 14, cy + yy)], fill=color, width=6)
    elif kind == "write":
        d.rounded_rectangle([cx - 32, cy - 36, cx + 16, cy + 38], radius=5, outline=color, width=lw)
        for yy in (-10, 6):
            d.line([(cx - 20, cy + yy), (cx + 4, cy + yy)], fill=color, width=6)
        d.line([(cx + 18, cy + 30), (cx + 42, cy - 16)], fill=color, width=10)
        d.polygon([(cx + 12, cy + 26), (cx + 22, cy + 34), (cx + 14, cy + 38)], fill=color)
    elif kind == "shell":  # terminal >_
        d.rounded_rectangle([cx - 38, cy - 28, cx + 38, cy + 32], radius=8, outline=color, width=lw)
        d.line([(cx - 22, cy - 11), (cx - 7, cy + 1), (cx - 22, cy + 13)], fill=color, width=6, joint="curve")
        d.line([(cx + 1, cy + 13), (cx + 21, cy + 13)], fill=color, width=6)


def make_feature_strip():
    """13 tool tiles grouped Reach / Mac / Files & Shell, one-word labels."""
    w, h = 1600, 620
    img = ink_background(w, h, glow_spots=[
        (0.12, 0.08, 0.30, (40, 24, 8), 0.6),
        (0.88, 0.92, 0.32, (6, 34, 30), 0.55),
    ]).convert("RGB")
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([24, 24, w - 24, h - 24], radius=24, fill=CARD, outline=BOX_LINE, width=2)
    groups = [
        ("REACH", EMBER, [("search", "Search"), ("fetch", "Fetch"),
                          ("weather", "Weather"), ("time", "Time")]),
        ("MAC", TEAL, [("apps", "Apps"), ("script", "AppleScript"), ("paste", "Paste"),
                       ("copy", "Copy"), ("system", "System")]),
        ("FILES & SHELL", AMBER_HI, [("folder", "Files"), ("read", "Read"),
                                     ("write", "Write"), ("shell", "Shell")]),
    ]
    margin, gap = 52, 18
    inner_w = w - 2 * margin
    header_h, tile_h, row_gap = 38, 118, 30
    y = 40
    for name, accent, items in groups:
        tracked_text(d, (margin + 4, y), name, font(24, bold=True), accent, tracking=5)
        count = f"{len(items)} tools"
        cw = d.textlength(count, font=font(20))
        d.text((margin + inner_w - cw, y + 3), count, font=font(20), fill=SLATE_DIM)
        y += header_h
        tw = (inner_w - gap * (len(items) - 1)) // len(items)
        for i, (kind, label) in enumerate(items):
            x = margin + i * (tw + gap)
            d.rounded_rectangle([x, y, x + tw, y + tile_h], radius=18,
                                fill=BOX_FILL, outline=BOX_LINE, width=2)
            d.rounded_rectangle([x, y, x + tw, y + 9], radius=4, fill=accent)
            _tool_glyph(d, kind, x + 66, y + tile_h // 2 + 4, accent)
            size = 30
            while size > 16 and d.textlength(label, font=font(size, bold=True)) > tw - 140:
                size -= 2
            d.text((x + 122, y + tile_h // 2 - size // 3), label,
                   font=font(size, bold=True), fill=OFFWHITE)
        y += tile_h + row_gap
    return img


# ---------------------------------------------------------------- architecture
def make_architecture():
    w, h = 1600, 700
    img = Image.new("RGB", (w, h), INK)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([28, 28, w - 28, h - 28], radius=26, fill=CARD, outline=BOX_LINE, width=2)

    tracked_text(d, (64, 62), "THE PIPELINE", font(22, bold=True), TEAL, tracking=6)
    d.text((62, 94), "Hotkey to spoken answer", font=font(42, bold=True), fill=OFFWHITE)

    boxes = [
        ("Hotkey /", "Menu bar", "Cmd+Shift+Space", EMBER),
        ("Listen", "(mic + silence)", "auto-send on pause", TEAL),
        ("Transcribe", "", "macOS or API", AMBER_HI),
        ("Think", "(streaming LLM)", "any provider", COPPER),
        ("Tools", "13 built in", "confirm destructive", EMBER),
        ("Speak", "(your TTS voices)", "edge voices, preview", TEAL),
    ]
    # reword so titles read as specified
    boxes = [
        (["Hotkey /", "Menu bar"], "Cmd+Shift+Space", EMBER),
        (["Listen"], "mic + silence detect", TEAL),
        (["Transcribe"], "macOS or API", AMBER_HI),
        (["Think"], "streaming LLM", COPPER),
        (["Tools"], "13 · confirm destructive", EMBER),
        (["Speak"], "your TTS voices", TEAL),
    ]
    n = len(boxes)
    margin_x = 64
    arrow_gap = 44
    avail = w - 2 * margin_x - arrow_gap * (n - 1)
    bw = avail // n
    bh = 216
    by = 212

    # loop-back line (drawn first, sits below boxes)
    last_cx = margin_x + bw * n + arrow_gap * (n - 1) - bw // 2
    second_cx = margin_x + bw + arrow_gap + bw // 2
    loop_y = by + bh + 44
    d.line([(last_cx, by + bh), (last_cx, loop_y), (second_cx, loop_y), (second_cx, by + bh + 16)],
           fill=SLATE_DIM, width=3)
    d.polygon([(second_cx - 9, by + bh + 19), (second_cx + 9, by + bh + 19), (second_cx, by + bh + 1)],
              fill=SLATE_DIM)
    label = "Multi-turn · type or talk"
    lw = d.textlength(label, font=font(26))
    d.text(((w - lw) / 2, loop_y + 12), label, font=font(26), fill=SLATE)

    for i, (lines, sub, accent) in enumerate(boxes):
        x = margin_x + i * (bw + arrow_gap)
        d.rounded_rectangle([x, by, x + bw, by + bh], radius=18, fill=BOX_FILL, outline=BOX_LINE, width=2)
        d.rounded_rectangle([x, by, x + bw, by + 10], radius=5, fill=accent)
        # step number chip
        d.ellipse([x + 16, by + 26, x + 52, by + 62], fill=accent)
        num = str(i + 1)
        nw = d.textlength(num, font=font(22, bold=True))
        d.text((x + 34 - nw / 2, by + 31), num, font=font(22, bold=True), fill=INK)
        # tiny waveform glyph under chip for listen/speak flair (simple shapes only)
        ty = by + 84
        for line in lines:
            tw = d.textlength(line, font=font(27, bold=True))
            d.text((x + (bw - tw) / 2, ty), line, font=font(27, bold=True), fill=OFFWHITE)
            ty += 38
        # subtitle, wrapped crudely to two lines if long
        words = sub.split(" ")
        sub_lines, cur = [], ""
        for wd in words:
            trial = (cur + " " + wd).strip()
            if d.textlength(trial, font=font(20)) > bw - 28 and cur:
                sub_lines.append(cur)
                cur = wd
            else:
                cur = trial
        if cur:
            sub_lines.append(cur)
        sy = ty + 10
        for line in sub_lines[:2]:
            tw = d.textlength(line, font=font(20))
            d.text((x + (bw - tw) / 2, sy), line, font=font(20), fill=SLATE)
            sy += 28
        # arrow to next box
        if i < n - 1:
            ax = x + bw + 8
            ay = by + bh // 2
            d.line([(ax, ay), (ax + arrow_gap - 20, ay)], fill=SLATE, width=4)
            d.polygon([(ax + arrow_gap - 20, ay - 9), (ax + arrow_gap - 20, ay + 9),
                       (ax + arrow_gap - 6, ay)], fill=SLATE)

    # footer strip
    fy = h - 108
    d.rounded_rectangle([margin_x, fy, w - margin_x, fy + 56], radius=14,
                        fill=INK, outline=BOX_LINE, width=2)
    foot = "API keys in macOS Keychain · errors shown, never hidden"
    fw = d.textlength(foot, font=font(25))
    d.ellipse([margin_x + 28, fy + 21, margin_x + 42, fy + 35], fill=EMBER)
    d.text(((w - fw) / 2 + 10, fy + 13), foot, font=font(25), fill=SLATE)
    return img


# ---------------------------------------------------------------- main
def main():
    (ROOT / "assets/readme").mkdir(parents=True, exist_ok=True)
    (ROOT / "Resources").mkdir(parents=True, exist_ok=True)

    master = make_icon_master()
    export_iconset(master)
    print(f"icon master        {master.size}  assets/readme/app-icon-1024.png")

    banner = make_banner()
    banner.save(ROOT / "Resources/banner.png")
    banner.save(ROOT / "assets/readme/banner.png")
    print(f"banner             {banner.size}")

    gif = make_orb_gif()
    print(f"orb gif            {GIF_SIZE}x{GIF_SIZE} x{GIF_FRAMES}")

    arch = make_architecture()
    arch.save(ROOT / "assets/readme/architecture.png")
    print(f"architecture       {arch.size}")

    strip = make_feature_strip()
    strip.save(ROOT / "assets/readme/feature-strip.png")
    print(f"feature strip      {strip.size}")

    for p in [ROOT / "Resources/banner.png", ROOT / "assets/readme/banner.png",
              ROOT / "assets/readme/app-icon-1024.png", gif,
              ROOT / "assets/readme/architecture.png",
              ROOT / "assets/readme/feature-strip.png"]:
        print(f"  {p.relative_to(ROOT)}  {p.stat().st_size/1024:.0f} KB")


if __name__ == "__main__":
    main()
