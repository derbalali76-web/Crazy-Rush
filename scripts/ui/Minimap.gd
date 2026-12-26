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
	var r := logic.runners[logic.player]
	_rot = lerp_angle(_rot, _heading(r.s), 1.0 - exp(-delta * 5.0))
	_n += 1
	if _n % 4 == 1:      # لوحة الأعلى تُحدَّث 12 مرة في الثانية، فلا داعي للرسم أكثر
		_c = _p2(r.s, r.x)
		queue_redraw()


var _n := 0


## ما حول المتسابق من الطرق فقط، يُرسم في مكانه مباشرة. (كان لوحًا كبيرًا واحدًا يُدار، فيختفي معظم السباق على بعض الهواتف.)
func _draw_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.08, 0.24, 0.62))
	var xf := Transform2D(-_rot, Vector2.ONE * SCALE, 0.0, Vector2(size.x * 0.5, size.y * 0.74)) * Transform2D(0.0, -_c)
	var far := (size.length() + 30.0) / SCALE
	var near: Array = []
	for l in _lines:
		var run := PackedVector2Array()
		var last := Vector2.INF
		for p in l.pts:
			if absf(p.x - _c.x) < far and absf(p.y - _c.y) < far:
				if run.is_empty() and last != Vector2.INF:
					run.append(xf * last)
				run.append(xf * p)
			elif not run.is_empty():
				run.append(xf * p)
				near.append([run, l])
				run = PackedVector2Array()
			last = p
		if run.size() > 1:
			near.append([run, l])
	for q in near:
		draw_polyline(q[0], Color(0.02, 0.05, 0.18, 0.95), 15.0 if int(q[1].k) < 0 else 12.0)
	for q in near:
		draw_polyline(q[0], q[1].col, 9.0 if int(q[1].k) < 0 else 7.0)
	shown = near.size()
	var f := xf * _finish
	if Rect2(Vector2.ZERO, size).grow(20.0).has_point(f):
		draw_set_transform(f, -_rot)
		for i in range(4):
			for j in range(2):
				draw_rect(Rect2(Vector2(-16 + i * 8, -8 + j * 8), Vector2(8, 8)), Color.WHITE if (i + j) % 2 == 0 else Color("20242e"))
		draw_set_transform(Vector2.ZERO)


var shown := 0      # للاختبار: كم قطعة طريق ظاهرة


func _to(p: Vector2) -> Vector2:
	return (p - _c).rotated(-_rot) * SCALE + Vector2(size.x * 0.5, size.y * 0.74)


func _draw() -> void:
	if logic == null:
		return
	_draw_map()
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
