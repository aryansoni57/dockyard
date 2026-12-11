#!/usr/bin/env -S uv run --quiet --python 3.12
# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = ["pillow", "numpy", "onnxruntime", "opencv-contrib-python-headless"]
# ///
"""Cut the foreground subject out of wallpapers with RMBG-1.4 (int8 ONNX, ~44 MB).

Writes one transparent PNG per wallpaper, so widgets can sit between the
wallpaper and the subject cutout (wallpaper < widgets < cutout).

Usage:
  extract-subject.py                  # current Plasma wallpapers + default dirs
  extract-subject.py PATH [PATH...]   # files and/or directories (recursive)
  extract-subject.py --current        # only wallpapers set in plasma appletsrc
  extract-subject.py --pick FILE      # process FILE and make it the active cutout
                                      # (writes current.json, prints one JSON line)
Options:
  -o DIR       output dir (default ~/.local/share/dockyard/subjects)
  -m MODEL     model tag, stored in index.json (default rmbg-1.4-int8)
  -f           redo even if the cutout is up to date
  --set K=V    override a threshold for this run (repeatable), e.g. --set hardness_min=0.4
  --no-skyline do not try the landscape fallback (see below)
  --debug      print every stat and pass/fail mark, and save <out>/debug/*.png previews

Output: <stem>.<hash8>.png per wallpaper, masks/<stem>.<hash8>.png (raw alpha),
and index.json (source -> verdict, reasons, stats).

When the model finds no subject (typical for landscapes), a skyline fallback cuts
the sky off instead: everything on the far side of the sky's brightness, down
to the horizon, so mountains and ridges become the subject.

A cutout is kept only if the mask looks like a real subject: a solid core
(not a soft haze), one dominant blob, not touching most borders. Reasons for a
rejection are stored in index.json. Tune with --debug and --set. Changing the
check (CHECK_VERSION) re-judges saved masks without running the model again.
"""
import argparse
import hashlib
import json
import re
import sys
from collections import deque
from pathlib import Path

EXTS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
DEFAULT_DIRS = [
    Path.home() / "Pictures",
    Path.home() / ".local/share/wallpapers",
    Path("/usr/share/wallpapers"),
]
APPLETSRC = Path.home() / ".config/plasma-org.kde.plasma.desktop-appletsrc"

CHECK_VERSION = 6
# Hard: any failure rejects. Soft: two or more failures reject. All are starting
# points; calibrate on real wallpapers with --debug.
THRESH = {
    "cover_min": 0.02, "cover_max": 0.95,
    "hardness_min": 0.50,      # solid share of foreground (a>=.9 / a>=.5)
    "core_min": 0.01,          # solid area, fraction of image
    "semi_max": 0.60,          # soft pixels among nonzero ones
    "largest_share_min": 0.60, # biggest blob / all foreground
    "n_sig_max": 4,            # blobs holding >=2% of foreground
    "border_max": 0.50,        # foreground share of the 1px frame
    "sides_max": 2,            # image sides the foreground touches
    "largest_area_min": 0.02,  # soft
    "extent_min": 0.20,        # soft
    "solidity_min": 0.35,      # soft
    "bbox_area_min": 0.03,     # soft
}


def current_wallpapers():
    if not APPLETSRC.exists():
        return []
    out = []
    for m in re.finditer(r"^Image=(.+)$", APPLETSRC.read_text(errors="ignore"), re.M):
        v = m.group(1).strip()
        v = v[7:] if v.startswith("file://") else v
        p = Path(v)
        if p.is_dir():  # Plasma wallpaper package
            p = p / "contents/images"
        out.append(p)
    return out


def collect(paths):
    seen, files = set(), []
    for p in paths:
        p = Path(p).expanduser()
        cands = [p] if p.is_file() else sorted(p.rglob("*")) if p.is_dir() else []
        for f in cands:
            if f.suffix.lower() in EXTS and f.is_file():
                r = f.resolve()
                if r not in seen:
                    seen.add(r)
                    files.append(r)
    return files


def file_hash(p):
    h = hashlib.sha1()
    with open(p, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()[:8]


# ---------------------------------------------------------------- mask stats

def label_components(binary):
    """8-connected labelling of a small 2D bool array. Returns (labels, sizes, bboxes)."""
    import numpy as np
    h, w = binary.shape
    labels = np.zeros((h, w), dtype=np.int32)
    sizes, boxes = [], []
    ys, xs = np.nonzero(binary)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if labels[y0, x0]:
            continue
        n = len(sizes) + 1
        labels[y0, x0] = n
        q = deque([(y0, x0)])
        cnt, miny, maxy, minx, maxx = 0, y0, y0, x0, x0
        while q:
            y, x = q.popleft()
            cnt += 1
            miny, maxy, minx, maxx = min(miny, y), max(maxy, y), min(minx, x), max(maxx, x)
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and binary[ny, nx] and not labels[ny, nx]:
                        labels[ny, nx] = n
                        q.append((ny, nx))
        sizes.append(cnt)
        boxes.append((minx, miny, maxx, maxy))
    return labels, sizes, boxes


def hull_area(mask):
    """Convex hull area of a bool mask, from each row's extreme x points."""
    import numpy as np
    pts = []
    for y in range(mask.shape[0]):
        xs = np.nonzero(mask[y])[0]
        if len(xs):
            pts += [(int(xs[0]), y), (int(xs[-1]) + 1, y), (int(xs[0]), y + 1), (int(xs[-1]) + 1, y + 1)]
    pts = sorted(set(pts))
    if len(pts) < 3:
        return 0.0

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    hull = lo[:-1] + up[:-1]
    s = 0.0
    for i in range(len(hull)):
        x1, y1 = hull[i]
        x2, y2 = hull[(i + 1) % len(hull)]
        s += x1 * y2 - x2 * y1
    return abs(s) / 2


def mask_stats(alpha_img):
    """Shape and softness stats of an 8-bit alpha mask. Every value is a fraction."""
    import numpy as np
    from PIL import Image, ImageFilter
    w, h = alpha_img.size
    k = 640 / max(w, h)
    big = alpha_img.resize((max(1, round(w * k)), max(1, round(h * k))), Image.BOX) if k < 1 else alpha_img
    a = np.asarray(big, dtype=np.float32) / 255.0
    fg = float((a >= 0.5).mean())
    core = float((a >= 0.9).mean())
    nz = int((a > 0.05).sum())
    soft = int(((a > 0.05) & (a < 0.95)).sum())
    s = {
        "cover": float(a.mean()), "fg": fg, "core": core,
        "hardness": core / max(fg, 1e-6),
        "semi": soft / max(nz, 1),
        "conf": float(np.abs(2 * a[a > 0.05] - 1).mean()) if nz else 0.0,
    }

    # Blobs, on a 320px binary copy with specks opened away.
    k2 = 320 / max(w, h)
    sm = alpha_img.resize((max(1, round(w * k2)), max(1, round(h * k2))), Image.BOX)
    sm = sm.point(lambda v: 255 if v >= 128 else 0).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    b = np.asarray(sm) > 127
    total = int(b.sum())
    labels, sizes, boxes = label_components(b)
    s["n_comp"] = len(sizes)
    if total and sizes:
        order = sorted(range(len(sizes)), key=lambda i: -sizes[i])
        big_i = order[0]
        s["n_sig"] = sum(1 for z in sizes if z >= 0.02 * total)
        s["largest_share"] = sizes[big_i] / total
        s["largest_area"] = sizes[big_i] / b.size
        x0, y0, x1, y1 = boxes[big_i]
        bw, bh = x1 - x0 + 1, y1 - y0 + 1
        s["extent"] = sizes[big_i] / (bw * bh)
        s["bbox_area"] = (bw * bh) / b.size
        comp = labels == big_i + 1
        s["solidity"] = sizes[big_i] / max(hull_area(comp), 1)
        s["_boxes"] = [boxes[i] for i in order if sizes[i] >= 0.02 * total][:6]
        s["_scale"] = k2
    else:
        s.update(n_sig=0, largest_share=0.0, largest_area=0.0, extent=0.0, bbox_area=0.0, solidity=0.0, _boxes=[], _scale=k2)

    # Border contact of the whole foreground.
    hh, ww = b.shape
    frame = np.concatenate([b[0], b[-1], b[:, 0], b[:, -1]])
    s["border_frac"] = float(frame.mean()) if frame.size else 0.0
    sides = [n for n, row in (("top", b[0]), ("bottom", b[-1]), ("left", b[:, 0]), ("right", b[:, -1])) if row.mean() > 0.02]
    s["sides"] = sides
    return s


def judge(s, th):
    hard, soft = [], []

    def chk(lst, name, val, op, lim):
        ok = val >= lim if op == ">=" else val <= lim
        if not ok:
            lst.append(f"{name} {val:.3g} {'<' if op == '>=' else '>'} {lim:g}")

    chk(hard, "cover", s["cover"], ">=", th["cover_min"])
    chk(hard, "cover", s["cover"], "<=", th["cover_max"])
    chk(hard, "hardness", s["hardness"], ">=", th["hardness_min"])
    chk(hard, "core", s["core"], ">=", th["core_min"])
    chk(hard, "semi", s["semi"], "<=", th["semi_max"])
    chk(hard, "largest_share", s["largest_share"], ">=", th["largest_share_min"])
    chk(hard, "n_sig", s["n_sig"], "<=", th["n_sig_max"])
    chk(hard, "border_frac", s["border_frac"], "<=", th["border_max"])
    chk(hard, "sides", len(s["sides"]), "<=", th["sides_max"])
    chk(soft, "largest_area", s["largest_area"], ">=", th["largest_area_min"])
    chk(soft, "extent", s["extent"], ">=", th["extent_min"])
    chk(soft, "solidity", s["solidity"], ">=", th["solidity_min"])
    chk(soft, "bbox_area", s["bbox_area"], ">=", th["bbox_area_min"])
    if len(soft) >= 2:
        hard.append("soft_fails>=2")
    return not hard, hard, soft


def pub_stats(s):
    out = {k: (round(v, 3) if isinstance(v, float) else v) for k, v in s.items() if not k.startswith("_")}
    return out


def debug_line(name, ok, s, reasons, soft):
    bad = " ".join(reasons)
    print(f"{name}  {'PASS' if ok else 'REJECT'}  cover {s['cover']:.3f} "
          f"hard {s['hardness']:.3f} core {s['core']:.4f} semi {s['semi']:.3f} "
          f"lshare {s['largest_share']:.2f} nsig {s['n_sig']} border {s['border_frac']:.2f} "
          f"sides {','.join(s['sides']) or '-'} | larea {s['largest_area']:.3f} ext {s['extent']:.2f} "
          f"sol {s['solidity']:.2f} bbox {s['bbox_area']:.3f}", file=sys.stderr)
    if reasons or soft:
        print(f"   fails: {bad} {'| soft: ' + ', '.join(soft) if soft else ''}", file=sys.stderr)


def debug_preview(src_img, alpha, s, ok, reasons, dest):
    from PIL import Image, ImageDraw
    W = 480
    h = round(W * src_img.height / src_img.width)
    base = src_img.convert("RGB").resize((W, h))
    a = alpha.resize((W, h))
    import numpy as np
    av = np.asarray(a, dtype=np.float32) / 255
    tint = np.zeros((h, W, 3), dtype=np.float32)
    tint[av > 0.05] = (60, 90, 255)
    tint[av >= 0.5] = (255, 220, 0)
    tint[av >= 0.9] = (255, 40, 40)
    ov = (np.asarray(base, dtype=np.float32) * 0.5 + tint * 0.5 * (av > 0.05)[..., None]).astype("uint8")
    left = Image.fromarray(ov)
    d = ImageDraw.Draw(left)
    sc = (W / src_img.width) / (s["_scale"])
    for i, (x0, y0, x1, y1) in enumerate(s["_boxes"]):
        d.rectangle([x0 * sc, y0 * sc, (x1 + 1) * sc, (y1 + 1) * sc], outline=(0, 255, 0) if i == 0 else (150, 150, 150), width=2)
    out = Image.new("RGB", (W * 2, h + 18), (20, 20, 20))
    out.paste(left, (0, 18))
    out.paste(a.convert("RGB"), (W, 18))
    ImageDraw.Draw(out).text((4, 3), f"{'PASS' if ok else 'REJECT'} " + "; ".join(reasons[:2]), fill=(255, 255, 255))
    out.save(dest)


# ------------------------------------------------------------ RMBG-1.4

RMBG_URL = "https://huggingface.co/briaai/RMBG-1.4/resolve/main/onnx/model_quantized.onnx"
RMBG_PATH = Path.home() / ".cache/dockyard/rmbg-1.4-int8.onnx"


def rmbg_session():
    import onnxruntime as ort
    if not RMBG_PATH.exists():
        import urllib.request
        RMBG_PATH.parent.mkdir(parents=True, exist_ok=True)
        tmp = RMBG_PATH.with_suffix(".part")
        print(f"downloading RMBG-1.4 int8 (~44 MB) from {RMBG_URL}", file=sys.stderr)
        urllib.request.urlretrieve(RMBG_URL, tmp)
        if tmp.stat().st_size < 20_000_000:
            tmp.unlink()
            raise RuntimeError("RMBG download too small")
        tmp.rename(RMBG_PATH)
    return ort.InferenceSession(str(RMBG_PATH), providers=["CPUExecutionProvider"])


def rmbg_alpha(sess, src):
    """Soft foreground alpha ('L', full size) from RMBG-1.4."""
    import numpy as np
    from PIL import Image
    x = np.asarray(src.resize((1024, 1024), Image.BILINEAR), dtype=np.float32) / 255.0
    x = (x - 0.5).transpose(2, 0, 1)[None].astype("float32")
    out = np.squeeze(sess.run(None, {sess.get_inputs()[0].name: x})[0])
    out = (out - out.min()) / max(float(out.max() - out.min()), 1e-6)
    return Image.fromarray((out * 255).astype("uint8")).resize(src.size, Image.BILINEAR)


# ------------------------------------------------------------ skyline mode

SKYSEG_URL = "https://huggingface.co/JianyuanWang/skyseg/resolve/main/skyseg.onnx"
SKYSEG_PATH = Path.home() / ".cache/dockyard/skyseg.onnx"


def sky_model_subject(src):
    """Non-sky mask (bool, full size) from the skyseg U2-Net model, or None if it is unavailable."""
    import numpy as np
    from PIL import Image
    try:
        import onnxruntime as ort
        if not SKYSEG_PATH.exists():
            import urllib.request
            SKYSEG_PATH.parent.mkdir(parents=True, exist_ok=True)
            tmp = SKYSEG_PATH.with_suffix(".part")
            print(f"downloading skyseg model (176 MB) from {SKYSEG_URL}", file=sys.stderr)
            urllib.request.urlretrieve(SKYSEG_URL, tmp)
            if tmp.stat().st_size < 100_000_000:
                tmp.unlink()
                raise RuntimeError("skyseg download too small")
            tmp.rename(SKYSEG_PATH)
        sess = ort.InferenceSession(str(SKYSEG_PATH), providers=["CPUExecutionProvider"])
        x = np.asarray(src.resize((320, 320), Image.BILINEAR), dtype=np.float32) / 255.0
        x = ((x - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]).transpose(2, 0, 1)[None].astype("float32")
        out = np.squeeze(sess.run(None, {sess.get_inputs()[0].name: x})[0])
        out = (out - out.min()) / max(float(out.max() - out.min()), 1e-6)
        big = np.asarray(Image.fromarray((out * 255).astype("uint8")).resize(src.size, Image.BILINEAR), dtype=np.float32) / 255.0
        top = big[: max(1, big.shape[0] // 20)]
        # Polarity is not documented; the sky is whatever fills the top strip.
        sky = big > 0.5 if float((top > 0.5).mean()) >= 0.5 else big <= 0.5
        if not 0.05 < float(sky.mean()) < 0.95:
            return None  # no real sky in this picture
        return ~sky
    except Exception as e:
        print(f"skyseg unavailable ({e}); using brightness threshold", file=sys.stderr)
        return None


def otsu_subject(src):
    """Fallback non-sky mask: Otsu split of the brightness, sky = the side that fills the top strip."""
    import numpy as np
    from PIL import ImageFilter
    w, h = src.size
    gray = src.convert("L").filter(ImageFilter.GaussianBlur(max(1, w // 800)))
    g = np.asarray(gray, dtype=np.float32)
    hist, _ = np.histogram(g, bins=256, range=(0, 256))
    tot = g.size
    sum_all = float((np.arange(256) * hist).sum())
    wb = sb = 0.0
    best, t = -1.0, 128
    for i in range(256):  # Otsu threshold
        wb += hist[i]
        if wb == 0 or wb == tot:
            continue
        sb += i * hist[i]
        mb, mf = sb / wb, (sum_all - sb) / (tot - wb)
        v = wb * (tot - wb) * (mb - mf) ** 2
        if v > best:
            best, t = v, i
    top = g[: max(1, h // 20)]
    sky_is_light = float((top > t).mean()) >= 0.5
    subj = (g <= t) if sky_is_light else (g > t)
    return subj


def skyline_mask(src):
    """Fallback for landscapes: cut everything darker (or lighter) than the sky off at the
    horizon, so mountains and ridges stand in front of widgets. Returns an 8-bit alpha mask or None."""
    import numpy as np
    from PIL import Image, ImageFilter
    w, h = src.size
    subj = sky_model_subject(src)
    if subj is None:
        subj = otsu_subject(src)

    # Keep large blobs that do not hang from the top edge, judged on a small copy.
    k = 480 / max(w, h)
    small = Image.fromarray((subj * 255).astype("uint8")).resize((max(1, round(w * k)), max(1, round(h * k))), Image.BOX)
    b = np.asarray(small) > 127
    labels, sizes, boxes = label_components(b)
    keep = np.zeros_like(b)
    for i, (z, bx) in enumerate(zip(sizes, boxes)):
        if z >= 0.01 * b.size and bx[1] > 2:
            keep |= labels == i + 1
    if not keep.any():
        return None
    big = Image.fromarray((keep * 255).astype("uint8")).resize((w, h), Image.BILINEAR).filter(ImageFilter.MaxFilter(5))
    m = subj & (np.asarray(big) > 127)

    # Horizon: the first row that is almost entirely subject-coloured. Cut there (feathered).
    rows = m.mean(axis=1)
    hz = np.nonzero(rows[h // 5:] > 0.85)[0]
    if len(hz):
        y = int(hz[0]) + h // 5
        m[y:] = False
        # Silhouette: lit peaks and snow match the sky, so fill each column from its ridge down to the horizon.
        # The ridge is snapped to the strongest vertical edge near the threshold crossing, then outliers are
        # median-filtered, so the line follows the real edge instead of the blurred threshold.
        m = np.asarray(Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))) > 127
        first = np.where(m.any(axis=0), m.argmax(axis=0), y)
        dy = np.abs(np.diff(np.asarray(src.convert("L").filter(ImageFilter.GaussianBlur(0.8)), dtype=np.float32), axis=0))
        r = max(4, w // 400)
        ref = first.copy()
        for x in range(w):
            f = int(first[x])
            if f >= y:
                continue
            lo, hi = max(0, f - r), min(y - 1, f + r + 1)
            ref[x] = lo + int(dy[lo:hi, x].argmax()) + 1
        ref = np.median(np.stack([np.roll(ref, k) for k in range(-2, 3)]), axis=0).astype(int)
        m = np.arange(h)[:, None] >= ref[None, :]
        m[y:] = False
    else:
        im = Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.MinFilter(15))
        m = np.asarray(im) > 127
    out = Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.7))
    if len(hz):
        fade = np.ones(h, dtype=np.float32)
        f = max(8, h // 50)
        fade[max(0, y - f):y] = np.linspace(1, 0, min(f, y))
        fade[y:] = 0  # the blur leaks a few faint rows below the horizon
        out = Image.fromarray((np.asarray(out) * fade[:, None]).astype("uint8"))
    return out


def refine_alpha(src, alpha):
    """Snap a model mask to the real edges of the full-size picture with a guided filter."""
    try:
        import cv2
        import numpy as np
        from PIL import Image
        guide = np.asarray(src.convert("L"), dtype=np.float32) / 255.0
        a = np.asarray(alpha, dtype=np.float32) / 255.0
        r = max(4, src.width // 500)
        out = cv2.ximgproc.guidedFilter(guide, a, r, 1e-4)
        return Image.fromarray((np.clip(out, 0, 1) * 255).astype("uint8"))
    except Exception as e:
        print(f"edge refinement skipped ({e})", file=sys.stderr)
        return alpha


# ---------------------------------------------------------------------- main

def parse_overrides(items):
    th = dict(THRESH)
    for it in items:
        k, _, v = it.partition("=")
        if k not in th:
            sys.exit(f"unknown threshold: {k}. Known: {', '.join(th)}")
        th[k] = type(th[k])(float(v))
    return th


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--current", action="store_true")
    ap.add_argument("--pick", metavar="FILE")
    ap.add_argument("-o", "--out", default=str(Path.home() / ".local/share/dockyard/subjects"))
    ap.add_argument("-m", "--model", default="rmbg-1.4-int8")
    ap.add_argument("-f", "--force", action="store_true")
    ap.add_argument("--set", action="append", default=[], metavar="K=V")
    ap.add_argument("--debug", action="store_true")
    ap.add_argument("--no-skyline", action="store_true", help="skip the landscape fallback")
    a = ap.parse_args()
    th = parse_overrides(a.set)

    if a.pick:
        sources = [a.pick]
    elif a.paths:
        sources = a.paths
    elif a.current:
        sources = current_wallpapers()
    else:
        sources = current_wallpapers() + DEFAULT_DIRS
    files = collect(sources)
    if not files:
        print("no wallpapers found", file=sys.stderr)
        if a.pick:
            print(json.dumps({"ok": False, "error": "not an image: " + a.pick}))
        return 1

    out = Path(a.out).expanduser()
    (out / "masks").mkdir(parents=True, exist_ok=True)
    if a.debug:
        (out / "debug").mkdir(exist_ok=True)
    idx_path = out / "index.json"
    index = json.loads(idx_path.read_text()) if idx_path.exists() else {}

    from PIL import Image
    session = None
    result = None
    for f in files:
        h = file_hash(f)
        stem = f"{f.stem}.{h}"
        mask_path = out / "masks" / f"{stem}.png"
        dest = out / f"{stem}.png"
        prev = index.get(str(f))
        fresh = (prev and prev.get("hash") == h and prev.get("model") == a.model
                 and prev.get("check") == CHECK_VERSION and not a.set)
        if not a.force and fresh and (prev["subject"] is None or Path(prev["subject"]).exists()):
            print(f"skip   {f.name}", file=sys.stderr)
            result = prev
            continue

        src = Image.open(f).convert("RGB")
        if not a.force and mask_path.exists() and prev and prev.get("hash") == h and prev.get("model") == a.model:
            alpha = Image.open(mask_path).convert("L")  # re-judge a saved mask, no inference
        else:
            if session is None:
                session = rmbg_session()
            alpha = rmbg_alpha(session, src)
            alpha.save(mask_path)

        s = mask_stats(alpha)
        ok, reasons, soft = judge(s, th)
        mode = "subject"
        if not ok and not a.no_skyline:  # landscapes: use the skyline as the subject
            sky = skyline_mask(src)
            if sky is not None:
                s2 = mask_stats(sky)
                ok2, reasons2, soft2 = judge(s2, th)
                if ok2:
                    alpha, s, ok, reasons, soft, mode = sky, s2, ok2, reasons2, soft2, "skyline"
                    mask_path = mask_path.with_suffix(".sky.png")
                    alpha.save(mask_path)
        if a.debug:
            debug_line(f.name, ok, s, reasons, soft)
            debug_preview(src, alpha, s, ok, reasons, out / "debug" / f"{stem}.png")
        entry = {"hash": h, "model": a.model, "check": CHECK_VERSION, "mode": mode, "subject": None,
                 "cover": round(s["cover"], 3), "verdict": "pass" if ok else "reject",
                 "reasons": reasons, "soft_fails": soft, "stats": pub_stats(s),
                 "mask": str(mask_path)}
        if ok:
            if mode == "subject":
                alpha = refine_alpha(src, alpha)
            cut = src.copy()
            cut.putalpha(alpha)
            cut.save(dest)
            entry["subject"] = str(dest)
            print(f"cut    {f.name} -> {dest.name} ({s['cover']:.0%})", file=sys.stderr)
        else:
            if dest.exists():
                dest.unlink()
            print(f"nosubj {f.name}: {'; '.join(reasons[:3])}", file=sys.stderr)
        if not a.set:  # threshold experiments must not overwrite the saved verdicts
            index[str(f)] = entry
            idx_path.write_text(json.dumps(index, indent=2))
        result = entry

    if a.pick and result is not None:
        pick = str(files[0])
        cur = {"ok": True, "source": pick, "subject": result["subject"], "verdict": result["verdict"],
               "reasons": result["reasons"], "stamp": result["hash"]}
        (out / "current.json").write_text(json.dumps(cur))
        print(json.dumps(cur))
    return 0


if __name__ == "__main__":
    sys.exit(main())
