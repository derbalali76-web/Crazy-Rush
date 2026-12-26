"""يكتب scripts/characters/FaceData.gd من /tmp/chars/*_0.json (مراكز العينين ومشوار الفك لكل شخصية)."""
import json, glob, os
R = {}
for f in sorted(glob.glob('/tmp/chars/*_0.json')):
    if 'prop' not in f: R[os.path.basename(f)[:-7]] = {k: ([round(float(q), 2) for q in v] if isinstance(v, list) else (round(float(v), 2) if not isinstance(v, str) else v)) for k, v in json.load(open(f)).items()}
o = 'class_name FaceData\nextends RefCounted\n## مولَّد بـ tools/blender/chars/face_data.py. الوحدات سم بمحاور النحت (x، y أمام، z لأعلى).\nconst D := {\n' + ''.join('\t"%s": %s,\n' % (k, json.dumps(v)) for k, v in R.items()) + '}\n'
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../scripts/characters/FaceData.gd'), 'w', encoding='utf8').write(o); print(o)
