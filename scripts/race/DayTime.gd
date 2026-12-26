class_name DayTime
extends RefCounted
## أوقات أخرى للحلبة: تلوين أخير (داخل مرور الصورة نفسه، فلا يكلّف الهاتف شيئًا) مع شمس وضباب مختلفين.
## 0 = وقت الحلبة الأصلي دائمًا.

const NAMES := {"day": "نهار", "sunset": "غروب", "night": "ليل", "dawn": "فجر"}
const OPTS := {
	"waterfalls": ["day", "sunset", "night"],
	"desert": ["day", "sunset", "night"],
	"forest": ["night", "dawn"],
	"city": ["night", "sunset"],
	"snow": ["night", "dawn"],
	"volcano": ["sunset", "night"],
}
## [نقاط منحنى كل قناة عند 0، 0.25، 0.5، 1]، لون الشمس، قوتها، ارتفاعها، ضرب الضباب
const LOOK := {
	"sunset": {"r": [0.03, 0.31, 0.60, 1.0], "g": [0.0, 0.20, 0.43, 0.93], "b": [0.05, 0.23, 0.41, 0.80], "fog": Color(0.95, 0.74, 0.60), "sun": Color("ffb070"), "e": 1.12, "tilt": -26.0},
	"dawn": {"r": [0.03, 0.34, 0.64, 1.0], "g": [0.01, 0.25, 0.51, 0.98], "b": [0.03, 0.25, 0.47, 0.88], "fog": Color(0.88, 0.74, 0.72), "sun": Color("ffd0b0"), "e": 1.15, "tilt": -30.0},
	"night": {"r": [0.0, 0.07, 0.18, 0.90], "g": [0.01, 0.11, 0.27, 0.94], "b": [0.04, 0.22, 0.48, 1.0], "fog": Color(0.46, 0.50, 0.58), "sun": Color("b8ccff"), "e": 0.78, "tilt": 0.0},
}


static func kind(track: String, i: int) -> String:
	var o: Array = OPTS.get(track, ["day"])
	return o[clampi(i, 0, o.size() - 1)]


static func apply(track: String, i: int, env: Environment, sun: DirectionalLight3D) -> void:
	if i <= 0:
		return
	var k := kind(track, i)
	var l: Dictionary = LOOK[k]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 1.0])
	var cs := PackedColorArray()
	for q in range(4):
		cs.append(Color(l.r[q], l.g[q], l.b[q]))
	g.colors = cs
	var t := GradientTexture1D.new()
	t.width = 128
	t.gradient = g
	env.adjustment_enabled = true
	env.adjustment_color_correction = t
	var pano := PanoramaSkyMaterial.new()      # السماءان من tools/gen_time_skies.py
	pano.panorama = load("res://assets/sky_%s.webp" % ("night" if k == "night" else "sunset"))
	env.sky.sky_material = pano
	env.fog_light_color = l.fog
	sun.light_color = l.sun
	sun.light_energy *= float(l.e)
	if float(l.tilt) < 0.0:
		sun.rotation_degrees.x = l.tilt
