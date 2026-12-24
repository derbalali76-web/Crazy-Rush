"""صور متجر الأزياء رُسمت والبطاقة الأولى «مختارة» (بنفسجي متوهج). نعيدها بطاقة عادية زرقاء مثل جاراتها،
والاختيار يرسمه المتجر نفسه. python3 tools/unlight_cards.py مجلد_الأصل"""
import re, sys
import numpy as np, cv2
SRC = sys.argv[1]
code = open('scripts/ui/CostumeStoreScreen.gd').read()
C = {m[0]: eval(m[1]) for m in re.findall(r'"(\w+)": (\[\[\[.*?\]\]\]),', code)}
rects = {'fox': ((1022, 222, 248, 236), (1291, 222, 248, 236))}
for n, (cx, cy) in C.items():
    rects[n] = ((cx[0][0], cy[0][0], cx[0][1], cy[0][1]), (cx[1][0], cy[0][0], cx[1][1], cy[0][1]))
G = 15
def strip_top(a):
    """أول صف من الشريط الداكن أسفل الصورة"""
    h, w = a.shape[:2]
    g = a[:, int(w * .12):int(w * .30)].astype(np.float32)
    r = a[:, int(w * .72):int(w * .88)].astype(np.float32)
    flat = [max(g[y].std(0).max(), r[y].std(0).max()) for y in range(h)]
    for y in range(int(h * .5), h - 12):
        if max(flat[y:y + 10]) < 9:
            return y
    return int(h * .66)
for n, (r1, r2) in rects.items():
    im = cv2.imread(f'{SRC}/cs_{n}.webp', cv2.IMREAD_UNCHANGED)
    al = im[:, :, 3:] if im.shape[2] == 4 else None
    im = im[:, :, :3].copy()
    x, y, w, h = r1; x2, y2, w2, h2 = r2
    a = im[y - G:y + h + G, x - G:x + w + G].copy()
    b = cv2.resize(im[y2 - G:y2 + h2 + G, x2 - G:x2 + w2 + G], (a.shape[1], a.shape[0]), interpolation=cv2.INTER_AREA)
    ya, yb = strip_top(a), strip_top(b)
    hsv = cv2.cvtColor(a.astype(np.float32) / 255, cv2.COLOR_BGR2HSV)
    H, S, V = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    hi = np.full(H.shape, 316.0 if n not in ('lulu', 'bibo') else 311.0)
    ww, hh = a.shape[1], a.shape[0]
    if n == 'lulu':
        hi[:, int(ww * .73):] = 338
    if n == 'bibo':
        hi[int(hh * .50):ya, int(ww * .66):] = 334
    if n == 'sosu':
        hi[:, :int(ww * .30)] = 340; hi[:, int(ww * .70):] = 340
    cand = ((H > 246) & (H < hi) & (S > .42) & (V > .16)).astype(np.uint8)
    if n == 'sosu':      # بقع الخلفية بين الريش معزولة عن الإطار
        lone = cand.copy(); lone[:, int(ww * .30):int(ww * .70)] = 0
    cnt, lab = cv2.connectedComponents(cand, connectivity=4)
    keep = np.zeros_like(cand)
    ring = np.zeros_like(cand); ring[G + 10:ya - 2, G + 10:G + 26] = 1; ring[G + 10:ya - 2, -G - 26:-G - 10] = 1; ring[G + 10:G + 26, G + 10:-G - 10] = 1
    for k in np.unique(lab[(ring > 0) & (cand > 0)]):
        if (lab == k).sum() > 60:
            keep[lab == k] = 1
    if n == 'sosu':
        keep |= lone
    small = cv2.morphologyEx(keep, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    m = cv2.GaussianBlur(cv2.dilate(small, np.ones((3, 3), np.uint8)).astype(np.float32), (0, 0), 1.3)
    soft = ((H > 236) & (H < hi + 14)).astype(np.float32)      # حواف الشخصية: لا نصبغ إلا ما فيه بنفسجي
    m = m * np.maximum(soft, 0.0)
    m = cv2.GaussianBlur(m, (0, 0), .7)[..., None]
    t = np.clip((H - 262) / 46.0, 0, 1)
    nh = 226 - 14 * t
    blue = cv2.cvtColor(np.dstack([nh, np.clip(S * 1.0, 0, 1), np.clip(V * (0.98 - .10 * t), 0, 1)]).astype(np.float32), cv2.COLOR_HSV2BGR) * 255
    pic = a * (1 - m) + blue * m
    mask = np.zeros(a.shape[:2], np.uint8)
    R = 30; I = G + 8
    cv2.rectangle(mask, (I + R, I), (a.shape[1] - I - R, ya), 255, -1, cv2.LINE_AA)
    cv2.rectangle(mask, (I, I + R), (a.shape[1] - I, ya), 255, -1, cv2.LINE_AA)
    for cx in (I + R, a.shape[1] - I - R):
        cv2.circle(mask, (cx, I + R), R, 255, -1, cv2.LINE_AA)
    mk = cv2.GaussianBlur(mask.astype(np.float32) / 255, (0, 0), 1.2)
    mk[ya + 1:] = 0
    out = b.astype(np.float32)
    if ya > yb:      # شريط جارتها أعلى: أزحه إلى مكانه
        out[yb:ya] = out[yb - 1:yb]
    out = out * (1 - mk[..., None]) + pic * mk[..., None]
    # وصل ناعم مع الخلفية حول البطاقة
    e = np.zeros(a.shape[:2], np.float32); e[3:-3, 3:-3] = 1; e = cv2.GaussianBlur(e, (0, 0), 1.6)[..., None]
    im[y - G:y + h + G, x - G:x + w + G] = np.clip(a * (1 - e) + out * e, 0, 255).astype(np.uint8)
    # بقايا التوهج الوردي خارج الإطار
    for xa, xb in ((max(x - 40, 0), x - G + 4), (x + w + G - 4, x2 - 3)):
        if xb - xa < 3:
            continue
        z = im[y - 8:y + h + 10, xa:xb].astype(np.float32) / 255
        q = cv2.cvtColor(z, cv2.COLOR_BGR2HSV)
        warm = np.clip((q[..., 0] - 244) / 12, 0, 1) + (q[..., 0] < 60)
        warm = cv2.GaussianBlur(np.clip(warm, 0, 1).astype(np.float32), (0, 0), 1.0)[..., None]
        cold = cv2.cvtColor(np.dstack([np.full(q.shape[:2], 228, np.float32), np.clip(q[..., 1] * 1.1 + .15, 0, .95), q[..., 2] * .72]), cv2.COLOR_HSV2BGR)
        im[y - 8:y + h + 10, xa:xb] = (np.clip(z * (1 - warm) + cold * warm, 0, 1) * 255).astype(np.uint8)
    if al is not None:
        im = np.dstack([im, al])
    cv2.imwrite(f'assets/ui/cs_{n}.webp', im, [cv2.IMWRITE_WEBP_QUALITY, 93])
    print(n, ya, yb)
