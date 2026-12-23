class_name Minimap
extends Control
## خريطة صغيرة تدور مع اللاعب: الطرق الرئيسية والبديلة أمامه، الطريق الذهبي، ومواضع المتسابقين. تساعد على اختيار الطريق قبل المفترق.

const SCALE := 0.98            # بكسل مرجعي لكل متر
const STEP_M := 6.0

var data: TrackData
var logic: RaceLogic
var icons: Array = []          # أيقونة كل متسابق
var colors: Array = []
var _lines: Array = []         # {pts, col, w, dash}
var _c := Vector2.ZERO
var _rot := 0.0
var _finish := Vector2.ZERO
var _launch: Array = []


func setup(p_data: TrackData, p_logic: RaceLogic, p_icons: Array, p_colors: Array) -> void:
	data = p_data
	logic = p_logic
	icons = p_icons
	colors = p_colors
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_lines.append({"pts": _path(0.0, VolcTrack.L if TrackData.is_volcano() else minf(TrackData.FINISH_S + 30.0, TrackData.LENGTH)), "col": Color("dfeaff"), "k": -1})
	if TrackData.has_warps():      # كل قطعة خط مستقل
		_lines.clear()
		var cuts: Array = [0.0]
		cuts.append_array(data.warps)
		cuts.append(TrackData.FINISH_S + 30.0)
		for i in range(cuts.size() - 1):
			_lines.append({"pts": _path(cuts[i], float(cuts[i + 1]) - 0.1), "col": Color("dfeaff"), "k": -1})
	for k in range(data.branches.size()):
		if float(data.branches[k].s0) < TrackData.FINISH_S:
			_lines.append({"pts": _path(TrackData.br_s(k, 0.0), TrackData.br_s(k, data.branches[k].len)), "col": Color("ffcb2e") if TrackData.gold == k else Color("63e08a"), "k": k})
	_finish = _p2(TrackData.FINISH_S, 0.0)
	_rot = _heading(TrackData.START_S)


func _p2(s: float, x: float) -> Vector2:
	var c := data.center(s) + data.right_flat(maxf(s, 0.0)) * x
	return Vector2(c.x, c.z)


func _path(a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := a
	while s < b:
		out.append(_p2(s, 0.0))
		s += STEP_M
	out.append(_p2(b - 0.01, 0.0))
	return out


func _heading(s: float) -> float:
	var f := data.forward(s)
	return atan2(f.x, -f.z)


func _process(delta: float) -> void:
	if logic == null or not is_visible_in_tree():
		return
	if _map == null:
		var bg := ColorRect.new()
		bg.color = Color(0.04, 0.08, 0.24, 0.62)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.show_behind_parent = true
		add_child(bg)
		_map = Control.new()
		_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map.show_behind_parent = true
		_map.draw.connect(_draw_map)
		clip_contents = true
		add_child(_map)
	var r := logic.runners[logic.player]
	_c = _p2(r.s, r.x)
	_rot = lerp_angle(_rot, _heading(r.s), 1.0 - exp(-delta * 5.0))
	_map.rotation = -_rot
	_map.position = Vector2(size.x * 0.5, size.y * 0.74) - (_c * SCALE).rotated(-_rot)
	queue_redraw()


## الطرق تُرسم مرة واحدة فقط، وكل إطار يحرّك الرسم ويدوّره (كان يعيد حساب مئات النقاط كل إطار).
var _map: Control


func _draw_map() -> void:
	for pass_ in range(2):
		for l in _lines:
			var pts := PackedVector2Array()
			for p in l.pts:
				pts.append(p * SCALE)
			if pts.size() < 2:
				continue
			var main: bool = int(l.k) < 0
			if pass_ == 0:
				_map.draw_polyline(pts, Color(0.02, 0.05, 0.18, 0.95), 15.0 if main else 12.0, true)
			else:
				_map.draw_polyline(pts, l.col, 9.0 if main else 7.0, true)
	var f := _finish * SCALE
	for i in range(4):
		for j in range(2):
			_map.draw_rect(Rect2(f + Vector2(-16 + i * 8, -8 + j * 8), Vector2(8, 8)), Color.WHITE if (i + j) % 2 == 0 else Color("20242e"))


func _to(p: Vector2) -> Vector2:
	return (p - _c).rotated(-_rot) * SCALE + Vector2(size.x * 0.5, size.y * 0.74)


func _draw() -> void:
	if logic == null:
		return
	for i in range(logic.runners.size()):
		if i != logic.player:
			var r := logic.runners[i]
			_dot(_to(_p2(r.s, r.x)), i, 15.0, colors[i])
	_dot(_to(_c), logic.player, 19.0, Color("ffffff"))


func _dot(p: Vector2, i: int, r: float, col: Color) -> void:
	var inside := Rect2(Vector2.ZERO, size).grow(-r * 0.6)
	var q := p.clamp(inside.position, inside.end)
	var dim := 1.0 if q.distance_to(p) < 1.0 else 0.55      # خارج الخريطة: يلتصق بالحافة باهتًا
	draw_circle(q, r, Color(0.03, 0.05, 0.16, 0.9 * dim))
	draw_circle(q, r - 2.0, Color(col, dim))
	if icons[i] != null:
		draw_texture_rect(icons[i], Rect2(q - Vector2.ONE * (r + 2.0), Vector2.ONE * (r + 2.0) * 2.0), false, Color(1, 1, 1, dim))
