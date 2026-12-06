"""Cut an AI character sheet into rigid puppet parts.

Each bone is a capsule (a->b, radius r). A foreground pixel goes to the
accepted bone with the smallest (distance to segment - r). Each child part
also keeps a disc of its parent's pixels around its pivot so rotation never
opens a gap. Writes per-part PNGs + rig.json at SCALE of the source.
"""
import json, os, sys
import cv2, numpy as np, scipy.ndimage as ndi
from mask import fg_mask
from rigs import RIGS

SCALE = 0.5


def seg_dist(px, py, a, b):
    ax, ay = a; bx, by = b
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    if L2 == 0:
        return np.hypot(px - ax, py - ay)
    t = np.clip(((px - ax) * dx + (py - ay) * dy) / L2, 0, 1)
    return np.hypot(px - (ax + t * dx), py - (ay + t * dy))


def cut(name, out_root, debug_root):
    spec = RIGS[name]
    src = spec.get("src", name)
    img, fg, alpha, bg = fg_mask(f"src/{src}.jpeg", skin=spec.get("skin", False), thr=spec.get("thr", 34))
    if "crop" in spec:  # sheets with several characters
        x0, y0, x1, y1 = spec["crop"]
        keep = np.zeros_like(fg); keep[y0:y1, x0:x1] = True
        fg &= keep
    H, W = fg.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    white = (img.min(2) > 236) & fg
    bones = spec["bones"]
    cost = np.full((len(bones), H, W), np.inf, np.float32)
    for i, bn in enumerate(bones):
        c = seg_dist(xx, yy, bn["a"], bn["b"]) - bn["r"]
        ok = fg.copy()
        acc = bn.get("accept", "all")
        if acc == "white": ok &= white
        elif acc == "other": ok &= ~white
        if "box" in bn:
            bx0, by0, bx1, by1 = bn["box"]
            box = np.zeros_like(ok); box[max(by0,0):by1, max(bx0,0):bx1] = True
            ok &= box
        c[~ok] = np.inf
        cost[i] = c
    lab = np.argmin(cost, 0)
    lab[~fg | ~np.isfinite(cost.min(0))] = -1
    if spec.get("tentacles"):
        bones, lab = trace_tentacles(spec, bones, lab, fg)
    # keep the biggest island of each part; hand the rest to the nearest part
    for i in range(len(bones)):
        m = lab == i
        cc, n = ndi.label(m)
        if n > 1:
            sz = ndi.sum(m, cc, range(1, n + 1))
            big = 1 + int(np.argmax(sz))
            lab[m & (cc != big)] = -2
    orphan = (lab == -2) | ((lab == -1) & fg)
    if orphan.any():
        _, (iy, ix) = ndi.distance_transform_edt(lab < 0, return_indices=True)
        lab[orphan] = lab[iy[orphan], ix[orphan]]

    names = [b["name"] for b in bones]
    # edge pixels are a mix of art and paper: give them the colour of the nearest solid pixel
    clean = img.copy()
    core = ndi.binary_erosion(fg, iterations=2)
    d, (iy, ix) = ndi.distance_transform_edt(~core, return_indices=True)
    edge = fg & ~core & (d <= 3)
    clean[edge] = img[iy[edge], ix[edge]]
    origin = np.array(spec["origin"], np.float32)  # ground point between the feet
    parts = []
    os.makedirs(f"{out_root}/{name}", exist_ok=True)
    dbg = np.full((H, W, 3), 255, np.uint8)
    rng = np.random.default_rng(3)
    cols = rng.integers(40, 230, (len(bones), 3))
    for i, bn in enumerate(bones):
        m = lab == i
        dbg[m] = cols[i]
        if bn.get("parent"):
            pi = names.index(bn["parent"])
            cr = bn.get("cap", bn["r"] * 1.1)
            disc = np.hypot(xx - bn["a"][0], yy - bn["a"][1]) <= cr
            m = m | (disc & (lab == pi))
        ys, xs = np.where(m)
        if len(xs) == 0:
            print("EMPTY PART", name, bn["name"]); continue
        x0, x1, y0, y1 = xs.min() - 2, xs.max() + 3, ys.min() - 2, ys.max() + 3
        x0, y0 = max(x0, 0), max(y0, 0)
        rgba = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
        rgba[..., :3] = clean[y0:y1, x0:x1]
        mm = ndi.binary_dilation(m, iterations=1)[y0:y1, x0:x1]
        rgba[..., 3] = (np.clip(alpha[y0:y1, x0:x1], 0, 1) * mm * 255).astype(np.uint8)
        # bleed colour into transparent pixels so filtering has no halo
        rgba[..., :3][rgba[..., 3] == 0] = img[y0:y1, x0:x1][rgba[..., 3] == 0]
        out = cv2.resize(rgba, (max(1, round((x1 - x0) * SCALE)), max(1, round((y1 - y0) * SCALE))), interpolation=cv2.INTER_AREA)
        cv2.imwrite(f"{out_root}/{name}/{bn['name']}.png", cv2.cvtColor(out, cv2.COLOR_RGBA2BGRA))
        piv = (np.array(bn["a"], np.float32) - origin) * SCALE
        tl = (np.array([x0, y0], np.float32) - origin) * SCALE
        parts.append({"name": bn["name"], "parent": bn.get("parent", ""), "pivot": [round(float(piv[0]), 2), round(float(piv[1]), 2)],
                      "tl": [round(float(tl[0]), 2), round(float(tl[1]), 2)], "z": bn.get("z", 0),
                      "tip": [round(float((bn["b"][0] - origin[0]) * SCALE), 2), round(float((bn["b"][1] - origin[1]) * SCALE), 2)]})
    ys, xs = np.where(fg)
    rig = {"name": name, "height": round(float((origin[1] - ys.min()) * SCALE), 2),
           "width": round(float((xs.max() - xs.min()) * SCALE), 2), "parts": parts, "kind": spec.get("kind", "biped")}
    json.dump(rig, open(f"{out_root}/{name}/rig.json", "w"), ensure_ascii=False, indent=1)
    for bn in bones:
        cv2.line(dbg, tuple(map(int, bn["a"])), tuple(map(int, bn["b"])), (0, 0, 0), 2)
        cv2.circle(dbg, tuple(map(int, bn["a"])), 4, (255, 0, 0), -1)
    ys, xs = np.where(fg)
    os.makedirs(debug_root, exist_ok=True)
    cv2.imwrite(f"{debug_root}/{name}_parts.png", dbg[ys.min():ys.max(), xs.min():xs.max(), ::-1])
    print(name, "parts", len(parts), "height", rig["height"])


def trace_tentacles(spec, bones, lab, fg):
    """Pixels no capsule bone claimed are tentacles. Skeletonize them, walk from each
    given tip back to the body, split each walk at `split` into an inner and outer part."""
    from skimage.morphology import skeletonize
    from collections import deque
    free = fg & (lab < 0)
    body = fg & (lab >= 0)
    sk = skeletonize(free)
    near_body = ndi.binary_dilation(body, iterations=3)
    H, W = fg.shape
    skp = set(zip(*np.where(sk)))
    pts = np.array(sorted(skp))
    new_bones = list(bones)
    pathlab = np.full(fg.shape, -1, np.int32)
    for k, t in enumerate(spec["tentacles"]):
        tip = t["tip"]
        j = np.argmin((pts[:, 0] - tip[1]) ** 2 + (pts[:, 1] - tip[0]) ** 2)
        start = tuple(pts[j])
        prev = {start: None}
        q = deque([start]); end = None
        while q:
            p = q.popleft()
            if near_body[p]:
                end = p; break
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    n = (p[0] + dy, p[1] + dx)
                    if n in skp and n not in prev:
                        prev[n] = p; q.append(n)
        if end is None:
            print("tentacle", k, "never reaches the body"); continue
        path = []
        p = end
        while p is not None:
            path.append(p); p = prev[p]
        # path runs root -> tip
        cut_i = int(len(path) * t.get("split", 0.45))
        root = (path[0][1], path[0][0]); mid = (path[cut_i][1], path[cut_i][0]); tp = (path[-1][1], path[-1][0])
        ia = len(new_bones); ib = ia + 1
        new_bones.append({"name": f"t{k}_a", "parent": t["parent"], "a": [float(root[0]), float(root[1])], "b": [float(mid[0]), float(mid[1])], "r": 8, "z": t.get("z", -1)})
        new_bones.append({"name": f"t{k}_b", "parent": f"t{k}_a", "a": [float(mid[0]), float(mid[1])], "b": [float(tp[0]), float(tp[1])], "r": 8, "z": t.get("z", -1)})
        for i, (y, x) in enumerate(path):
            if pathlab[y, x] < 0:
                pathlab[y, x] = ia if i < cut_i else ib
    _, (iy, ix) = ndi.distance_transform_edt(pathlab < 0, return_indices=True)
    lab = lab.copy()
    lab[free] = pathlab[iy[free], ix[free]]
    return new_bones, lab


if __name__ == "__main__":
    for n in sys.argv[1:]:
        cut(n, "out", "debug")
