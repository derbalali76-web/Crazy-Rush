class_name Sharp
extends TextureRect
## مشهد السباق يُرسم في نافذة فرعية بدقة أقل، ثم يُعرض تحت الواجهة بمرشّح حدّة.
## كان المرشّح يقرأ الشاشة نفسها (hint_screen_texture)، ونسخها كاملة في كل إطار يقصم معالجات الهواتف: هاتف علي هبط من 60 إلى 37.
## الكاميرا الحقيقية تبقى في النافذة الرئيسية (للحسابات)، وهنا نسخة منها تتبعها.

var vp: SubViewport
var cam: Camera3D


static func add(to: Node) -> Sharp:
	var l := CanvasLayer.new()
	l.layer = -1
	to.add_child(l)
	var s := Sharp.new()
	l.add_child(s)
	return s


func _ready() -> void:
	process_priority = 1000      # بعد أن يحرّك السباق كاميرته
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vp = SubViewport.new()
	vp.world_3d = get_viewport().find_world_3d()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.gui_disable_input = true
	add_child(vp)
	cam = Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	texture = vp.get_texture()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sharpen.gdshader")
	material = m
	follow()


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _process(_d: float) -> void:
	follow()


func follow() -> void:
	var root := get_viewport()
	if not root.disable_3d:
		root.disable_3d = true
	var k := root.scaling_3d_scale
	var full := Vector2(get_window().size)
	var sz := Vector2i(maxi(2, ceili(full.x * k)), maxi(2, ceili(full.y * k)))
	if vp.size != sz:
		vp.size = sz
		(material as ShaderMaterial).set_shader_parameter("amount", 0.17 if k < 0.985 else 0.0)
	if vp.msaa_3d != root.msaa_3d:
		vp.msaa_3d = root.msaa_3d
	if vp.mesh_lod_threshold != root.mesh_lod_threshold:
		vp.mesh_lod_threshold = root.mesh_lod_threshold
	var c := root.get_camera_3d()
	if c == null:
		return
	_grade(c)
	cam.global_transform = c.get_camera_transform()
	cam.fov = c.fov
	cam.near = c.near
	cam.far = c.far
	cam.keep_aspect = c.keep_aspect
	cam.cull_mask = c.cull_mask
	cam.attributes = c.attributes
	cam.environment = c.environment


## المحرك يصحح الألوان ويضيف التوهج في مرور منفصل يكلّف هاتف علي 3.8 مللي ثانية، والتوهج نفسه لا يُرى إلا سطوعًا بنحو 3%.
## تبقى قيم البيئة هي المرجع (يغيّرها السباق)، ويطبقها المرشّح هنا.
func _grade(c: Camera3D) -> void:
	var w := c.get_world_3d()
	var env: Environment = w.environment if w.environment else c.environment
	if env == null:
		return
	if env.adjustment_enabled:
		env.adjustment_enabled = false
		_adj = true
	if env.glow_enabled:
		env.glow_enabled = false
		_glow = true
	var k := [_adj, _glow and Settings.quality != Settings.Quality.LOW, env.adjustment_brightness, env.adjustment_contrast, env.adjustment_saturation, env.adjustment_color_correction]
	if k == _gk:
		return
	_gk = k
	var m: ShaderMaterial = material
	m.set_shader_parameter("lift", 1.035 if k[1] else 1.0)
	m.set_shader_parameter("bcs", Vector3(k[2], k[3], k[4]) if _adj else Vector3.ONE)
	m.set_shader_parameter("has_lut", 1.0 if _adj and k[5] != null else 0.0)
	if k[5] != null:
		m.set_shader_parameter("lut", k[5])


var _adj := false
var _glow := false
var _gk := []
