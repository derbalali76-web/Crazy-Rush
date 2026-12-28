class_name RacerAI
extends RefCounted
## متحكم المتسابق الآلي: يقرأ المسار ويولّد نفس مدخلات اللاعب (steer/jump/slide/punch/special).
## المهارة (0..1) تحدد احتمال الخطأ وسرعة الاستجابة ونزعة الهجوم.

var skill := 0.8
var aggression := 0.5
var lane_x := 0.0
var _tick := 0.0
var _rng := RandomNumberGenerator.new()
var _decided: Dictionary = {}     # معرّف العائق -> هل سيتصرف بشكل صحيح
var _lane_t := 0.0
var _lap := 0
const MERCY := 8.0            # من ضُرب للتو يتركه الآخرون: لا يتناوبون عليه
var chasing := false
var _routes := {}              # معرّف التفرع -> true للمسار العلوي (اختصار بمهارة) / false للنفق


func _init(p_skill: float, p_aggr: float, seed_v: int) -> void:
	skill = p_skill
	aggression = p_aggr
	_rng.seed = seed_v
	lane_x = _rng.randf_range(-4.5, 4.5)


## أهداف التزلج: بوابة التعرج أو منحدر القفز القادم، والشقلبة في الهواء.
func _ride_goals(r: Runner, free: bool) -> void:
	if free:
		for list in [r.track.gates, r.track.kickers, r.track.rails_ice]:
			for g in list:
				var d := float(g.s) - r.s
				if d > 0.5 and d < 24.0:
					var key := "g%.0f" % float(g.s)
					if not _routes.has(key):
						_routes[key] = _rng.randf() < 0.25 + 0.55 * skill
					if _routes[key]:
						lane_x = float(g.x)
						_lane_t = 0.3
					break
	if r.riding and r._air_big and r.t_trick < 0.0 and r.trick_n == 0 and r.vy > -2.0 and r.vy < 9.0:
		var k2 := "t%d" % int(r._respawn_s)
		if not _routes.has(k2):
			_routes[k2] = _rng.randf() < 0.2 + 0.6 * skill
		if _routes[k2]:
			r.input.steer = [0.0, 1.0, -1.0][int(r.s) % 3]
			r.input.jump = true


## على السكك: اختر سكة سليمة خلال 30 م القادمة، والأقرب إليك أولًا.
func _cart(r: Runner) -> void:
	r.input.steer = 0.0
	if r.t_hop > 0.0:
		return
	var best := r.cart_lane
	var bv := -1e9
	for i in range(3):
		var lx := r.lane_pos(i)
		var clear := r.track.clear_ahead(r.s, lx)
		var v := minf(clear, 26.0) - 4.0 * absf(i - r.cart_lane)
		if v > bv:
			bv = v
			best = i
	if best != r.cart_lane and _decide("c%d_%d" % [int(r.s / 14.0), int(r.time / 0.7)], 0.72 + 0.28 * skill):
		r.cart_shift(1 if best > r.cart_lane else -1)
	lane_x = r.x


## الطيران: الحلقة القادمة أولًا، مع تفادي الطائرات وأشعة الإعلانات.
func _wing(r: Runner) -> void:
	var lv := r.wing_lv
	var goal := lv
	var tx := lane_x
	for i in range(r._ring_i, r.track.rings.size()):
		var g: Dictionary = r.track.rings[i]
		var ds := float(g.s) - r.s
		if ds < 1.5:
			continue
		if ds < 30.0 and _decide("r%d" % i, 0.35 + 0.55 * skill):
			tx = float(g.x)
			goal = int(g.lv)
		break
	for o in r.track.obs_ahead(r.s):
		if o.type != "drone" and o.type != "holo":
			continue
		var d := float(o.s) - r.s
		if d < -0.5 or d > 15.0 or not _decide("w%.0f_%.0f" % [o.s, o.x], 0.55 + 0.45 * skill):
			continue
		if o.type == "holo":
			if int(o.lv) == goal or int(o.lv) == lv and d < 5.0:
				goal = 1 if int(o.lv) != 1 else (2 if lv == 2 else 0)
		elif int(o.lv) == lv and absf(float(o.x) - r.x) < 1.9 or int(o.lv) == goal and absf(float(o.x) - tx) < 1.9 and d < 9.0:
			var sd := signf(r.x - float(o.x))
			tx = float(o.x) + (sd if sd != 0.0 else 1.0) * 2.7
			if absf(tx) > 7.0:
				tx = float(o.x) - signf(tx) * 2.7
	lane_x = tx
	_lane_t = 0.3
	if goal != lv and _tick <= 0.0:
		_tick = lerpf(0.30, 0.16, skill)
		if goal > lv:
			r.input.jump = true
		else:
			r.input.slide = true
	r.input.steer = clampf((lane_x - r.x) * 0.9, -1.0, 1.0)


## بين الفطر وعلى الكروم: صوّب إلى أقرب قبعة في الصف القادم، واضغط في اللحظة المناسبة.
func _forest_air(r: Runner) -> void:
	r.input.steer = 0.0
	if r.swing >= 0:
		if r._sw_tap == 0 and r.swing_u() > 0.78 and _decide("sw%d" % r.swing, 0.20 + 0.65 * skill):
			r.input.jump = true
		return
	var rows: Array = r.track.hops[r.hop_i].rows
	if r.hop_row + 1 < rows.size():
		var row: Dictionary = rows[r.hop_row + 1]
		var left := (r._hop_b - r.s) / maxf(r.speed, 1.0)
		var tx := ForestTrack.nearest_cap(row, r.x, r.time + left)
		if not _decide("hp%d_%d_%d" % [r.hop_i, r.hop_row, r.falls], 1.0 - (1.0 - skill) * 0.30):
			tx += 1.9 if tx < 1.0 else -1.9
		lane_x = tx
		r.input.steer = clampf((tx - r.x) * 0.9, -1.0, 1.0)
	if r._hop_tap == 0 and r.hop_u() > 0.82 and _decide("ht%d_%d" % [r.hop_i, r.hop_row], 0.15 + 0.6 * skill):
		r.input.jump = true


## واجهة القيادة الآلية: على نظام «يتبع الإصبع» يتحول الهدف الجانبي إلى سحبات.
func update(dt: float, r: Runner, others: Array) -> void:
	if r.lap != _lap:      # لفة جديدة: قرارات جديدة
		_lap = r.lap
		_routes.clear()
		_decided.clear()
	_drive(dt, r, others)
	if not r.lanes or r.carting:
		return
	r.input.steer = 0.0
	if press:
		_press(r)
	else:
		_thumb(dt, r)


func _drive(dt: float, r: Runner, others: Array) -> void:
	if r.state == Runner.State.FINISHED or r.state == Runner.State.WAIT:
		r.input.steer = 0.0
		return
	if r.state == Runner.State.FALLING:
		for k in _decided.keys():
			if str(k).begins_with("pit"):
				_decided.erase(k)
	_tick -= dt
	_lane_t -= dt
	# تفرعات: اختر المسار (علوي بمهارة وخطر وجائزة سرعة، أو نفق آمن) والتزم بعموده حتى نهاية التفرع
	var fk := r.track.fork_at(r.s, 42.0)
	if not fk.is_empty():
		var fid: String = fk.id
		if not _routes.has(fid):
			_routes[fid] = _rng.randf() < clampf(0.05 + skill * 0.50 + aggression * 0.06, 0.0, 0.9)
		if TrackData.is_volcano() and r.s < float(fk.s0) + 4.0:      # الحمم مرتفعة عند وصوله: الأعلى
			var lp := VolcTrack.lap(r.s)
			if lp == 2 or (lp == 1 and skill > 0.5 and VolcTrack.flood_h(r.track.floods[0], r.time + (float(fk.s0) + 34.0 - r.s) / 15.0) > -1.0):
				_routes[fid] = true
		var col: int = fk.high_col if _routes[fid] else fk.low_col
		lane_x = TrackData.COLX[col]
		_lane_t = 1.0
	# مفترق طرق: قرر مرة واحدة (الطريق الذهبي أكثر إغراءً) والزم جانبك
	if TrackData.has_warps():      # بوابات: اختر واحدة من الموجودة عند الموضع نفسه
		for i in range(r.track.choices.size()):
			var c: Dictionary = r.track.choices[i]
			var dc := float(c.s0) - r.s
			if r.s < TrackData.BR and dc > 0.0 and dc < 40.0:
				var pk := "w%.0f" % float(c.s0)
				if not _routes.has(pk):
					var u := _rng.randf()
					_routes[pk] = -1 if u < 0.38 else 0
					if u >= 0.38:
						var cs: Array = []
						for j in range(r.track.choices.size()):
							if is_equal_approx(float(r.track.choices[j].s0), float(c.s0)):
								cs.append(j)
								if TrackData.gold == int(r.track.choices[j].k):
									cs.append(j)
						_routes[pk] = cs[_rng.randi() % cs.size()]
				if typeof(_routes[pk]) == TYPE_INT and int(_routes[pk]) >= 0:
					if r.pick_i != int(_routes[pk]) or r.pick <= 0:
						r.pick = 1
						r.pick_i = int(_routes[pk])
					lane_x = float(r.track.choices[int(_routes[pk])].hx)
				elif dc < 16.0:
					lane_x = 0.0
					r.pick = 0
				_lane_t = 0.3
				break
	var jn := -1 if TrackData.has_warps() else r.track.junction_ahead(r.s, 24.0 if TrackData.is_volcano() else 40.0 if TrackData.is_city() else 48.0)
	if jn >= 0:
		var b: Dictionary = r.track.branches[jn]
		if not _routes.has(b.id + "*"):
			_routes[b.id + "*"] = _rng.randf() < (0.62 if TrackData.gold == jn else 0.34)
		if r.pick_i != jn:
			r.choose_route(jn, int(signf(b.x0)) * (1 if _routes[b.id + "*"] else -1))
		var sg := signf(b.x0)
		lane_x = sg * 4.4 if _routes[b.id + "*"] else (lane_x if lane_x * sg < 0.4 else -sg * 1.2)
		_lane_t = 0.3
	elif r.s >= TrackData.BR:
		lane_x = clampf(lane_x, -3.4, 3.4)
	# صندوق أداة قريب ويده فارغة: مِل إليه
	if r.item == "" and r.t_roll <= 0.0 and jn < 0 and fk.is_empty():
		for b2 in r.track.boxes:
			var db: float = float(b2.s) - r.s
			if db > 2.0 and db < 16.0 and absf(float(b2.x) - lane_x) < 1.5:
				lane_x = float(b2.x)
				_lane_t = 0.2
				break
	if (TrackData.is_volcano() or TrackData.is_city() or TrackData.is_desert() or TrackData.is_forest()) and not r.carting and jn < 0 and r.track.clear_ahead(r.s, lane_x) < 24.0:
		var bx := lane_x
		var bc := -99.0
		for cx in ([-4.0, 0.0, 4.0] if fk.is_empty() else [lane_x]):
			var cv := r.track.clear_ahead(r.s, cx) - absf(cx - r.x) * 0.6
			if cv > bc:
				bc = cv
				bx = cx
		lane_x = bx
		_lane_t = 0.5
	if TrackData.is_snow():
		_ride_goals(r, jn < 0)
	elif TrackData.is_forest() and jn < 0 and r.s < TrackData.BR:
		for f in r.track.flows:
			if r.s > float(f.s0) - 14.0 and r.s < float(f.s1) - 3.0 and _decide("fl%.0f" % float(f.s0), 0.25 + 0.6 * skill):
				lane_x = float(f.x)
				_lane_t = 0.3
		for q in r.track.trails:
			if r.s > float(q[0]) - 6.0 and r.s < float(q[1]) and _decide("tr%.0f_%d" % [q[0], int(r.s / 36.0)], 0.10 + 0.5 * skill):
				lane_x = ForestTrack.trail_x(q, r.s + r.speed * 0.25)
				_lane_t = 0.2
	if _lane_t <= 0.0:
		_lane_t = _rng.randf_range(1.5, 3.5)
		lane_x = clampf(lane_x + _rng.randf_range(-2.5, 2.5), -4.8, 4.8)
	if r.winging:
		_wing(r)
		return
	if r.carting:
		_cart(r)
		if _tick > 0.0:
			return
	if r.hopping or r.swing >= 0:
		_forest_air(r)
		return
	var steer_target := lane_x
	if _tick > 0.0:
		r.input.steer = clampf((steer_target - r.x) * 0.9, -1.0, 1.0)
		return
	_tick = lerpf(0.09, 0.03, skill)
	var track := r.track
	# حفر: اقفز قبل الحافة بمسافة تناسب السرعة (مع احتمال خطأ ضئيل)
	var lead := r.speed * (0.13 if r.mounted else 0.17) + 0.4
	var pit := track.pit_at(r.s + lead, r.x)
	if not pit.is_empty() and not pit.get("hop", false) and r.is_grounded():
		var key := "pit%d_%d" % [int(pit.s0), TrackData.col_of(r.x)]
		if _decide(key, 1.0 - (1.0 - skill) * (0.22 if TrackData.layout >= 6 else 0.5)):
			r.input.jump = true
	for o in track.obs_ahead(r.s):
		if not o.alive:
			continue
		var d: float = o.s0 - r.s
		if o.type == "meteor":
			if d > -1.0 and d < 15.0 and absf(lane_x - float(o.x)) < 2.2:
				var md := VolcTrack.meteor_dt(o, r.time + (d + 1.4) / maxf(r.speed, 1.0))
				if (md < 0.25 or md > float(o.period) - 0.8) and _decide("m%.0f_%d" % [o.s, int(r.time / 3.0)], skill):
					lane_x = clampf(float(o.x) + (3.1 if float(o.x) < 0.0 else -3.1), -4.8, 4.8)
					_lane_t = 0.4
			continue
		if o.type == "ball":
			if r.s < TrackData.BR and r.s > float(o.a) - 20.0 and r.s < float(o.b):
				var bd := TrackData.ball_s(o, r.time) - r.s
				if bd > -0.5 and bd < (15.0 if float(o.v) > 0.0 else 24.0) and absf(lane_x - float(o.x)) < 2.3:
					var side := signf(lane_x - float(o.x)) if absf(float(o.x)) < 2.0 else -signf(float(o.x))
					lane_x = clampf(float(o.x) + (side if side != 0.0 else 1.0) * 3.0, -4.8, 4.8)
					_lane_t = maxf(_lane_t, 0.4)
			continue
		if d < -0.2 or d > 12.0:
			continue
		if o.type == "crate" and TrackData.is_kit() and absf(float(o.x) - lane_x) < 1.2 and d > 5.0 and _decide("cr%.0f_%.0f" % [o.s, o.x], 0.25 + 0.4 * skill):      # بدّل المسار إن كان الطريق مسدودًا
			_dodge_crate(r, o)
		if o.type == "spikes":
			if r.x > float(o.x0) - 0.5 and r.x < float(o.x1) + 0.5 and _decide("sp%.0f_%.0f" % [o.s, o.x0], 0.45 + 0.55 * skill):
				var up := DesertTrack.spike_k(o, r.time + d / maxf(r.speed, 1.0)) > 0.3 or DesertTrack.spike_k(o, r.time + (d + 2.2) / maxf(r.speed, 1.0)) > 0.3
				if up and d < lead + 0.5 and r.is_grounded():
					r.input.jump = true
			continue
		if o.type == "door":
			if _decide("dr%.0f" % o.s, 0.5 + 0.5 * skill):
				lane_x = DesertTrack.door_x(o, r.time + d / maxf(r.speed, 1.0))
				_lane_t = 0.3
			continue
		if o.type == "devil":
			continue
		if o.type == "whirl":
			if absf(float(o.x) - lane_x) < 2.0 and _decide("wh%.0f_%.0f" % [o.s, o.x], 0.4 + 0.6 * skill):
				lane_x = clampf(float(o.x) + (2.6 if float(o.x) < 0.0 else -2.6), -4.8, 4.8)
				_lane_t = 0.4
			continue
		if o.type == "tram":      # أين سيكون الترام حين أصل؟
			if _decide("t%.0f" % o.s, 0.5 + 0.5 * skill):
				var tx := CityTrack.tram_x(o, r.time + d / maxf(r.speed, 1.0))
				if absf(tx - lane_x) < 4.2:
					lane_x = -4.6 if tx > 0.0 else 4.6
					_lane_t = 0.4
			continue
		if o.type == "hammer":
			# اختر جانبًا خاليًا من المطرقة عند الاقتراب
			if d < 9.0:
				var head := r.hammer_head(o, r.time + d / maxf(r.speed, 1.0))
				var hx: float = head.y
				if absf(hx - lane_x) < 1.9:
					lane_x = clampf(-signf(hx) * 3.0 if absf(hx) > 0.1 else 3.0, -4.8, 4.8)
			continue
		if o.type == "roller":
			var rxp: float = r.roller_x(o, r.time + d / maxf(r.speed, 1.0))
			if absf(rxp - lane_x) < 2.4:
				lane_x = clampf(-signf(rxp) * 4.2 if absf(rxp) > 0.1 else 4.2, -4.8, 4.8)
			continue
		if r.x < o.x0 - 0.6 or r.x > o.x1 + 0.6:
			continue
		var key2 := "o_%s_%.1f_%.1f" % [o.type, o.s, o.x0]
		var ok := _decide(key2, skill)
		match o.type:
			"log":
				if ok and d < lead + 0.6 and r.is_grounded():
					r.input.jump = true
			"vine":
				if ok and d < lead + 0.8:
					r.input.slide = true
			"crate":
				if ok and d < (r.speed * Runner.PUNCH_HIT_AT + 1.2 if TrackData.is_kit() else 1.5) and r.punch_ready():      # القبضة تصل بعد خُمس ثانية
					r.input.punch = true
				elif ok and d < lead + 0.5 and not r.punch_ready() and int(o.levels) == 1 and r.is_grounded():
					r.input.jump = true
	# قتال: اضرب منافسًا أمامك مباشرة
	if r.punch_ready() and r.state != Runner.State.STUMBLE:
		for other in others:
			if other == r or other.t_invuln > 0.0 or other.t_won > 0.0 or other.time - other.last_hit < MERCY or other.battered():
				continue
			var ds: float = other.s - r.s
			if ds > -0.2 and ds < Runner.PUNCH_RANGE - 0.2 and absf(other.x - r.x) < 1.5:
				if _rng.randf() < aggression * (0.35 + 0.65 * skill):
					if other.human and ds > 0.2:
						r.wind_up(Runner.WIND[RaceLogic.level])
					else:
						r.input.punch = true
					break
	chasing = false
	# هجوم: توجّه نحو أقرب منافس أمامك خلال 7 أمتار
	if aggression > 0.3 and fk.is_empty() and jn < 0:
		var prey: Runner = null      # الأقرب، لا أول القائمة: كانوا يتجمعون كلهم خلف متسابق واحد
		for other in others:
			var ds2: float = other.s - r.s
			if other != r and not other.out and ds2 > 0.6 and ds2 < 14.0 and other.state != Runner.State.FALLING and (prey == null or other.s < prey.s):
				prey = other
		if prey != null:
			if prey.s - r.s < 9.0 and prey.time - prey.last_hit > MERCY and not prey.battered():
				lane_x = lerpf(lane_x, prey.x, 0.8)
			chasing = true
	# قدرة خاصة: عند الجاهزية في مقطع مستقيم
	var fits := true
	if r.ability == "robo" or r.ability == "bibo":        # لا قفزة عالية في نفق أو قبله مباشرة
		for tn in r.track.tunnels:
			if r.s > float(tn.s0) - 22.0 and r.s < float(tn.s1):
				fits = false
	elif r.ability == "bombo":     # اللكمة الخارقة فقط حين يوجد خصم أمامه
		fits = false
		for other in others:
			if other != r and other.s > r.s and other.s - r.s < Runner.SUPER_RANGE and absf(other.x - r.x) < Runner.SUPER_REACH_X:
				fits = true
	elif r.ability == "dino" or r.ability == "arthur" or r.ability == "kung":
		var reach := RaceLogic.STORM_R if r.ability == "arthur" else (RaceLogic.STOMP_R if r.ability == "dino" else 4.0)
		fits = false
		for other in others:
			if other != r and absf(other.s - r.s) < reach:
				fits = true
	elif r.ability == "lulu":       # الفخ لمن خلفها
		fits = false
		for other in others:
			if other.s < r.s - 2.0 and other.s > r.s - 30.0:
				fits = true
	elif r.ability == "batboot":    # الانزلاق يصطدم بالجذوع والصناديق ويسقط في الحفر: يحتاج طريقًا خاليًا
		var room := r.speed * 1.5
		for q in range(1, 12):
			if not track.solid_at(r.s + room * q / 11.0, r.x):
				fits = false
		for o in track.obs_ahead(r.s):
			if o.alive and o.type != "vine" and o.s > r.s and o.s - r.s < room:
				fits = false
	if fits and r.dash_ready() and r.state == Runner.State.RUN and _rng.randf() < 0.02:
		r.input.special = true
	r.input.steer = 0.0 if r.carting else clampf((steer_target - r.x) * 0.9, -1.0, 1.0)


func _dodge_crate(r: Runner, o: Dictionary) -> void:
	var lx: Array = Runner.LANE_W if r.s < TrackData.BR else Runner.LANE_BR
	var best := lane_x
	var bd := 1e9
	for cx in lx:
		var free := true
		for q in r.track.obs_ahead(r.s):
			if q.alive and absf(float(q.s) - float(o.s)) < 3.0 and q.type in ["crate", "log", "vine"] and float(cx) > float(q.x0) - 0.6 and float(cx) < float(q.x1) + 0.6:
				free = false
		if free and absf(float(cx) - r.x) < bd:
			bd = absf(float(cx) - r.x)
			best = cx
	if bd < 1e8:
		lane_x = best
		_lane_t = 0.6


func _decide(key: String, p: float) -> bool:
	if not _decided.has(key):
		_decided[key] = _rng.randf() < p
	return _decided[key]


var press := false               # يقود بالضغط على جانبي الشاشة
var _pr_dir := 0


func _press(r: Runner) -> void:
	var rl := r.track.rails(r.s)
	var d := clampf(lane_x, rl.x, rl.y) - r.x - r._ln_v * r.rate / Runner.HOLD_K      # أين سيقف لو رفع إصبعه الآن
	if _pr_dir != 0 and d * _pr_dir <= 0.05:
		_pr_dir = 0
	elif _pr_dir == 0 and absf(d) > 0.55:
		_pr_dir = int(signf(d))
	r.input.hold = _pr_dir
	r.input.hold_tap = false


var _th_left := 0.0
var _th_t := 0.0


## إصبع وهمي نحو المكان الذي يختاره الحاسوب، بسحبات قصيرة كالبشر (للتصوير والاختبار).
func _thumb(dt: float, r: Runner) -> void:
	if _th_t <= 0.0:
		var rl := r.track.rails(r.s)
		var w := r.lane_x(2)
		var d := clampf(lane_x, rl.x, rl.y) / w - r._side
		if absf(d) > 0.22:
			_th_left = clampf(d, -1.3, 1.3)
			_th_t = 0.20
		return
	var k := minf(dt / _th_t, 1.0)
	r.input.drag = _th_left * k
	_th_left -= r.input.drag
	_th_t -= dt
	if _th_t <= 0.0:
		_th_t = 0.0
		_th_left = 0.0
