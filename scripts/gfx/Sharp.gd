class_name Sharp
extends ColorRect
## مرشّح حدّة فوق مشهد السباق وتحت كل الواجهة: يسمح برسم المشهد بدقة أقل بلا ضبابية.


static func add(to: Node) -> Sharp:
	var l := CanvasLayer.new()
	l.layer = -1
	to.add_child(l)
	var s := Sharp.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sharpen.gdshader")
	s.material = m
	l.add_child(s)
	return s


func _process(_d: float) -> void:
	var k := get_viewport().scaling_3d_scale
	visible = k < 0.985
	var m := material as ShaderMaterial
	var r := clampf(0.80 / maxf(k, 0.3), 1.0, 1.7)
	if m.get_shader_parameter("reach") != r:
		m.set_shader_parameter("reach", r)
