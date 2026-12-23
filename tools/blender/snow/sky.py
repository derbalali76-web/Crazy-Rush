"""سماء ليل قطبي (panorama 2:1): نجوم، شفق أخضر وبنفسجي، قمر، وسلسلة جبال مثلجة عند الأفق."""
import numpy as np, cv2, os, math
O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/snow"); W, H = 2048, 1024; r = np.random.default_rng(7)
v = np.linspace(0, 1, H, dtype=np.float32)[:, None]; el = np.clip((.5 - v) * 2, 0, 1)
K = [(0, (150, 196, 246)), (.10, (96, 150, 232)), (.30, (44, 86, 190)), (.65, (22, 44, 128)), (1, (14, 26, 88))]
im = np.stack([np.interp(el[:, 0], [k[0] for k in K], [k[1][c] for k in K]) for c in range(3)], 1).astype(np.float32)[:, None, :].repeat(W, 1)
st = np.zeros((H, W), np.uint8)
for i in range(900): x, y = int(r.integers(0, W)), int(r.integers(0, 440)); cv2.circle(st, (x, y), 1 if r.random() < .93 else 2, int(r.integers(90, 255)), -1, cv2.LINE_AA)
im += st[..., None] * .75
def tile(n, seed):   # ضجيج دوري على العرض
    q = np.random.default_rng(seed); a = q.random(n).astype(np.float32); a = np.r_[a, a[:4]]; x = np.arange(W) / W * n; i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f); return a[i] * (1 - f) + a[i + 1] * f
yy = np.arange(H, dtype=np.float32)[:, None]; aur = np.zeros((H, W, 3), np.float32)
for j, (y0, amp, hh, c0, c1, op) in enumerate(((330, 90, 190, (60, 255, 170), (90, 120, 255), .95), (250, 70, 170, (70, 240, 220), (190, 80, 255), .75), (395, 50, 120, (90, 255, 190), (60, 190, 255), .6))):
    base = y0 + (tile(5, 11 + j) - .5) * 2 * amp + (tile(17, 31 + j) - .5) * 30; ray = .45 + .55 * tile(150, 51 + j) * (.5 + .8 * tile(37, 71 + j)); env = np.clip((tile(6, 91 + j) - .22) * 2.2, 0, 1)
    u = (base - yy) / (hh * (.7 + .6 * tile(29, 5 + j))); a = np.where(u < 0, np.exp(-(u * 9) ** 2), np.clip(1 - u, 0, 1) ** 1.7) * ray * env * op; t = np.clip(u, 0, 1)[..., None]; aur += a[..., None] * (np.array(c0) * (1 - t) + np.array(c1) * t)
aur = cv2.GaussianBlur(aur, (0, 0), 2.2); im = im * (1 - np.clip(aur.max(2) / 255, 0, 1)[..., None] * .45) + aur * .85
mx, my = 1500, 250; g = np.zeros((H, W), np.uint8); cv2.circle(g, (mx, my), 40, 255, -1, cv2.LINE_AA); im += cv2.GaussianBlur(g, (0, 0), 46)[..., None] * np.array((.55, .75, 1.)) * 1.4; im = im * (1 - g[..., None] / 255.) + g[..., None] / 255. * np.array((250, 250, 238))
for (dx, dy, q) in ((-12, -10, 8), (10, 6, 11), (4, -20, 5), (-14, 16, 6)): cv2.circle(im, (mx + dx, my + dy), q, (226, 230, 232), -1, cv2.LINE_AA)
# جبال: خط قمم متعدد الأوكتافات، وأوجه مضاءة/مظللة تنحدر من الحواف
def fold(n, seed): return 1 - np.abs(tile(n, seed) * 2 - 1)
xx = np.arange(W)
for layer, (h0, hh, lit, sh, hz, n) in enumerate(((514, 150, (206, 224, 255), (104, 138, 214), .42, 9), (517, 92, (232, 243, 255), (112, 150, 224), .16, 15))):
    prof = np.zeros(W, np.float32); a = 1.
    for o in range(6): prof += a * fold(n * 2 ** o, 200 + layer * 20 + o) ** 1.25; a *= .46
    prof = (prof - prof.min()) / (prof.max() - prof.min()); top = h0 - hh * (.22 + .78 * prof)
    # سفوح: كل خط ينحدر مائلًا فيرث ميل القمة التي فوقه، مع أخاديد
    d = np.gradient(np.convolve(np.r_[prof[-8:], prof, prof[:8]], np.hanning(11) / np.hanning(11).sum(), "same")[8:-8]); y0 = int(top.min()); field = np.zeros((h0 - y0 + 6, W), np.float32); cur = d / np.abs(d).max()
    for k in range(field.shape[0]):
        w = tile(23 * (1 + layer), 300 + layer) * .5 + tile(61, 330 + layer) * .5; sx = (xx - np.sign(cur) * .9 + (w - .5) * 1.6) % W; cur = np.interp(sx, np.r_[xx, W], np.r_[cur, cur[0]]).astype(np.float32); field[k] = cur
    field = cv2.GaussianBlur(field, (0, 0), 1.0); f = np.clip(field * 7 * -1 + .5, 0, 1)[..., None]; yk = np.arange(y0, y0 + field.shape[0])[:, None]
    al = np.clip(yk - top[None] + .5, 0, 1)[..., None]; dep = np.clip((yk - top[None]) / hh, 0, 1)[..., None]; col = np.array(sh) * (1 - f) + np.array(lit) * f; hzz = np.clip(hz + dep * .45, 0, 1); col = col * (1 - hzz) + np.array((122, 168, 238)) * hzz
    im[y0:y0 + field.shape[0]] = im[y0:y0 + field.shape[0]] * (1 - al) + col * al
im[H // 2 + 4:] = (118, 160, 232); im = im.clip(0, 255).astype(np.uint8)
cv2.imwrite(f"{O}/sky.webp", im[:, :, ::-1], [cv2.IMWRITE_WEBP_QUALITY, 92]); cv2.imwrite("/tmp/sky.jpg", im[100:560, :, ::-1])
