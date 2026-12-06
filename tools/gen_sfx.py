#!/usr/bin/env python3
"""Procedural placeholder sound effects for Blue Lake (蓝湖), chapter 1.

Every file is synthesised from noise and sine waves — no recordings, no third-party audio —
so they can be replaced one by one with real recordings later (see docs/asset_sources.md).
Run from the project root:  python3 tools/gen_sfx.py   → writes assets/sfx/*.wav and prints a manifest.
"""
import math
import re
import os
import struct
import sys
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sfx")
rng = np.random.default_rng(20261116)
MANIFEST = {}


# ---------------------------------------------------------------- building blocks
def t(dur, sr=SR):
    return np.arange(int(dur * sr)) / sr


def env(n, a=0.002, d=0.1, s=0.0, r=0.05, sr=SR, hold=0.0):
    """attack / decay-to-sustain / hold / release, in seconds; returns n samples."""
    out = np.zeros(n)
    ia, idec, ih, ir = (int(x * sr) for x in (a, d, hold, r))
    i = 0
    if ia:
        out[:ia] = np.linspace(0, 1, ia)
        i = ia
    if idec:
        seg = np.linspace(1, s, idec)
        out[i:i + idec] = seg[:max(0, n - i)]
        i += idec
    if ih:
        out[i:i + ih] = s
        i += ih
    if ir and i < n:
        seg = np.linspace(s, 0, ir)
        out[i:i + ir] = seg[:max(0, n - i)]
        i += ir
    return out[:n]


def noise(dur, sr=SR):
    return rng.standard_normal(int(dur * sr))


def bandpass(x, lo, hi, sr=SR):
    """crude but good enough: FFT mask with soft edges."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / sr)
    m = np.zeros_like(f)
    m[(f >= lo) & (f <= hi)] = 1.0
    # soften the edges over a third of an octave
    for edge, sign in ((lo, 1), (hi, -1)):
        w = edge * 0.26
        if w <= 0:
            continue
        sel = (f > edge - w) & (f < edge + w)
        ramp = (f[sel] - (edge - w)) / (2 * w)
        m[sel] = np.maximum(m[sel], ramp if sign > 0 else 1 - ramp)
    return np.fft.irfft(np.fft.rfft(x) * m, n)


def lowpass(x, hi, sr=SR):
    return bandpass(x, 0, hi, sr)


def sine(freq, dur, sr=SR, phase=0.0):
    return np.sin(2 * math.pi * freq * t(dur, sr) + phase)


def sweep(f0, f1, dur, sr=SR):
    tt = t(dur, sr)
    f = f0 * (f1 / f0) ** (tt / dur)
    ph = 2 * math.pi * np.cumsum(f) / sr
    return np.sin(ph)


def ring(freq, dur, decay, harmonics=((1, 1.0),), sr=SR, inharm=0.0):
    tt = t(dur, sr)
    out = np.zeros_like(tt)
    for k, a in harmonics:
        fk = freq * (k + inharm * k * k)
        out += a * np.sin(2 * math.pi * fk * tt) * np.exp(-tt * decay * (0.6 + 0.5 * k))
    return out


def click(dur=0.004, sr=SR):
    n = int(dur * sr)
    return rng.standard_normal(n) * np.linspace(1, 0, n)


def fit(x, n):
    """trim or zero-pad x to n samples"""
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def delay(x, secs, gain, sr=SR):
    d = int(secs * sr)
    out = np.zeros(len(x) + d)
    out[:len(x)] += x
    out[d:] += x * gain
    return out


def reverb(x, taps=((0.011, 0.5), (0.023, 0.35), (0.041, 0.25), (0.067, 0.18), (0.097, 0.12)), tail=0.0, sr=SR):
    out = x.copy()
    for secs, g in taps:
        out = mix(out, np.concatenate([np.zeros(int(secs * sr)), x * g]))
    if tail > 0:
        n = len(out)
        tl = int(tail * sr)
        imp = rng.standard_normal(tl) * np.exp(-np.arange(tl) / (tl / 4))
        imp = lowpass(imp, 2500)
        out = np.convolve(out, imp / (np.abs(imp).sum() * 0.35 + 1e-9))
    return out


def norm(x, peak=0.8):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def fade_edges(x, ms=3.0, sr=SR):
    n = int(ms / 1000 * sr)
    if n <= 0 or n * 2 >= len(x):
        return x
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def write(name, x, peak=0.8, sr=SR, loop=False):
    os.makedirs(OUT, exist_ok=True)
    x = norm(fade_edges(x, 2.0 if not loop else 0.0, sr), peak)
    data = np.clip(x, -1, 1)
    pcm = (data * 32767).astype("<i2")
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    base = re.sub(r"_\d+$", "", name)
    MANIFEST.setdefault(base, {"count": 0, "loop": loop})
    MANIFEST[base]["count"] += 1


def variants(base, n, fn, **kw):
    for i in range(1, n + 1):
        write(f"{base}_{i}", fn(i), **kw)


# ---------------------------------------------------------------- materials
def wood_tap(i, size=1.0):
    """a frame's wood: short, a little hollow"""
    f = 420 * size * (1 + 0.05 * (i - 2))
    body = ring(f, 0.12, 34, ((1, 1.0), (2.3, 0.35), (3.7, 0.15)), inharm=0.02)
    return mix(click(0.003) * 0.6, body, bandpass(noise(0.05), 800, 3000) * env(int(0.05 * SR), 0.001, 0.04) * 0.3)


def paper_rustle(i, dur=0.16):
    n = int(dur * SR)
    x = bandpass(noise(dur), 1800, 9000) * env(n, 0.004, dur * 0.4, 0.3, dur * 0.5)
    # a few crinkles
    for _ in range(3 + i):
        p = rng.integers(0, n - 200)
        x[p:p + 200] += click(200 / SR)[:200] * 0.5
    return x


def glass_tick(i):
    f = 2600 * (1 + 0.04 * (i - 2))
    return mix(click(0.002) * 0.8, ring(f, 0.09, 60, ((1, 1.0), (2.7, 0.4), (4.1, 0.2)), inharm=0.03))


def cloth_brush(i, dur=0.2):
    n = int(dur * SR)
    return bandpass(noise(dur), 300, 2200) * env(n, 0.02, dur * 0.5, 0.4, dur * 0.4) * (0.8 + 0.1 * i)


def stone_knock(i):
    f = 190 * (1 + 0.06 * (i - 2))
    return mix(click(0.004), ring(f, 0.25, 18, ((1, 1.0), (1.9, 0.3), (3.2, 0.12)), inharm=0.04),
               lowpass(noise(0.03), 900) * env(int(0.03 * SR), 0.001, 0.025) * 0.4)


def water_plip(i):
    f0 = 900 * (1 + 0.1 * (i - 2))
    return mix(sweep(f0, f0 * 2.4, 0.08) * env(int(0.08 * SR), 0.002, 0.06, 0.0, 0.02),
               lowpass(noise(0.12), 1500) * env(int(0.12 * SR), 0.003, 0.1) * 0.25)


def chalk_dot(i, dur=0.07):
    n = int(dur * SR)
    return bandpass(noise(dur), 2500, 7500) * env(n, 0.002, dur * 0.8) * (0.9 + 0.05 * i)


def chalk_drag(i, lo, hi, dur=0.18):
    n = int(dur * SR)
    g = bandpass(noise(dur), lo, hi) * env(n, 0.01, dur * 0.3, 0.6, dur * 0.4)
    # grain: amplitude flutter
    g *= 0.6 + 0.4 * np.abs(lowpass(noise(dur), 60))[:n] / 0.3
    return g


# ---------------------------------------------------------------- 5.1 basic actions
def gen_closeups():
    for mat, fn in (("frame", wood_tap), ("paper", paper_rustle), ("glass", glass_tick), ("cloth", cloth_brush), ("stone", stone_knock)):
        variants(f"closeup_open_{mat}", 3, lambda i, fn=fn: fn(i))
        variants(f"closeup_close_{mat}", 2, lambda i, fn=fn: fn(i)[::-1] * 0.7 if fn is paper_rustle else fn(i + 1) * 0.6)
    # LAN's own close-ups (the blue line): a chalk line being drawn once round
    variants("closeup_open_chalk", 2, lambda i: chalk_drag(i, 2200, 7000, 0.26))
    variants("closeup_close_chalk", 2, lambda i: chalk_dot(i, 0.05))


def gen_touch():
    variants("touch_paper", 3, lambda i: paper_rustle(i, 0.07) * 0.6)
    variants("touch_frame", 3, lambda i: wood_tap(i, 1.3) * 0.7)
    variants("touch_glass", 3, lambda i: glass_tick(i) * 0.6)
    variants("touch_cloth", 3, lambda i: cloth_brush(i, 0.09))
    variants("touch_stone", 3, lambda i: stone_knock(i) * 0.6)
    variants("touch_water", 3, water_plip)


def gen_dialogue():
    variants("page_paper", 3, lambda i: paper_rustle(i, 0.05) * 0.5)
    variants("page_chalk", 3, lambda i: chalk_dot(i, 0.04))


def footstep(kind, i):
    if kind == "carpet":
        n = int(0.11 * SR)
        x = lowpass(noise(0.11), 420) * env(n, 0.004, 0.06, 0.2, 0.04)
        return x + lowpass(noise(0.11), 180) * env(n, 0.001, 0.03) * 0.8
    if kind == "wood":
        f = 150 * (1 + 0.08 * ((i % 3) - 1))
        return mix(click(0.003) * 0.5, ring(f, 0.14, 26, ((1, 1.0), (2.1, 0.4), (3.3, 0.18)), inharm=0.03),
                   bandpass(noise(0.05), 600, 2500) * env(int(0.05 * SR), 0.001, 0.045) * 0.3)
    if kind == "concrete":
        body = mix(click(0.004), bandpass(noise(0.06), 900, 5000) * env(int(0.06 * SR), 0.001, 0.05) * 0.8,
                   ring(1100 * (1 + 0.05 * (i - 2)), 0.05, 70, ((1, 0.4),)))
        return reverb(body, tail=0.35) * 1.0
    if kind == "belt":
        n = int(0.16 * SR)
        sticky = bandpass(noise(0.16), 1500, 6000) * env(n, 0.02, 0.05, 0.5, 0.09)
        sticky *= 0.5 + 0.5 * (np.sin(2 * math.pi * 55 * t(0.16)) > 0)   # the rubber peeling off in little tears
        return mix(lowpass(noise(0.1), 300) * env(int(0.1 * SR), 0.002, 0.08) * 0.8, sticky * 0.5)
    raise ValueError(kind)


def gen_footsteps():
    for kind in ("carpet", "wood", "concrete", "belt"):
        variants(f"step_{kind}", 4, lambda i, k=kind: footstep(k, i))


def gen_belt():
    sr = 22050
    dur = 4.0
    tt = t(dur, sr)
    motor = (np.sin(2 * math.pi * 48 * tt) + 0.5 * np.sin(2 * math.pi * 96 * tt) + 0.25 * np.sin(2 * math.pi * 144.5 * tt))
    motor *= 1 + 0.08 * np.sin(2 * math.pi * 0.7 * tt)
    hiss = lowpass(noise(dur, sr), 700, sr) * 0.25
    x = motor * 0.5 + hiss
    # seams over the rollers: a 嗒 every 0.8 s
    for k in range(5):
        p = int((k * 0.8 + 0.3) * sr)
        tap = mix(click(0.003, sr), ring(260, 0.08, 40, ((1, 1.0), (2.2, 0.3)), sr=sr)) * 0.5
        x[p:p + len(tap)] += tap[:max(0, len(x) - p)]
    write("belt_loop", x, 0.6, sr=sr, loop=True)
    # the belt stopping: a long sigh of air out and the motor winding down
    n = int(1.6 * SR)
    wind = sweep(96, 20, 1.6) * env(n, 0.01, 1.2, 0.0, 0.3) * 0.5
    sigh = bandpass(noise(1.6), 400, 2500) * env(n, 0.03, 0.9, 0.1, 0.6) * 0.8
    write("belt_stop", mix(wind, sigh, click(0.01) * 0.6), 0.7)


def gen_take_put():
    # chalk into a pocket: a chalk tick and a little cloth
    write("take_chalk", mix(chalk_dot(1, 0.05), np.concatenate([np.zeros(int(0.04 * SR)), cloth_brush(1, 0.14) * 0.7])))
    # a brass key lifting off paper: paper then a thin metal ring
    key_ring = ring(3100, 0.3, 14, ((1, 1.0), (1.5, 0.5), (2.9, 0.3)), inharm=0.02)
    write("take_key", mix(paper_rustle(2, 0.1) * 0.5, np.concatenate([np.zeros(int(0.08 * SR)), key_ring * 0.6])))
    # the key turning in the lock: a tooth-by-tooth ratchet and a bolt
    for i in (1, 2):
        x = np.zeros(int(0.45 * SR))
        for k in range(6):
            p = int((0.03 + k * 0.055) * SR)
            tk = mix(click(0.002), ring(1800 + 120 * k + 200 * i, 0.03, 90, ((1, 1.0),))) * 0.5
            x[p:p + len(tk)] += tk
        bolt = mix(click(0.005), ring(420 + 60 * i, 0.2, 22, ((1, 1.0), (2.4, 0.4)), inharm=0.03)) * 0.9
        p = int(0.36 * SR)
        x[p:p + len(bolt)] += bolt[:len(x) - p]
        write(f"key_turn_{i}", x)
    # a glove coming off: cloth dragged, and the damp fingers letting go
    glove = mix(cloth_brush(2, 0.32), np.concatenate([np.zeros(int(0.22 * SR)), bandpass(noise(0.08), 2000, 7000) * env(int(0.08 * SR), 0.002, 0.07) * 0.5]))
    write("glove_off", glove)
    # a frame going back on the wall: wood against plaster, a small knock, settle
    write("frame_install", mix(wood_tap(2) * 0.8, np.concatenate([np.zeros(int(0.12 * SR)), stone_knock(2) * 0.4]),
                               np.concatenate([np.zeros(int(0.2 * SR)), wood_tap(3, 0.8) * 0.5])))
    # a thermal-paper label peeling off
    n = int(0.4 * SR)
    peel = bandpass(noise(0.4), 1200, 7000) * env(n, 0.03, 0.15, 0.5, 0.2)
    peel *= 0.5 + 0.5 * np.abs(np.sin(2 * math.pi * 23 * t(0.4)))
    write("label_peel", peel)
    # a small metal handle found under the UV lamp: a short dull clink
    write("handle_found", mix(click(0.003), ring(900, 0.18, 30, ((1, 1.0), (2.6, 0.35), (4.3, 0.15)), inharm=0.04)))
    # an arm settling onto Venus's shoulder: stone on stone, then a scrape as it seats
    write("arm_install", mix(stone_knock(2), np.concatenate([np.zeros(int(0.1 * SR)), bandpass(noise(0.25), 300, 1800) * env(int(0.25 * SR), 0.01, 0.2) * 0.4])))
    # the mirror appearing between her palms: a glassy swell
    n = int(1.2 * SR)
    write("mirror_rise", mix(sweep(600, 1900, 1.2) * env(n, 0.3, 0.6, 0.3, 0.3) * 0.4, ring(2400, 1.2, 4, ((1, 0.5), (1.5, 0.3))) * env(n, 0.5, 0.4, 0.5, 0.3)))
    # a brass key etc.: generic "put down" on wood
    write("put_wood", wood_tap(2, 0.8))


def gen_lamp():
    # a bulb screwing into its socket: 3 turns of thread, glass and brass
    x = np.zeros(int(0.9 * SR))
    for k in range(3):
        p = int(k * 0.27 * SR)
        turn = bandpass(noise(0.2), 1500, 6000) * env(int(0.2 * SR), 0.01, 0.1, 0.4, 0.09)
        turn *= 0.5 + 0.5 * np.abs(np.sin(2 * math.pi * 31 * t(0.2)))
        x[p:p + len(turn)] += turn * 0.6
        g = glass_tick(k + 1) * 0.3
        x[p:p + len(g)] += g
    write("bulb_screw", x)
    # the filament coming on: a tiny 叮 and the hum starting
    n = int(0.6 * SR)
    ding = ring(3800, 0.5, 9, ((1, 1.0), (2.1, 0.3)))
    hum = (np.sin(2 * math.pi * 100 * t(0.6)) + 0.4 * np.sin(2 * math.pi * 200 * t(0.6))) * env(n, 0.15, 0.1, 0.5, 0.3) * 0.25
    write("bulb_on", mix(click(0.002) * 0.4, ding * 0.7, hum))
    # the picture lamp notched to each of its four angles: pitch rises with the angle
    for i in range(1, 5):
        f = 520 * (1.19 ** (i - 1))
        write(f"lamp_angle_{i}", mix(click(0.003), ring(f, 0.12, 35, ((1, 1.0), (2.5, 0.3), (4.1, 0.12)), inharm=0.02),
                                      bandpass(noise(0.04), 1000, 4000) * env(int(0.04 * SR), 0.001, 0.035) * 0.3))
    # a floor-lamp switch
    write("lamp_switch", mix(click(0.004), ring(1500, 0.05, 80, ((1, 0.8), (2.2, 0.3))), np.concatenate([np.zeros(int(0.06 * SR)), click(0.003) * 0.6])))
    # Venus's eye lighting: two beams crossing — a soft bright chord, no melody
    n = int(1.6 * SR)
    chord = sum(np.sin(2 * math.pi * f * t(1.6)) * a for f, a in ((660, 0.5), (990, 0.35), (1320, 0.25), (1980, 0.12)))
    write("eye_lit", mix(chord * env(n, 0.08, 0.9, 0.2, 0.6) * 0.5, bandpass(noise(1.6), 3000, 9000) * env(n, 0.02, 0.5, 0.1, 1.0) * 0.15))
    # the UV lamp: a click, then a thin high buzz that keeps going a moment
    n = int(0.5 * SR)
    write("uv_on", mix(click(0.004), np.sin(2 * math.pi * 120 * t(0.5)) * env(n, 0.05, 0.1, 0.3, 0.35) * 0.3,
                       bandpass(noise(0.5), 6000, 11000) * env(n, 0.05, 0.2, 0.3, 0.3) * 0.25))
    write("uv_off", mix(click(0.004), np.sin(2 * math.pi * 120 * t(0.2)) * env(int(0.2 * SR), 0.001, 0.15) * 0.3))


def gen_lake():
    # Space in: the room sinks under water (a downward whoosh with a bubble or two); out: it comes back up
    n = int(1.1 * SR)
    down = mix(sweep(2200, 180, 1.1) * env(n, 0.02, 0.6, 0.2, 0.5) * 0.35,
               lowpass(noise(1.1), 600) * env(n, 0.05, 0.5, 0.3, 0.55) * 0.9)
    for k, (at, f) in enumerate(((0.55, 700), (0.8, 950))):
        b = sweep(f, f * 1.8, 0.07) * env(int(0.07 * SR), 0.003, 0.06)
        p = int(at * SR)
        down[p:p + len(b)] += b * 0.5
    write("lake_dive", down)
    n = int(0.9 * SR)
    up = mix(sweep(180, 2600, 0.9) * env(n, 0.02, 0.4, 0.3, 0.5) * 0.3,
             bandpass(noise(0.9), 600, 6000) * env(n, 0.01, 0.3, 0.3, 0.6) * 0.8)
    write("lake_surface", up)


def gen_chalk():
    variants("chalk_wood", 3, lambda i: chalk_drag(i, 900, 4500, 0.16))
    variants("chalk_paper", 3, lambda i: chalk_drag(i, 2000, 8000, 0.14))
    variants("chalk_canvas", 3, lambda i: chalk_drag(i, 1200, 6000, 0.18))
    variants("chalk_glass", 3, lambda i: mix(chalk_drag(i, 3000, 9000, 0.1), ring(4200, 0.08, 50, ((1, 0.3),))))
    variants("chalk_stone", 3, lambda i: chalk_drag(i, 500, 3000, 0.18))


def gen_doors():
    write("door_handle", mix(click(0.005), ring(640, 0.15, 28, ((1, 1.0), (2.3, 0.4)), inharm=0.03),
                             np.concatenate([np.zeros(int(0.1 * SR)), click(0.004) * 0.7])))
    write("door_latch", mix(click(0.006), ring(380, 0.22, 24, ((1, 1.0), (1.8, 0.4), (3.1, 0.15)), inharm=0.04)))
    n = int(1.3 * SR)
    creak = sweep(420, 300, 1.3) * env(n, 0.1, 0.8, 0.3, 0.4)
    creak *= 0.6 + 0.4 * np.sin(2 * math.pi * 13 * t(1.3))
    write("door_hinge", mix(creak * 0.35, lowpass(noise(1.3), 400) * env(n, 0.05, 1.0, 0.1, 0.2) * 0.5))
    # a rusted door: the same hinge, grittier
    write("door_rust", mix(creak * 0.3, bandpass(noise(1.3), 300, 3000) * env(n, 0.05, 1.0, 0.2, 0.2) * 0.6 * (0.5 + 0.5 * np.abs(np.sin(2 * math.pi * 19 * t(1.3))))))
    # 《窗》 opening: a wooden sash sliding and a gust
    n = int(1.4 * SR)
    sash = bandpass(noise(0.8), 300, 2000) * env(int(0.8 * SR), 0.05, 0.4, 0.5, 0.3) * 0.6
    gust = lowpass(noise(1.4), 900) * env(n, 0.4, 0.5, 0.4, 0.5) * 0.7
    write("window_open", mix(sash, gust, np.concatenate([np.zeros(int(0.7 * SR)), wood_tap(2) * 0.6])))
    # the curtain on 《窗》 pulled a notch: rings on a rod
    for i in (1, 2):
        x = np.zeros(int(0.5 * SR))
        for k in range(5 + i):
            p = int((0.02 + k * 0.06) * SR)
            r = ring(2100 + 300 * ((k * 7) % 5), 0.06, 60, ((1, 1.0), (2.4, 0.3))) * 0.5
            x[p:p + len(r)] += r[:len(x) - p]
        x = mix(x, cloth_brush(i, 0.45) * 0.6)
        write(f"curtain_{i}", x)


def gen_hyper():
    """One very dry, very close sound per insert — the room goes silent, only this is left."""
    # a child's hand through the frame: skin on paper, a fingernail
    write("hyper_hand", mix(bandpass(noise(0.3), 500, 4000) * env(int(0.3 * SR), 0.02, 0.2, 0.3, 0.1) * 0.6,
                            np.concatenate([np.zeros(int(0.18 * SR)), paper_rustle(1, 0.1) * 0.5])))
    # sweating fingers gripping a marble arm: skin squeaking on stone
    n = int(0.5 * SR)
    write("hyper_marble", mix(sweep(1400, 2200, 0.5) * env(n, 0.05, 0.3, 0.2, 0.2) * 0.3, stone_knock(2) * 0.5,
                              bandpass(noise(0.5), 800, 3000) * env(n, 0.03, 0.4, 0.2, 0.1) * 0.4))
    # a brass lock cylinder: the pins dropping
    x = np.zeros(int(0.5 * SR))
    for k in range(5):
        p = int((0.05 + k * 0.08) * SR)
        pin = mix(click(0.002), ring(2600 + 180 * k, 0.05, 70, ((1, 1.0), (1.7, 0.4)))) * 0.6
        x[p:p + len(pin)] += pin
    write("hyper_brass", x)
    # a real eyelid closing: wet, soft, a single blink very close to the microphone
    n = int(0.4 * SR)
    write("hyper_eyelid", mix(lowpass(noise(0.4), 500) * env(n, 0.06, 0.2, 0.3, 0.15) * 0.8,
                              np.concatenate([np.zeros(int(0.17 * SR)), water_plip(2) * 0.3])))
    # a wet eyeball dropping onto carpet
    n = int(0.45 * SR)
    write("hyper_eyeball", mix(lowpass(noise(0.45), 350) * env(n, 0.003, 0.12, 0.1, 0.3),
                               np.concatenate([np.zeros(int(0.02 * SR)), bandpass(noise(0.12), 1500, 5000) * env(int(0.12 * SR), 0.002, 0.1) * 0.4]),
                               np.concatenate([np.zeros(int(0.03 * SR)), water_plip(1) * 0.5])))
    # a wet sponge pressed to a lens
    n = int(0.6 * SR)
    sq = bandpass(noise(0.6), 400, 3000) * env(n, 0.05, 0.3, 0.3, 0.25)
    sq *= 0.5 + 0.5 * np.abs(np.sin(2 * math.pi * 9 * t(0.6)))
    write("hyper_sponge", mix(sq * 0.7, lowpass(noise(0.6), 300) * env(n, 0.02, 0.4, 0.2, 0.2) * 0.5))
    # a jumping spider's main eyes: nothing to hear but the room's own silence — a faint, dry, close breath
    n = int(0.7 * SR)
    write("hyper_spider", lowpass(noise(0.7), 1200) * env(n, 0.25, 0.2, 0.4, 0.25) * 0.5)
    # eight apertures closing on Graham's hand: iris blades, one after another
    x = np.zeros(int(0.6 * SR))
    for k in range(8):
        p = int((0.02 + k * 0.065) * SR)
        bl = mix(click(0.002), bandpass(noise(0.04), 2000, 7000) * env(int(0.04 * SR), 0.001, 0.035)) * (0.6 + 0.05 * k)
        x[p:p + len(bl)] += bl
    write("hyper_aperture", x)
    # fluorescent-yellow liquid on skin: a wet smear
    n = int(0.5 * SR)
    write("hyper_fluor", mix(bandpass(noise(0.5), 1500, 6000) * env(n, 0.04, 0.25, 0.4, 0.2) * 0.5 * (0.6 + 0.4 * np.abs(np.sin(2 * math.pi * 7 * t(0.5)))),
                             np.concatenate([np.zeros(int(0.25 * SR)), water_plip(3) * 0.3])))


def gen_ambience():
    sr = 22050
    # S01: a clock's tick and the 出口 lamp's hum (the hum is its own loop so it can stop when the lamp is fixed)
    dur = 8.0
    x = lowpass(noise(dur, sr), 250, sr) * 0.12   # the hall's own quiet
    for k in range(8):
        p = int(k * 1.0 * sr)
        tick = mix(click(0.002, sr), ring(1900 if k % 2 == 0 else 1500, 0.06, 80, ((1, 1.0), (2.3, 0.3)), sr=sr)) * 0.5
        x[p:p + len(tick)] += tick
    write("amb_s01", x, 0.5, sr=sr, loop=True)
    tt = t(dur, sr)
    hum = (np.sin(2 * math.pi * 120 * tt) + 0.5 * np.sin(2 * math.pi * 240 * tt) + 0.2 * np.sin(2 * math.pi * 360 * tt))
    hum *= 0.8 + 0.2 * (lowpass(noise(dur, sr), 3, sr) > 0)   # the loose contact: it stutters
    write("amb_hum", hum * 0.3 + bandpass(noise(dur, sr), 4000, 8000, sr) * 0.03, 0.4, sr=sr, loop=True)
    # S02/S03: the dark gallery — only a very distant drip, with a long echo
    dur = 10.0
    x = lowpass(noise(dur, sr), 150, sr) * 0.15
    for at in (1.3, 4.1, 5.0, 8.2):
        p = int(at * sr)
        d = reverb(water_plip(2)[::2], tail=0.9, sr=sr) * 0.35   # the plip at half rate ≈ lower, farther
        x[p:p + len(d)] += d[:len(x) - p]
    write("amb_s02", x, 0.5, sr=sr, loop=True)
    # S04 bright: almost silence (a thin room tone); S04 dark: fabric rustling (the visitors shifting)
    dur = 8.0
    write("amb_s04_bright", lowpass(noise(dur, sr), 200, sr) * 0.1 + bandpass(noise(dur, sr), 5000, 9000, sr) * 0.015, 0.35, sr=sr, loop=True)
    x = lowpass(noise(dur, sr), 200, sr) * 0.1
    for _ in range(14):
        at = rng.uniform(0, dur - 0.5)
        p = int(at * sr)
        r = cloth_brush(2, rng.uniform(0.15, 0.4))[::2] * rng.uniform(0.2, 0.5)
        x[p:p + len(r)] += r[:len(x) - p]
    write("amb_s04_dark", x, 0.5, sr=sr, loop=True)
    # S05–S08: a big empty hall — a long room tone with a slow echo, and a mop now and then
    dur = 12.0
    x = reverb(lowpass(noise(dur, sr), 300, sr) * 0.2, tail=1.2, sr=sr)[:int(dur * sr)]
    for at in (2.0, 2.9, 7.5, 8.4):
        p = int(at * sr)
        mop = fit(bandpass(noise(0.7), 300, 2500)[::2], int(0.7 * sr)) * env(int(0.7 * sr), 0.1, 0.3, 0.4, 0.25, sr=sr) * 0.25
        mop *= 0.5 + 0.5 * np.abs(np.sin(2 * math.pi * 1.5 * t(0.7, sr)))
        x[p:p + len(mop)] += mop[:len(x) - p]
    write("amb_s05", x, 0.5, sr=sr, loop=True)
    # the theatre stage: a large dark room, nothing but air
    dur = 10.0
    write("amb_theater", reverb(lowpass(noise(dur, sr), 120, sr) * 0.3, tail=2.0, sr=sr)[:int(dur * sr)], 0.4, sr=sr, loop=True)


def gen_mouse():
    # claws in a hurry: a flurry of tiny ticks
    def scurry(i):
        x = np.zeros(int(0.45 * SR))
        for k in range(10 + 2 * i):
            p = int(rng.uniform(0, 0.4) * SR)
            tk = mix(click(0.0015), ring(2800 + rng.uniform(-400, 400), 0.02, 120, ((1, 0.8),))) * 0.5
            x[p:p + len(tk)] += tk[:len(x) - p]
        return x
    variants("mouse_scurry", 3, scurry)
    # gnawing an apple: a loop of little crunches
    sr = 22050
    dur = 2.0
    x = np.zeros(int(dur * sr))
    k = 0
    while k * 0.17 < dur - 0.1:
        p = int((k * 0.17 + 0.02) * sr)
        cr = fit(bandpass(noise(0.07), 1200, 5000)[::2], int(0.07 * sr)) * env(int(0.07 * sr), 0.002, 0.05, sr=sr) * rng.uniform(0.4, 0.8)
        x[p:p + len(cr)] += cr[:len(x) - p]
        k += 1
    write("mouse_gnaw", x, 0.4, sr=sr, loop=True)
    # it pops out from behind the bucket (S08): the bucket tipping over
    write("bucket_tip", mix(click(0.005), ring(300, 0.6, 7, ((1, 1.0), (2.6, 0.5), (4.1, 0.3), (6.3, 0.15)), inharm=0.03),
                            np.concatenate([np.zeros(int(0.3 * SR)), ring(260, 0.5, 9, ((1, 0.7), (2.6, 0.4)), inharm=0.03)]),
                            lowpass(noise(0.8), 700) * env(int(0.8 * SR), 0.01, 0.5, 0.1, 0.3) * 0.5))


def gen_misc():
    # S08: the circle of black closing to a point, then the stage lights snapping on
    n = int(0.5 * SR)
    write("stage_light", mix(click(0.006), np.sin(2 * math.pi * 90 * t(0.5)) * env(n, 0.002, 0.08, 0.2, 0.4) * 0.5,
                             bandpass(noise(0.5), 2000, 9000) * env(n, 0.002, 0.12, 0.1, 0.3) * 0.5))
    # S03: Blue Lake's figure developing opposite (a layer of water, very faint)
    n = int(2.5 * SR)
    write("figure_water", bandpass(noise(2.5), 400, 2500) * env(n, 0.8, 0.6, 0.6, 0.9) * 0.4 * (0.6 + 0.4 * np.sin(2 * math.pi * 0.8 * t(2.5))))
    # the ESC menu: move / confirm (paper-ish, quiet)
    write("ui_move", paper_rustle(1, 0.04) * 0.4)
    write("ui_confirm", mix(paper_rustle(2, 0.06) * 0.4, wood_tap(2, 1.6) * 0.3))
    # the chalk line snapping / a wrong guess ("这里只是灰"): chalk dust
    write("chalk_dust", bandpass(noise(0.2), 3000, 9000) * env(int(0.2 * SR), 0.01, 0.15, 0.1, 0.05) * 0.4)
    # the shadow pieces in S06: a piece scraping on concrete; two shadows meeting (a low 咔)
    variants("scrape_concrete", 3, lambda i: bandpass(noise(0.3), 300, 2500) * env(int(0.3 * SR), 0.02, 0.15, 0.5, 0.12) * (0.5 + 0.5 * np.abs(np.sin(2 * math.pi * (11 + i) * t(0.3)))))
    write("shadow_lock", mix(click(0.006), ring(140, 0.3, 16, ((1, 1.0), (2.0, 0.3)), inharm=0.02)))
    # S05: the lens sliding a notch along its brass rail
    for i in (1, 2):
        write(f"lens_notch_{i}", mix(bandpass(noise(0.12), 800, 4000) * env(int(0.12 * SR), 0.005, 0.1) * 0.5,
                                     np.concatenate([np.zeros(int(0.09 * SR)), mix(click(0.003), ring(1400 + 200 * i, 0.08, 50, ((1, 1.0), (2.1, 0.3))))])))


def main():
    for fn in (gen_closeups, gen_touch, gen_dialogue, gen_footsteps, gen_belt, gen_take_put, gen_lamp, gen_lake,
               gen_chalk, gen_doors, gen_hyper, gen_ambience, gen_mouse, gen_misc):
        fn()
    # print the manifest as GDScript, for scripts/sfx.gd
    print("const MANIFEST := {")
    for name in sorted(MANIFEST):
        m = MANIFEST[name]
        print(f'\t"{name}": [{m["count"]}, {"true" if m["loop"] else "false"}],')
    print("}")
    print(f"# {sum(m['count'] for m in MANIFEST.values())} files", file=sys.stderr)


if __name__ == "__main__":
    main()
