#!/usr/bin/env python3
"""سماءان للحلبات النهارية: غروب وليل. الألوان المطلوبة تُقلب عبر منحنيات DayTime كي تخرج صحيحة بعد التلوين الأخير."""
import re, numpy as np, cv2
from PIL import Image
W, H = 1536, 768
src = open("scripts/race/DayTime.gd", encoding="utf8").read()
def look(k):
    row = re.search(r'"%s": \{"r": (\[.*?\]), "g": (\[.*?\]), "b": (\[.*?\])' % k, src)
    return [eval(row.group(i)) for i in (1, 2, 3)]
def inv(img, k):
    out = np.empty_like(img)
    for c, cur in enumerate(look(k)):
        out[..., c] = np.interp(img[..., c], cur, [0, .25, .5, 1.0])
    return out
def ramp(v, stops):
    xs = [s[0] for s in stops]
    return np.stack([np.interp(v, xs, [s[1][c] / 255 for s in stops]) for c in range(3)], -1)
rng = np.random.default_rng(5)
v = np.linspace(0, 1, H, dtype=np.float32)[:, None].repeat(W, 1)      # 0 أعلى، 0.5 الأفق
u = np.linspace(0, 1, W, endpoint=False, dtype=np.float32)[None].repeat(H, 0)
def clouds(seed, fx, fy):
    r = np.random.default_rng(seed); a = np.zeros((H, W), np.float32); amp = 1.0; tot = 0
    for o in range(5):
        gx, gy = fx * 2 ** o, fy * 2 ** o
        n = r.random((gy + 1, gx), dtype=np.float32); n = np.concatenate([n, n[:, :1]], 1)
        a += amp * cv2.resize(n, (W, H), interpolation=cv2.INTER_CUBIC); tot += amp; amp *= .5
    return a / tot
def disc(cu, cv, rad):
    du = (np.abs(u - cu) + .5) % 1 - .5
    return np.hypot((np.abs(u - cu)) * 2 * np.cos((cv - .5) * np.pi), v - cv) / rad
# غروب
s = ramp(v, [(0, (70, 62, 140)), (.22, (128, 84, 168)), (.36, (226, 116, 142)), (.45, (255, 158, 104)), (.50, (255, 206, 132)), (.56, (246, 170, 120)), (1, (150, 90, 90))])
c = np.clip((clouds(3, 5, 9) - .52) * 5, 0, 1) * np.clip((.50 - v) / .12, 0, 1) * np.clip(v / .15, 0, 1)
lit = ramp(v, [(0, (190, 130, 190)), (.30, (255, 168, 150)), (.46, (255, 226, 170)), (1, (255, 226, 170))])
s = s * (1 - c[..., None] * .75) + lit * c[..., None] * .75
for cu in (.5, .0, 1.0):      # الشمس أمام أول الطريق وخلفه: الحلبات تلتف
    d = disc(cu, .455, .035); s += np.exp(-np.maximum(d - 1, 0) * .55)[..., None] * np.array([.35, .24, .10]); s = np.where((d < 1)[..., None], [1, .95, .74], s)
# ليل
n = ramp(v, [(0, (9, 14, 48)), (.25, (17, 28, 84)), (.42, (38, 62, 138)), (.50, (84, 118, 190)), (.58, (50, 76, 140)), (1, (16, 24, 60))])
c = np.clip((clouds(8, 4, 8) - .54) * 4, 0, 1) * np.clip((.5 - v) / .1, 0, 1)
n = n * (1 - c[..., None] * .5) + np.array([.24, .33, .60]) * c[..., None] * .5
st = np.zeros((H, W), np.float32)
for _ in range(520):
    y = int(rng.uniform(.04, .44) * H); x = int(rng.integers(3, W - 3)); r = rng.choice([0, 0, 0, 1])
    cv2.circle(st, (x, y), int(r), float(rng.uniform(.5, 1)), -1, cv2.LINE_AA)
n += (cv2.GaussianBlur(st, (0, 0), .8) * 1.3 * (1 - c * .8))[..., None] * np.array([.9, .95, 1])
for cu in (.44, .94):
    d = disc(cu, .30, .042); n += np.exp(-np.maximum(d - 1, 0) * .8)[..., None] * np.array([.16, .20, .28])
    crater = np.clip(clouds(21, 40, 22) - .5, 0, 1) * .5
    n = np.where((d < 1)[..., None], np.array([.95, .96, .88]) - crater[..., None], n)
for k, im in (("sunset", s), ("night", n)):
    im = inv(np.clip(im, 0, 1), k)
    im += (rng.random(im.shape) - .5) / 255 * 1.5
    Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)).save("assets/sky_%s.webp" % k, quality=82, method=6)
hor = {k: inv(np.array([[c]]) / 255., k)[0, 0] for k, c in (("sunset", (246, 178, 128)), ("night", (52, 80, 148)))}
print({k: ["%.3f" % x for x in q] for k, q in hor.items()})
