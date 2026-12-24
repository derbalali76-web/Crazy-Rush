"""أيقونات التطبيق من التصميم الأصلي (assets/icon/icon_original_1254.png). python3 tools/make_icon.py
الأيقونة المتكيفة في أندرويد لا يظهر منها إلا الوسط (72 من 108)، فيُصغَّر التصميم ليظهر كله وتُمدّ خلفيته تحت القصّ."""
import os, math
import cairocffi as C
import cv2
import numpy as np
from PIL import Image, ImageDraw

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'icon')
SRC = Image.open(os.path.join(R, 'icon_original_1254.png')).convert('RGB')
N = SRC.width


def rr_mask(inset, rad, k=1):
    m = Image.new('L', (N * k, N * k))
    ImageDraw.Draw(m).rounded_rectangle((inset * k, inset * k, (N - 1 - inset) * k, (N - 1 - inset) * k), rad * k, fill=255)
    return np.array(m.resize((N, N), Image.LANCZOS) if k > 1 else m)


def extended(pad):
    """التصميم بلا إطاره الذهبي، وخلفيته ممتدة بانعكاس حوافه ثم تنعيمها."""
    im = np.array(SRC)
    logo = Image.new('L', (N, N))
    ImageDraw.Draw(logo).polygon([(300, 165), (318, 95), (372, 38), (560, 14), (800, 4), (842, 6), (858, 24), (905, 20), (962, 62), (968, 130), (948, 190), (880, 220), (870, 300), (368, 342), (258, 268)], fill=255)
    logo = np.array(logo) > 127
    frame = rr_mask(30, 292) > 127                 # داخل الإطار الذهبي
    clean = im.copy()                              # الخلفية بلا شعار: منها تُمدّ الحواف
    k = 8
    sm = cv2.resize(im, (N // k, N // k), interpolation=cv2.INTER_AREA)
    hole = cv2.dilate((logo | ~frame).astype(np.uint8), np.ones((17, 17), np.uint8))
    sm = cv2.inpaint(sm, cv2.resize(hole, (N // k, N // k), interpolation=cv2.INTER_NEAREST), 4, cv2.INPAINT_TELEA)
    sm = cv2.resize(cv2.GaussianBlur(sm, (0, 0), 2), (N, N), interpolation=cv2.INTER_CUBIC)
    clean[hole > 0] = sm[hole > 0]
    inner = frame
    big = np.zeros((N + 2 * pad, N + 2 * pad, 3), np.uint8); big[pad:-pad, pad:-pad] = im
    ok = np.zeros(big.shape[:2], bool); ok[pad:-pad, pad:-pad] = inner
    dist, lab = cv2.distanceTransformWithLabels((~ok).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    ys, xs = np.nonzero(ok)
    ly = np.zeros(lab.max() + 1, np.int32); lx = ly.copy()
    ly[lab[ok]] = ys; lx[lab[ok]] = xs
    Y, X = np.mgrid[0:big.shape[0], 0:big.shape[1]]
    by, bx = ly[lab], lx[lab]
    ry = np.clip(2 * by - Y, 0, big.shape[0] - 1); rx = np.clip(2 * bx - X, 0, big.shape[1] - 1)
    bad = ~ok[ry, rx]; ry[bad] = by[bad]; rx[bad] = bx[bad]
    big2 = np.zeros_like(big); big2[pad:-pad, pad:-pad] = clean
    fill = big2[ry, rx]
    soft = cv2.GaussianBlur(fill, (0, 0), 14)
    w = np.clip(dist / 26.0, 0, 1)[..., None]
    lg = np.zeros(big.shape[:2], np.uint8); lg[pad:-pad, pad:-pad] = logo * 255
    a = np.maximum(ok * 255.0, lg)
    a = np.maximum(cv2.GaussianBlur(a, (0, 0), 1.2), 0)[..., None] / 255.0
    out = big * a + (fill * (1 - w) + soft * w) * (1 - a)
    return Image.fromarray(out.clip(0, 255).astype(np.uint8))


def layers():
    """طبقتان حقيقيتان: الرسم في الأمامية، وخلفية من ألوانه بأشعة سرعة داخل دائرة كاملة.
    الهاتف العادي يقص الوسط (72 من 108) فلا يرى طرف الدائرة، والواجهة التي ترسم الطبقات كاملة بلا قص (كما ظهر على هاتف علي) تراها أيقونة دائرية نظيفة."""
    s, down = 0.226, 8.0
    pad = int((432 / s - N) / 2) + 60
    e = np.array(extended(pad)).astype(np.float32)
    M = e.shape[0]
    c = M / 2.0
    # الأمامية: ما داخل الإطار الذهبي بحافة ذائبة + الشعار كاملًا
    ins = np.zeros((M, M), np.uint8); ins[pad:-pad, pad:-pad] = rr_mask(58, 262)
    ins = cv2.GaussianBlur(ins, (0, 0), 14).astype(np.float32)
    lg = Image.new('L', (N, N))
    ImageDraw.Draw(lg).polygon([(300, 165), (318, 95), (372, 38), (560, 14), (800, 4), (842, 6), (858, 24), (905, 20), (962, 62), (968, 130), (948, 190), (880, 220), (870, 300), (368, 342), (258, 268)], fill=255)
    lm = np.zeros((M, M), np.uint8); lm[pad:-pad, pad:-pad] = np.array(lg)
    al = np.maximum(ins, cv2.GaussianBlur(lm, (0, 0), 1.2).astype(np.float32))
    # الخلفية: امتداد مذاب حول الرسم ثم أشعة زرقاء
    near = cv2.resize(cv2.GaussianBlur(cv2.resize(e, (M // 4, M // 4), interpolation=cv2.INTER_AREA), (0, 0), 7), (M, M), interpolation=cv2.INTER_CUBIC)
    Y, X = np.mgrid[0:M, 0:M].astype(np.float32)
    r = np.hypot(X - c, Y - c) * s
    k = np.clip((r - 141) / 22.0, 0, 1)[..., None]; k = k * k * (3 - 2 * k)
    ray = np.sin(np.arctan2(Y - c, X - c) * 16.0)
    ray = np.clip(ray * 5.0, -1, 1)[..., None]
    v = np.clip((Y - c) * s / 432 + 0.5, 0, 1)[..., None]
    blue = np.float32([66, 170, 255]) * (1 - v) + np.float32([28, 74, 214]) * v
    burst = np.clip(blue * (1.0 + 0.10 * ray) + 8 * np.maximum(ray, 0), 0, 255)
    bg = near * (1 - k) + burst * k
    h = 216 / s
    def crop(z, dy):
        t = np.float32([[1, 0, -(c - h)], [0, 1, -(c - h) + dy / s]])
        z = cv2.warpAffine(z, t, (round(2 * h), round(2 * h)), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        return cv2.resize(z, (432, 432), interpolation=cv2.INTER_AREA)
    fg = np.dstack([crop(e, down), crop(al, down)])
    return Image.fromarray(np.clip(fg, 0, 255).astype(np.uint8), 'RGBA'), Image.fromarray(np.clip(crop(bg, down), 0, 255).astype(np.uint8), 'RGB')


def disc(size, k=4):
    m = Image.new('L', (size * k, size * k)); ImageDraw.Draw(m).ellipse((0, 0, size * k - 1, size * k - 1), fill=255)
    return m.resize((size, size), Image.LANCZOS)


def adaptive():
    fg, bg = layers()
    fg.save(os.path.join(R, 'adaptive_fg_432.png'))
    b = bg.convert('RGBA'); b.putalpha(disc(432)); b.save(os.path.join(R, 'adaptive_bg_432.png'))


def legacy():
    """أيقونة الأجهزة القديمة: الدائرة نفسها التي يراها الجهاز الحديث، بلا إطار."""
    fg, bg = layers()
    a = bg.convert('RGBA'); a.alpha_composite(fg); a = a.crop((72, 72, 360, 360)).resize((192, 192), Image.LANCZOS)
    a.putalpha(disc(192)); a.save(os.path.join(R, 'main_192.png'))
    e = extended(40); e.crop((26, 26, e.width - 26, e.height - 26)).resize((512, 512), Image.LANCZOS).save(os.path.join(R, 'icon_512.png'))


def mono():
    """رأس ثعلب بنظارة سباق بلون واحد (أيقونات أندرويد الملوّنة بلون الخلفية)."""
    k = 4
    s = C.ImageSurface(C.FORMAT_ARGB32, 432 * k, 432 * k); c = C.Context(s); c.scale(k, k); c.translate(216, 222); c.scale(0.86, 0.86)
    c.set_source_rgb(1, 1, 1); c.set_line_join(C.LINE_JOIN_ROUND); c.set_line_cap(C.LINE_CAP_ROUND)
    c.move_to(-104, -138)
    for p in ((-78, -112, -52, -84, -36, -76), (-14, -82, 14, -82, 36, -76), (52, -84, 78, -112, 104, -138), (116, -92, 116, -40, 102, 2), (118, 14, 126, 24, 132, 40), (96, 44, 74, 66, 52, 88), (34, 106, 16, 116, 0, 116), (-16, 116, -34, 106, -52, 88), (-74, 66, -96, 44, -132, 40), (-126, 24, -118, 14, -102, 2), (-116, -40, -116, -92, -104, -138)):
        c.curve_to(*p)
    c.set_line_width(14); c.stroke_preserve(); c.fill()
    c.set_operator(C.OPERATOR_DEST_OUT)
    for q in (-1, 1):                              # عدستا النظارة
        c.save(); c.translate(q * 44, -14); c.rotate(q * 0.10); c.scale(1.12, 0.92); c.arc(0, 0, 36, 0, 7); c.restore(); c.fill()
    c.set_line_width(13); c.move_to(-10, -18); c.line_to(10, -18); c.stroke()
    for q in (-1, 1):
        c.move_to(q * 84, -22); c.line_to(q * 122, -34); c.stroke()
    c.set_line_width(9); c.move_to(-34, 74); c.curve_to(-14, 92, 14, 92, 34, 74); c.stroke()
    c.save(); c.translate(0, 58); c.scale(1.35, 0.9); c.arc(0, 0, 12, 0, 7); c.restore(); c.fill()
    c.set_operator(C.OPERATOR_OVER)
    for q in (-1, 1):                              # لمعة داخل العدسة
        c.save(); c.translate(q * 44 - 10, -24); c.rotate(-0.6); c.scale(1.9, 0.75); c.arc(0, 0, 8, 0, 7); c.restore(); c.fill()
    a = np.frombuffer(bytes(s.get_data()), np.uint8).reshape(432 * k, 432 * k, 4)[..., 3]
    im = Image.new('RGBA', (432 * k, 432 * k), (255, 255, 255, 0)); im.putalpha(Image.fromarray(a.copy()))
    im.resize((432, 432), Image.LANCZOS).save(os.path.join(R, 'adaptive_mono_432.png'))


def boot():
    """شاشة الإقلاع: شعار اللعبة على لون القائمة بدل شعار المحرك."""
    w, h = 1600, 720
    c = Image.new('RGB', (w, h), (13, 26, 74))
    g = Image.new('L', (w, h)); ImageDraw.Draw(g).ellipse((w / 2 - 520, h / 2 - 330, w / 2 + 520, h / 2 + 330), fill=150)
    g = Image.fromarray(cv2.GaussianBlur(np.array(g), (0, 0), 90))
    c.paste(Image.new('RGB', (w, h), (44, 88, 214)), (0, 0), g)
    l = Image.open(os.path.join(R, '..', 'ui', 'hud', 'logo.png')).convert('RGBA'); l = l.resize((720, round(720 * l.height / l.width)), Image.LANCZOS)
    c.paste(l, ((w - l.width) // 2, (h - l.height) // 2), l)
    c.save(os.path.join(R, 'boot.png'))


adaptive(); legacy(); mono(); boot()
