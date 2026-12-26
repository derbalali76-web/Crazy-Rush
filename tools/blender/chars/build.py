"""python3 build.py [T] char[:costume] ...  -> /tmp/chars/<char>_<c>.bin + .png (ثم tools/pack_chars.gd يحزمها)."""
import sys, os, time, struct; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import json, numpy as np, cv2, base, chars, detail, engine, face as face_; from engine import build, shift_head
OUT = '/tmp/chars'; os.makedirs(OUT, exist_ok=True)
open(OUT + '/bones.txt', 'w').write(','.join(base.NAMES))
def flat(L):
    for q in L:
        if isinstance(q, (list, tuple)): yield from flat(q)
        elif q is not None: yield q; yield from q.extra
def run(cid, c, T=1024, tris=None):
    tris = tris or (8800 if c == 0 else 7200)
    t = time.time(); face_.INFO.clear(); base.FACE_W.clear(); r = chars.ALL[cid](c)
    if r is None: return print('skip', cid, c)
    parts, face = r; parts = list(flat(parts)); shift_head(parts, base.HDZ)
    if any(p.name == 'skirt' for p in parts):          # الفخذ أنحف تحت التنورة من الخلف فلا يخترقها عند الركض
        for p in parts:
            if p.name in ('pants', 'legs', 'shorts'): p.node = engine.Node((lambda f: lambda P: f(P) + 2.4 * base.ss(43, 51, P[:, 2]) * base.ss(8, -2, P[:, 1]))(p.node.f), p.node.lo, p.node.hi)
    for p in parts: p.tex *= {'soles': .62, 'legs': .85, 'torso': .85, 'belt': .85, 'mouthin': .6, 'legj': .7, 'joints': .7}.get(p.name, 1.0)
    face = ((face[0][0], face[0][1], face[0][2] + base.HDZ),) + tuple(face[1:]); m, img = build(parts, base.weightfn, base.NAMES, tris, T, face, detail=lambda p, P, N, C, A: detail.apply(cid, p, P, N, C, A)); g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
    with open(f'{OUT}/{cid}_{c}.bin', 'wb') as f:
        f.write(struct.pack('<ii', len(m['pos']), len(m['idx']) * 3)); f.write((g(m['pos']) / 100).astype('<f4').tobytes()); f.write(g(m['nor']).astype('<f4').tobytes()); f.write(m['uv'].astype('<f4').tobytes()); f.write(m['bi'].astype('<i4').tobytes()); f.write(m['bw'].astype('<f4').tobytes()); f.write(m['idx'][:, ::-1].astype('<i4').tobytes())
    cv2.imwrite(f'{OUT}/{cid}_{c}.png', img[..., [2, 1, 0, 3]]); json.dump(face_.INFO, open(f'{OUT}/{cid}_{c}.json', 'w'), default=float); print(cid, c, f'{time.time() - t:.1f}s', flush=True)
if __name__ == '__main__':
    a = sys.argv[1:]; T = 1024
    if a[0].isdigit(): T = int(a.pop(0))
    for s in a: cid, _, c = s.partition(':'); run(cid, int(c or 0), T)
