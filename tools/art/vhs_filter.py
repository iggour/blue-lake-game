"""Old-VHS look for the hyper-real insert frames.

usage: python3 vhs.py IN OUT [seed]
Steps: low-res luma, smeared + offset chroma, lifted blacks and faded colour,
scanlines, tape noise, a few horizontal dropout streaks, a tracking-error band
near the bottom, soft vignette.  No on-screen text.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
rng = np.random.default_rng(int(sys.argv[3]) if len(sys.argv) > 3 else 7)

im = Image.open(src).convert("RGB")
W, H = 1408, 792
im = im.resize((W, H), Image.LANCZOS)

# 1) VHS resolution: ~330 lines of luma detail horizontally -> downscale width, keep height
ycc = im.convert("YCbCr")
y, cb, cr = ycc.split()
y = y.resize((W // 3, H), Image.BILINEAR).resize((W, H), Image.BILINEAR)
y = y.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))  # VCR edge enhancement halo
# chroma is far blurrier and lags to the right
cb = cb.resize((W // 14, H // 2), Image.BILINEAR).resize((W, H), Image.BILINEAR)
cr = cr.resize((W // 14, H // 2), Image.BILINEAR).resize((W, H), Image.BILINEAR)
shift = 6
cb = Image.fromarray(np.roll(np.asarray(cb), shift, axis=1))
cr = Image.fromarray(np.roll(np.asarray(cr), shift + 2, axis=1))

Y = np.asarray(y).astype(np.float32)
CB = np.asarray(cb).astype(np.float32)
CR = np.asarray(cr).astype(np.float32)

# 2) faded tape: lift blacks, soften whites, drop saturation a little
Y = 16 + Y * (220 / 255)
CB = 128 + (CB - 128) * 0.8
CR = 128 + (CR - 128) * 0.85 + 2.0  # slight warm/magenta drift

# 3) tape noise: per-pixel luma grain, stronger in the dark; plus line-to-line jitter in brightness
grain = rng.normal(0, 1, (H, W)).astype(np.float32)
grain = np.asarray(Image.fromarray(((grain * 40) + 128).clip(0, 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(0.6))).astype(np.float32) - 128
Y += grain * (0.35 + 0.65 * (1 - Y / 255)) * 0.55
Y += rng.normal(0, 1.6, (H, 1)).astype(np.float32)

# 4) dropouts: a few short bright horizontal streaks
for _ in range(rng.integers(5, 10)):
    r = rng.integers(0, H)
    x0 = rng.integers(0, W - 40)
    L = rng.integers(20, 180)
    Y[r, x0:x0 + L] = np.minimum(255, Y[r, x0:x0 + L] + rng.uniform(60, 140))

rgb = Image.merge("YCbCr", [Image.fromarray(a.clip(0, 255).astype(np.uint8)) for a in (Y, CB, CR)]).convert("RGB")
A = np.asarray(rgb).astype(np.float32)

# 5) gentle horizontal wobble over the whole frame, tracking band near the bottom
out = np.empty_like(A)
band_top = int(H * 0.90)
for r in range(H):
    off = int(round(1.2 * np.sin(r / 23.0) + rng.normal(0, 0.4)))
    if r >= band_top:
        k = (r - band_top) / (H - band_top)
        off += int(round(6 + 26 * k + rng.normal(0, 4)))
    out[r] = np.roll(A[r], off, axis=0)
band = out[band_top:]
noise = rng.uniform(0, 255, band.shape[:2])[..., None]
mix = np.linspace(0.05, 0.35, band.shape[0])[:, None, None]
out[band_top:] = band * (1 - mix) + noise * mix * 0.8

# 6) scanlines (every other line a touch darker) + soft vignette
out[1::2] *= 0.90
yy, xx = np.mgrid[0:H, 0:W]
d = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2)
out *= (1 - 0.22 * np.clip(d - 0.55, 0, 1))[..., None]

Image.fromarray(out.clip(0, 255).astype(np.uint8)).save(dst, quality=92)
print("wrote", dst)
