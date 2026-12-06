#!/usr/bin/env python3
"""S01 style sample (winter, just walked in): photo-based art test for the entrance hall.

Standalone: writes assets/style_sample/s01_*.png only; does not touch main.gd.
Plan: docs/design/第一章_美术与角色方向.md 1.1 and 1.8.

Sources (art/raw/s01 unless noted):
  IMG_2536  oak grain          -> wall panels
  IMG_2538  door with lever    -> the door (the face's mouth)
  IMG_2537  user's impasto painting -> brushstroke relief for 《观看的永恒》 (texture only)
  IMG_2540  folded paper       -> the guide map's paper
  museum2/IMG_1894 exit sign   -> the 出口 lamp (the face's nose)
Everything else is drawn here (placeholders for the artist's work).

Run from the project root:  python3 tools/art/s01_style_sample.py
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RAW = os.path.join(ROOT, "art", "raw")
OUT = os.path.join(ROOT, "assets", "style_sample")
FONT = os.path.join(ROOT, "assets", "fonts", "candidates", "LXGWWenKai-Regular.ttf")
S = 2                         # art is 2x the 1152x648 view
W, H = 1152 * S, 648 * S
WALL_BOTTOM = 476             # 1x: where the wall meets the floor
WALL_TOP = 0
RAILS = ((0, 26), (338, 9))   # crown moulding, chair rail (1x y, height)
RUNNER = (110, 505, 1040, 600)
rng = np.random.default_rng(1116)

# 1x layout. The face: two eyes (the paintings), the nose (出口 lamp), the mouth (the door).
LAYOUT = {
    "photo": (95, 196, 150, 112),
    "map": (276, 196, 92, 104),
    "clocks": (420, 140, 220, 132),
    "eye": (850, 140, 140, 132),
    "sign": (688, 244, 64, 38),
    "door": (668, 300, 104, 176),
}
LIGHT = np.array([-0.62, -0.78])  # light comes from the upper left


# ---------------------------------------------------------------- helpers
def load(rel, max_side=None):
    im = ImageOps.exif_transpose(Image.open(os.path.join(RAW, rel))).convert("RGB")
    if max_side:
        im.thumbnail((max_side, max_side), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def to_pil(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def from_pil(im):
    return np.asarray(im).astype(np.float32) / 255.0


def resize(a, w, h):
    return cv2.resize(a, (int(w), int(h)), interpolation=cv2.INTER_AREA)


def r(v):
    return int(round(v * S))


def paste(base, rgba, x, y):
    """alpha-composite an RGBA float array onto base at (x, y) in 2x pixels"""
    h, w = rgba.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(base.shape[1], x + w), min(base.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return
    src = rgba[y0 - y:y1 - y, x0 - x:x1 - x]
    a = src[..., 3:4]
    base[y0:y1, x0:x1] = base[y0:y1, x0:x1] * (1 - a) + src[..., :3] * a


def opaque(rgb):
    return np.dstack([rgb, np.ones(rgb.shape[:2], np.float32)])


def drop_shadow(base, x, y, w, h, strength=0.6, blur=10, dx=7, dy=9):
    """a soft shadow toward the lower right (light is upper left)"""
    m = np.zeros(base.shape[:2], np.float32)
    cv2.rectangle(m, (x + r(dx), y + r(dy)), (x + w + r(dx), y + h + r(dy)), 1.0, -1)
    m = cv2.GaussianBlur(m, (0, 0), r(blur))
    base *= (1 - strength * m)[..., None]


def grade(a, mult, lift=0.0):
    return np.clip(a * np.array(mult, np.float32) + lift, 0, 1)


def noise(h, w, sigma=1.0):
    n = rng.standard_normal((h, w)).astype(np.float32)
    return cv2.GaussianBlur(n, (0, 0), sigma) if sigma > 0 else n


def nnoise(h, w, sigma=1.0):
    """like noise(), but scaled back to unit spread after the blur"""
    n = noise(h, w, sigma)
    return n / (n.std() + 1e-6)


def bevel_frame(w, h, border, base_col, hi=1.35, lo=0.55, inner_line=True):
    """a picture frame as RGBA: lit on top/left, dark bottom/right, transparent hole"""
    f = np.zeros((h, w, 4), np.float32)
    col = np.array(base_col, np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d_left, d_top, d_right, d_bottom = xx, yy, w - 1 - xx, h - 1 - yy
    d = np.minimum(np.minimum(d_left, d_top), np.minimum(d_right, d_bottom))
    ring = d < border
    shade = np.ones((h, w), np.float32)
    shade[(d_top == d) | (d_left == d)] = hi
    shade[(d_bottom == d) | (d_right == d)] = lo
    # a rounded profile across the moulding
    prof = 0.75 + 0.35 * np.sin(np.clip(d / border, 0, 1) * np.pi)
    grain = 1 + 0.06 * noise(h, w, 1.2)
    rgb = col * (shade * prof * grain)[..., None]
    f[..., :3] = np.clip(rgb, 0, 1)
    f[..., 3] = ring.astype(np.float32)
    if inner_line:
        k = (np.abs(d - (border - 1.5)) < 1.2) & ring
        f[k, :3] *= 0.45
    return f


# ---------------------------------------------------------------- wall
def build_wall():
    wall_h = r(WALL_BOTTOM)
    wood = load("s01/IMG_2536.JPG", 1400)               # portrait oak grain
    scale = wall_h / wood.shape[0]
    wood = resize(wood, wood.shape[1] * scale, wall_h)
    wall = np.zeros((wall_h, W, 3), np.float32)
    plank = r(64)
    x = 0
    while x < W:
        sx = int(rng.integers(0, max(1, wood.shape[1] - plank)))
        strip = wood[:, sx:sx + plank].copy()
        if rng.random() < 0.5:
            strip = strip[::-1]
        strip *= 1 + rng.uniform(-0.07, 0.07)
        w = min(plank, W - x)
        wall[:, x:x + w] = strip[:, :w]
        # the seam: a dark groove, a lit lip on its left (light from the left)
        wall[:, x:x + r(1)] *= 0.35
        if x + r(1) + r(1) < W:
            wall[:, x + r(1):x + r(2)] *= 1.25
        x += plank
    # warm, old, kept under mid grey so the three bright points read
    g = cv2.cvtColor(wall, cv2.COLOR_RGB2GRAY)
    wall = 0.55 * wall + 0.45 * g[..., None]
    wall = grade(wall, (0.62, 0.43, 0.28))
    # crown moulding and a chair rail: dead straight, so the face reads from afar
    for y0, hh in RAILS:
        y0, hh = r(y0), r(hh)
        band = np.linspace(1.25, 0.45, hh, dtype=np.float32)[:, None, None]
        wall[y0:y0 + hh] = np.clip(np.array([0.24, 0.15, 0.09]) * band * 1.4, 0, 1)
    wall[r(RAILS[1][0]) + r(9):r(RAILS[1][0]) + r(12)] *= 0.5   # shadow under the rail
    return wall


def lightmap(h, w):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # the room's one main light: a ceiling lamp high and to the left
    d = np.sqrt(((xx - r(260)) / r(900)) ** 2 + ((yy + r(260)) / r(700)) ** 2)
    lm = 0.30 + 0.70 * np.exp(-d * 1.6)
    # picture lamps: a warm pool washing down over each exhibit
    # the two "eyes" get the strongest lamps; photo and map on the left stay dimmer so the face reads
    for key, strength in (("photo", 0.45), ("map", 0.40), ("clocks", 1.05), ("eye", 1.05)):
        x, y, iw, ih = LAYOUT[key]
        cx, top = x + iw / 2, y - 26
        px = (xx - r(cx)) / r(iw * 0.75 + 30)
        py = (yy - r(top)) / r(ih + 70)
        above = np.exp(-(np.clip(-py, 0, None) / 0.10) ** 2)
        pool = np.exp(-(px ** 2) * 2.2) * np.exp(-np.clip(py, 0, None) * 1.3) * above
        lm += strength * pool
    return lm


def build_floor():
    fh = H - r(WALL_BOTTOM)
    yy = np.linspace(0, 1, fh, dtype=np.float32)[:, None]
    pile = 1 + 0.10 * noise(fh, W, 0.7) + 0.05 * noise(fh, W, 3)
    carpet = np.array([0.20, 0.09, 0.07], np.float32) * pile[..., None]
    carpet *= (1.05 - 0.55 * yy)[..., None]                 # darker toward the viewer
    # the runner: deep red with a faded gold line, in front of the wall
    x0, x1 = r(RUNNER[0]), r(RUNNER[2])
    y0, y1 = r(RUNNER[1]) - r(WALL_BOTTOM), r(RUNNER[3]) - r(WALL_BOTTOM)
    runner = np.array([0.34, 0.07, 0.06], np.float32) * pile[y0:y1, x0:x1, None] * (1.05 - 0.55 * yy[y0:y1])[..., None]
    carpet[y0:y1, x0:x1] = runner
    gold = np.array([0.55, 0.40, 0.18], np.float32)
    for inset in (r(7), r(9)):
        carpet[y0 + inset, x0 + inset:x1 - inset] = gold * 0.8
        carpet[y1 - inset, x0 + inset:x1 - inset] = gold * 0.55
        carpet[y0 + inset:y1 - inset, x0 + inset] = gold * 0.75
        carpet[y0 + inset:y1 - inset, x1 - inset] = gold * 0.6
    # contact shadow where the floor meets the wall
    carpet[:r(16)] *= np.linspace(0.35, 1.0, r(16), dtype=np.float32)[:, None, None]
    return carpet


# ---------------------------------------------------------------- exhibits
def build_clocks(eyes=True):
    """《观看的永恒》 placeholder: two clock-face eyeballs on a winter field, then impasto relief
    lifted from the user's own thick painting. Only to show the material; the artist paints the real one."""
    x, y, w, h = LAYOUT["clocks"]
    border = 12
    iw, ih = r(w - 2 * border), r(h - 2 * border)
    k = 2                                                   # draw at 2x of 2x, then downsample
    cw, ch = iw * k, ih * k
    im = Image.new("RGB", (cw, ch))
    d = ImageDraw.Draw(im)
    horizon = int(ch * 0.58)
    for yy in range(horizon):                               # cold winter sky
        t = yy / horizon
        d.line([(0, yy), (cw, yy)], fill=tuple(int(255 * v) for v in (0.42 + 0.20 * t, 0.47 + 0.18 * t, 0.53 + 0.14 * t)))
    for yy in range(horizon, ch):                           # snow
        t = (yy - horizon) / (ch - horizon)
        d.line([(0, yy), (cw, yy)], fill=tuple(int(255 * v) for v in (0.80 - 0.22 * t, 0.82 - 0.21 * t, 0.85 - 0.19 * t)))
    d.polygon([(0, horizon), (cw * 0.2, horizon - ch * 0.04), (cw * 0.45, horizon - ch * 0.01),
               (cw * 0.7, horizon - ch * 0.05), (cw, horizon - ch * 0.02), (cw, horizon + 6), (0, horizon + 6)],
              fill=(58, 62, 66))                            # a dark tree line far off
    rad = int(ch * 0.27)
    for i, (cx, melt) in enumerate(((cw * 0.27, 0.22), (cw * 0.73, 0.32)) if eyes else ()):
        cy = int(ch * 0.42)
        # the drip first, so the eyeball sits over it: paint running down, not a shape
        drip_w = rad * 0.55
        d.polygon([(cx - drip_w, cy + rad * 0.55), (cx + drip_w, cy + rad * 0.55),
                   (cx + drip_w * 0.35, cy + rad + ch * melt), (cx, cy + rad + ch * melt + rad * 0.25),
                   (cx - drip_w * 0.35, cy + rad + ch * melt)], fill=(232, 228, 214))
        d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad * 1.08], fill=(236, 232, 220))
        # the iris is a clock face (grey-green: never the reserved blue)
        ir = int(rad * 0.62)
        d.ellipse([cx - ir, cy - ir, cx + ir, cy + ir], fill=(108, 128, 114))
        d.ellipse([cx - ir * 0.84, cy - ir * 0.84, cx + ir * 0.84, cy + ir * 0.84], fill=(196, 196, 178))
        for t in range(12):
            a = t / 12 * 2 * np.pi
            r0, r1 = ir * 0.66, ir * (0.80 if t % 3 else 0.84)
            d.line([(cx + r0 * np.sin(a), cy - r0 * np.cos(a)), (cx + r1 * np.sin(a), cy - r1 * np.cos(a))],
                   fill=(40, 40, 36), width=max(2, ir // 14))
        for ang, ln, wd in ((300 if i == 0 else 30, 0.45, ir // 7), (60 if i == 0 else 200, 0.70, ir // 11)):
            a = np.radians(ang)
            d.line([(cx, cy), (cx + ir * ln * np.sin(a), cy - ir * ln * np.cos(a))], fill=(26, 26, 24), width=max(2, wd))
        d.ellipse([cx - ir * 0.09, cy - ir * 0.09, cx + ir * 0.09, cy + ir * 0.09], fill=(14, 14, 14))
    paint = from_pil(im)
    paint = cv2.edgePreservingFilter((paint * 255).astype(np.uint8), flags=1, sigma_s=30, sigma_r=0.2).astype(np.float32) / 255
    # brushstroke relief from the user's impasto painting (luminance only), lit from the upper left
    src = load("s01/IMG_2537.JPG", 1800)
    sh, sw = src.shape[:2]
    crop = src[int(sh * 0.25):int(sh * 0.80), int(sw * 0.30):int(sw * 0.70)]
    hgt = cv2.cvtColor(resize(crop, cw, ch), cv2.COLOR_RGB2GRAY)
    hgt = hgt - cv2.GaussianBlur(hgt, (0, 0), 18)
    own = cv2.cvtColor(paint, cv2.COLOR_RGB2GRAY)
    hgt = hgt * 1.0 + (own - cv2.GaussianBlur(own, (0, 0), 6)) * 0.8
    gx = cv2.Sobel(hgt, cv2.CV_32F, 1, 0, ksize=3)
    gy = cv2.Sobel(hgt, cv2.CV_32F, 0, 1, ksize=3)
    lit = -(gx * LIGHT[0] + gy * LIGHT[1])
    paint = paint * (1 + 0.55 * lit)[..., None]
    paint += np.clip(lit - 0.15, 0, None)[..., None] * 0.6   # palette-knife highlights catch the light
    # winter: frost creeping in from the corners
    yy, xx = np.mgrid[0:ch, 0:cw].astype(np.float32)
    corner = np.minimum(np.minimum(xx, cw - xx), np.minimum(yy, ch - yy)) / (ch * 0.22)
    frost = np.clip(1 - corner, 0, 1) ** 2 * (0.5 + 0.5 * (noise(ch, cw, 1.5) > 0.6))
    paint = paint * (1 - 0.2 * frost[..., None]) + 0.2 * frost[..., None] * 0.95
    paint = np.clip(resize(paint, iw, ih), 0, 1)
    frame = bevel_frame(r(w), r(h), r(border), (0.62, 0.46, 0.20))   # gilded
    out = np.zeros((r(h), r(w), 4), np.float32)
    out[r(border):r(border) + ih, r(border):r(border) + iw, :3] = paint
    out[..., 3] = 1
    m = frame[..., 3:4]
    out[..., :3] = out[..., :3] * (1 - m) + frame[..., :3] * m
    return out


def build_eye(eye=True):
    """《这不是一只眼睛》 placeholder: flat and smooth, with a real convex glass over the cornea."""
    x, y, w, h = LAYOUT["eye"]
    border = 7
    iw, ih = r(w - 2 * border), r(h - 2 * border)
    k = 3
    cw, ch = iw * k, ih * k
    im = Image.new("RGB", (cw, ch), (220, 206, 176))
    d = ImageDraw.Draw(im)
    cx, cy = cw / 2, ch * 0.42
    ew, eh = cw * 0.40, ch * 0.22
    pts_top = [(cx + ew * t, cy - eh * (1 - t * t)) for t in np.linspace(-1, 1, 60)]
    pts_bot = [(cx + ew * t, cy + eh * 0.78 * (1 - t * t)) for t in np.linspace(1, -1, 60)]
    ir = eh * 0.95
    if not eye:
        pts_top, pts_bot = [], []
    if eye:
        d.polygon(pts_top + pts_bot, fill=(240, 236, 222))
    if eye:
        d.ellipse([cx - ir, cy - ir, cx + ir, cy + ir], fill=(112, 124, 108))
        d.ellipse([cx - ir * 0.42, cy - ir * 0.42, cx + ir * 0.42, cy + ir * 0.42], fill=(18, 18, 18))
        # the eyelids hide the top and bottom of the iris
        mask = Image.new("L", (cw, ch), 0)
        ImageDraw.Draw(mask).polygon(pts_top + pts_bot, fill=255)
        bg = Image.new("RGB", (cw, ch), (220, 206, 176))
        im = Image.composite(im, bg, mask)
        d = ImageDraw.Draw(im)
        d.line(pts_top, fill=(70, 50, 36), width=k * 3)
        d.line(pts_bot, fill=(110, 86, 64), width=k * 2)
    try:
        font = ImageFont.truetype(FONT, int(ch * 0.10))
        text = "这不是一只眼睛"
        tw = d.textlength(text, font=font)
        d.text((cx - tw / 2, ch * 0.78), text, font=font, fill=(64, 44, 30))
    except OSError:
        pass
    im = im.filter(ImageFilter.GaussianBlur(k * 0.6))        # porcelain-smooth: no brush marks at all
    paint = resize(from_pil(im), iw, ih)
    # convex glass over the cornea: edge darkening, one curved highlight, one hard specular dot
    gx, gy, gr = iw / 2, ih * 0.42, ir / k * 1.35
    yy, xx = np.mgrid[0:ih, 0:iw].astype(np.float32)
    if not eye:
        frame = bevel_frame(r(w), r(h), r(border), (0.16, 0.12, 0.10), hi=1.8, lo=0.6, inner_line=False)
        out = np.zeros((r(h), r(w), 4), np.float32)
        out[r(border):r(border) + ih, r(border):r(border) + iw, :3] = paint
        out[..., 3] = 1
        m = frame[..., 3:4]
        out[..., :3] = out[..., :3] * (1 - m) + frame[..., :3] * m
        return out
    dd = np.sqrt((xx - gx) ** 2 + (yy - gy) ** 2) / gr
    inside = dd < 1
    paint[inside] *= (1 - 0.18 * dd[inside] ** 4)[..., None]
    ang = np.arctan2(yy - gy, xx - gx)
    arc = inside & (np.abs(dd - 0.78) < 0.07) & (ang > -2.7) & (ang < -1.6)
    paint[arc] = paint[arc] * 0.3 + 0.7
    spec = np.sqrt((xx - (gx - gr * 0.38)) ** 2 + (yy - (gy - gr * 0.42)) ** 2) < gr * 0.07
    paint[spec] = 0.98
    ring = np.abs(dd - 1) < 0.035
    paint[ring] *= 0.6
    frame = bevel_frame(r(w), r(h), r(border), (0.16, 0.12, 0.10), hi=1.8, lo=0.6, inner_line=False)  # dark lacquer
    out = np.zeros((r(h), r(w), 4), np.float32)
    out[r(border):r(border) + ih, r(border):r(border) + iw, :3] = paint
    out[..., 3] = 1
    m = frame[..., 3:4]
    out[..., :3] = out[..., :3] * (1 - m) + frame[..., :3] * m
    return out


def build_photo():
    """《美术馆开幕日》, winter: a flash snapshot with an orange date stamp, behind glass."""
    x, y, w, h = LAYOUT["photo"]
    k = 3
    cw, ch = r(w) * k, r(h) * k
    border = r(6) * k
    im = Image.new("RGB", (cw, ch), (236, 232, 220))
    d = ImageDraw.Draw(im)
    ix0, iy0, ix1, iy1 = border, border, cw - border, ch - border * 2   # deeper bottom margin, like a print
    iwid, ihei = ix1 - ix0, iy1 - iy0
    d.rectangle([ix0, iy0, ix1, iy1], fill=(36, 34, 44))   # night beyond the flash
    ground = iy0 + int(ihei * 0.70)
    d.rectangle([ix0, ground, ix1, iy1], fill=(214, 216, 222))
    # the red house at the far end of a long road across the snow (user's reference): the flash
    # only reaches the near snow; far off, the house is lit by its own lamp over the door
    horizon = iy0 + int(ihei * 0.52)
    d.rectangle([ix0, horizon, ix1, iy1], fill=(206, 210, 218))
    d.polygon([(ix0, horizon + 2 * k), (ix0 + iwid * 0.3, horizon - 2 * k), (ix0 + iwid * 0.5, horizon),
               (ix0 + iwid * 0.75, horizon - 3 * k), (ix1, horizon + 1 * k), (ix1, horizon + 3 * k), (ix0, horizon + 3 * k)],
              fill=(150, 156, 168))                                        # far snowy hills
    cx = ix0 + iwid * 0.5
    d.polygon([(cx - iwid * 0.30, iy1), (cx + iwid * 0.30, iy1), (cx + iwid * 0.025, horizon), (cx - iwid * 0.025, horizon)],
              fill=(120, 116, 112))                                        # the road, ploughed
    for side in (-1, 1):                                                   # snow banks along it
        d.line([(cx + side * iwid * 0.30, iy1), (cx + side * iwid * 0.025, horizon)], fill=(238, 240, 244), width=k * 2)
    hw, hh = iwid * 0.18, ihei * 0.16
    hx0, hx1, hy0 = cx - hw / 2, cx + hw / 2, horizon - hh
    d.rectangle([hx0, hy0, hx1, horizon], fill=(120, 44, 36))
    d.polygon([(hx0 - 2 * k, hy0), (cx, hy0 - hh * 0.7), (hx1 + 2 * k, hy0)], fill=(235, 238, 242))   # snow on the roof
    for wx in (hx0 + hw * 0.12, hx1 - hw * 0.34):
        d.rectangle([wx, hy0 + hh * 0.18, wx + hw * 0.22, hy0 + hh * 0.42], fill=(214, 186, 120))
    dw = hw * 0.20
    d.rectangle([cx - dw / 2, horizon - hh * 0.55, cx + dw / 2, horizon], fill=(30, 24, 22))
    lamp = (cx, horizon - hh * 0.62)
    d.ellipse([lamp[0] - 1.5 * k, lamp[1] - 1.5 * k, lamp[0] + 1.5 * k, lamp[1] + 1.5 * k], fill=(255, 236, 170))
    lx = cx + dw / 2 + 2 * k                                               # the ladder, and Graham on it
    d.line([(lx, horizon), (lx - 3 * k, lamp[1])], fill=(110, 110, 110), width=k)
    d.line([(lx + 3 * k, horizon), (lx, lamp[1])], fill=(110, 110, 110), width=k)
    d.ellipse([lx - 2.5 * k, lamp[1] + 0.5 * k, lx - 0.5 * k, lamp[1] + 2.5 * k], fill=(26, 26, 30))
    d.rectangle([lx - 2.5 * k, lamp[1] + 2.5 * k, lx - 0.5 * k, lamp[1] + 6 * k], fill=(54, 66, 82))
    # LAN as the small white bear in the snow, close to the camera: the one reserved-blue spot in this room
    bx, by = ix0 + iwid * 0.16, iy1 - ihei * 0.14
    d.ellipse([bx - 6 * k, by - 4 * k, bx + 6 * k, by + 6 * k], fill=(246, 246, 246))
    d.ellipse([bx - 4 * k, by - 9 * k, bx + 4 * k, by - 1 * k], fill=(248, 248, 248))
    for ex in (-1.6, 1.6):
        d.ellipse([bx + ex * k - k, by - 6 * k - k, bx + ex * k + k, by - 6 * k + k], fill=(0, 120, 215))
    a = from_pil(im)
    # the flash: the near snow burns out, the far edges sink
    yy, xx = np.mgrid[0:ch, 0:cw].astype(np.float32)
    fd = np.sqrt(((xx - cw * 0.48) / (cw * 0.60)) ** 2 + ((yy - ch * 0.95) / (ch * 0.55)) ** 2)
    flash = 1.45 - 0.95 * np.clip(fd, 0, 1.2)
    inner = (xx >= ix0) & (xx <= ix1) & (yy >= iy0) & (yy <= iy1)
    a[inner] = np.clip(a[inner] * flash[inner][..., None] * np.array([1.04, 1.0, 0.94]), 0, 1)
    a[inner] += 0.05 * noise(ch, cw, 0.8)[inner][..., None]   # film grain
    pil = to_pil(a)
    d = ImageDraw.Draw(pil)
    try:
        sf = ImageFont.truetype(FONT, int(ihei * 0.09))
    except OSError:
        sf = ImageFont.load_default()
    stamp = "'97 12 24"
    sx, sy = ix1 - d.textlength(stamp, font=sf) - 6 * k, iy1 - ihei * 0.15
    glow = Image.new("L", pil.size, 0)
    ImageDraw.Draw(glow).text((sx, sy), stamp, font=sf, fill=255)
    glow = glow.filter(ImageFilter.GaussianBlur(2 * k))
    pil = Image.composite(Image.new("RGB", pil.size, (255, 120, 30)), pil, glow.point(lambda v: int(v * 0.6)))
    ImageDraw.Draw(pil).text((sx, sy), stamp, font=sf, fill=(255, 150, 60))
    a = resize(from_pil(pil), r(w), r(h))
    # behind glass: one diagonal reflection
    yy, xx = np.mgrid[0:r(h), 0:r(w)].astype(np.float32)
    band = np.exp(-((xx * 0.55 + yy - r(h) * 0.55) / r(14)) ** 2)
    a = np.clip(a + 0.13 * band[..., None], 0, 1)
    frame = bevel_frame(r(w), r(h), r(3), (0.10, 0.09, 0.08), hi=1.6, lo=0.7, inner_line=False)
    out = opaque(a)
    m = frame[..., 3:4]
    out[..., :3] = out[..., :3] * (1 - m) + frame[..., :3] * m
    return out


def build_map(brain_print=True):
    """the guide map: real folded paper pinned to the wall, printed in two slightly misregistered inks."""
    x, y, w, h = LAYOUT["map"]
    paper = load("s01/IMG_2540.JPG", 2000)                   # portrait photo, paper in the upper half
    ph, pw = paper.shape[:2]
    crop = paper[int(ph * 0.17):int(ph * 0.42), int(pw * 0.12):int(pw * 0.79)]
    crop = np.rot90(crop, 1)                                 # the folds become horizontal
    ch_, cw_ = crop.shape[:2]
    want = h / w
    if ch_ / cw_ > want:
        hh = int(cw_ * want)
        crop = crop[(ch_ - hh) // 2:(ch_ - hh) // 2 + hh]
    else:
        ww = int(ch_ / want)
        crop = crop[:, (cw_ - ww) // 2:(cw_ - ww) // 2 + ww]
    k = 3
    cw, ch = r(w) * k, r(h) * k
    a = resize(crop, cw, ch)
    a = grade(a, (1.0, 0.96, 0.86))
    # the print: a brain-shaped outline and grooves; cyan plate half a millimetre off
    def brain(dd, col, off, width):
        cx, cy = cw * 0.5 + off, ch * 0.44 + off * 0.6
        pts = []
        for t in np.linspace(0, 2 * np.pi, 120):
            rr = 1 + 0.06 * np.sin(t * 9) + 0.04 * np.sin(t * 5 + 1)
            pts.append((cx + cw * 0.36 * rr * np.cos(t), cy + ch * 0.25 * rr * np.sin(t) * (1.1 if np.sin(t) < 0 else 0.9)))
        dd.line(pts + [pts[0]], fill=col, width=width)
        g = np.random.default_rng(7)
        for _ in range(9):
            sx, sy = cx + g.uniform(-0.28, 0.24) * cw, cy + g.uniform(-0.16, 0.14) * ch
            seg = [(sx, sy)]
            for _ in range(4):
                sx += g.uniform(-0.07, 0.09) * cw
                sy += g.uniform(-0.05, 0.05) * ch
                seg.append((sx, sy))
            dd.line(seg, fill=col, width=max(1, width - k))
    pil = to_pil(a)
    if not brain_print:
        brain = lambda dd, col, off, width: None   # the game draws its own maze over the paper
    ink = Image.new("RGB", pil.size, (255, 255, 255))
    brain(ImageDraw.Draw(ink), (0, 170, 190), k * 1.5, k * 2)
    pil = Image.fromarray(np.minimum(np.asarray(pil), np.asarray(ink)))
    ink2 = Image.new("RGB", pil.size, (255, 255, 255))
    brain(ImageDraw.Draw(ink2), (60, 50, 46), 0, k * 2)
    pil = Image.fromarray((np.asarray(pil).astype(np.float32) * np.asarray(ink2).astype(np.float32) / 255).astype(np.uint8))
    d = ImageDraw.Draw(pil)
    if brain_print:
        dot = (cw * 0.80, ch * 0.46)                        # 你在这里: a rubber-stamp red dot
        d.ellipse([dot[0] - 3 * k, dot[1] - 3 * k, dot[0] + 3 * k, dot[1] + 3 * k], fill=(190, 40, 34))
    try:
        f = ImageFont.truetype(FONT, int(ch * 0.075))
        if brain_print:
            d.text((cw * 0.10, ch * 0.80), "真理社区导览", font=f, fill=(60, 50, 46))
    except OSError:
        pass
    a = resize(from_pil(pil), r(w), r(h))
    out = opaque(a)
    # a brass pin at the top
    pin = np.zeros_like(out)
    cv2.circle(pin, (r(w) // 2, r(5)), r(3), (0.75, 0.58, 0.25, 1.0), -1)
    cv2.circle(pin, (r(w) // 2 - 1, r(5) - 1), r(1), (1.0, 0.92, 0.7, 1.0), -1)
    m = pin[..., 3:4]
    out[..., :3] = out[..., :3] * (1 - m) + pin[..., :3] * m
    return out


def build_sign():
    """the 出口 lamp: the one readymade on the wall, cut from a real exit sign photo, turned green."""
    x, y, w, h = LAYOUT["sign"]
    src = load("museum2/IMG_1894.JPG", 2400)
    sh, sw = src.shape[:2]
    crop = src[int(sh * 0.113):int(sh * 0.157), int(sw * 0.447):int(sw * 0.545)]
    hsv = cv2.cvtColor(crop, cv2.COLOR_RGB2HSV)
    sat = hsv[..., 1] > 0.25
    hsv[..., 0][sat] = 130.0                                 # cyan-ish in the photo -> exit green
    hsv[..., 1][sat] = np.clip(hsv[..., 1][sat] * 1.2, 0, 1)
    crop = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB)
    a = resize(crop, r(w), r(h))
    a = np.clip(a * 1.25 + 0.05, 0, 1)                       # it is lit from inside
    return opaque(a)


def build_door():
    """the door: the user's photo of a real door, darkened into the face's mouth, with a casing."""
    x, y, w, h = LAYOUT["door"]
    src = load("s01/IMG_2538.JPG", 2400)
    sh, sw = src.shape[:2]
    crop = src[int(sh * 0.20):int(sh * 0.99), int(sw * 0.07):int(sw * 0.07) + int(sh * 0.79 * w / h)]
    a = resize(crop, r(w), r(h))
    g = cv2.cvtColor(a, cv2.COLOR_RGB2GRAY)
    a = 0.6 * a + 0.4 * g[..., None]
    a = grade(a, (0.24, 0.15, 0.10))                         # stained dark walnut: the face's mouth
    yy = np.linspace(0, 1, r(h), dtype=np.float32)[:, None, None]
    a *= 0.85 + 0.25 * (1 - yy)
    out = opaque(a)
    casing = bevel_frame(r(w), r(h) + r(10), r(7), (0.20, 0.12, 0.07), hi=1.5, lo=0.6, inner_line=False)[:r(h)]
    m = casing[..., 3:4]
    out[..., :3] = out[..., :3] * (1 - m) + casing[..., :3] * m
    return out


def lamp_fixture(base, key):
    x, y, w, h = LAYOUT[key]
    cx = r(x + w / 2)
    top = r(y - 24)
    cv2.rectangle(base, (cx - r(3), top - r(14)), (cx + r(3), top), (0.18, 0.13, 0.08), -1)
    cv2.ellipse(base, (cx, top), (r(16), r(5)), 0, 0, 360, (0.40, 0.30, 0.14), -1)
    cv2.ellipse(base, (cx, top + r(2)), (r(13), r(2)), 0, 0, 180, (1.0, 0.92, 0.7), -1)


# ---------------------------------------------------------------- Graham's silhouette
def build_graham(height=150):
    """a solid silhouette to fix her height against the room before any character art exists"""
    hh = r(height)
    ww = r(70)
    im = Image.new("L", (ww, hh), 0)
    d = ImageDraw.Draw(im)
    u = hh / 150.0
    cx = ww / 2
    d.ellipse([cx - 11 * u, 2 * u, cx + 11 * u, 26 * u], fill=255)                 # head
    d.ellipse([cx + 4 * u, 0, cx + 16 * u, 12 * u], fill=255)                       # a knot of hair
    d.rectangle([cx - 4 * u, 24 * u, cx + 4 * u, 32 * u], fill=255)                 # neck
    d.polygon([(cx - 20 * u, 34 * u), (cx + 20 * u, 34 * u), (cx + 17 * u, 86 * u), (cx - 17 * u, 86 * u)], fill=255)  # work jacket
    d.polygon([(cx - 20 * u, 36 * u), (cx - 26 * u, 80 * u), (cx - 20 * u, 82 * u), (cx - 14 * u, 44 * u)], fill=255)  # arms, slack
    d.polygon([(cx + 20 * u, 36 * u), (cx + 26 * u, 80 * u), (cx + 20 * u, 82 * u), (cx + 14 * u, 44 * u)], fill=255)
    d.rectangle([cx + 14 * u, 70 * u, cx + 32 * u, 92 * u], fill=255)               # tool bag on the hip
    d.polygon([(cx - 16 * u, 84 * u), (cx - 2 * u, 84 * u), (cx - 4 * u, 146 * u), (cx - 14 * u, 146 * u)], fill=255)  # legs
    d.polygon([(cx + 2 * u, 84 * u), (cx + 16 * u, 84 * u), (cx + 14 * u, 146 * u), (cx + 4 * u, 146 * u)], fill=255)
    d.rectangle([cx - 16 * u, 144 * u, cx - 2 * u, 150 * u], fill=255)
    d.rectangle([cx + 2 * u, 144 * u, cx + 18 * u, 150 * u], fill=255)
    a = from_pil(im)
    out = np.zeros((hh, ww, 4), np.float32)
    out[..., :3] = (0.07, 0.07, 0.09)
    out[..., 3] = a
    return out


# ---------------------------------------------------------------- assemble
def main():
    os.makedirs(OUT, exist_ok=True)
    base = np.zeros((H, W, 3), np.float32)
    wall = build_wall()
    base[:wall.shape[0]] = wall
    base[r(462):r(476)] = np.array([0.13, 0.08, 0.05]) * np.linspace(1.4, 0.7, r(14))[:, None, None]  # skirting
    base[r(WALL_BOTTOM):] = build_floor()
    items = {"door": build_door(), "photo": build_photo(), "map": build_map(), "clocks": build_clocks(),
             "eye": build_eye(), "sign": build_sign()}
    for key in ("photo", "map", "clocks", "eye", "door"):
        x, y, w, h = LAYOUT[key]
        if key != "door":
            drop_shadow(base, r(x), r(y), r(w), r(h), 0.65 if key != "map" else 0.45, 9 if key != "map" else 5,
                        7 if key != "map" else 3, 9 if key != "map" else 4)
    # light the wall and floor (the exhibits get it after they are hung, gentler)
    lm = lightmap(H, W)
    base *= lm[..., None]
    for key in ("door", "photo", "map", "clocks", "eye"):
        x, y, w, h = LAYOUT[key]
        it = items[key].copy()
        sub = lm[r(y):r(y) + it.shape[0], r(x):r(x) + it.shape[1]]
        dim = {"door": 0.9, "photo": 0.8, "map": 0.78}.get(key, 1.0)
        it[..., :3] *= (0.55 + 0.45 * sub[..., None]) * dim if key != "door" else (0.6 + 0.3 * sub[..., None])
        paste(base, it, r(x), r(y))
        if key != "door":
            lamp_fixture(base, key)
    # the 出口 lamp glows green onto the wall around it
    x, y, w, h = LAYOUT["sign"]
    glow = np.zeros((H, W), np.float32)
    cv2.rectangle(glow, (r(x), r(y)), (r(x + w), r(y + h)), 1.0, -1)
    glow = cv2.GaussianBlur(glow, (0, 0), r(22))
    base += glow[..., None] * np.array([0.05, 0.30, 0.12], np.float32)
    paste(base, items["sign"], r(x), r(y))
    # one layer of film grain over everything ties the materials together
    base += 0.022 * noise(H, W, 0.6)[..., None]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    vig = 1 - 0.35 * (((xx - W / 2) / (W * 0.62)) ** 2 + ((yy - H * 0.45) / (H * 0.75)) ** 2)
    base *= np.clip(vig, 0.4, 1)[..., None]
    base = np.clip(base, 0, 1)
    to_pil(base).save(os.path.join(OUT, "s01_normal.png"))
    gra = build_graham()
    Image.fromarray((np.clip(gra, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "s01_graham.png"))
    white = gra.copy()
    white[..., :3] = 1.0                                     # the same shape in white, for the game to tint
    Image.fromarray((np.clip(white, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "s01_graham_mask.png"))
    # checks: a preview with Graham, the grey version, and a stamp-sized grey thumbnail (does the wall read as a face?)
    prev = base.copy()
    gx, feet = r(230), r(588)
    sh = np.zeros((H, W), np.float32)
    cv2.ellipse(sh, (gx + r(4), feet), (r(26), r(6)), 0, 0, 360, 1.0, -1)
    prev *= (1 - 0.5 * cv2.GaussianBlur(sh, (0, 0), r(3)))[..., None]
    paste(prev, gra, gx - gra.shape[1] // 2, feet - gra.shape[0])
    to_pil(prev).save(os.path.join(OUT, "s01_preview.png"))
    grey = cv2.cvtColor(base, cv2.COLOR_RGB2GRAY)
    to_pil(np.dstack([grey] * 3)).save(os.path.join(OUT, "s01_check_gray.png"))
    stamp = resize(grey, 144, 81)
    to_pil(np.dstack([cv2.resize(stamp, (576, 324), interpolation=cv2.INTER_NEAREST)] * 3)).save(os.path.join(OUT, "s01_check_stamp.png"))
    print("wrote s01_normal / s01_graham / s01_preview / s01_check_gray / s01_check_stamp")


def glass_overlay(radius):
    """the convex glass over 《这不是一只眼睛》's cornea, as a transparent overlay (the game draws the eye under it)"""
    n = r(radius * 2 + 4)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    c = n / 2
    gr = r(radius)
    dd = np.sqrt((xx - c) ** 2 + (yy - c) ** 2) / gr
    out = np.zeros((n, n, 4), np.float32)
    inside = dd < 1
    out[inside, 3] = 0.22 * dd[inside] ** 4                   # darker toward the rim
    ang = np.arctan2(yy - c, xx - c)
    arc = inside & (np.abs(dd - 0.78) < 0.07) & (ang > -2.7) & (ang < -1.6)
    out[arc, :3] = 1.0
    out[arc, 3] = 0.7
    spec = np.sqrt((xx - (c - gr * 0.38)) ** 2 + (yy - (c - gr * 0.42)) ** 2) < gr * 0.08
    out[spec, :3] = 1.0
    out[spec, 3] = 0.95
    ring = np.abs(dd - 1) < 0.04
    out[ring, 3] = 0.45
    return out


def save_rgba(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))


def build_game():
    """the same art cut to the game's own S01 layout (main.gd): a room, and one image per exhibit.
    Everything that moves (clock hands, the eye, the door opening, the sign flickering) the game still draws."""
    global WALL_BOTTOM, RAILS, RUNNER
    WALL_BOTTOM, RAILS, RUNNER = 372, ((58, 22), (300, 8)), (120, 404, 1000, 470)
    LAYOUT.update({"photo": (110, 215, 140, 100), "map": (270, 225, 80, 90), "clocks": (430, 185, 190, 110),
                   "eye": (850, 185, 120, 110), "sign": (704, 254, 32, 16), "door": (680, 282, 80, 90)})
    base = np.zeros((H, W, 3), np.float32)
    wall = build_wall()
    base[:wall.shape[0]] = wall
    base[r(362):r(372)] = np.array([0.13, 0.08, 0.05]) * np.linspace(1.4, 0.7, r(10))[:, None, None]
    base[r(WALL_BOTTOM):] = build_floor()
    for key in ("photo", "map", "clocks", "eye", "door"):
        x, y, w, h = LAYOUT[key]
        small = key == "map"
        drop_shadow(base, r(x), r(y), r(w), r(h), 0.45 if small else 0.6, 4 if small else 7, 2 if small else 5, 3 if small else 7)
    lm = lightmap(H, W)
    base *= lm[..., None]
    for key in ("photo", "map", "clocks", "eye"):
        lamp_fixture(base, key)
    base += 0.022 * noise(H, W, 0.6)[..., None]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    vig = 1 - 0.35 * (((xx - W / 2) / (W * 0.62)) ** 2 + ((yy - H * 0.45) / (H * 0.75)) ** 2)
    base *= np.clip(vig, 0.4, 1)[..., None]
    to_pil(np.clip(base, 0, 1)).save(os.path.join(OUT, "s01_game_room.png"))
    items = {"photo": build_photo(), "map": build_map(brain_print=False), "clocks": build_clocks(eyes=False),
             "eye": build_eye(eye=False), "door": build_door(), "sign": build_sign()}
    for key, it in items.items():
        x, y, w, h = LAYOUT[key]
        if key != "sign":
            sub = lm[r(y):r(y) + it.shape[0], r(x):r(x) + it.shape[1]]
            dim = {"door": 0.9, "photo": 0.8, "map": 0.78}.get(key, 1.0)
            it[..., :3] *= (0.55 + 0.45 * sub[..., None]) * dim if key != "door" else (0.6 + 0.3 * sub[..., None])
        save_rgba(it, "s01_game_%s.png" % key)
    save_rgba(glass_overlay(30), "s01_game_eye_glass.png")
    print("wrote s01_game_room / photo / map / clocks / eye / eye_glass / door / sign")


# ================================================================ S02 / S03 第二展厅“表与里”
S02_AXIS = 552


def build_s02_game():
    """the second hall, cut to main.gd's layout: one room image. Left (表) is wallpaper over a carpet,
    right (里) is white tile over concrete; the change runs through Venus on the axis.
    Everything that moves or changes (belt, doors' state, paintings, guard, bonsai, light) the game draws."""
    wall_bottom = 372
    # 表: the user's wallpaper (birds and flowers), faded and warmed so it sits behind the exhibits
    paper = load("s02/IMG_2545.JPG", 2600)
    ph, pw = paper.shape[:2]
    tile_h = r(wall_bottom)
    scale = tile_h / ph
    paper = resize(paper, pw * scale, tile_h)
    left = np.zeros((tile_h, W, 3), np.float32)
    x, flip = 0, False
    while x < W:                                             # mirrored repeats: no visible seam
        piece = paper[:, ::-1] if flip else paper
        w = min(piece.shape[1], W - x)
        left[:, x:x + w] = piece[:, :w]
        x += w
        flip = not flip
    g = cv2.cvtColor(left, cv2.COLOR_RGB2GRAY)
    left = 0.45 * left + 0.55 * g[..., None]
    left = grade(left, (0.70, 0.46, 0.38))
    # 里: the user's white tile wall, the part above the wet-floor sign
    # the photo (IMG_2542) is a little skewed, so the tiles are rebuilt dead straight from its colour and gloss
    tile = load("s02/IMG_2542.JPG", 1200)
    th, tw = tile.shape[:2]
    sample = tile[int(th * 0.05):int(th * 0.45), int(tw * 0.15):int(tw * 0.85)]
    tile_col = np.median(sample.reshape(-1, 3), axis=0)
    right = np.ones_like(left) * tile_col * (1 + 0.03 * noise(tile_h, W, 1.0))[..., None]
    tw_, th_ = r(52), r(26)
    for gx in range(0, W, tw_):
        right[:, gx:gx + r(1)] *= 0.62
    for gy in range(r(80), tile_h, th_):
        right[gy:gy + r(1)] *= 0.62
    # a soft gloss band, like the photo's ceiling light on the glaze
    yy_ = np.linspace(0, 1, tile_h, dtype=np.float32)[:, None]
    right *= (0.92 + 0.12 * np.exp(-((yy_ - 0.35) / 0.12) ** 2))[..., None]
    right = grade(right, (0.66, 0.72, 0.78))
    # the change runs through the axis: a ragged, uneven seam rather than a straight cut
    xx = np.arange(W, dtype=np.float32)[None, :]
    yy = np.arange(tile_h, dtype=np.float32)[:, None]
    wob = cv2.GaussianBlur(rng.standard_normal((tile_h, 1)).astype(np.float32), (0, 0), r(18))[:, :] * r(120)
    k = np.clip((xx - r(S02_AXIS) - wob) / r(40) + 0.5, 0, 1)
    k = np.clip(k + 0.25 * noise(tile_h, W, 2.0) * (k * (1 - k) * 4), 0, 1)
    wall = left * (1 - k[..., None]) + right * k[..., None]
    # crown moulding on both sides; a chair rail only on the 表 side (tile has none)
    hh = r(22)
    band = np.linspace(1.25, 0.45, hh, dtype=np.float32)[:, None, None]
    wall[r(58):r(58) + hh] = np.clip(np.array([0.24, 0.15, 0.09]) * band * 1.4 * (1 - k[r(58):r(58) + hh, :, None]) +
                                     np.array([0.55, 0.60, 0.64]) * band * k[r(58):r(58) + hh, :, None], 0, 1)
    rail = r(300), r(8)
    rb = np.linspace(1.25, 0.45, rail[1], dtype=np.float32)[:, None, None]
    wall[rail[0]:rail[0] + rail[1]] = (wall[rail[0]:rail[0] + rail[1]] * k[rail[0]:rail[0] + rail[1], :, None] +
                                       np.array([0.24, 0.15, 0.09]) * rb * 1.4 * (1 - k[rail[0]:rail[0] + rail[1], :, None]))
    base = np.zeros((H, W, 3), np.float32)
    base[:tile_h] = wall
    base[:r(58)] *= 0.25
    # floor: warm carpet on the 表 side, concrete on the 里 side (the belt itself is drawn by the game)
    fh = H - tile_h
    pile = 1 + 0.10 * noise(fh, W, 0.7) + 0.05 * noise(fh, W, 3)
    carpet = np.array([0.20, 0.09, 0.07], np.float32) * pile[..., None]
    cg = 0.55 + 0.05 * noise(fh, W, 6) + 0.04 * noise(fh, W, 1.2) + 0.08 * (noise(fh, W, 0.6) > 2.2)
    conc = grade(np.dstack([cg] * 3).astype(np.float32), (0.42, 0.46, 0.50))
    kf = np.clip((xx - r(S02_AXIS)) / r(60) + 0.5, 0, 1)
    floor = carpet * (1 - kf[..., None]) + conc * kf[..., None]
    floor *= (1.05 - 0.55 * np.linspace(0, 1, fh, dtype=np.float32)[:, None])[..., None]
    floor[:r(14)] *= np.linspace(0.35, 1.0, r(14), dtype=np.float32)[:, None, None]
    base[tile_h:] = floor
    base[r(362):r(372)] = base[r(362):r(372)] * 0.5 + np.array([0.12, 0.08, 0.06]) * 0.5 * (1 - k[r(362):r(372), :, None]) \
        + np.array([0.35, 0.38, 0.40]) * 0.5 * k[r(362):r(372), :, None]
    # one dim light per side, high up: the room is dark until the mirror, so keep it low and even
    yy2, xx2 = np.mgrid[0:H, 0:W].astype(np.float32)
    lm = 0.45 + 0.55 * np.exp(-(((xx2 - r(330)) / r(520)) ** 2 + ((yy2 + r(60)) / r(520)) ** 2)) \
        + 0.55 * np.exp(-(((xx2 - r(774)) / r(520)) ** 2 + ((yy2 + r(60)) / r(520)) ** 2))
    base *= lm[..., None]
    for key_rect in ((280, 215, 100, 96), (2 * S02_AXIS - 380, 215, 100, 96), (92, 270, 52, 102), (2 * S02_AXIS - 144, 270, 52, 102)):
        x0, y0, w0, h0 = key_rect
        drop_shadow(base, r(x0), r(y0), r(w0), r(h0), 0.5, 6, 4, 6)
    base += 0.022 * noise(H, W, 0.6)[..., None]
    vig = 1 - 0.35 * (((xx2 - W / 2) / (W * 0.62)) ** 2 + ((yy2 - H * 0.45) / (H * 0.75)) ** 2)
    base *= np.clip(vig, 0.4, 1)[..., None]
    to_pil(np.clip(base, 0, 1)).save(os.path.join(OUT, "s02_game_room.png"))
    # the two doors: S01's door photo, once as stained wood (表) and once rusted iron (里)
    LAYOUT["door"] = (92, 270, 52, 102)
    wood = build_door()
    save_rgba(wood, "s02_game_door_wood.png")
    rust = wood.copy()
    rg = cv2.cvtColor(rust[..., :3], cv2.COLOR_RGB2GRAY)
    spots = np.clip(noise(rust.shape[0], rust.shape[1], 3.0) * 1.4, 0, 1)
    rust[..., :3] = np.clip(np.dstack([rg * 1.9 + 0.12, rg * 1.0 + 0.05, rg * 0.55]) * (1 - 0.4 * spots[..., None])
                            + spots[..., None] * np.array([0.42, 0.18, 0.07]), 0, 1)
    save_rgba(rust, "s02_game_door_rust.png")
    # the inventory tag: thermal paper from the user's receipt, grey print
    rec = load("s02/IMG_2546.JPG", 2600)
    rh, rw = rec.shape[:2]
    tag = rec[int(rh * 0.27):int(rh * 0.36), int(rw * 0.30):int(rw * 0.70)]
    tg = cv2.cvtColor(tag, cv2.COLOR_RGB2GRAY)
    tg = np.clip((tg - 0.25) * 1.5, 0, 1) * 0.35 + 0.62
    save_rgba(opaque(np.dstack([tg * 0.95, tg * 0.98, tg]).astype(np.float32)), "s02_game_tag.png")
    print("wrote s02_game_room / door_wood / door_rust / tag")


# The map's print is the user's own sagittal MRI (IMG_2597, 2026-11-16, given for this use).
# The cerebrum fills this box of the image (fractions); main.gd lays that box over the maze.
MRI_BRAIN = (0.104, 0.088, 0.940, 0.863)


def build_map_print():
    src = ImageOps.exif_transpose(Image.open(os.path.join(RAW, "s01", "IMG_2597.JPG"))).convert("L")
    w0, h0 = src.size
    c = src.crop((int(w0 * 0.24), int(h0 * 0.29), int(w0 * 0.84), int(h0 * 0.29 + (h0 * 0.37) * 0.80)))
    g = np.asarray(c).astype(np.float32) / 255
    g = cv2.resize(g, (1306, int(1306 * g.shape[0] / g.shape[1])), interpolation=cv2.INTER_AREA)
    h, w = g.shape
    # printed like an old anatomy plate: tissue is ink, the dark of the scan is bare paper
    ink = np.clip((g - 0.20) / 0.62, 0, 1) ** 1.2
    ink = np.round(ink * 5) / 5 * 0.85 + ink * 0.15                     # a few flat ink tones
    ink *= 0.9 + 0.1 * noise(h, w, 0.7)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    fade = np.clip(1.6 - np.sqrt(((xx - w * 0.52) / (w * 0.55)) ** 2 + ((yy - h * 0.45) / (h * 0.62)) ** 2), 0, 1)
    out = np.zeros((h, w, 4), np.float32)
    out[..., :3] = (0.24, 0.17, 0.12)
    out[..., 3] = np.clip(ink * fade * 0.85, 0, 1)
    save_rgba(out, "s01_game_map_print.png")
    # the paper for the map's close-up, landscape this time
    paper = load("s01/IMG_2540.JPG", 2000)
    ph, pw = paper.shape[:2]
    crop = paper[int(ph * 0.17):int(ph * 0.40), int(pw * 0.12):int(pw * 0.79)]
    crop = resize(crop, 1400, 760)
    save_rgba(opaque(grade(crop, (1.0, 0.96, 0.86))), "s01_game_map_big.png")
    print("wrote s01_game_map_print / map_big, brain box", MRI_BRAIN)


# ================================================================ S04 画作展厅（整间是一只眼睛）
S04_WINDOW = (590, 285)


def s04_rod(a):
    """the same picture through the rods: the game's own window/level mapping (main.gd _s04_c), then soft and grainy"""
    lum = a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114
    g = np.clip((lum - (0.42 - 0.6)) / 1.2, 0, 1)
    out = np.dstack([g * 0.46, g * 0.52, g * 0.60]).astype(np.float32)
    out = cv2.GaussianBlur(out, (0, 0), r(1.6))
    out += 0.05 * noise(out.shape[0], out.shape[1], 0.8)[..., None]
    return np.clip(out, 0, 1)


def cutout(src, mask, pad=0.04):
    """RGBA crop of src around a 0/1 mask, feathered edge"""
    m = (mask > 0).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m)
    if n > 1:
        big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        m = (lab == big).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((25, 25), np.uint8))
    cnts, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    m = np.zeros_like(m)
    cv2.drawContours(m, cnts, -1, 1, -1)
    ys, xs = np.nonzero(m)
    h, w = m.shape
    py, px = int((ys.max() - ys.min()) * pad), int((xs.max() - xs.min()) * pad)
    y0, y1 = max(0, ys.min() - py), min(h, ys.max() + py)
    x0, x1 = max(0, xs.min() - px), min(w, xs.max() + px)
    alpha = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 2.0)[y0:y1, x0:x1]
    return np.dstack([src[y0:y1, x0:x1], alpha]).astype(np.float32)


def fit_rgba(a, w, h):
    """scale an RGBA cut-out to fit inside w x h (2x px), centred at the bottom"""
    sh, sw = a.shape[:2]
    k = min(w / sw, h / sh)
    b = cv2.resize(a, (max(1, int(sw * k)), max(1, int(sh * k))), interpolation=cv2.INTER_AREA)
    out = np.zeros((h, w, 4), np.float32)
    oy, ox = h - b.shape[0], (w - b.shape[1]) // 2
    out[oy:oy + b.shape[0], ox:ox + b.shape[1]] = b
    return out


def build_s04_game():
    # ---- the room: a white box, the light pouring from 《窗》 in the middle; two "developments" of one picture
    wall_bottom = 372
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    wx, wy = r(S04_WINDOW[0]), r(S04_WINDOW[1])
    base = np.zeros((H, W, 3), np.float32)
    wall = np.array([0.86, 0.84, 0.80], np.float32) * (1 + 0.025 * noise(H, W, 2.5))[..., None]
    base[:] = wall
    # skylight track along the top, then the wall meets a pale polished floor
    base[r(58):r(70)] = np.array([0.30, 0.31, 0.33])
    for lx in range(r(150), W - r(100), r(150)):
        cv2.rectangle(base, (lx - r(8), r(70)), (lx + r(8), r(80)), (0.22, 0.23, 0.25), -1)
    fl = np.array([0.62, 0.62, 0.60], np.float32) * (1 + 0.05 * noise(H, W, 5) + 0.02 * noise(H, W, 0.8))[..., None]
    base[r(wall_bottom):] = fl[r(wall_bottom):]
    base[r(362):r(372)] = np.array([0.80, 0.79, 0.76])
    base[r(372):r(376)] *= 0.55
    # the pupil: everything is lit from the window; the corners fall away
    d = np.sqrt(((xx - wx) / r(520)) ** 2 + ((yy - wy) / r(420)) ** 2)
    lm = 0.30 + 0.95 * np.exp(-d * 1.4)
    floor_glow = np.exp(-(((xx - wx) / r(160)) ** 2 + ((yy - r(470)) / r(70)) ** 2))   # its reflection on the floor
    base = base * lm[..., None] + floor_glow[..., None] * np.array([0.20, 0.17, 0.10]) * (yy > r(wall_bottom))[..., None]
    # a warm cast in the bright layer
    cone = np.clip(grade(base, (1.04, 1.0, 0.92)) * 1.05, 0, 1)
    vig = 1 - 0.30 * (((xx - W / 2) / (W * 0.62)) ** 2 + ((yy - H * 0.45) / (H * 0.75)) ** 2)
    cone *= np.clip(vig, 0.4, 1)[..., None]
    to_pil(cone).save(os.path.join(OUT, "s04_game_room_cone.png"))
    to_pil(s04_rod(cone)).save(os.path.join(OUT, "s04_game_room_rod.png"))

    # ---- the curtain on 《窗》: the user's closed curtain (IMG_2633), one panel
    cur = load("s04/IMG_2633.JPG", 2400)
    ch_, cw_ = cur.shape[:2]
    panel = cur[int(ch_ * 0.13):int(ch_ * 0.95), int(cw_ * 0.28):int(cw_ * 0.86)]
    panel = resize(panel, 400, 440)
    panel = grade(panel, (1.0, 0.93, 0.84))
    save_rgba(opaque(panel), "s04_game_curtain.png")

    # ---- 《双生》: the user's red apple, whole and bitten; the green one is the same apple re-coloured (placeholder)
    def apple(fname):
        a = load(fname, 1600)
        hsv = cv2.cvtColor(a, cv2.COLOR_RGB2HSV)
        red = (((hsv[..., 0] < 30) | (hsv[..., 0] > 330)) & (hsv[..., 1] > 0.38) & (hsv[..., 2] > 0.42)).astype(np.uint8)
        red = cv2.morphologyEx(red, cv2.MORPH_OPEN, np.ones((9, 9), np.uint8))
        n, lab, stats, _ = cv2.connectedComponentsWithStats(red)
        big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
        red = (lab == big).astype(np.uint8)
        cnts, _ = cv2.findContours(red, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        hull = np.zeros_like(red)
        cv2.drawContours(hull, [cv2.convexHull(np.vstack(cnts))], -1, 1, -1)
        flesh = (hull > 0) & (a[..., 0] - a[..., 2] > 0.10) & (hsv[..., 2] > 0.62) & (hsv[..., 1] < 0.6)
        ys_, _ = np.nonzero(red)
        top_band = np.zeros_like(red, bool)
        top_band[:int(ys_.min() + (ys_.max() - ys_.min()) * 0.22)] = True     # the stem is only at the top
        stem = (hull > 0) & top_band & (hsv[..., 2] < 0.45) & (hsv[..., 1] > 0.3)
        m = ((red > 0) | flesh | stem).astype(np.uint8)
        return cutout(a, m, 0.06)
    red_whole = apple("s04/IMG_2635.JPG")
    red_bit = apple("s04/IMG_2636.JPG")
    def greened(rgba):
        g = rgba.copy()
        hsv = cv2.cvtColor(g[..., :3], cv2.COLOR_RGB2HSV)
        skin = hsv[..., 1] > 0.38
        hsv[..., 0][skin] = 88.0 + (hsv[..., 0][skin] % 30) * 0.5     # red -> apple green (degrees)
        hsv[..., 1][skin] *= 0.85
        hsv[..., 2][skin] = np.clip(hsv[..., 2][skin] * 1.1, 0, 1)
        g[..., :3] = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB)
        return g
    size = (r(28), r(30))
    for name, img in (("apple_red", red_whole), ("apple_red_bitten", red_bit),
                      ("apple_green", greened(red_whole)), ("apple_green_bitten", greened(red_bit))):
        save_rgba(fit_rgba(img, *size), "s04_game_%s.png" % name)
    # the shadow box they sit in: deep, black, one hard light from the top
    bw, bh = r(56), r(52)
    box = np.zeros((bh, bw, 4), np.float32)
    by, bx = np.mgrid[0:bh, 0:bw].astype(np.float32)
    light = np.exp(-((bx - bw / 2) / (bw * 0.35)) ** 2) * np.exp(-(by / (bh * 0.9)))
    box[..., :3] = (0.05 + 0.35 * light)[..., None] * np.array([1.0, 0.96, 0.9])
    box[..., 3] = 1
    box[:r(3)] = (0.55, 0.52, 0.48, 1)
    box[:, :r(3)] = box[:, -r(3):] = (0.20, 0.19, 0.18, 1)
    box[-r(3):] = (0.20, 0.19, 0.18, 1)
    glare = (np.abs((bx - by * 0.6) - bw * 0.55) < r(2)).astype(np.float32) * 0.25   # glass front
    box[..., :3] += glare[..., None]
    save_rgba(box, "s04_game_twins_box.png")

    # ---- the restorer's bench: the user's tabletop with a jar, a bottle, a blade and a swab
    bench = load("s04/IMG_2637.JPG", 2400)
    bh_, bw_ = bench.shape[:2]
    top = bench[int(bh_ * 0.21):int(bh_ * 0.87), int(bw_ * 0.05):int(bw_ * 0.81)]
    top = resize(top, r(52) * 2, r(34) * 2)
    save_rgba(opaque(grade(top, (0.95, 0.93, 0.90))), "s04_game_bench.png")

    # ---- a visitor: the user's paper strip on a stack of coins, made grey-blue (torn card body, coin head)
    v = load("s04/IMG_2638.JPG", 2000)
    hsv = cv2.cvtColor(v, cv2.COLOR_RGB2HSV)
    strip = ((hsv[..., 0] > 60) & (hsv[..., 0] < 140) & (hsv[..., 1] > 0.25) & (hsv[..., 2] > 0.55)).astype(np.uint8)
    body = cutout(v, strip, 0.0)
    lum = cv2.cvtColor(body[..., :3], cv2.COLOR_RGB2GRAY)
    body[..., :3] = np.dstack([lum * 0.58, lum * 0.66, lum * 0.78])
    ys, xs = np.nonzero(strip)
    sx0, sx1, sy1 = xs.min(), xs.max(), ys.max()
    sw_ = sx1 - sx0
    coins = v[sy1 - int(sw_ * 0.05):sy1 + int(sw_ * 0.45), sx0 - int(sw_ * 0.10):sx1 + int(sw_ * 0.10)]
    ch2, cw2 = coins.shape[:2]
    cyy, cxx = np.mgrid[0:ch2, 0:cw2].astype(np.float32)
    calpha = np.clip(1.6 - np.sqrt(((cxx - cw2 / 2) / (cw2 * 0.48)) ** 2 + ((cyy - ch2 / 2) / (ch2 * 0.55)) ** 2) * 1.6, 0, 1)
    cg = cv2.cvtColor(coins, cv2.COLOR_RGB2GRAY)
    head = np.dstack([cg * 0.82, cg * 0.86, cg * 0.92, calpha]).astype(np.float32)
    vw, vh = r(24), r(112)
    out = np.zeros((vh, vw, 4), np.float32)
    hd = fit_rgba(head, vw, r(24))
    out[:r(24)] = hd
    bd = cv2.resize(body, (r(18), vh - r(22)), interpolation=cv2.INTER_AREA)
    ox = (vw - bd.shape[1]) // 2
    seg = out[r(22):, ox:ox + bd.shape[1]]
    a2 = bd[..., 3:4]
    seg[..., :3] = seg[..., :3] * (1 - a2) + bd[..., :3] * a2
    seg[..., 3:4] = np.maximum(seg[..., 3:4], a2)
    save_rgba(out, "s04_game_visitor.png")
    print("wrote s04_game_room_cone / room_rod / curtain / apples / twins_box / bench / visitor")


# ================================================================ v2 (2026-11-19): drawn, not pasted
# The user found S04's pasted photos (apples, curtain, bench) ugly. Small things in the room view are now
# drawn: clean silhouettes, one light direction, contact shadows; photos are only used as material
# (wood grain) or as references. Everything is drawn 4x and scaled down so the edges stay clean.
Q = 4   # supersampling


def _down(im, w, h):
    return im.resize((w, h), Image.LANCZOS)


def _rgba(im):
    return np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0


def _shade_mask(mask_img, base, light, dark, lx=-0.6, ly=-0.7, spec=None, rim=None):
    """fill a shape (L mask) with a soft 3D shading lit from (lx, ly): base colour, lit side, dark side"""
    m = np.asarray(mask_img).astype(np.float32) / 255.0
    h, w = m.shape
    dist = cv2.distanceTransform((m > 0.5).astype(np.uint8), cv2.DIST_L2, 5)
    dist = dist / (dist.max() + 1e-6)
    blur = cv2.GaussianBlur(m, (0, 0), max(2, w / 18))
    gx = cv2.Sobel(blur, cv2.CV_32F, 1, 0, ksize=5)
    gy = cv2.Sobel(blur, cv2.CV_32F, 0, 1, ksize=5)
    n = np.sqrt(gx ** 2 + gy ** 2) + 1e-6
    facing = np.clip(-(gx * lx + gy * ly) / n, -1, 1) * (1 - dist) + 0.25 * dist
    t = np.clip(0.5 + 0.5 * facing, 0, 1)[..., None]
    col = np.array(dark) * (1 - t) + np.array(base) * np.clip(t * 2, 0, 1) * (t < 0.5) \
        + (np.array(base) * (1 - (t - 0.5) * 2) + np.array(light) * (t - 0.5) * 2) * (t >= 0.5)
    out = np.zeros((h, w, 4), np.float32)
    out[..., :3] = col
    out[..., 3] = m
    if spec is not None:
        sx, sy, sr = spec
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        s = np.exp(-(((xx - sx) ** 2 + (yy - sy) ** 2) / (sr ** 2)))
        out[..., :3] = out[..., :3] * (1 - 0.85 * s[..., None]) + 0.85 * s[..., None]
    if rim is not None:
        edge = np.clip(1 - dist * 6, 0, 1) * (facing < -0.2)
        out[..., :3] = out[..., :3] + edge[..., None] * np.array(rim) * 0.5
    return out


def draw_apple(kind, bitten, w=28, h=30):
    """an apple, drawn: two-lobed body, soft shading from the window side, a stem and a leaf"""
    W4, H4 = w * S * Q, h * S * Q
    cx, cy = W4 * 0.5, H4 * 0.56
    rx, ry = W4 * 0.42, H4 * 0.38
    mask = Image.new("L", (W4, H4), 0)
    d = ImageDraw.Draw(mask)
    pts = []
    for a in np.linspace(0, 2 * np.pi, 160):
        top = np.sin(a) < 0
        k = 1 - 0.10 * np.exp(-((np.cos(a)) / 0.18) ** 2) * top          # the dip at the stem
        bulge = 1 + 0.04 * np.cos(2 * a)
        pts.append((cx + rx * np.cos(a) * bulge, cy + ry * np.sin(a) * k * (0.92 if not top else 1.0)))
    d.polygon(pts, fill=255)
    bite = None
    if bitten:
        bx, by, br = cx + rx * 0.95, cy + ry * 0.05, rx * 0.42
        d.ellipse([bx - br, by - br * 1.2, bx + br, by + br * 1.2], fill=0)
        bite = (bx, by, br)
    mask = mask.filter(ImageFilter.GaussianBlur(Q * 0.6))
    if kind == "red":
        base, light, dark = (0.70, 0.10, 0.08), (0.96, 0.42, 0.30), (0.30, 0.03, 0.04)
    else:
        base, light, dark = (0.46, 0.70, 0.24), (0.80, 0.92, 0.48), (0.16, 0.32, 0.10)
    m_ = np.asarray(mask).astype(np.float32) / 255.0
    yy_, xx_ = np.mgrid[0:H4, 0:W4].astype(np.float32)
    nx, ny = (xx_ - cx) / (rx * 1.05), (yy_ - cy) / (ry * 1.1)
    nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1))
    L = np.array([-0.55, -0.6, 0.58]); L = L / np.linalg.norm(L)
    lam = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    t = (0.18 + 0.82 * lam)[..., None]
    col = np.array(dark) * (1 - t) + np.array(base) * t
    col = col + np.clip(t - 0.75, 0, 1) * 2.0 * (np.array(light) - np.array(base))
    rimlight = np.clip(1 - nz * 2.2, 0, 1) * (nx > 0.2)                   # a cool bounce on the far side
    col = col + rimlight[..., None] * 0.18
    spec = np.exp(-(((xx_ - (cx - rx * 0.40)) / (rx * 0.10)) ** 2 + ((yy_ - (cy - ry * 0.38)) / (ry * 0.08)) ** 2))
    col = col * (1 - 0.7 * spec[..., None]) + 0.7 * spec[..., None]
    streak = (0.5 + 0.5 * np.sin(np.arctan2(nx, -ny) * 20)) * 0.05     # faint streaks from the stem
    col *= (1 - streak)[..., None]
    out = np.zeros((H4, W4, 4), np.float32)
    out[..., :3] = np.clip(col, 0, 1)
    out[..., 3] = m_
    hh, ww = out.shape[:2]
    # tiny lenticels
    g = np.random.default_rng(3 if kind == "red" else 5)
    for _ in range(18):
        x0, y0 = g.uniform(cx - rx * 0.8, cx + rx * 0.8), g.uniform(cy - ry * 0.7, cy + ry * 0.8)
        xi, yi = int(x0), int(y0)
        if out[yi, xi, 3] > 0.9:
            out[yi - 1:yi + 2, xi - 1:xi + 2, :3] = out[yi - 1:yi + 2, xi - 1:xi + 2, :3] * 0.6 + np.array(light) * 0.4
    if bite:
        bx, by, br = bite
        # the flesh inside the bite: cream, darker toward the core
        flesh = Image.new("L", (W4, H4), 0)
        ImageDraw.Draw(flesh).ellipse([bx - br * 1.18, by - br * 1.38, bx + br * 0.6, by + br * 1.38], fill=255)
        fm = (np.asarray(flesh).astype(np.float32) / 255) * (out[..., 3] > 0.5)
        yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
        tone = np.clip(1 - np.sqrt(((xx - bx) / br) ** 2 + ((yy - by) / (br * 1.2)) ** 2) * 0.5, 0, 1)
        cream = np.dstack([0.96 - 0.12 * tone, 0.90 - 0.14 * tone, 0.70 - 0.20 * tone])
        out[..., :3] = out[..., :3] * (1 - fm[..., None]) + cream * fm[..., None]
    # stem and leaf
    im = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im)
    top_y = cy - ry * 0.88
    d.line([(cx, top_y + Q * 4), (cx + Q * 3, top_y - Q * 8)], fill=(70, 45, 25, 255), width=int(Q * 2.2))
    leaf = [(cx + Q * 3, top_y - Q * 5), (cx + Q * 14, top_y - Q * 11), (cx + Q * 9, top_y - Q * 3)]
    d.polygon(leaf, fill=(70, 120, 40, 255) if kind == "red" else (90, 140, 50, 255))
    return _rgba(_down(im, w * S, h * S))


def draw_curtain_panel():
    """heavy velvet, cut like a stage curtain: deep folds, a sheen on each crest, a fringe of tassels"""
    w, h = 220 * Q // 2, 440 * Q // 2
    xx = np.arange(w, dtype=np.float32)[None, :]
    yy = np.arange(h, dtype=np.float32)[:, None]
    folds = 0.5 + 0.5 * np.cos(xx / w * 2 * np.pi * 7 + 0.6 * np.sin(yy / h * 3.0))
    folds = folds ** 1.3
    sheen = np.exp(-((folds - 0.92) / 0.06) ** 2) * 0.35
    base = np.array([0.38, 0.06, 0.09], np.float32)
    col = base * (0.35 + 0.75 * folds)[..., None] + sheen[..., None] * np.array([0.9, 0.55, 0.6])
    col *= (1 + 0.05 * noise(h, w, 1.0))[..., None]
    # gathered heading at the top, a little shadow under it
    col[:int(h * 0.05)] *= 0.7
    col[int(h * 0.05):int(h * 0.07)] *= 0.55
    out = np.dstack([np.clip(col, 0, 1), np.ones((h, w), np.float32)])
    im = Image.fromarray((out * 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im)
    for x in range(0, w, w // 18):                                 # tassels along the hem
        d.line([(x + w // 36, h * 0.93), (x + w // 36, h * 0.995)], fill=(196, 160, 96, 255), width=Q * 2)
        d.ellipse([x + w // 36 - Q * 3, h * 0.975, x + w // 36 + Q * 3, h * 0.998], fill=(176, 138, 78, 255))
    d.rectangle([0, h * 0.925, w, h * 0.94], fill=(150, 112, 60, 255))
    return _rgba(_down(im, 200, 440))


def draw_bench():
    """the restorer's bench, side-on at eye level: oak top (the user's grain), trestles, and her tools
    gathered in the middle within reach: a magnifier lamp, a jar of brushes, a palette knife, swabs"""
    w, h = 60, 54
    W4, H4 = w * S * Q, h * S * Q
    im = Image.new("RGBA", (W4, H4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = W4 / 60.0
    top = 20 * u
    # trestle legs
    for lx in (8, 46):
        d.polygon([(lx * u, top + 3 * u), ((lx + 6) * u, top + 3 * u), ((lx + 5) * u, H4), ((lx + 1) * u, H4)], fill=(78, 52, 32, 255))
    d.line([(10 * u, 44 * u), (50 * u, 44 * u)], fill=(66, 44, 28, 255), width=int(2 * u))
    # the top: oak grain from the user's photo, thick edge
    wood = load("s01/IMG_2536.JPG", 900)
    strip = resize(wood[:, :int(wood.shape[1] * 0.25)].transpose(1, 0, 2), W4, int(4 * u))
    strip = grade(strip, (0.85, 0.62, 0.42))
    im.paste(Image.fromarray((strip * 255).astype(np.uint8)), (0, int(top - 1 * u)))
    d.rectangle([0, top + 3 * u, W4, top + 4.2 * u], fill=(60, 40, 24, 255))
    # magnifier lamp: base, arm, ring of glass
    d.rectangle([14 * u, top - 1.5 * u, 20 * u, top], fill=(70, 74, 80, 255))
    d.line([(17 * u, top - 1.5 * u), (21 * u, 6 * u), (30 * u, 4 * u)], fill=(90, 94, 100, 255), width=int(1.2 * u))
    d.ellipse([27 * u, 1 * u, 35 * u, 9 * u], outline=(120, 124, 130, 255), width=int(1.2 * u))
    d.ellipse([28.2 * u, 2.2 * u, 33.8 * u, 7.8 * u], fill=(200, 225, 240, 110))
    # a jar of brushes
    d.rectangle([35 * u, top - 7 * u, 40 * u, top], fill=(150, 170, 175, 200))
    for k, (dx, hh, c) in enumerate(((36, 14, (150, 90, 50)), (37.5, 16, (120, 70, 40)), (39, 12, (170, 110, 60)))):
        d.line([(dx * u, top - 6 * u), ((dx + 0.6) * u, top - hh * u)], fill=(*c, 255), width=int(0.8 * u))
    # palette knife and a few swabs lying flat
    d.line([(22 * u, top - 0.4 * u), (31 * u, top - 0.6 * u)], fill=(170, 172, 176, 255), width=int(0.7 * u))
    d.line([(24 * u, top - 0.4 * u), (26 * u, top - 0.4 * u)], fill=(110, 70, 40, 255), width=int(1.1 * u))
    for k in range(3):
        y = top - 0.5 * u - k * 0.4 * u
        d.line([(42 * u, y), (47 * u, y)], fill=(235, 232, 225, 255), width=int(0.5 * u))
        d.ellipse([46.5 * u, y - 0.6 * u, 48 * u, y + 0.6 * u], fill=(245, 245, 240, 255))
    return _rgba(_down(im, w * S, h * S))


def draw_visitor(seed=1):
    """a visitor: a column torn from grey-blue card, a head that is a stack of coins seen side-on"""
    w, h = 24, 112
    W4, H4 = w * S * Q, h * S * Q
    g = np.random.default_rng(seed)
    u = W4 / 24.0
    # the body: torn edges (fibrous noise on both sides), a soft round top
    body = Image.new("L", (W4, H4), 0)
    left, right = [], []
    for y in np.linspace(26 * u, H4 - 1, 90):
        tear = g.normal(0, 0.35 * u)
        left.append((3.4 * u + tear, y))
        right.append((20.6 * u + g.normal(0, 0.35 * u), y))
    ImageDraw.Draw(body).polygon(left + right[::-1], fill=255)
    ImageDraw.Draw(body).ellipse([3.4 * u, 22 * u, 20.6 * u, 32 * u], fill=255)
    bm = np.asarray(body).astype(np.float32) / 255
    xx = np.arange(W4, dtype=np.float32)[None, :]
    cyl = 0.78 + 0.30 * np.cos((xx / W4 - 0.35) * np.pi)            # a card bent into a column, lit from the left
    card = np.dstack([0.47 * cyl, 0.54 * cyl, 0.63 * cyl]) * (1 + 0.04 * noise(H4, W4, 1.2))[..., None]
    out = np.zeros((H4, W4, 4), np.float32)
    out[..., :3] = card
    out[..., 3] = bm
    # pale paper fibres along the torn edge
    edge = cv2.morphologyEx((bm > 0.5).astype(np.uint8), cv2.MORPH_GRADIENT, np.ones((int(u), int(u)), np.uint8)).astype(np.float32)
    out[..., :3] = out[..., :3] * (1 - 0.6 * edge[..., None]) + 0.6 * edge[..., None] * np.array([0.82, 0.85, 0.88])
    im = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im)
    # the head: five coins, each a thin milled edge, a little out of line
    for k in range(5):
        y = (4 + k * 3.6) * u
        off = g.normal(0, 0.6) * u
        x0, x1 = 2.5 * u + off, 21.5 * u + off
        d.rounded_rectangle([x0, y, x1, y + 3.0 * u], radius=1.4 * u, fill=(150, 152, 150, 255))
        d.rectangle([x0 + 0.8 * u, y + 0.6 * u, x1 - 0.8 * u, y + 1.2 * u], fill=(205, 205, 198, 255))
        for mx in np.arange(x0 + u, x1 - u, 0.9 * u):
            d.line([(mx, y + 1.5 * u), (mx, y + 2.6 * u)], fill=(110, 112, 110, 255), width=max(1, int(0.25 * u)))
    return _rgba(_down(im, w * S, h * S))


def build_s04_v2():
    save_rgba(draw_apple("red", False), "s04_game_apple_red.png")
    save_rgba(draw_apple("red", True), "s04_game_apple_red_bitten.png")
    save_rgba(draw_apple("green", False), "s04_game_apple_green.png")
    save_rgba(draw_apple("green", True), "s04_game_apple_green_bitten.png")
    save_rgba(draw_curtain_panel(), "s04_game_curtain.png")
    save_rgba(draw_bench(), "s04_game_bench.png")
    save_rgba(draw_visitor(1), "s04_game_visitor.png")
    print("wrote s04 v2: drawn apples / velvet curtain / bench / visitor")


# ================================================================ S05–S08 传感器迭代展
S05_VP_ = (560.0, 80.0)
S05_FAR_SCALE_ = 0.5
S05_NEAR_Y_, S05_FAR_Y_ = 520.0, 300.0


def _s05_px(x, z):
    s = 1 + (S05_FAR_SCALE_ - 1) * z
    return S05_VP_[0] + (x - S05_VP_[0]) * s


def build_s05_game():
    """the sensor hall: a cold white box in one-point perspective, polished concrete with the cleaner's
    mop arcs and a pair of wet footprints; the far wall is a printed mural (halftone, inks off register)"""
    far_l, far_r = _s05_px(84, 1), _s05_px(1020, 1)
    far_top = S05_VP_[1] + (58 - S05_VP_[1]) * S05_FAR_SCALE_
    far_b = S05_FAR_Y_

    def ext(p, q, x):
        """the screen y where the line p->q reaches x"""
        return p[1] + (q[1] - p[1]) * (x - p[0]) / (q[0] - p[0])
    base = np.zeros((H, W, 3), np.float32)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    # regions (1x coordinates), extended past the old frame to fill the screen
    ceil_l = ext((84, 58), (far_l, far_top), 0)
    ceil_r = ext((1020, 58), (far_r, far_top), 1152)
    floor_l = ext((84, 520), (far_l, far_b), 0)
    floor_r = ext((1020, 520), (far_r, far_b), 1152)
    def poly(pts):
        m = np.zeros((H, W), np.uint8)
        cv2.fillPoly(m, [np.array([[r(x), r(y)] for x, y in pts], np.int32)], 1)
        return m.astype(bool)
    ceiling = poly([(0, 0), (1152, 0), (1152, ceil_r), (far_r, far_top), (far_l, far_top), (0, ceil_l)])
    lwall = poly([(0, ceil_l), (far_l, far_top), (far_l, far_b), (0, floor_l)])
    rwall = poly([(1152, ceil_r), (far_r, far_top), (far_r, far_b), (1152, floor_r)])
    floor = poly([(0, floor_l), (far_l, far_b), (far_r, far_b), (1152, floor_r), (1152, 648), (0, 648)])
    wall_col = np.array([0.80, 0.83, 0.86], np.float32)
    base[ceiling] = np.array([0.55, 0.58, 0.62])
    base[lwall] = wall_col * 0.86
    base[rwall] = wall_col * 0.78
    # walls darken toward the camera, brighten toward the lit far end
    depth = np.clip((yy - r(far_b)) / r(648 - far_b), 0, 1)
    side = np.clip(np.abs(xx - r(560)) / r(560), 0, 1)
    base[lwall | rwall] *= (1.08 - 0.40 * side[lwall | rwall])[..., None]
    # fluorescent strips on the ceiling, receding to the vanishing point
    for zf in (0.15, 0.35, 0.55, 0.75):
        s = 1 + (S05_FAR_SCALE_ - 1) * zf
        y = S05_VP_[1] + (58 - S05_VP_[1]) * s - 2
        x0, x1 = _s05_px(400, zf), _s05_px(720, zf)
        cv2.rectangle(base, (r(x0), r(y - 3 * s)), (r(x1), r(y)), (0.95, 0.97, 1.0), -1)
    # polished concrete: grey with a faint mottling, the far wall's colours smeared in the shine
    conc = 0.50 + 0.05 * noise(H, W, 8) + 0.03 * noise(H, W, 1.2)
    fl = np.dstack([conc * 0.92, conc * 0.95, conc * 1.0])
    fl *= (1.10 - 0.45 * depth)[..., None]
    refl = np.exp(-((xx - r(556)) / r(170)) ** 2) * np.exp(-np.clip(yy - r(far_b), 0, None) / r(90))
    fl += refl[..., None] * np.array([0.10, 0.12, 0.06])
    # the cleaner's mop: wide wet arcs, darker and glossier
    g = np.random.default_rng(55)
    mop = np.zeros((H, W), np.float32)
    for _ in range(7):
        cx, cy = r(g.uniform(150, 1000)), r(g.uniform(360, 620))
        ax = r(g.uniform(90, 200))
        cv2.ellipse(mop, (int(cx), int(cy)), (int(ax), int(ax * 0.22)), float(g.uniform(-10, 10)), 200, 340, 1.0, r(9))
    mop = cv2.GaussianBlur(mop, (0, 0), r(4))
    fl *= (1 - 0.18 * mop)[..., None]
    fl += (mop * np.clip(noise(H, W, 2) * 0.5 + 0.5, 0, 1) * 0.06)[..., None]
    base[floor] = fl[floor]
    # a pair of wet footprints near the cleaner's spot (S05_CLEANER_X 1000, z 0.61)
    zf = 0.61
    sf = 1 + (S05_FAR_SCALE_ - 1) * zf
    px, py = _s05_px(1000, zf), S05_NEAR_Y_ + (S05_FAR_Y_ - S05_NEAR_Y_) * zf
    for k in range(2):
        qx, qy = px + (-8 + k * 14) * sf, py + (-2 + k * 3) * sf
        for dx, dy, rx_, ry_ in ((0, 0, 4.5, 6.5), (0, -9, 3.2, 3.6)):
            cv2.ellipse(base, (r(qx + dx * sf), r(qy + dy * sf)), (max(1, r(rx_ * sf)), max(1, r(ry_ * sf * 0.45))), 0, 0, 360,
                        tuple(float(c) for c in (base[r(qy), r(qx)] * 0.78)), -1)
    # skirting along the bottom of both side walls
    for (p, q) in (((0, floor_l), (far_l, far_b)), ((1152, floor_r), (far_r, far_b))):
        cv2.line(base, (r(p[0]), r(p[1])), (r(q[0]), r(q[1])), (0.62, 0.64, 0.66), r(3))
    base += 0.02 * noise(H, W, 0.6)[..., None]
    vig = 1 - 0.30 * (((xx - W / 2) / (W * 0.62)) ** 2 + ((yy - H * 0.5) / (H * 0.75)) ** 2)
    base *= np.clip(vig, 0.45, 1)[..., None]
    to_pil(np.clip(base, 0, 1)).save(os.path.join(OUT, "s05_game_room.png"))

    # ---- the mural: an enlarged print of the eye-test picture; halftone dots, inks off register
    mw, mh = far_r - far_l, far_b - far_top
    k4 = 3
    MW, MH = int(mw * S * k4), int(mh * S * k4)
    def P(x, y):
        return ((x - far_l) * S * k4, (y - far_top) * S * k4)
    pic = Image.new("RGB", (MW, MH), (143, 195, 234))
    d = ImageDraw.Draw(pic)
    horizon, cxm = 203.0, 556.0
    d.rectangle([P(far_l, horizon), P(far_r, far_b)], fill=(106, 168, 79))
    sx, sy = P(far_l + mw * 0.12, far_top + 24)
    d.ellipse([sx - 12 * S * k4, sy - 12 * S * k4, sx + 12 * S * k4, sy + 12 * S * k4], fill=(243, 227, 160))
    d.polygon([P(cxm - 70, far_b), P(cxm + 70, far_b), P(cxm + 6, horizon), P(cxm - 6, horizon)], fill=(201, 185, 141))
    hw, hh, bse = 46.0, 54.0, horizon + 4.0
    d.rectangle([P(cxm - hw, bse - hh), P(cxm + hw, bse)], fill=(194, 64, 47))
    d.polygon([P(cxm - hw - 8, bse - hh), P(cxm + hw + 8, bse - hh), P(cxm, bse - hh - 30)], fill=(122, 42, 34))
    a = np.asarray(pic).astype(np.float32) / 255
    # CMYK-ish halftone: one screen per ink at its own angle, the cyan plate a little off
    c, m_, y_ = 1 - a[..., 0], 1 - a[..., 1], 1 - a[..., 2]
    kk = np.minimum(np.minimum(c, m_), y_)
    yy2, xx2 = np.mgrid[0:MH, 0:MW].astype(np.float32)
    cell = 4.0 * k4
    def screen(ink, ang, dx=0.0, dy=0.0):
        ca, sa = np.cos(np.radians(ang)), np.sin(np.radians(ang))
        u = ((xx2 + dx) * ca + (yy2 + dy) * sa) / cell
        v = (-(xx2 + dx) * sa + (yy2 + dy) * ca) / cell
        dd = np.sqrt((u - np.round(u)) ** 2 + (v - np.round(v)) ** 2)
        return (dd < np.sqrt(np.clip(ink, 0, 1)) * 0.62).astype(np.float32)
    cs = screen(np.roll(c - kk, (int(1.5 * k4), int(2 * k4)), (0, 1)), 15)
    ms = screen(m_ - kk, 75)
    ys = screen(y_ - kk, 0)
    ks = screen(kk, 45)
    paper = np.array([0.95, 0.94, 0.90])
    img = np.ones((MH, MW, 3), np.float32) * paper
    img *= (1 - cs[..., None] * np.array([0.92, 0.0, 0.0]))
    img *= (1 - ms[..., None] * np.array([0.0, 0.88, 0.0]))
    img *= (1 - ys[..., None] * np.array([0.0, 0.0, 0.92]))
    img *= (1 - ks[..., None] * 0.9)
    img = cv2.GaussianBlur(img, (0, 0), k4 * 0.6)
    # from across the room it still reads as the picture: blend the print over its own blur
    far = cv2.GaussianBlur(a, (0, 0), cell * 0.6)
    img = 0.35 * img + 0.65 * (far * 0.92 + 0.04)
    img = resize(np.clip(img, 0, 1), int(mw * S), int(mh * S))
    save_rgba(opaque(img), "s05_game_mural.png")

    # ---- the cleaner's bucket with a mop standing in it (after the user's reference: a ribbed white pail)
    w, h = 40, 80
    W4, H4 = w * S * Q, h * S * Q
    u = W4 / 40.0
    im = Image.new("RGBA", (W4, H4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.line([(26 * u, 58 * u), (31 * u, 2 * u)], fill=(170, 120, 70, 255), width=int(1.6 * u))     # mop handle
    pail = Image.new("L", (W4, H4), 0)
    ImageDraw.Draw(pail).polygon([(9 * u, 52 * u), (31 * u, 52 * u), (29 * u, 79 * u), (11 * u, 79 * u)], fill=255)
    pm = _shade_mask(pail, (0.88, 0.88, 0.85), (0.98, 0.98, 0.96), (0.55, 0.56, 0.56), lx=-0.8, ly=-0.2)
    pim = Image.fromarray((np.clip(pm, 0, 1) * 255).astype(np.uint8), "RGBA")
    im.alpha_composite(pim)
    d = ImageDraw.Draw(im)
    for rx_ in np.arange(12, 30, 2.2):                                                         # ribs
        d.line([(rx_ * u, 54 * u), ((rx_ - 0.3) * u, 78 * u)], fill=(200, 200, 196, 255), width=max(1, int(0.5 * u)))
    d.ellipse([9 * u, 50 * u, 31 * u, 55 * u], fill=(120, 132, 140, 255), outline=(210, 210, 206, 255), width=int(0.8 * u))  # grey water
    d.arc([7 * u, 38 * u, 33 * u, 64 * u], 200, 340, fill=(150, 152, 150, 255), width=int(0.8 * u))                       # handle
    d.line([(17 * u, 79 * u), (19 * u, 70 * u), (18 * u, 64 * u)], fill=(150, 150, 146, 255), width=max(1, int(0.5 * u)))  # the crack
    for k in range(9):                                                                            # mop strands over the rim
        x0 = (22 + k * 0.9) * u
        d.line([(x0, 51 * u), (x0 + (k - 4) * 0.5 * u, 58 * u)], fill=(214, 206, 188, 255), width=int(0.9 * u))
    save_rgba(_rgba(_down(im, w * S, h * S)), "s05_game_bucket.png")
    # kicked over: the pail on its side
    side = im.crop((int(7 * u), int(49 * u), int(33 * u), int(80 * u))).rotate(-95, expand=True, resample=Image.BICUBIC)
    side = side.resize((max(1, int(side.width / Q)), max(1, int(side.height / Q))), Image.LANCZOS)
    save_rgba(_rgba(side), "s05_game_bucket_over.png")

    # ---- a plinth: white, matte, a soft shadow at its foot
    w, h = 52, 52
    W4, H4 = w * S * Q, h * S * Q
    u = W4 / 52.0
    im = Image.new("RGBA", (W4, H4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([4 * u, 6 * u, 48 * u, 52 * u], fill=(206, 210, 212, 255))
    d.rectangle([4 * u, 6 * u, 18 * u, 52 * u], fill=(226, 229, 230, 255))                     # lit face (left)
    d.rectangle([0, 0, 52 * u, 6 * u], fill=(236, 238, 238, 255))
    d.rectangle([0, 5 * u, 52 * u, 6.4 * u], fill=(170, 174, 178, 255))
    save_rgba(_rgba(_down(im, w * S, h * S)), "s05_game_plinth.png")

    # ---- the hyper-real insert for S05: a wet sponge pressed to glass (drawn after the user's reference)
    hw_, hh_ = 680, 400
    Hs, Ws = hh_ * 2, hw_ * 2
    yy3, xx3 = np.mgrid[0:Hs, 0:Ws].astype(np.float32)
    sp = np.ones((Hs, Ws, 3), np.float32) * np.array([0.07, 0.08, 0.09])
    # the sponge: a rounded block, squashed where it presses on the glass (flatter, darker, wetter)
    ex = np.abs((xx3 - Ws * 0.5) / (Ws * 0.36)) ** 4 + np.abs((yy3 - Hs * 0.48) / (Hs * 0.36)) ** 4
    shape = np.clip((1.0 - ex) * 6, 0, 1)
    tone = 0.85 + 0.15 * np.clip(nnoise(Hs, Ws, 40), -1, 1)
    sponge = np.dstack([0.90 * tone, 0.74 * tone, 0.44 * tone]).astype(np.float32)
    gg = np.random.default_rng(77)
    for _ in range(2600):                          # open cells: round holes, lit lip on the lower right
        x0, y0 = gg.uniform(0, Ws), gg.uniform(0, Hs)
        rr = float(np.clip(gg.lognormal(1.6, 0.55), 2, 26))
        ax, ay = int(rr * gg.uniform(0.8, 1.3)), int(rr * gg.uniform(0.7, 1.1))
        ang = float(gg.uniform(0, 180))
        cv2.ellipse(sponge, (int(x0 + rr * 0.25), int(y0 + rr * 0.25)), (ax, ay), ang, 0, 360, (0.98, 0.86, 0.58), -1)
        cv2.ellipse(sponge, (int(x0), int(y0)), (ax, ay), ang, 0, 360, (0.30, 0.22, 0.12), -1)
        cv2.ellipse(sponge, (int(x0 - rr * 0.2), int(y0 - rr * 0.2)), (max(1, int(ax * 0.6)), max(1, int(ay * 0.6))), ang, 0, 360, (0.12, 0.09, 0.05), -1)
    sponge = cv2.GaussianBlur(sponge, (0, 0), 1.0)
    press = np.exp(-(((xx3 - Ws * 0.5) / (Ws * 0.22)) ** 2 + ((yy3 - Hs * 0.5) / (Hs * 0.24)) ** 2))
    sponge *= (1 - 0.35 * press)[..., None]                           # soaked grey water where it presses
    sponge += press[..., None] * np.array([0.03, 0.04, 0.05])
    sp = sp * (1 - shape[..., None]) + sponge * shape[..., None]
    # grey water squeezed out, running down the glass in two trails, catching the light
    for x0, w0 in ((Ws * 0.62, 14), (Ws * 0.44, 10)):
        run = np.exp(-((xx3 - x0 - 12 * np.sin(yy3 / 70)) / w0) ** 2) * (yy3 > Hs * 0.78)
        sp = sp * (1 - 0.6 * run[..., None]) + run[..., None] * np.array([0.42, 0.45, 0.47])
    beads = (nnoise(Hs, Ws, 1.2) > 3.0).astype(np.float32) * shape
    sp += cv2.GaussianBlur(beads, (0, 0), 1.2)[..., None] * 0.8
    save_rgba(opaque(np.clip(sp, 0, 1)), "hyper_sponge.png")
    print("wrote s05_game_room / mural / bucket / bucket_over / plinth, hyper_sponge")


if __name__ == "__main__":
    main()
    build_game()
    build_s02_game()
    build_map_print()
    build_s04_game()
    build_s04_v2()      # drawn versions replace the pasted apples / curtain / bench / visitor
    build_s05_game()
