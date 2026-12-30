class_name AbilityFx
extends Node3D
## جسيمات القدرات: باعث واحد لكل متسابق يُضبط حسب قدرته (نار، ثلج، غبار، بريق...) + صواعق زين.
## الجسيمات لوحات ناعمة تواجه الكاميرا؛ لا تُنشأ أي عقدة أثناء السباق.

# المفاتيح: c تدرج الألوان، n العدد، life، v السرعة، dir الاتجاه المحلي (+z خلف المتسابق)، spread، g الجاذبية، size، add إضاءة جمعية، y الارتفاع، tex شكل
const KITS := {
	"fox": {"c": [Color(0.7, 1, 1, 0.9), Color(0.2, 0.75, 1, 0.6), Color(0.1, 0.4, 1, 0)], "n": 26, "life": 0.5, "v": 2.5, "dir": Vector3(0, 0.2, 1), "spread": 35.0, "g": 0.5, "size": 0.38, "add": true, "y": 0.8, "tex": "star"},
	"bombo": {"c": [Color(1, 0.95, 0.6, 1), Color(1, 0.4, 0.1, 0.8), Color(0.6, 0.05, 0, 0)], "n": 30, "life": 0.4, "v": 6.0, "dir": Vector3(0, 0.3, -1), "spread": 40.0, "g": 1.0, "size": 0.8, "add": true, "y": 1.0, "tex": "soft"},
	"ziko": {"c": [Color(0.55, 0.5, 0.9, 0.55), Color(0.3, 0.25, 0.6, 0.35), Color(0.2, 0.2, 0.4, 0)], "n": 26, "life": 0.7, "v": 1.6, "dir": Vector3(0, 0.3, 1), "spread": 60.0, "g": 0.6, "size": 0.95, "add": false, "y": 0.6, "tex": "soft"},
	"robo": {"c": [Color(1, 1, 0.8, 1), Color(1, 0.55, 0.1, 0.85), Color(0.35, 0.35, 0.4, 0)], "n": 34, "life": 0.45, "v": 7.5, "dir": Vector3(0, -1, 0.15), "spread": 14.0, "g": -1.0, "size": 0.6, "add": true, "y": 0.25, "tex": "soft"},
	"lulu": {"c": [Color(1, 0.8, 1, 1), Color(0.85, 0.3, 1, 0.8), Color(0.5, 0.1, 0.9, 0)], "n": 34, "life": 0.8, "v": 2.6, "dir": Vector3(0, 1, 0.6), "spread": 70.0, "g": -1.5, "size": 0.42, "add": true, "y": 0.7, "tex": "star"},
	"dino": {"c": [Color(0.86, 0.66, 0.44, 0.75), Color(0.72, 0.52, 0.36, 0.5), Color(0.6, 0.45, 0.32, 0)], "n": 40, "life": 0.75, "v": 7.5, "dir": Vector3(0, 0.12, 0), "spread": 180.0, "flat": 0.88, "g": 1.2, "size": 1.25, "add": false, "y": 0.2, "tex": "soft"},
	"bibo": {"c": [Color(1, 0.95, 1, 0.9), Color(1, 0.6, 0.85, 0.7), Color(1, 0.5, 0.8, 0)], "n": 22, "life": 0.6, "v": 3.5, "dir": Vector3(0, -1, 0), "spread": 55.0, "g": 0.4, "size": 0.7, "add": false, "y": 0.15, "tex": "soft"},
	"batboot": {"c": [Color(1, 1, 1, 0.9), Color(0.55, 0.85, 1, 0.7), Color(0.4, 0.7, 1, 0)], "n": 46, "life": 0.5, "v": 8.0, "dir": Vector3(0, 0.55, 1), "spread": 32.0, "g": -10.0, "size": 0.5, "add": false, "y": 0.1, "tex": "soft"},
	"kung": {"c": [Color(1, 1, 0.8, 0.9), Color(1, 0.82, 0.25, 0.7), Color(1, 0.6, 0.1, 0)], "n": 30, "life": 0.9, "v": 2.2, "dir": Vector3(0, 1, 0), "spread": 25.0, "g": 0.6, "size": 0.42, "add": true, "y": 0.1, "ring": 0.95, "tex": "star"},
	"sosu": {"c": [Color(1, 0.85, 0.4, 0.7), Color(1, 0.42, 0.05, 0.7), Color(0.9, 0.10, 0.02, 0.4), Color(0.25, 0.03, 0.03, 0)], "n": 50, "life": 0.5, "v": 7.0, "dir": Vector3(0, 0.7, 1), "spread": 30.0, "g": 3.0, "size": 0.85, "add": true, "y": 0.6, "ring": 0.35, "tex": "soft"},
	"zain": {"c": [Color(1, 1, 1, 1), Color(0.5, 0.85, 1, 0.9), Color(0.2, 0.4, 1, 0)], "n": 24, "life": 0.3, "v": 4.0, "dir": Vector3(0, 0.4, 1), "spread": 90.0, "g": 0.0, "size": 0.34, "add": true, "y": 0.8, "tex": "star"},
	"arthur": {"c": [Color(1, 1, 1, 1), Color(0.8, 0.95, 1, 0.9), Color(0.6, 0.85, 1, 0)], "n": 60, "life": 1.1, "v": 7.5, "dir": Vector3(0, 0.35, 0), "spread": 180.0, "flat": 0.7, "g": -2.0, "size": 0.36, "add": false, "y": 0.8, "tex": "flake"},
	"slow": {"c": [Color(1, 1, 1, 0.9), Color(0.7, 0.92, 1, 0.8), Color(0.6, 0.85, 1, 0)], "n": 14, "life": 0.7, "v": 0.8, "dir": Vector3(0, 1, 0), "spread": 60.0, "g": -1.0, "size": 0.24, "add": false, "y": 1.0, "ring": 0.6, "tex": "flake"},
}

static var _tex := {}
var _em: Array = []        # CPUParticles3D لكل متسابق
var _key: Array = []
var _bolts: Array = []
var _bolt_t := 0.0
var showcase := -1         # في المقدمة: من يُعرض الآن تظهر جسيمات قدرته


## نسيج صغير يُولَّد مرة واحدة: soft هالة، star بريق رباعي، flake ندفة.
static func texture(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var n := 48
	var im := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var p := Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE
			var r := p.length()
			var a := 0.0
			match kind:
				"star":
					a = clampf(0.10 / (absf(p.x) * absf(p.y) * 14.0 + 0.10) * (1.0 - r), 0.0, 1.0) + clampf(0.5 - r * 1.6, 0.0, 0.5)
				"flake":
					var an := fposmod(atan2(p.y, p.x), PI / 3.0) - PI / 6.0
					var q := Vector2(cos(an), sin(an)) * r
					a = 1.0 if absf(absf(q.y) - q.x * 0.577) < 0.09 and r < 0.92 else 0.0
					if r < 0.24 or (absf(r - 0.58) < 0.07 and absf(absf(q.y) - q.x * 0.577) < 0.22):
						a = 1.0
				_:
					a = pow(clampf(1.0 - r, 0.0, 1.0), 1.3)
			im.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	im.generate_mipmaps()
	_tex[kind] = ImageTexture.create_from_image(im)
	return _tex[kind]


static func particle_mat(kind: String, additive: bool) -> StandardMaterial3D:
	var k := "m_%s_%s" % [kind, additive]
	if _tex.has(k):
		return _tex[k]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = texture(kind)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tex[k] = m
	return m


static func quad(kind: String, additive: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.material = particle_mat(kind, additive)
	return q


func _ready() -> void:
	for i in range(RaceLogic.RACERS):
		var p := CPUParticles3D.new()
		p.emitting = false
		p.local_coords = false
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.55))
		sc.add_point(Vector2(0.25, 1.0))
		sc.add_point(Vector2(1, 0.35))
		p.scale_amount_curve = sc
		add_child(p)
		_em.append(p)
		_key.append("")
	var bm := FxShapes.mat(Color(0.80, 0.95, 1.0, 1.0))
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.vertex_color_use_as_albedo = true
	for i in range(RaceLogic.RACERS):
		var b := MeshInstance3D.new()
		b.mesh = ImmediateMesh.new()
		b.material_override = bm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		_bolts.append(b)


func _setup(i: int, key: String) -> void:
	_key[i] = key
	var k: Dictionary = KITS[key]
	var p: CPUParticles3D = _em[i]
	p.amount = maxi(6, int(float(k.n) * (1.0 if Settings.quality != Settings.Quality.LOW else 0.5)))
	p.lifetime = k.life
	p.mesh = quad(k.tex, k.add)
	(p.mesh as QuadMesh).size = Vector2.ONE * float(k.size)
	p.spread = k.spread
	p.direction = k.dir
	p.local_coords = key not in ["dino", "ziko", "fox"]   # البقية تسير مع المتسابق (وإلا تتأخر خلفه فورًا)
	p.flatness = float(k.get("flat", 0.0))
	p.initial_velocity_min = float(k.v) * 0.5
	p.initial_velocity_max = float(k.v)
	p.gravity = Vector3(0, float(k.g), 0)
	var r := float(k.get("ring", 0.0))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r if r > 0.0 else 0.22
	var burst: bool = key in ["dino", "arthur", "bombo"]
	p.explosiveness = 0.92 if burst else 0.0
	p.one_shot = burst
	var g := Gradient.new()
	var cs: Array = k.c
	var of := PackedFloat32Array()
	for j in range(cs.size()):
		of.append(float(j) / (cs.size() - 1))
	g.offsets = of
	g.colors = PackedColorArray(cs)
	p.color_ramp = g


## انفجار القدرات الدفعية لحظة الاستخدام.
func burst(i: int, key: String) -> void:
	if key in ["dino", "arthur", "bombo"]:
		_setup(i, key)
		_em[i].restart()
		_em[i].emitting = true


func update(delta: float, logic: RaceLogic, data: TrackData, focus_s: float) -> void:
	_bolt_t -= delta
	var redraw := _bolt_t <= 0.0
	if redraw:
		_bolt_t = 0.045
	for i in range(RaceLogic.RACERS):
		var a := logic.runners[i]
		var p: CPUParticles3D = _em[i]
		var near := data.apart(a.s, focus_s) < 45.0
		var active := near and (a.t_dash > 0.0 or i == showcase) and a.state != Runner.State.FALLING
		var key := a.ability if active else ("slow" if near and a.t_slow > 0.0 else "")
		var ability_burst: bool = key in ["dino", "arthur", "bombo"]
		if key != "" and not ability_burst:
			if _key[i] != key:
				_setup(i, key)
			p.emitting = true
		elif key == "" and not p.one_shot:
			p.emitting = false
		var kit: Dictionary = KITS.get(_key[i], KITS["fox"])
		var b := data.frame(a.s).basis
		p.global_transform = Transform3D(b, data.world(a.s, a.x, a.y + float(kit.y)))
		var bolt: MeshInstance3D = _bolts[i]
		bolt.visible = active and a.ability == "zain"
		if bolt.visible:
			bolt.global_transform = Transform3D(b, data.world(a.s, a.x, a.y))
			if redraw:
				_draw_bolts(bolt.mesh as ImmediateMesh)


## صواعق متعرجة حول الجسم تتغير كل 45 مللي ثانية.
func _draw_bolts(im: ImmediateMesh) -> void:
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(5):
		var an := randf() * TAU
		var pt := Vector3(cos(an) * 0.45, randf_range(0.2, 0.7), sin(an) * 0.45 + 0.1)
		var step := Vector3(cos(an) * 0.10, 0.28, sin(an) * 0.05 + 0.10)
		for k in range(5):
			var q := pt + step + Vector3(randf_range(-0.22, 0.22), randf_range(-0.12, 0.12), randf_range(-0.12, 0.12))
			for lay in [[0.085, Color(0.15, 0.45, 1.0, 0.7)], [0.030, Color(1, 1, 1, 1)]]:
				var w: Vector3 = (q - pt).cross(Vector3(0, 0, 1)).normalized() * float(lay[0]) * (1.0 - k * 0.15)
				im.surface_set_color(lay[1])
				for v in [pt - w, pt + w, q + w, pt - w, q + w, q - w]:
					im.surface_add_vertex(v)
			pt = q
	im.surface_end()
