"""صندوق الجوائز وعملة وجوهرة ونجمة بنفس محرك الشخصيات. python3 props.py  -> /tmp/chars/prop_*.bin/.png"""
import sys, os, struct; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wear import *; from engine import build; import cv2
GO, PU, PD = '#ffc420', '#7a2ce6', '#4a14a8'
def wood(c, d, ax=2):
    p = Paint(c, .45); p.L.append(lambda P, N, C, A: (C * (1 + .10 * np.sin(P[:, 0] * .5 + 4 * noise(P, 9)) + .06 * (noise(P * np.array([.2, 1, 1], np.float32), 1.6) - .5))[:, None], A)); p.L.append(lambda P, N, C, A: (np.where((np.abs(((P[:, ax] + 60) % 8) - 4) < .45)[:, None], hexc(d), C), A)); return p
def chest():
    base = [Part('b', SUB(box((0, 0, 13), (24, 15, 13), 3), box((0, 0, 25), (20.5, 11.5, 12), 2), k=1), wood(PU, PD).fill(box((0, 0, 25), (21, 12, 12.4), 2), '#2a0a50'), 'hips', .7, 1.4, keep=True),
            Part('g', U(MIR(INT(SHELL(box((0, 0, 13), (24, 15, 13), 3), 1.5), slab(0, 13.4, 18))), INT(SHELL(box((0, 0, 13), (24, 15, 13), 3), 1.6), slab(2, 22.4, 26)), INT(SHELL(box((0, 0, 13), (24, 15, 13), 3), 1.7), slab(2, -.5, 4)), k=.6), Paint(GO, .9), 'hips', .6, 1.8, keep=True), Part('st', U(*[MIR(ell((15.7, 15.8, z), 1.5)) for z in (7, 13, 19)]), Paint('#fff0a0', .95), 'hips', .5, .4),
            Part('gold', U(*[ell((x, y, 20 + z), (4.4, 4.4, 2.8)) for x in (-15, -8, 0, 8, 15) for y, z in ((-6, 0), (1, 1.2), (7, .2))], k=.6), Paint('#ffd84a', .95).fur(.2, 2), 'hips', .8, 1.0)]
    L0 = INT(cyl((0, 0, 26), 15, 24, 3, (0, 90, 0)), slab(2, 26, 60)); L1 = lambda t: SHELL(cyl((0, 0, 26), 15, 24, 3, (0, 90, 0)), t)
    lp = wood(PU, PD); lp.L[-1] = lambda P, N, C, A: (np.where((np.abs(np.sin(np.arctan2(P[:, 1], P[:, 2] - 26) * 4.0)) < .10)[:, None], hexc(PD), C), A)
    lid = [Part('l', SUB(L0, INT(cyl((0, 0, 26), 11.5, 20.5, 1, (0, 90, 0)), slab(2, 20, 60)), k=1), lp.fill(INT(cyl((0, 0, 26), 12.2, 21.2, 1, (0, 90, 0))), '#2a0a50'), 'hips', .7, 1.4, keep=True), Part('lg', INT(U(MIR(INT(L1(1.5), slab(0, 13.4, 18))), INT(L1(1.6), slab(2, 26, 29.4)), MIR(INT(L1(1.6), slab(0, 21.6, 26))), k=.6), slab(2, 26, 60)), Paint(GO, .9), 'hips', .6, 1.8, keep=True),
           Part('lock', prism([(-5.4, 4), (5.4, 4), (5.4, -4), (0, -8), (-5.4, -4)], 2.6, (0, 16.8, 27), None, 1, .8), Paint('#ffe27a', .95).decal(emblem('star', 8, '#ff3a6a', '#a01040', .5), (0, 19.4, 26.4), (9.4, 9.4)), 'hips', .45, 2.6, keep=True)]
    o = np.array([0, 15, -26], np.float32)          # المفصل خلف الغطاء عند الأصل
    for p in lid: n, q = p.node, p.paint; p.node = Node((lambda f: lambda P: f(P - o))(n.f), n.lo + o, n.hi + o); p.paint = (lambda q: lambda P, N: q(P - o, N))(q)
    return base, lid
def coin():
    R = (90, 0, 0); p = Paint(GO, .95).line(cyl((0, 0, 0), 8.6, 9, .3, R), 1.0, '#c07a00').decal(emblem('star', 11, '#fff0a0', '#c07a00', .5), (0, 2, 0), (14.3, 14.3)).decal(emblem('star', 11, '#fff0a0', '#c07a00', .5), (0, -2, 0), (14.3, 14.3), d=(0, -1, 0)); return [Part('coin', U(cyl((0, 0, 0), 11, 1.6, .7, R), SUB(cyl((0, 0, 0), 11.2, 2.3, .9, R), cyl((0, 0, 0), 8.8, 5, .5, R)), k=.4), p, 'hips', .45, 1)]
def star(): return [Part('star', prism(star_pts(0, 0, 12, .52), 2.0, (0, 0, 0), None, 1.4, 2.6), Paint('#ffd23a', .95), 'hips', .45, 1)]
def save(n, parts, T=512, tris=2600):
    m, img = build(parts, base_w, None, tris, T); g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
    with open(f'/tmp/chars/{n}.bin', 'wb') as f:
        f.write(struct.pack('<ii', len(m['pos']), len(m['idx']) * 3)); f.write((g(m['pos']) / 100).astype('<f4').tobytes()); f.write(g(m['nor']).astype('<f4').tobytes()); f.write(m['uv'].astype('<f4').tobytes()); f.write(m['bi'].astype('<i4').tobytes()); f.write(m['bw'].astype('<f4').tobytes()); f.write(m['idx'][:, ::-1].astype('<i4').tobytes())
    from PIL import Image; Image.fromarray(img).save(f'/home/claude/crazy-rush/assets/characters/mesh/{n}.webp', quality=88, method=6, exact=True); print(n, len(m['idx']))
base_w = lambda r, P: (np.zeros((len(P), 4), np.int32), np.tile(np.array([1, 0, 0, 0], np.float32), (len(P), 1)))
def facet_gem(n='prop_gem'):
    # جوهرة بأوجه مسطحة حادة: مضلع محدّب من أنصاف فضاءات، لكل وجه لون ثابت في الخامة
    from scipy.spatial import HalfspaceIntersection, ConvexHull; from PIL import Image
    ns = []
    for i in range(8):
        a = i * np.pi / 4 + np.pi / 8; ns += [((np.sin(a) * .80, np.cos(a) * .80, .62), 9.4), ((np.sin(a) * .80, np.cos(a) * .80, -.62), 9.2)]
        a += np.pi / 8; ns += [((np.sin(a) * .62, np.cos(a) * .62, .80), 8.75)]
    ns.append(((0, 0, 1), 7.2)); N = np.array([np.array(q) / np.linalg.norm(q) for q, _ in ns]); D = np.array([d for _, d in ns])
    V = HalfspaceIntersection(np.c_[N, -D], np.zeros(3)).intersections; pos, nor, uv, idx = [], [], [], []; img = np.zeros((64, 64, 4), np.uint8); L = np.array([-.45, .62, .64])
    for f, (nn, d) in enumerate(zip(N, D)):
        P = V[np.abs(V @ nn - d) < 1e-6]; P = np.unique(P.round(5), axis=0)
        if len(P) < 3: continue
        u = np.cross(nn, [0, 0, 1.]) if abs(nn[2]) < .9 else np.array([1., 0, 0]); u /= np.linalg.norm(u); v = np.cross(nn, u); c = P.mean(0); P = P[np.argsort(np.arctan2((P - c) @ v, (P - c) @ u))]
        k = float(nn @ L) * .5 + .5; col = np.array([150, 40, 245]) * (.45 + .75 * k) + np.array([90, 130, 20]) * max(0, k - .5) * 1.9 + (18 if f % 2 else 0); x, y = f % 8 * 8, f // 8 * 8; img[y:y + 8, x:x + 8] = [*np.clip(col, 0, 255).astype(int), 128]
        b = len(pos); pos += list(P); nor += [nn] * len(P); uv += [((x + 4) / 64, (y + 4) / 64)] * len(P); idx += [(b, b + i, b + i + 1) for i in range(1, len(P) - 1)]
    m = dict(pos=np.array(pos, np.float32), nor=np.array(nor, np.float32), uv=np.array(uv, np.float32), idx=np.array(idx, np.int32)); g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1); nv = len(pos)
    T = m['idx']; e = np.einsum('ij,ij->i', np.cross(m['pos'][T[:, 1]] - m['pos'][T[:, 0]], m['pos'][T[:, 2]] - m['pos'][T[:, 0]]), m['nor'][T[:, 0]]); T[e < 0] = T[e < 0][:, ::-1]
    with open(f'/tmp/chars/{n}.bin', 'wb') as f:
        f.write(struct.pack('<ii', nv, len(T) * 3)); f.write((g(m['pos']) / 100).astype('<f4').tobytes()); f.write(g(m['nor']).astype('<f4').tobytes()); f.write(m['uv'].astype('<f4').tobytes()); f.write(np.zeros((nv, 4), '<i4').tobytes()); f.write(np.zeros((nv, 4), '<f4').tobytes()); f.write(T[:, ::-1].astype('<i4').tobytes())
    Image.fromarray(img).save(f'/home/claude/crazy-rush/assets/characters/mesh/{n}.webp', lossless=True, exact=True); print(n, len(T))
facet_gem()
if __name__ == '__main__' and 'gem' in sys.argv: sys.exit()
b, l = chest(); save('prop_chest', b); save('prop_lid', l); save('prop_coin', coin(), 256, 700); save('prop_star', star(), 256, 600)
