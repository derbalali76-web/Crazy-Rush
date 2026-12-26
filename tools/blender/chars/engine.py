"""محرك نحت الشخصيات: أشكال SDF -> شبكة مبسطة + نسيج مرسوم (ألوان، شعارات، ظل تلامس). الوحدات سنتيمتر، z لأعلى، +y أمام."""
import ctypes, os, subprocess, tempfile
import numpy as np, cv2
from skimage.measure import marching_cubes
from scipy import ndimage as ndi
import fast_simplification as fsim
f32 = np.float32
INF = 1e6


def hexc(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], f32)


def rotm(r):
    rx, ry, rz = np.radians(r); cx, sx, cy, sy, cz, sz = np.cos(rx), np.sin(rx), np.cos(ry), np.sin(ry), np.cos(rz), np.sin(rz)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]); Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]); Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return (Z @ Y @ X).astype(f32)


class Node:
    def __init__(s, f, lo, hi): s.f, s.lo, s.hi = f, np.array(lo, f32), np.array(hi, f32)
    def __call__(s, P): return s.f(P)


def _box(c, e): c = np.array(c, f32); e = np.array(e, f32); return c - e, c + e


def ell(c, r, rot=None):
    c = np.array(c, f32); r = np.array(r if np.ndim(r) else [r] * 3, f32); R = rotm(rot) if rot is not None else None
    def f(P):
        q = P - c
        if R is not None: q = q @ R
        k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
        return np.where(k0 > 1e-4, k0 * (k0 - 1) / np.maximum(k1, 1e-6), -r.min())
    e = r if R is None else np.abs(R) @ r
    return Node(f, *_box(c, e))


def chain(pts, rs, flat=None, close=False):
    """كبسولات متصلة بأنصاف أقطار متغيرة. flat=(محور، نسبة): مقطع مفلطح على ذلك المحور."""
    p = np.array(pts, f32); r = np.array(rs if np.ndim(rs) else [rs] * len(p), f32)
    if close: p = np.vstack([p, p[:1]]); r = np.append(r, r[0])
    ax = None
    if flat is not None: ax = np.array(flat[0], f32); ax = ax / np.linalg.norm(ax); fk = 1.0 / flat[1]
    def f(P):
        best = None
        for i in range(len(p) - 1):
            a, b = p[i], p[i + 1]; ab = b - a; L2 = float(ab @ ab) + 1e-9
            t = np.clip(((P - a) @ ab) / L2, 0, 1); q = P - a - t[:, None] * ab
            if ax is not None: q = q + (q @ ax)[:, None] * (fk - 1) * ax
            d = np.linalg.norm(q, axis=1) - (r[i] + t * (r[i + 1] - r[i]))
            if ax is not None: d = d * (0.5 + 0.5 / fk)
            best = d if best is None else np.minimum(best, d)
        return best
    return Node(f, (p - r[:, None]).min(0), (p + r[:, None]).max(0))


def bez(pts, n=9):
    """منحنى ناعم يمر بالنقاط (Catmull-Rom)."""
    p = np.array(pts, float); q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []
    seg = len(p) - 1
    for i in range(seg):
        a, b, c, d = q[i:i + 4]
        for t in np.linspace(0, 1, max(2, n // seg + 1), endpoint=(i == seg - 1)):
            out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out, f32)


def curve(pts, rs, n=9, flat=None):
    q = bez(pts, n); u = np.linspace(0, len(rs) - 1, len(q)); return chain(q, np.interp(u, range(len(rs)), rs), flat)


def spike(a, b, r, bend=(0, 0, 0), flat=None, n=8, tip=.25, belly=.28):
    """خصلة شعر: تنتفخ قليلًا ثم تنتهي برأس مدبب."""
    a, b = np.array(a, float), np.array(b, float); m = (a + b) / 2 + np.array(bend, float); q = bez([a, m, b], n); u = np.linspace(0, 1, len(q))
    rr = r * np.where(u < belly, .88 + .12 * np.sin(u / belly * np.pi / 2), (1 - np.clip((u - belly) / (1 - belly), 0, 1) ** 1.35)); rr = np.maximum(rr, tip)
    return chain(q, rr, flat)


def box(c, h, r=1.0, rot=None):
    c = np.array(c, f32); h = np.array(h, f32); R = rotm(rot) if rot is not None else None
    def f(P):
        q = P - c
        if R is not None: q = q @ R
        q = np.abs(q) - (h - r); return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
    e = h if R is None else np.abs(R) @ h
    return Node(f, *_box(c, e))


def cyl(c, R0, h, r=.6, rot=None, R1=None, hole=0, sq=1.0):
    """أسطوانة/مخروط محوره z المحلي، نصف ارتفاع h، نصف قطر R0 أسفل وR1 أعلى. sq يفلطح المحور y."""
    c = np.array(c, f32); R = rotm(rot) if rot is not None else None; R1 = R0 if R1 is None else R1
    def f(P):
        q = P - c
        if R is not None: q = q @ R
        rad = np.sqrt(q[:, 0] ** 2 + (q[:, 1] / sq) ** 2); t = np.clip((q[:, 2] + h) / (2 * h), 0, 1); rr = R0 + t * (R1 - R0)
        a = (rad - rr) * (2 * h / np.hypot(2 * h, R1 - R0)); 
        if hole: a = np.maximum(a, -(rad - rr + hole))
        a = a + r; b = np.abs(q[:, 2]) - h + r
        return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - r
    m = max(R0, R1); e = np.array([m, m * max(sq, 1), h], f32); e = e if R is None else np.abs(R) @ e
    return Node(f, *_box(c, e))


def tor(c, R0, r, rot=None, sq=1.0, flat=1.0):
    """حلقة محورها z المحلي؛ sq يفلطح y، flat ارتفاع المقطع نسبة لسماكته."""
    c = np.array(c, f32); R = rotm(rot) if rot is not None else None
    def f(P):
        q = P - c
        if R is not None: q = q @ R
        a = np.sqrt(q[:, 0] ** 2 + (q[:, 1] / sq) ** 2) - R0; return np.hypot(a, q[:, 2] / flat) - r if flat == 1 else (np.hypot(a / r, q[:, 2] / (r * flat)) - 1) * r * min(1, flat)
    e = np.array([R0 + r, (R0 + r) * max(sq, 1), r * flat], f32); e = e if R is None else np.abs(R) @ e
    return Node(f, *_box(c, e))


def poly2(pts, x, y):
    p = np.array(pts, f32); d = np.full(len(x), INF, f32); s = np.ones(len(x), f32); n = len(p)
    for i in range(n):
        a, b = p[i], p[i - 1]; ex, ey = b - a; wx, wy = x - a[0], y - a[1]
        t = np.clip((wx * ex + wy * ey) / (ex * ex + ey * ey + 1e-9), 0, 1); d = np.minimum(d, (wx - ex * t) ** 2 + (wy - ey * t) ** 2)
        c1, c2, c3 = y >= a[1], y < b[1], ex * wy > ey * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)


def prism(pts, h, c=(0, 0, 0), rot=None, r=.4, puff=0.0):
    """مضلع (x,z محلي) بسماكة 2h على y المحلي. puff: يقوس السطح للخارج."""
    c = np.array(c, f32); R = rotm(rot) if rot is not None else None; p = np.array(pts, f32); m = np.abs(p).max()
    def f(P):
        q = P - c
        if R is not None: q = q @ R
        a = poly2(p, q[:, 0], q[:, 2]) + r; hh = h + (puff * np.clip(-a / (m * .5), 0, 1) ** .5 if puff else 0); b = np.abs(q[:, 1]) - hh + r
        return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - r
    e = np.array([np.abs(p[:, 0]).max(), h + puff, np.abs(p[:, 1]).max()], f32); e = e if R is None else np.abs(R) @ e
    return Node(f, *_box(c, e))


def star(R0, k=.48, n=5, a0=0): return [((R0 if i % 2 == 0 else R0 * k) * np.sin(i * np.pi / n + a0), (R0 if i % 2 == 0 else R0 * k) * np.cos(i * np.pi / n + a0)) for i in range(2 * n)]


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * h * k / 6


def U(*n, k=0.0):
    n = [x for x in n if x is not None]
    def f(P):
        d = n[0](P)
        for x in n[1:]: d = smin(d, x(P), k) if k > 0 else np.minimum(d, x(P))
        return d
    return Node(f, np.min([x.lo for x in n], 0) - k * .2, np.max([x.hi for x in n], 0) + k * .2)


def SUB(a, *b, k=0.0):
    def f(P):
        d = a(P)
        for x in b: d = -smin(-d, x(P), k) if k > 0 else np.maximum(d, -x(P))
        return d
    return Node(f, a.lo, a.hi)


def INT(a, *b, k=0.0):
    def f(P):
        d = a(P)
        for x in b: d = -smin(-d, -x(P), k) if k > 0 else np.maximum(d, x(P))
        return d
    lo, hi = a.lo.copy(), a.hi.copy()
    for x in b: lo, hi = np.maximum(lo, x.lo), np.minimum(hi, x.hi)
    return Node(f, lo - k * .2, hi + k * .2)


def OFF(a, d): return Node(lambda P: a(P) - d, a.lo - d, a.hi + d)
def MIR(a): 
    hx = max(abs(a.lo[0]), abs(a.hi[0])); lo, hi = a.lo.copy(), a.hi.copy(); lo[0], hi[0] = -hx, hx
    return Node(lambda P: a(np.c_[np.abs(P[:, 0]), P[:, 1:]]), lo, hi)
def FLIP(a):
    lo, hi = a.lo.copy(), a.hi.copy(); lo[0], hi[0] = -a.hi[0], -a.lo[0]; return Node(lambda P: a(P * np.array([-1, 1, 1], f32)), lo, hi)
def half(n, d):
    """نصف فراغ: داخل حيث n·p < d."""
    n = np.array(n, f32); n = n / np.linalg.norm(n); return Node(lambda P: P @ n - d, [-INF] * 3, [INF] * 3)
def slab(ax, a, b): return Node(lambda P: np.maximum(a - P[:, ax], P[:, ax] - b), [-INF] * 3, [INF] * 3)
def SHELL(a, t): return Node(lambda P: np.abs(a(P)) - t, a.lo - t, a.hi + t)
def XF(a, c=(0, 0, 0), t=(0, 0, 0), rot=None, s=1.0):
    """يدوّر/يكبّر الشكل حول c ثم ينقله بـ t."""
    c, t = np.array(c, f32), np.array(t, f32); R = rotm(rot) if rot is not None else np.eye(3, dtype=f32)
    s3 = np.array(s if np.ndim(s) else [s] * 3, f32)
    def f(P): return a(((P - c - t) @ R) / s3 + c) * s3.min()
    cor = np.array([[(a.lo, a.hi)[i][0], (a.lo, a.hi)[j][1], (a.lo, a.hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)]); q = ((cor - c) * s3) @ R.T + c + t
    return Node(f, q.min(0), q.max(0))
def WAVE(a, amp, freq, ax=0, by=2, ph=0.0):
    """تموّج القماش: إزاحة على المحور ax حسب المحور by."""
    def f(P):
        Q = P.copy(); Q[:, ax] -= amp * np.sin(P[:, by] * freq + ph); return a(Q) * .8
    lo, hi = a.lo.copy(), a.hi.copy(); lo[ax] -= amp; hi[ax] += amp; return Node(f, lo, hi)


# ------------------------------------------------------------------ الرسم
def _noise3(P, s, seed=0):
    rng = np.random.default_rng(seed); G = rng.random((32, 32, 32)).astype(f32); return ndi.map_coordinates(G, (P / s).T % 31, order=1, mode='wrap')


def noise(P, s, seed=0): return (_noise3(P, s, seed) + .5 * _noise3(P, s * .5, seed + 1) + .25 * _noise3(P, s * .25, seed + 2)) / 1.75


def cov(d, w=.12): return np.clip(.5 - d / (2 * w), 0, 1)[:, None]


class Paint:
    """طبقات لون فوق أساس. alpha: 1 مطفأ .. 0.5 لامع، أقل من 0.45 = يشع."""
    def __init__(s, base, gloss=.25): s.base, s.g, s.L = base, gloss, []
    def copy(s): q = Paint(s.base, s.g); q.L = list(s.L); return q
    def fill(s, node, col, gloss=None, w=.12):
        c = hexc(col); s.L.append(lambda P, N, C, A: (C + (c - C) * cov(node(P), w), A if gloss is None else A + (gloss - A) * cov(node(P), w)[:, 0])); return s
    def line(s, node, width, col, gloss=None, k=1.0, within=None):
        c = hexc(col)
        def f(P, N, C, A):
            m = cov(np.abs(node(P)) - width / 2, .1) * k
            if within is not None: m = m * cov(within(P), .1)
            return C + (c - C) * m, A if gloss is None else A + (gloss - A) * m[:, 0]
        s.L.append(f); return s
    def grad(s, ax, a, b, ca, cb, k=1.0):
        ca, cb = hexc(ca), hexc(cb)
        def f(P, N, C, A):
            t = np.clip((P[:, ax] - a) / (b - a), 0, 1); t = (t * t * (3 - 2 * t))[:, None]; g = ca + (cb - ca) * t; return C + (g - C) * k, A
        s.L.append(f); return s
    def mul(s, fn): s.L.append(lambda P, N, C, A: (C * np.clip(fn(P, N), 0, 3)[:, None], A)); return s
    def fur(s, amt=.10, sc=1.6, dirn=(0, 0, 1), seed=0):
        """ضربات فرو: ضجيج ممطوط على اتجاه الشعر."""
        d = np.array(dirn, f32); d = d / np.linalg.norm(d)
        def f(P, N, C, A):
            Q = P - (P @ d)[:, None] * d * .8; n = noise(Q, sc, seed); return C * (1 + amt * (n - .5) * 2)[:, None], A
        s.L.append(f); return s
    def strands(s, c0, amt=.22, freq=.9, seed=1):
        """خصلات شعر: خطوط لون حول مركز الرأس."""
        c0 = np.array(c0, f32)
        def f(P, N, C, A):
            q = P - c0; an = np.arctan2(q[:, 0], -q[:, 1] + 1e-3); n = np.sin(an * 14 * freq + 3 * noise(P, 9, seed)) * .5 + np.sin(an * 37 * freq + 5 * noise(P, 6, seed + 3)) * .5
            return C * (1 + amt * n)[:, None], A
        s.L.append(f); return s
    def decal(s, img, c, size, d=(0, 1, 0), up=(0, 0, 1), depth=14, gloss=None, glow=None, amin=.15, mirror=False):
        """صورة RGBA تُسقط باتجاه d على ما يواجهها حول c (العرض size[0]، الارتفاع size[1] سم)."""
        c = np.array(c, f32); d = np.array(d, f32); d /= np.linalg.norm(d); up = np.array(up, f32); r = np.cross(d, up); r /= np.linalg.norm(r); u = np.cross(r, d)
        H, W = img.shape[:2]; im = img.astype(f32) / 255
        def one(P, N, C, A, c, d, r, u, flip):
            q = P - c; x = (q @ r) / size[0] + .5; y = .5 - (q @ u) / size[1]
            if flip: x = 1 - x
            m = (N @ d > amin) & (np.abs(q @ d) < depth) & (x > 0) & (x < 1) & (y > 0) & (y < 1)
            if not m.any(): return C, A
            mx, my = (x[m] * (W - 1)).astype(f32), (y[m] * (H - 1)).astype(f32); n0 = len(mx); pad = -n0 % 4096
            s4 = cv2.remap(im, np.pad(mx, (0, pad)).reshape(-1, 4096), np.pad(my, (0, pad)).reshape(-1, 4096), cv2.INTER_LINEAR).reshape(-1, 4)[:n0]
            C, A = C.copy(), A.copy(); a = s4[:, 3:]; rgb = s4[:, :3]; C[m] = C[m] + (rgb - C[m]) * a
            if gloss is not None: A[m] = A[m] + (gloss - A[m]) * a[:, 0]
            if glow is not None: A[m] = A[m] + (glow - A[m]) * a[:, 0]
            return C, A
        def f(P, N, C, A):
            C, A = one(P, N, C, A, c, d, r, u, False)
            if mirror: M = np.array([-1, 1, 1], f32); C, A = one(P, N, C, A, c * M, d * M, -r * M, u * M, True)
            return C, A
        s.L.append(f); return s
    def __call__(s, P, N):
        C = np.tile(hexc(s.base), (len(P), 1)) if isinstance(s.base, str) else s.base(P, N); A = np.full(len(P), 1 - s.g * .5, f32)
        for l in s.L: C, A = l(P, N, C, A)
        return C, A


GLOW = .10          # ألفا الشيء المشع (0 أقوى .. 0.44)
class Part:
    """mesh: دالة تعيد (نقاط، نواظم، مثلثات، مواضع الأوزان) لقطعة قماش رقيقة بشبكة منتظمة بدل النحت. ao: قوة ظل التلامس. extra: قطع ملحقة (البطانة)."""
    def __init__(s, name, node, paint, bone, h=1.0, w=1.0, tex=1.0, hide=1.2, keep=False, mesh=None, ao=1.0, extra=()):
        s.mesh, s.ao, s.extra = mesh, ao, list(extra)
        s.name, s.node, s.paint, s.bone, s.h, s.w, s.tex, s.hide, s.keep = name, node, paint if isinstance(paint, Paint) else Paint(paint), bone, h, w, tex, hide, keep


# ------------------------------------------------------------------ البناء
_C = r'''
#include <math.h>
#include <string.h>
void raster(int T,int n,const float*uv,const float*pos,const float*nor,const int*pid,float*outp,float*outn,int*outid){
 for(int t=0;t<n;t++){const float*u=uv+t*6;float x0=u[0]*T-.5f,y0=u[1]*T-.5f,x1=u[2]*T-.5f,y1=u[3]*T-.5f,x2=u[4]*T-.5f,y2=u[5]*T-.5f;
  float A=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0);if(fabsf(A)<1e-7f)continue;
  int ax=(int)floorf(fminf(x0,fminf(x1,x2))-1),bx=(int)ceilf(fmaxf(x0,fmaxf(x1,x2))+1),ay=(int)floorf(fminf(y0,fminf(y1,y2))-1),by=(int)ceilf(fmaxf(y0,fmaxf(y1,y2))+1);
  if(ax<0)ax=0;if(ay<0)ay=0;if(bx>T-1)bx=T-1;if(by>T-1)by=T-1;
  for(int y=ay;y<=by;y++)for(int x=ax;x<=bx;x++){float a=((x1-x)*(y2-y)-(x2-x)*(y1-y))/A,b=((x2-x)*(y0-y)-(x0-x)*(y2-y))/A,c=1-a-b;
   float m=fminf(a,fminf(b,c));int k=y*T+x;if(m<-0.0f){ if(m<-.35f||outid[k]>=0)continue; float s=0;a=a<0?0:a;b=b<0?0:b;c=c<0?0:c;s=a+b+c;a/=s;b/=s;c/=s; }
   for(int j=0;j<3;j++){outp[k*3+j]=a*pos[t*9+j]+b*pos[t*9+3+j]+c*pos[t*9+6+j];outn[k*3+j]=a*nor[t*9+j]+b*nor[t*9+3+j]+c*nor[t*9+6+j];}
   outid[k]=(m<0)?(outid[k]>=0?outid[k]:pid[t]):pid[t];}}}
'''
def _lib():
    so = os.path.join(tempfile.gettempdir(), 'crchar_raster.so')
    if not os.path.exists(so):
        c = so[:-3] + '.c'; open(c, 'w').write(_C); subprocess.check_call(['gcc', '-O3', '-march=native', '-shared', '-fPIC', c, '-o', so, '-lm'])
    return ctypes.CDLL(so)


def grid_eval(node, lo, hi, h):
    n = np.maximum(np.ceil((hi - lo) / h).astype(int) + 1, 2); ax = [lo[i] + np.arange(n[i], dtype=f32) * h for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3); out = np.empty(len(G), f32)
    for i in range(0, len(G), 400000): out[i:i + 400000] = node(G[i:i + 400000])
    return out.reshape(n), lo


def gradn(node, P, e=.25):
    o = np.eye(3, dtype=f32) * e; g = np.stack([node(P + o[i]) - node(P - o[i]) for i in range(3)], 1); return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)


def mesh_part(p, tris):
    if p.name == 'hatcone': p.h = 3.4          # شبكة خشنة منتظمة: التبسيط كان يلغي انحناء القبعة
    lo, hi = p.node.lo - 2 * p.h, p.node.hi + 2 * p.h; V, o = grid_eval(p.node, lo, hi, p.h)
    v, f, _, _ = marching_cubes(V, 0.0, spacing=(p.h,) * 3); v = (v + o).astype(f32); f = f[:, ::-1].astype(np.int32)
    return v, f


def finish_part(p, v, f, tris, others):
    if others:          # حذف المدفون داخل قطع أخرى
        d = np.full(len(v), INF, f32)
        for q in others:
            m = np.all((v > q.node.lo - 1) & (v < q.node.hi + 1), 1)
            if m.any(): d[m] = np.minimum(d[m], q.node(v[m]))
        hid = d < -p.hide; keep = ~hid[f].all(1); f = f[keep]
        if len(f) == 0: return None
        u, inv = np.unique(f, return_inverse=True); v = v[u]; f = inv.reshape(-1, 3).astype(np.int32)
    if len(f) > tris: v, f = fsim.simplify(v, f, target_count=int(tris), agg=3 if fixed(p) else 6)
    if len(f) > tris * 1.3: v, f = fsim.simplify(v.astype(f32), f.astype(np.int32), target_count=int(tris), agg=8); v = v.astype(f32); f = f.astype(np.int32)
    for _ in range(2):          # إعادة النقاط إلى السطح الحقيقي
        n = gradn(p.node, v); v = v - n * np.clip(p.node(v), -.8, .8)[:, None]
    n = gradn(p.node, v, .35)
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; fn = np.cross(b - a, c - a); ar = np.linalg.norm(fn, axis=1); ok = ar > 1e-5; f = f[ok]; fn = fn[ok]
    flip = (fn * (n[f].mean(1))).sum(1).mean() < 0
    if flip: f = f[:, ::-1]
    return v, n, f


DIRS = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], f32)
def charts(v, n, f):
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    lab = (fn @ DIRS.T).argmax(1); E = {}
    for i, t in enumerate(f):
        for k in range(3): E.setdefault((min(t[k], t[k - 1]), max(t[k], t[k - 1])), []).append(i)
    adj = [[] for _ in f]
    for l in E.values():
        if len(l) == 2: adj[l[0]].append(l[1]); adj[l[1]].append(l[0])
    dots = fn @ DIRS.T
    for _ in range(4):          # تنعيم حدود الرقع
        new = lab.copy()
        for i, a in enumerate(adj):
            if len(a) >= 2:
                c = np.bincount(lab[a], minlength=6); j = c.argmax()
                if c[j] >= 2 and j != lab[i] and dots[i, j] > .35: new[i] = j
        lab = new
    comp = np.full(len(f), -1); k = 0
    for i in range(len(f)):
        if comp[i] >= 0: continue
        st = [i]; comp[i] = k
        while st:
            a = st.pop()
            for b in adj[a]:
                if comp[b] < 0 and lab[b] == lab[i]: comp[b] = k; st.append(b)
        k += 1
    sz = np.bincount(comp)          # دمج الرقع الصغيرة في جيرانها
    for _ in range(3):
        for i, a in enumerate(adj):
            if sz[comp[i]] < 10 and a:
                best = max(a, key=lambda b: sz[comp[b]])
                if sz[comp[best]] > sz[comp[i]] and dots[i, lab[best]] > .05: sz[comp[i]] -= 1; comp[i] = comp[best]; lab[i] = lab[best]; sz[comp[best]] += 1
    out = []
    for c in np.unique(comp): idx = np.where(comp == c)[0]; out.append((idx, lab[idx[0]]))
    return out


def pack(rects, T, pad=3):
    """يرص المستطيلات (w,h بالسنتيمتر * كثافة) داخل مربع T بأكبر مقياس ممكن. skyline."""
    order = sorted(range(len(rects)), key=lambda i: -max(rects[i][1], rects[i][0] * .5))
    def tryp(s):
        sky = [(0, 0, T)]; pos = {}
        for i in order:
            w, h = int(np.ceil(rects[i][0] * s)) + 2 * pad, int(np.ceil(rects[i][1] * s)) + 2 * pad; best = None
            if w > T: return None
            for j in range(len(sky)):
                x = sky[j][0]
                if x + w > T: break
                y = 0; k = j; rem = w
                while rem > 0: y = max(y, sky[k][1]); rem -= sky[k][2]; k += 1
                if y + h <= T and (best is None or (y + h, x) < best[:2]): best = (y + h, x, y)
            if best is None: return None
            top, x, y = best; pos[i] = (x + pad, y + pad); new = []
            for a, b, c in sky:
                if a + c <= x or a >= x + w: new.append((a, b, c)); continue
                if a < x: new.append((a, b, x - a))
                if a + c > x + w: new.append((x + w, b, a + c - x - w))
            new.append((x, top, w)); new.sort(); m = [new[0]]
            for q in new[1:]:
                if q[1] == m[-1][1]: m[-1] = (m[-1][0], m[-1][1], m[-1][2] + q[2])
                else: m.append(q)
            sky = m
        return pos
    lo, hi = 0.5, 60.0
    for _ in range(18):
        mid = (lo + hi) / 2
        if tryp(mid): lo = mid
        else: hi = mid
    return lo, tryp(lo)


MIRB = ('arm', 'sleeve', 'armu', 'forearm', 'shin', 'leg', 'thigh', 'ear', 'earall', 'wing', 'lid', 'lidtip', 'brow')
def mirror_half(p, v, f):
    """القطع المزدوجة (أطراف، أحذية، آذان): يبقى النصف الأيمن فقط ثم يُعكس، والنصفان يتقاسمان النسيج نفسه فتتضاعف دقته."""
    if p.bone not in MIRB or p.mesh or np.abs(v[:, 0]).min() < 1.0: return None
    r = v[f].mean(1)[:, 0] > 0; k = r.sum()
    if k == 0 or k == len(f): return None
    S = v[v[:, 0] > 0][::7]; d = p.node(S * np.array([-1, 1, 1], f32))
    if np.abs(d).max() > .6: return None          # غير متناظرة
    return f[r]


def shift_head(parts, dz, zs=1.0):
    """كل ما يتبع الرأس يُنزل dz دون تغيير تعريفه."""
    o = np.array([0, 0, dz], f32)
    for p in parts:
        if p.bone in ('head', 'hair', 'ear', 'earall', 'face', 'jaw', 'eye', 'lid', 'lidtip', 'brow'):
            n, q = p.node, p.paint; p.node = Node((lambda f: lambda P: f(P - o))(n.f), n.lo + o, n.hi + o); p.paint = (lambda q: lambda P, N: q(P - o, N))(q)


def sheet(pt, U_, V_, closed, t, tin, trim=True):
    """قماش من دالة pt(u,v)->(نقاط، ناظم خارجي): سطح خارجي وحافة، وبطانة داخلية بنفس الأوزان فلا يخترق أحدهما الآخر."""
    nu, nv = len(U_), len(V_); uu, vv = np.meshgrid(U_, V_, indexing='ij'); C0, N0 = pt(uu.ravel(), vv.ravel()); C0, N0 = C0.astype(f32), N0.astype(f32); q = []
    for i in range(nu - (0 if closed else 1)):
        for j in range(nv - 1): a, b, c, d = i * nv + j, ((i + 1) % nu) * nv + j, ((i + 1) % nu) * nv + j + 1, i * nv + j + 1; q += [(a, b, c), (a, c, d)]
    F = np.array(q, np.int32); O, I = C0 + N0 * t, C0 - N0 * tin
    fn = np.cross(O[F[:, 1]] - O[F[:, 0]], O[F[:, 2]] - O[F[:, 0]])
    if (fn * N0[F[:, 0]]).sum() < 0: F = F[:, ::-1]
    # الحافة: الذيل ثم الجانبان المفتوحان
    ring = [[i * nv + nv - 1 for i in range(nu)] + ([nv - 1] if closed else [])]
    if not closed: ring += [[j for j in range(nv)], [(nu - 1) * nv + j for j in range(nv)]]
    vs, ns, fs, wp = [O], [N0], [F], [C0]; off = len(O); cen = C0.reshape(nu, nv, 3)
    for k, r in enumerate(ring):
        r = np.array(r); inn = np.array([i - 1 for i in r]) if k == 0 else (r + nv if k == 1 else r - nv); out = C0[r] - C0[inn]; out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-6); n = len(r)
        a, b = np.arange(n - 1), np.arange(1, n); f = np.concatenate([np.stack([a, b, b + n], 1), np.stack([a, b + n, a + n], 1)]); vv_ = np.concatenate([O[r], I[r]]); nn = np.concatenate([out, out]); cr = np.cross(vv_[f[:, 1]] - vv_[f[:, 0]], vv_[f[:, 2]] - vv_[f[:, 0]])
        if (cr * nn[f[:, 0]]).sum() < 0: f = f[:, ::-1]
        vs.append(vv_); ns.append(nn); fs.append(f.astype(np.int32) + off); wp.append(np.concatenate([C0[r], C0[r]])); off += 2 * n
    return (np.concatenate(vs), np.concatenate(ns).astype(f32), np.concatenate(fs), np.concatenate(wp)), (I, -N0, F[:, ::-1].copy(), C0)


# مثلثات ثابتة لأجزاء الوجه: هي ما يُرى عن قرب ويتحرك، فلا يأكل منها التبسيط
FACE_T = dict(eyes=420, lids=200, blink=220, brows=150, teethu=150, teethl=80, tongue=110, lash=150, nose=100, buck=90, dmask=320, fangsu=90, fangsl=40, mouthglow=60, hatcone=900)
def fixed(p): return FACE_T.get(p.name, 1900 if p.name == 'head' and p.bone == 'face' else (1300 if p.name == 'head' else (420 if p.name in ('jaw', 'beaku', 'beakl') else 0)))


def build(parts, weightfn, bones, tris=7000, T=1024, face=None, log=True, detail=None):
    """parts -> dict(pos,nor,uv,idx,bi,bw), نسيج RGBA uint8. face=(c, half w, half h, density): منطقة وجه بإسقاط أمامي وكثافة أعلى."""
    raw = [p.mesh()[::2] if p.mesh else mesh_part(p, 0) for p in parts]; areas = []; tris = max(tris - sum(len(r[1]) for p, r in zip(parts, raw) if p.mesh) * .55, tris * .8)
    for p, (v, f) in zip(parts, raw): areas.append((np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1).sum() / 2) ** .62 * p.w)
    tris = max(tris - sum(fixed(p) for p in parts), 2800); tot = sum(a for a, p in zip(areas, parts) if not p.mesh and not fixed(p)); M = []
    for i, (p, (v, f)) in enumerate(zip(parts, raw)):
        if p.mesh: M.append(p.mesh()[:3]); continue
        hf = mirror_half(p, v, f); mir = hf is not None
        if mir: u_, inv_ = np.unique(hf, return_inverse=True); v = v[u_]; f = inv_.reshape(-1, 3).astype(np.int32)
        oth = [q for j, q in enumerate(parts) if j != i and np.all(q.node.hi > v.min(0)) and np.all(q.node.lo < v.max(0))] if not p.keep else []
        M.append(finish_part(p, v, f, (fixed(p) or max(70, tris * areas[i] / tot)) * (.5 if mir else 1), oth)); p.mir = mir
    VP, VN, VU, VI, VB, VW, rects, info = [], [], [], [], [], [], [], []
    for pi, (p, m) in enumerate(zip(parts, M)):
        if m is None: continue
        v, n, f = m
        ch = []
        if face is not None and p.name == 'head':
            c, hw, hh, dens = face; cen = v[f].mean(1); fn = n[f].mean(1); isf = (fn[:, 1] > .12) & (np.abs(cen[:, 0] - c[0]) < hw) & (np.abs(cen[:, 2] - c[2]) < hh); idx = np.where(isf)[0]
            rest = np.where(~isf)[0]; ch.append((idx, 2, dens))
            for a, l in charts(v, n, f[rest]): ch.append((rest[a], l, 1.0))
        else: ch = [(a, l, 1.0) for a, l in charts(v, n, f)]
        for idx, l, dn in ch:
            if len(idx) == 0: continue
            ff = f[idx]; u, inv = np.unique(ff, return_inverse=True); q = v[u]; ax = [(1, 2), (1, 2), (0, 2), (0, 2), (0, 1), (0, 1)][l]; s2 = q[:, ax].copy()
            if dn == 1.0 and len(u) > 8:          # أدر الرقعة إلى أصغر مستطيل
                (_, _), (w0, h0), an = cv2.minAreaRect(s2.astype(f32)); t = np.radians(an); R2 = np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]], f32); s2 = s2 @ R2
                if np.ptp(s2[:, 0]) > np.ptp(s2[:, 1]): s2 = s2[:, ::-1]
            s2 = s2 - s2.min(0); d = dn * p.tex * (.55 if l == 5 and p.name != 'head' else 1.0); rects.append((s2[:, 0].max() * d + 1e-3, s2[:, 1].max() * d + 1e-3)); info.append((pi, u, inv.reshape(-1, 3), s2 * d))
    s, pos = pack(rects, T); off = 0; TU, TP, TN, TI = [], [], [], []
    for k, (pi, u, tri, s2) in enumerate(info):
        v, n, f = M[pi]; uv = (s2 * s + np.array(pos[k]) + .5) / T; VP.append(v[u]); VN.append(n[u]); VU.append(uv); VI.append(tri + off); off += len(u)
        bi, bw = weightfn(parts[pi].bone, (parts[pi].mesh()[3] if parts[pi].mesh else v)[u]); VB.append(bi); VW.append(bw); TU.append(uv[tri].reshape(-1, 6)); TP.append(v[u][tri].reshape(-1, 9)); TN.append(n[u][tri].reshape(-1, 9)); TI.append(np.full(len(tri), pi, np.int32))
        if getattr(parts[pi], 'mir', False):
            X = np.array([-1, 1, 1], f32); VP.append(v[u] * X); VN.append(n[u] * X); VU.append(uv); VI.append(tri[:, ::-1] + off); off += len(u); bi, bw = weightfn(parts[pi].bone, v[u] * X); VB.append(bi); VW.append(bw)
    TU, TP, TN, TI = np.concatenate(TU).astype(f32), np.concatenate(TP).astype(f32), np.concatenate(TN).astype(f32), np.concatenate(TI)
    op, on, oi = np.zeros((T * T, 3), f32), np.zeros((T * T, 3), f32), np.full(T * T, -1, np.int32); L = _lib(); P_ = lambda a: a.ctypes.data_as(ctypes.c_void_p)
    L.raster(T, len(TU), P_(TU), P_(TP), P_(TN), P_(TI), P_(op), P_(on), P_(oi))
    on /= np.maximum(np.linalg.norm(on, axis=1, keepdims=True), 1e-6)
    # ظل تلامس من شبكة المسافة الكلية
    lo = np.min([p.node.lo for p in parts], 0) - 6; hi = np.max([p.node.hi for p in parts], 0) + 6; h = 2.0; nG = np.ceil((hi - lo) / h).astype(int) + 1; G = np.full(nG, 40.0, f32)
    for p in parts:
        a = np.maximum(((p.node.lo - 14 - lo) / h).astype(int), 0); b = np.minimum(((p.node.hi + 14 - lo) / h).astype(int) + 2, nG); sl = tuple(slice(x, y) for x, y in zip(a, b))
        g = np.stack(np.meshgrid(*[lo[i] + np.arange(a[i], b[i], dtype=f32) * h for i in range(3)], indexing='ij'), -1).reshape(-1, 3); G[sl] = np.minimum(G[sl], p.node(g).reshape(G[sl].shape))
    img = np.zeros((T * T, 4), f32)
    for pi, p in enumerate(parts):
        m = np.where(oi == pi)[0]
        if len(m) == 0: continue
        P, N = op[m], on[m]; C, A = p.paint(P, N); C = detail(p, P, N, C, A) if detail else C; ao = np.zeros(len(m), f32)
        for d, w in ((3, .30), (6, .30), (11, .25), (18, .15)):
            s_ = ndi.map_coordinates(G, ((P + N * d - lo) / h).T, order=1, mode='nearest'); ao += w * np.clip(1 - s_ / d, 0, 1)
        ao = np.clip(ao * 1.15, 0, 1) * p.ao; em = (A < .45); k = np.where(em, 0, ao)[:, None]
        L_ = (C * np.array([.3, .59, .11], f32)).sum(1, keepdims=True); deep = np.clip(L_ + (C - L_) * 1.25, 0, 1) * np.array([.50, .46, .62], f32)          # الظل أشبع وأميل للبنفسجي
        C = C + (deep - C) * k * (.55 if p.bone in ('face', 'head') else .78); C = C * np.where(em, 1, .93 + .09 * N[:, 2])[:, None]
        img[m, :3] = np.clip(C, 0, 1); img[m, 3] = np.clip(A, 0, 1)
    im = img.reshape(T, T, 4); miss = (oi < 0).reshape(T, T); ii = ndi.distance_transform_edt(miss, return_distances=False, return_indices=True); im = im[ii[0], ii[1]]
    r = dict(pos=np.concatenate(VP).astype(f32), nor=np.concatenate(VN).astype(f32), uv=np.concatenate(VU).astype(f32), idx=np.concatenate(VI).astype(np.int32), bi=np.concatenate(VB).astype(np.int32), bw=np.concatenate(VW).astype(f32))
    if log: print(f"  tris {len(r['idx'])} verts {len(r['pos'])} px/cm {s:.2f} fill {(oi >= 0).mean():.2f}", flush=True)
    return r, (im * 255 + .5).astype(np.uint8)


def plane(nx, ny, nz, d):
    """داخل حيث nx*x+ny*y+nz*z < d (بلا تطبيع مسبق)."""
    L = float(np.sqrt(nx * nx + ny * ny + nz * nz)); return half((nx, ny, nz), d / L)
