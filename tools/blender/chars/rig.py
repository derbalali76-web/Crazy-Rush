"""يصدّر assets/characters/rig.glb: الهيكل المشترك وكل الحركات (مثلث وهمي للجلد). python3 rig.py OUT"""
import sys, os, math, json; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy; from mathutils import Euler, Matrix, Vector; import base
FPS = 60; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS
B = {n: (p, Vector(h) / 100, Vector(t) / 100) for n, (p, h, t) in base.BONES.items()}
arm = bpy.data.armatures.new('Rig'); rig = bpy.data.objects.new('Rig', arm); bpy.context.scene.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
for n, (p, h, t) in B.items(): e = arm.edit_bones.new(n); e.head = h; e.tail = t
for n, (p, h, t) in B.items():
    if p: arm.edit_bones[n].parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')
me = bpy.data.meshes.new('Dummy'); vs = []; fs = []
for i, n in enumerate(B): c = B[n][1]; vs += [c[:], (c + Vector((.001, 0, 0)))[:], (c + Vector((0, 0, .001)))[:]]; fs.append((3 * i, 3 * i + 1, 3 * i + 2))
me.from_pydata(vs, [], fs); o = bpy.data.objects.new('Dummy', me); bpy.context.scene.collection.objects.link(o)
for i, n in enumerate(B): o.vertex_groups.new(name=n).add([3 * i, 3 * i + 1, 3 * i + 2], 1.0, 'REPLACE')
o.modifiers.new('Armature', 'ARMATURE').object = rig; o.parent = rig
D = os.path.dirname(HERE); clips = json.load(open(D + '/foxy_clips.json')); clips.update(json.load(open(D + '/clips2.json')))
M = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))); RATIO = B['thigh.L'][1].z / .68
NODE = [("hips", "hips"), ("head", "head"), ("arm_l", "arm.L"), ("elbow_l", "forearm.L"), ("arm_r", "arm.R"), ("elbow_r", "forearm.R"), ("leg_l", "thigh.L"), ("knee_l", "shin.L"), ("leg_r", "thigh.R"), ("knee_r", "shin.R")]
# ذيل، ميل الأذن، رفرفتها، سعة القماش، دورات، رفع العباءة، رفرفة الجناح
SEC = {"idle": (.3, .05, .0, .2, 3, .06, .10), "run": (.5, .30, .07, 1.0, 1, .62, .16), "dash": (.5, .75, .12, 1.4, 1, 1.05, .26), "turn_l": (.5, .30, .07, 1.0, 1, .62, .16), "turn_r": (.5, .30, .07, 1.0, 1, .62, .16), "jump": (1.0, -.12, .05, 1.2, 1, .25, .55), "fall": (.2, .55, .1, 1.2, 1, 1.25, .60),
       "land": (.4, .2, .0, .8, 1, .5, .3), "slide": (.2, .85, .0, .6, 1, .9, .1), "stumble": (.0, .1, .5, 1.0, 2, .4, .5), "pit_fall": (1.2, .9, .2, 1.6, 2, 1.5, .7), "victory": (.8, -.08, .05, .9, 1, .15, .45), "punch": (.5, .30, .07, 1.0, 1, .62, .16), "punch_l": (.5, .30, .07, 1.0, 1, .62, .16)}
rest = {n: arm.bones[n].matrix_local.to_3x3() for n in B}; inv = {n: rest[n].inverted() for n in B}
bpy.ops.object.mode_set(mode='POSE'); rig.animation_data_create()
for pb in rig.pose.bones: pb.rotation_mode = 'QUATERNION'
def rq(b, e, gd=False):
    rg = (Matrix.Rotation(e[1], 3, 'Y') @ Matrix.Rotation(e[0], 3, 'X') @ Matrix.Rotation(e[2], 3, 'Z')) if gd else Euler(e, 'YXZ').to_matrix(); return (inv[b] @ (M @ rg @ M.inverted()) @ rest[b]).to_quaternion()
def key(b, e, fr, gd=False): pb = rig.pose.bones[b]; pb.rotation_quaternion = rq(b, e, gd); pb.keyframe_insert('rotation_quaternion', frame=fr)
for name, cl in clips.items():
    act = bpy.data.actions.new(name); act.use_fake_user = True; rig.animation_data.action = act; F = cl['frames']; n = len(F) - 1; total = max(int(round(cl['length'] * FPS)), 1); tc, eb, ef, sa, cy, cl_, wf = SEC[name]; gd = bool(cl.get('godot'))
    for pb in rig.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    lean = -1.0 if name == 'turn_l' else (1.0 if name == 'turn_r' else 0.0); S = math.sin; tau = math.tau
    for k in range(n + 1):
        u = k / n; fr = 1 + u * total; row = F[k]
        for j, (_, b) in enumerate(NODE): key(b, (row[1 + j * 3], row[2 + j * 3], row[3 + j * 3]), fr, gd)
        hp = rig.pose.bones['hips']; hp.location = inv['hips'] @ Vector((0, 0, (row[0] - .70) * RATIO)); hp.keyframe_insert('location', frame=fr)
        for i in range(3):
            ph = tau * cy * u - i * .9; key(f'tail.{i + 1}', (.10 - tc * .10 + S(ph) * .06, S(ph) * (.18 + .05 * i) - lean * .15, 0), fr)
            ph = tau * 2 * cy * u - i * 1.1; fl = .12 + .14 * sa; key(f'scarf.{i + 1}', (.10 + S(ph) * fl * .5, S(ph + 1) * fl * .8 - lean * .1, 0), fr)
            key(f'hair.{i + 1}', (.05 * sa + S(ph + .6) * fl * .35, S(ph * .5 * (2 if cy > 1 else 1) * 1.0 + 1) * fl * .35 if False else S(ph + 1.4) * fl * .30 - lean * .08, 0), fr)
            key(f'cape.{i + 1}', (-(cl_ * (.62 if i == 0 else .22) + S(ph) * fl * .45), 0, S(ph + 1) * fl * .25 + lean * .06), fr)
        for si, s in enumerate('LR'):
            ph = tau * 3 * u + si * 1.7; sg = 1 if s == 'L' else -1; key('ear.' + s, (eb + S(ph) * ef, 0, -.06 * sg - lean * .1), fr)
            ph = tau * 2 * cy * u; key('wing.' + s, (0, S(ph + .8) * wf * .3 * sg, -sg * (S(ph) * wf + .05)), fr)
    act.use_frame_range = True; act.frame_start = 1; act.frame_end = 1 + total; act.use_cyclic = bool(cl['loop'])
bpy.ops.object.mode_set(mode='OBJECT'); bpy.ops.object.select_all(action='SELECT'); OUT = os.path.abspath(sys.argv[1])
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_skins=True, export_yup=True, export_animation_mode='ACTIONS', export_force_sampling=False, export_optimize_animation_size=True, export_def_bones=False)
print('SIZE', os.path.getsize(OUT))
