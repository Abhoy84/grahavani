"""Cut Vaani's mouth shapes from a talking clip, lined up with the calm clip.

    pip install numpy opencv-python-headless
    python tools/gen_vaani_mouths.py assets/vaani/idle.mp4 path/to/talk.mp4

Writes assets/vaani/mouth/: mouth_<level><variant>.png and mouths.json (patch box, levels, and the calm clip's head
movement per frame, which the app uses to keep the mouth on her face).

Both clips must be square, start from the same picture, and have the mouth
near MOUTH below (pixels of a 640 px frame); adjust the boxes for new clips.
"""

import json
import os
import sys

import cv2
import numpy as np

SIZE = 640
MOUTH = (320, 365)
FACE = (225, 150, 415, 335)          # tracked region: forehead, eyes, nose, cheeks
NOT_MOUTH = (285, 330, 355, 400)
INNER = (288, 350, 352, 392)         # where an open mouth shows teeth or darkness
LIPS = (255, 328, 405, 415)          # where to look for the lips
BOX = (236, 300, 200, 140)           # patch box x, y, w, h
# Each patch is opaque over both mouths (hers in the calm clip and the new
# one), so no lip shows twice; this much more at the corners and the edges,
# then it fades out over skin.
GROW = (25, 13)
FEATHER = 3.5
LEVELS = [0.0, 0.02, 0.04, 0.06, 0.09, 0.13, 0.19, 0.30]
VARIANTS = 2


def frames(path):
    cap = cv2.VideoCapture(path)
    out = []
    while True:
        ok, f = cap.read()
        if not ok:
            break
        if f.shape[:2] != (SIZE, SIZE):
            sys.exit(f'{path}: expected {SIZE}x{SIZE}, got {f.shape[1]}x{f.shape[0]}')
        out.append(f)
    return out


def head_motion(fs, ref):
    """Similarity transform from the reference frame to each frame."""
    g0 = cv2.cvtColor(ref, cv2.COLOR_BGR2GRAY)
    mask = np.zeros_like(g0)
    cv2.rectangle(mask, FACE[:2], FACE[2:], 255, -1)
    cv2.rectangle(mask, NOT_MOUTH[:2], NOT_MOUTH[2:], 0, -1)
    p0 = cv2.goodFeaturesToTrack(g0, 300, 0.01, 6, mask=mask)
    out = []
    for f in fs:
        g = cv2.cvtColor(f, cv2.COLOR_BGR2GRAY)
        p1, st, _ = cv2.calcOpticalFlowPyrLK(g0, g, p0, None, winSize=(21, 21), maxLevel=4)
        good = st.ravel() == 1
        m, _ = cv2.estimateAffinePartial2D(p0[good], p1[good], method=cv2.RANSAC, ransacReprojThreshold=1.5)
        out.append(m)
    return out


def openness(img):
    x0, y0, x1, y1 = INNER
    hsv = cv2.cvtColor(img[y0:y1, x0:x1], cv2.COLOR_BGR2HSV)
    v, s = hsv[..., 2].astype(int), hsv[..., 1].astype(int)
    return float(((v < 95) | ((v > 165) & (s < 80))).mean())


def mouth_shape(img):
    """Lips and mouth opening, filled (convex hull), as a 0/1 mask."""
    x0, y0, x1, y1 = LIPS
    a = cv2.cvtColor(img, cv2.COLOR_BGR2LAB)[y0:y1, x0:x1, 1]
    t, _ = cv2.threshold(a, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    hsv = cv2.cvtColor(img[y0:y1, x0:x1], cv2.COLOR_BGR2HSV)
    v, s = hsv[..., 2].astype(int), hsv[..., 1].astype(int)
    m = ((a > t) | (v < 95) | ((v > 165) & (s < 80))).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    n, comp, stats, _ = cv2.connectedComponentsWithStats(m)
    big = np.isin(comp, [i for i in range(1, n) if stats[i, cv2.CC_STAT_AREA] > 150])
    out = np.zeros(img.shape[:2], np.uint8)
    pts = cv2.findNonZero(big.astype(np.uint8))
    if pts is not None:
        cv2.fillConvexPoly(out, cv2.convexHull(pts + [x0, y0]), 1)
    return out


def stabilise(fs, motion):
    return [cv2.warpAffine(f, cv2.invertAffineTransform(m), (SIZE, SIZE), flags=cv2.INTER_CUBIC,
                           borderMode=cv2.BORDER_REPLICATE) for f, m in zip(fs, motion)]


def main(idle_path, talk_path, out_dir='assets/vaani/mouth'):
    idle, talk = frames(idle_path), frames(talk_path)
    ref = idle[0]
    idle_motion = head_motion(idle, ref)
    stab = stabilise(talk, head_motion(talk, ref))
    op = np.array([openness(f) for f in stab])

    # Her own mouth anywhere in the calm clip.
    own = np.zeros((SIZE, SIZE), np.uint8)
    for f in stabilise(idle, idle_motion):
        own |= mouth_shape(f)
    grow = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, GROW)

    x, y, w, h = BOX
    base = ref[y:y + h, x:x + w].astype(np.float32)

    os.makedirs(out_dir, exist_ok=True)
    used, levels = [], []
    for li, target in enumerate(LEVELS):
        files = []
        for k in range(VARIANTS):
            i = next(int(i) for i in np.argsort(np.abs(op - target)) if all(abs(int(i) - u) > 3 for u in used))
            used.append(i)
            cover = cv2.dilate(own | mouth_shape(stab[i]), grow)
            alpha = cv2.GaussianBlur(cover.astype(np.float32), (0, 0), FEATHER)[y:y + h, x:x + w]
            alpha[alpha > 0.98] = 1
            ring = (alpha > 0.05) & (alpha < 0.6)
            p = stab[i][y:y + h, x:x + w].astype(np.float32)
            p = np.clip(p * base[ring].mean(0) / np.maximum(p[ring].mean(0), 1), 0, 255)
            name = f'mouth_{li}{"abcdefgh"[k]}.png'
            cv2.imwrite(os.path.join(out_dir, name), np.dstack([p, alpha * 255]).astype(np.uint8),
                        [cv2.IMWRITE_PNG_COMPRESSION, 9])
            files.append(name)
        levels.append({'open': target, 'files': files})

    idle_m = [[round(float(v), 4) for v in m.ravel()] for m in idle_motion]
    with open(os.path.join(out_dir, 'mouths.json'), 'w') as f:
        json.dump({'fps': 24, 'size': SIZE, 'box': list(BOX), 'levels': levels, 'idle': idle_m}, f,
                  separators=(',', ':'))
    print(f'{len(used)} shapes from frames {sorted(used)} -> {out_dir}')


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
