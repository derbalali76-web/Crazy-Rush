"""شخصيات السباق (foxy/robo/ziko/bombo): من قطع منحوتة (<char>/stl، ميليمتر، Z لأعلى، الوجه -Y) إلى GLB بهيكل اللعبة (19 عظمة) وحركاتها.
التشغيل: python3 tools/blender/build_char.py robo assets/characters/robo.glb   (pip install bpy numpy scipy)"""
import json, math, os, re, sys
import bpy, numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__)); CHAR = sys.argv[1]; OUT = os.path.abspath(sys.argv[2]); FOX = CHAR == "foxy"
SRC = open(os.path.join(HERE, "build_foxy.py"), encoding="utf8").read()
S = 0.0068; FPS = 60
BUDGET = dict(fur=2900, white_face=950, white_tail=420, white_wear=1000, ear_pink=140, ear_tip=130, eye_white=420, iris=200, pupil=460, brow=180,
              goggle_frame=620, lens=160, black=1650, jacket=850, shorts=380, green=850, yellow=620)
GLOSSY = {"eye_white", "iris", "pupil", "lens", "goggle_frame"}
HEAD_S, ARM_S, HAND_S = .90, 1.26, 1.10          # رأس أصغر وذراعان أطول: الأيدي تظهر من كاميرا الخلف
if not FOX:
    import glob
    BUDGET = {}
    for f in sorted(glob.glob(f"{HERE}/{CHAR}/stl/*.stl.gz")): BUDGET[os.path.basename(f)[:-7]] = 0
    GLOSSY = {n for n in BUDGET if n.endswith(("__glow", "__iris")) or n in ("head__dark", "head__eye", "head__gem", "body__gem") or n == "head__white" and CHAR != "arthur" or CHAR == "robo" and n.endswith("__yellow") or CHAR == "bombo" and n == "arm__red"}
lin = lambda h: np.array([(((int(h[i:i+2], 16) / 255) + .055) / 1.055) ** 1.75 for i in (0, 2, 4)])
ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
SH = np.array([30, 0, 144.]); ARM = np.array([53, -4, -51.]); ARM /= np.linalg.norm(ARM); LELB = 42.0
TAIL = np.array([[0, 24, 90], [8, 56, 80], [22, 88, 104], [24, 92, 146], [14, 78, 182], [4, 66, 200.]]); TR = np.array([8, 17, 27, 28, 17, 2.]); TAIL_S = .84
REST_TURN = math.radians(31)          # الذراع من 47° إلى 16° عن العمودي (وضع الراحة)
STRETCH = 18.0                        # إطالة الساقين

def stretch(z): return z + STRETCH * ss(34, 80, z)
def tailinfo(P):
    best = np.full(len(P), 1e9); u = np.zeros(len(P))
    for i in range(len(TAIL) - 1):
        a, b = TAIL[i], TAIL[i + 1]; ab = b - a; t = np.clip((P - a) @ ab / (ab @ ab), 0, 1)
        d = np.linalg.norm(P - a - t[:, None] * ab, axis=1) - (TR[i] + t * (TR[i + 1] - TR[i]))
        m = d < best; best[m] = d[m]; u[m] = i + t[m]
    return best, u / (len(TAIL) - 1)

# مسارات العظام الثانوية: (الأب، النقاط). tailb شعر/ذيل حصان على الرأس، tailh ذيل على الورك، scarfb شريط رأس، capeb عباءة
PATHS = {"tailb": ("head", [(0, 40, 258), (2, 64, 274), (6, 88, 270), (12, 112, 250)]), "tailh": ("hips", [(0, 18, 92), (4, 46, 74), (8, 80, 66), (12, 114, 82)]),
         "scarfb": ("head", [(0, 48, 228), (6, 68, 224), (10, 90, 212), (12, 112, 212)]), "capeb": ("hips", [(0, 28, 150), (0, 42, 124), (0, 60, 100), (0, 84, 84)])}
if CHAR == "lulu": PATHS["tailb"] = ("head", [(0, 44, 206), (4, 62, 184), (8, 84, 162), (12, 112, 152)])
if CHAR == "batboot": PATHS["capeb"] = ("hips", [(0, 36, 98), (0, 46, 84), (0, 58, 72), (0, 74, 64)])
if CHAR == "bibo": PATHS["tailh"] = ("hips", [(0, 24, 92), (0, 200, 92), (0, 210, 92), (0, 220, 92)])
def chain(P, g, pre):
    q = PATHS[g][1]; s3, s2 = ss(q[2][1] - 9, q[2][1] + 9, P[:, 1]), ss(q[1][1] - 9, q[1][1] + 9, P[:, 1]); return {pre + ".3": s3, pre + ".2": s2 * (1 - s3), pre + ".1": (1 - s2) * (1 - s3)}
def group_weights(g, P):
    x, y, z = P.T; one = np.ones(len(P)); L = (x >= 0).astype(float); out = {}
    def both(base, w): out[base + ".L"] = w * L; out[base + ".R"] = w * (1 - L)
    if g == "head": return {"head": one}
    if g in ("tailb", "tailh"): return chain(P, g, "tail")
    if g in ("scarfb", "capeb"): return chain(P, g, "scarf")
    if g == "earb": both("ear", one); return out
    Q = np.stack([np.abs(x), y, z], 1); t = (Q - SH) @ ARM
    if g == "arm": f = ss(LELB - 8, LELB + 8, t); both("forearm", f); both("arm", 1 - f); return out
    if g == "leg":
        k = 1 - ss(46, 62, z); h = ss(70, 90, z); both("shin", k); both("thigh", (1 - k) * (1 - h)); out["hips"] = (1 - k) * h; return out
    perp = np.linalg.norm(Q - SH - t[:, None] * ARM, axis=1)
    a = ss(0, 18, t) * (1 - ss(18, 23, perp)) * ss(30, 46, np.abs(x)) * ss(104, 116, z + np.abs(x) * .25)
    both("arm", a); out["hips"] = 1 - a; return out
def weights(n, P):
    """يعيد {عظمة: أوزان} لكل نقاط القطعة (إحداثيات النحت الأصلية)."""
    if not FOX: return group_weights(n.split("__")[0], P)
    N = len(P); W = {}; left = np.ones(N)
    def give(b, w):
        nonlocal left
        w = np.clip(w, 0, 1) * left; W[b] = W.get(b, 0) + w; left = left - w
    x, y, z = P.T; side = np.where(x >= 0, "L", "R")   # بعد الدوران 180° يصبح +x يسارًا
    def pair(base, w, blend=None):
        for s in "LR": give(base + "." + s, np.where(side == s, w, 0))
    if n in ("fur", "white_tail"):
        d, u = tailinfo(P); it = (d < 5) & (y > 20) & ~((z > 150) & (y < 56)) | (y > 58) if n == "fur" else np.ones(N, bool)
        w3 = ss(.62, .84, u); w2 = ss(.26, .46, u) * (1 - w3)
        for b, w in (("tail.3", w3), ("tail.2", w2)): give(b, np.where(it, w, 0) / np.maximum(left, 1e-6))
        give("tail.1", np.where(it, ss(20, 34, y), 0)); give("hips", np.where(it, 1, 0))
    if n in ("fur", "ear_pink", "ear_tip", "white_wear"):
        pair("ear", np.where((np.abs(x) > 22) & (z > 236), ss(238, 256, z) if n == "fur" else 1.0, 0) * (1 if n != "white_wear" else (z > 200)))
    if n in ("white_face", "eye_white", "iris", "pupil", "brow", "lens", "ear_pink", "ear_tip"): give("head", np.ones(N))
    if n == "goggle_frame": give("head", z > 170)
    if n in ("fur", "black", "white_wear"): give("head", z > (152 if n == "fur" else 190))
    Q = P * np.array([1, 1, 1.]); Q[:, 0] = np.abs(x); V = Q - SH; t = V @ ARM; perp = np.linalg.norm(V - t[:, None] * ARM, axis=1)
    if n in ("fur", "black", "white_wear", "jacket", "yellow"):
        a = ss(-4, 16, t) * (1 - ss(19, 24, perp)); a = np.where((t > 34) & (np.abs(x) > 48), np.where(perp < 60, 1, 0), a)
        if n == "jacket": a = a * ss(30, 46, np.abs(x)) * ss(104, 116, z + np.abs(x) * .25)
        a = np.where(((z < 60) & ((np.abs(x) < 48) | (z < 40))) | ((n == "yellow") & (np.abs(x) < 40)) | ((n == "fur") & (z > 152)), 0, a)
        f = ss(LELB - 8, LELB + 8, t)
        pair("forearm", a * f); pair("arm", np.where(left > 1e-6, a * (1 - f) / np.maximum(1e-6, 1 - a * f), 0))
    if n in ("fur", "white_wear", "black", "green", "yellow", "shorts", "goggle_frame"):
        leg = (1 - ss(66, 90, z)) if n == "shorts" else ((z < (90 if n == "fur" else 62)) & ((np.abs(x) < 48) | (z < 40))).astype(float)
        k = 1 - ss(46, 62, z); 
        if n == "shorts": k = k * 0
        pair("shin", leg * k); pair("thigh", np.where(left > 1e-6, leg * (1 - k) / np.maximum(1e-6, 1 - leg * k), 0))
    if n == "green":
        s3, s2, s1 = ss(74, 92, y), ss(48, 66, y), ss(30, 40, y)
        give("scarf.3", s3); give("scarf.2", s2); give("scarf.1", s1)
    give("hips", np.ones(N)); return W

def repose(P):
    """يُنزل الذراعين إلى وضع الراحة ويطيل الساقين."""
    P = P.copy(); return P
def lower_arms(P, wa):
    sg = np.where(P[:, 0] >= 0, 1.0, -1.0); a = wa * REST_TURN
    dx = np.abs(P[:, 0]) - SH[0]; dz = P[:, 2] - SH[2]; c, s = np.cos(a), np.sin(a)
    # إطالة الذراع على محورها ثم إنزالها
    Q = np.stack([dx, P[:, 1], dz], 1); t = Q @ ARM; T0 = 70.0
    nt = np.where(t < 0, t, np.where(t < T0, t * ARM_S, T0 * ARM_S + (t - T0) * HAND_S)); sc = np.where(t > T0 - 8, HAND_S, 1.0)
    ax = t[:, None] * ARM; Q2 = nt[:, None] * ARM + (Q - ax) * sc[:, None]; Q = Q + wa[:, None] * (Q2 - Q); dx, dz = Q[:, 0], Q[:, 2]
    P = P.copy(); P[:, 1] = np.where(wa > 0, Q[:, 1], P[:, 1]); nx = dx * c + dz * s; nz = -dx * s + dz * c
    m = wa > 0; P[m, 0] = (sg * (SH[0] + nx))[m]; P[m, 2] = (SH[2] + nz)[m]; return P
NECK = np.array([0, 4, 157.])
def shrink_head(P, wh): return P + wh[:, None] * (HEAD_S - 1) * (P - NECK)
def to_game(P):
    P = P.copy(); P[:, 2] = stretch(P[:, 2]); return np.stack([-P[:, 0], -P[:, 1], P[:, 2] - 6.4], 1) * S   # الوجه +Y

bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS
src = {}
for n in BUDGET:
    import gzip, tempfile
    tmp = os.path.join(tempfile.gettempdir(), n + ".stl"); open(tmp, "wb").write(gzip.open(f"{HERE}/{CHAR}/stl/{n}.stl.gz").read())
    bpy.ops.wm.stl_import(filepath=tmp); o = bpy.context.object; o.name = n; src[n] = o
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.remove_doubles(threshold=.001); bpy.ops.object.mode_set(mode="OBJECT")
bvh = {n: BVHTree.FromPolygons([v.co[:] for v in o.data.vertices], [p.vertices[:] for p in o.data.polygons]) for n, o in src.items()}
DIRS = [Vector(d).normalized() for d in ((.31, .2, .93), (-.83, .41, .37), (.23, -.91, -.35))]
def inside(tree, p, margin):
    d = tree.find_nearest(p)[3]
    if d is None or d <= margin: return False
    votes = 0
    for dr in DIRS:
        q = p.copy(); c = 0
        while c < 40:
            h = tree.ray_cast(q, dr)[0]
            if h is None: break
            c += 1; q = h + dr * 1e-3
        votes += c % 2
    return votes >= 2
import bmesh
if not FOX:          # ميزانية بحسب مساحة السطح
    ar = {n: sum(p.area for p in o.data.polygons) ** .75 * (1.7 if n.startswith("head__") and n in GLOSSY else 1) for n, o in src.items()}; tot = sum(ar.values())
    BUDGET = {n: max(90, int(8600 * a / tot)) for n, a in ar.items()}
for n, o in src.items():        # حذف ما لا يُرى أبدًا (مدفون داخل قطعة أخرى)
    margin = {"fur": 5.0, "white_wear": 3.0}.get(n, 1.6)
    others = [b for m, b in bvh.items() if m != n and m not in ("yellow",)]
    if not FOX: margin = 5.0 if n.startswith(("arm", "leg", "body")) else 2.0
    hid = [any(inside(b, v.co, margin) for b in others) for v in o.data.vertices]
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(hid[v.index] for v in f.verts)], context="FACES"); bm.to_mesh(o.data); bm.free()
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 3
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1, BUDGET[n] / max(1, len(o.data.polygons)))
    bpy.ops.object.modifier_apply(modifier="s"); bpy.ops.object.modifier_apply(modifier="d")
rng = np.random.default_rng(3); k = np.arange(28) + .5; ph = k * 2.399963; zc = 1 - k / 28; HEM = np.stack([np.sqrt(1 - zc**2) * np.cos(ph), np.sqrt(1 - zc**2) * np.sin(ph), zc], 1)
buf = {g: dict(v=[], f=[], c=[], w=[]) for g in ("Body", "Glossy")}
for n, o in src.items():
    me = o.data; P = np.array([v.co[:] for v in me.vertices]); NR = np.array([v.normal[:] for v in me.vertices])
    col = lin(re.search(r'color "#(\w+)"', open(f"{HERE}/{CHAR}/partdown/{n}.part.txt").read()).group(1))
    ao = np.ones(len(P))
    if n not in ("eye_white", "iris", "pupil", "lens") and not n.endswith(("__glow", "__iris")) and n not in ("head__dark", "head__eye") and not (n == "head__white" and CHAR != "arthur"):
        for i in range(len(P)):
            nn = Vector(NR[i]); q = nn.to_track_quat("Z", "X"); p0 = Vector(P[i]) + nn * .8; hit = 0
            for h in HEM:
                dd = q @ Vector(h)
                if any(b.ray_cast(p0, dd, 26)[0] is not None for b in bvh.values()): hit += 1
            ao[i] = 1 - hit / len(HEM)
        ao = .68 + .32 * np.clip(ao * 1.35, 0, 1)
    c = col[None] * ao[:, None]
    if n == "fur": # عمق لوني: أفتح أعلى الرأس وأدفأ أسفل الذيل والأطراف
        g = np.clip(.5 + .5 * NR[:, 2], 0, 1)[:, None]; c = c * (.80 + .28 * g) * np.array([[1, 1, 1]]) ; c[:, 1] *= .92 + .14 * g[:, 0]
    if n in ("lens",): c = c * (.55 + .9 * ss(238, 268, P[:, 2]))[:, None]
    if n == "iris" or n.endswith("__iris"): c = c * (1.25 - .75 * ss(196, 220, P[:, 2]))[:, None]
    if n in ("jacket", "shorts", "green") or not FOX and n not in GLOSSY: c = c * (.86 + .22 * np.clip(.5 + .5 * NR[:, 2], 0, 1))[:, None]
    W = weights(n, P); wa = sum((W.get(b, 0) for b in ("arm.L", "arm.R", "forearm.L", "forearm.R")), np.zeros(len(P)))
    z0 = np.zeros(len(P)); wt = sum((W.get("tail.%d" % i, 0) for i in (1, 2, 3)), z0) if FOX else z0; P = P + wt[:, None] * (TAIL_S - 1) * (P - TAIL[0])
    wh = sum((W.get(b, 0) for b in ("head", "ear.L", "ear.R") + (() if FOX else tuple(f"{q}.{i}" for q in ("tail", "scarf") for i in (1, 2, 3) if n.startswith(("tailb", "scarfb"))))), z0); P = shrink_head(P, wh)
    G = to_game(lower_arms(P, wa)); B = buf["Glossy" if n in GLOSSY else "Body"]; off = len(B["v"])
    B["v"] += G.tolist(); B["c"] += np.c_[np.clip(c, 0, 1), np.full(len(c), .45 if n.endswith("__glow") else 1.0)].tolist(); B["f"] += [[i + off for i in p.vertices] for p in me.polygons]
    names = list(W); mat = np.stack([np.broadcast_to(W[b], len(P)) for b in names], 1)
    for row in mat:
        top = np.argsort(row)[::-1][:4]; s = row[top].sum(); B["w"].append([(names[j], row[j] / s) for j in top if row[j] > .01 * s])
for o in src.values(): bpy.data.objects.remove(o)

def J(x, y, z, arm=False, head=False):       # مفصل من إحداثيات النحت
    p = np.array([[x, y, z]], float)
    if arm: p = lower_arms(p, np.ones(1))
    if head: p = shrink_head(p, np.ones(1))
    return Vector(to_game(p)[0])
B = {"root": (None, Vector((0, 0, 0)), Vector((0, 0, .1))), "hips": ("root", J(0, 0, 84), J(0, 0, 140)), "head": ("hips", J(0, 4, 160), J(0, 4, 250))}
el = SH + ARM * LELB; ha = SH + ARM * 74
for s, sd in (("L", 1), ("R", -1)):
    m = np.array([sd, 1, 1])
    B["arm." + s] = ("hips", J(*(SH * m), arm=True), J(*(el * m), arm=True)); B["forearm." + s] = ("arm." + s, J(*(el * m), arm=True), J(*(ha * m), arm=True))
    B["thigh." + s] = ("hips", J(19 * sd, 0, 80), J(21 * sd, 0, 54)); B["shin." + s] = ("thigh." + s, J(21 * sd, 0, 54), J(21 * sd, 0, 14))
    B["ear." + s] = ("head", J(40 * sd, 4, 243, head=True), J(66 * sd, 6, 315, head=True))
for i, (a, b) in enumerate(((0, 1.7), (1.7, 3.2), (3.2, 5))):
    q = lambda u: TAIL[0] + TAIL_S * (TAIL[min(int(u), 4)] + (u - min(int(u), 4)) * (TAIL[min(int(u), 4) + 1] - TAIL[min(int(u), 4)]) - TAIL[0])
    B["tail.%d" % (i + 1)] = ("hips" if i == 0 else "tail.%d" % i, J(*q(a)), J(*q(b)))
SC = [(-3, 32, 157), (-18, 56, 160), (-30, 82, 152), (-42, 104, 164)]
for i in range(3): B["scarf.%d" % (i + 1)] = ("hips" if i == 0 else "scarf.%d" % i, J(*SC[i]), J(*SC[i + 1]))
if not FOX:
    has = {n.split("__")[0] for n in BUDGET}
    for q, g in (("tail", "tailh" if "tailh" in has else "tailb"), ("scarf", "capeb" if "capeb" in has else "scarfb")):
        par, pts = PATHS[g]; hd = par == "head"
        for i in range(3): B["%s.%d" % (q, i + 1)] = (par if i == 0 else "%s.%d" % (q, i), J(*pts[i], head=hd), J(*pts[i + 1], head=hd))
ns = dict(bpy=bpy, math=math, json=json, os=os, Euler=Euler, Matrix=Matrix, Vector=Vector, FPS=FPS, BONES=B, HIPS_Y=.70, M=Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))))
arm = bpy.data.armatures.new("FoxyRig"); rig = bpy.data.objects.new("FoxyRig", arm); bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
for n, (p, h, t) in B.items(): e = arm.edit_bones.new(n); e.head = h; e.tail = t
for n, (p, h, t) in B.items():
    if p: arm.edit_bones[n].parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode="OBJECT")
RATIO = B["thigh.L"][1].z / .68; print("HIP ratio", round(RATIO, 3))
for g, b in buf.items():
    me = bpy.data.meshes.new(g); me.from_pydata(b["v"], [], b["f"]); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.array(b["c"]).ravel()); me.color_attributes.active_color = ca
    o = bpy.data.objects.new(g, me); bpy.context.scene.collection.objects.link(o); vg = {n: o.vertex_groups.new(name=n) for n in B}
    for i, w in enumerate(b["w"]):
        for n, v in w: vg[n].add([i], float(v), "REPLACE")
    o.modifiers.new("Armature", "ARMATURE").object = rig; o.parent = rig; me.materials.append(bpy.data.materials.new("Foxy" + g)); print(g, len(me.polygons), len(me.vertices))
code = SRC[SRC.index("NODE_BONES = ["):SRC.index("def main():")]
code = code.replace("Vector((0, 0, row[0] - HIPS_Y))", "Vector((0, 0, (row[0] - HIPS_Y) * %f))" % RATIO)
code = code.replace("e = (-0.28 - tail_curl * 0.12 + math.sin(ph * 0.7) * 0.06,", "e = (0.10 - tail_curl * 0.10 + math.sin(ph) * 0.06,").replace("math.sin(ph * 0.8 + 1.0)", "math.sin(ph + 1.0)").replace("(0.35 if i == 0 else 0.0)", "0.0").replace("- lean * 0.15, 0.0)", "- lean * 0.15 + (0.42 if i == 0 else 0.10), 0.0)" if FOX else "- lean * 0.15, 0.0)")
code = code.replace("def rot_q(bone, eul_godot):\n        rg = Euler(eul_godot, \"YXZ\").to_matrix()", "def rot_q(bone, eul_godot):\n        rg = (Matrix.Rotation(eul_godot[1], 3, 'Y') @ Matrix.Rotation(eul_godot[0], 3, 'X') @ Matrix.Rotation(eul_godot[2], 3, 'Z')) if clip.get('godot') else Euler(eul_godot, \"YXZ\").to_matrix()")
assert "clip.get('godot')" in code
clips = json.load(open(os.path.join(HERE, "foxy_clips.json"))); clips.update(json.load(open(os.path.join(HERE, "clips2.json"))))
exec(code, ns); ns["build_actions"](rig, clips)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=True, export_skins=True, export_yup=True, export_animation_mode="ACTIONS", export_force_sampling=True,
    export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_optimize_animation_size=False, export_def_bones=False)
print("SIZE", os.path.getsize(OUT))
