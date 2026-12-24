class_name CharMoves
extends RefCounted
## حركة استعراض خاصة بكل شخصية (المقدمة السينمائية والفوز). تُحسب لحظيًا فوق مقطع الوقوف.
## المحاور بالنسبة للجسم: +x يمين الشخصية، +y أعلى، -z أمامها. الذراع/الساق = [اتجاه العضد، اتجاه الساعد].

const DOWN := Vector3(0, -1, 0)
const FWD := Vector3(0, 0, -1)
const UP := Vector3(0, 1, 0)


static func _k(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, t)


static func _mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k).normalized(), (a[1] as Vector3).lerp(b[1], k).normalized()]


## اليد على الخصر
static func _hip(s: float) -> Array:
	return [Vector3(s * 0.95, -0.6, 0.35).normalized(), Vector3(s * -0.75, -0.55, -0.35).normalized()]


static func _rest(s: float) -> Array:
	return [Vector3(s * 0.30, -1, 0.05).normalized(), Vector3(s * 0.12, -1, -0.35).normalized()]


## يعيد: r,l ذراعان | lr,ll ساقان (اختياري) | yaw,pitch,roll,pos | flip دوران كامل حول مركز الجسم
static func pose(id: String, t: float) -> Dictionary:
	var p := {"r": _rest(1.0), "l": _rest(-1.0), "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "pos": Vector3.ZERO, "flip": 0.0}
	match id:
		"fox":
			# لفة قافزة ثم يشير إلى الكاميرا
			var sp := _k(0.05, 0.55, t)
			p.yaw = sp * TAU
			p.pos = Vector3(0, sin(sp * PI) * 0.55, 0)
			var k := _k(0.45, 0.70, t)
			var nod := sin(t * 9.0) * 0.06 * k
			p.r = _mix([Vector3(0.9, 0.5, 0), Vector3(0.6, 0.8, 0)], [Vector3(0.28, 0.10 + nod, -1).normalized(), Vector3(0.05, 0.12 + nod, -1).normalized()], k)
			p.l = _mix([Vector3(-0.9, 0.5, 0), Vector3(-0.6, 0.8, 0)], _hip(-1.0), k)
			p.roll = -0.10 * k
		"bombo":
			# ملاكمة في الهواء: لكمات متبادلة ثم قبضة مرفوعة
			var ph := t * 3.4
			var end := _k(1.05, 1.25, t)
			for s in [1.0, -1.0]:
				var j := pow(maxf(sin(ph * TAU * 0.5 + (0.0 if s > 0.0 else PI)), 0.0), 0.6)
				var guard := [Vector3(s * 0.55, -0.75, -0.45).normalized(), Vector3(s * -0.35, 0.85, -0.5).normalized()]
				var jab := [Vector3(s * 0.10, 0.12, -1).normalized(), Vector3(s * -0.10, 0.10, -1).normalized()]
				p["r" if s > 0.0 else "l"] = _mix(_mix(guard, jab, j), [Vector3(s * 0.7, 0.45, 0).normalized(), Vector3(s * -0.1, 1, 0).normalized()], end)
			p.yaw = sin(ph * TAU * 0.5) * 0.45 * (1.0 - end)
			p.pos = Vector3(sin(t * 7.0) * 0.06, absf(sin(t * 10.0)) * 0.07, 0)
			p.pitch = -0.10 * (1.0 - end)
		"ziko":
			# ضم اليدين، شقلبة خلفية، ثم وقفة نينجا
			var seal := [Vector3(0.45, -0.70, -0.55).normalized(), Vector3(-0.75, 0.45, -0.50).normalized()]
			var seal_l := [Vector3(-0.45, -0.70, -0.55).normalized(), Vector3(0.75, 0.45, -0.50).normalized()]
			var f := _k(0.32, 0.85, t)
			p.flip = f * TAU
			p.pos = Vector3(0, sin(f * PI) * 1.05, 0)
			var st := _k(0.78, 0.98, t)
			p.r = _mix(seal, [Vector3(0.35, 0.05, -1).normalized(), Vector3(0.0, 0.55, -0.85).normalized()], st)
			p.l = _mix(seal_l, [Vector3(-0.75, 0.25, 0.75).normalized(), Vector3(-0.35, 0.95, 0.2).normalized()], st)
			if f > 0.02 and f < 0.98:
				var tk := sin(f * PI)
				for q in [["lr", 1.0], ["ll", -1.0]]:
					p[q[0]] = _mix([Vector3(q[1] * 0.05, -1, 0), DOWN], [Vector3(q[1] * 0.12, -0.25, -1).normalized(), Vector3(0, -0.8, 0.6).normalized()], tk)
			else:
				p.lr = _mix([Vector3(0.05, -1, 0), DOWN], [Vector3(0.45, -0.85, -0.45).normalized(), Vector3(0.10, -1, 0.15).normalized()], st)
				p.ll = _mix([Vector3(-0.05, -1, 0), DOWN], [Vector3(-0.50, -0.85, 0.30).normalized(), Vector3(-0.25, -0.9, 0.45).normalized()], st)
				p.pos = Vector3(0, -0.10 * st, 0)
			p.yaw = -0.35 * st
		"robo":
			# رقصة الروبوت: حركات متقطعة بزوايا قائمة
			var n := int(t * 4.4)
			var u := _k(0.0, 0.45, fposmod(t * 4.4, 1.0))
			var a := n % 2 == 0
			var up_r := [Vector3(1, 0.0, 0), Vector3(0.05, 1, 0).normalized()]
			var dn_r := [Vector3(1, 0.0, 0), Vector3(0.05, -1, 0).normalized()]
			var up_l := [Vector3(-1, 0.0, 0), Vector3(-0.05, 1, 0).normalized()]
			var dn_l := [Vector3(-1, 0.0, 0), Vector3(-0.05, -1, 0).normalized()]
			p.r = _mix(_swing(dn_r, u, a, 1.0), up_r if a else dn_r, 1.0 if u > 0.98 else 0.0)
			p.l = _mix(_swing(up_l, u, a, -1.0), dn_l if a else up_l, 1.0 if u > 0.98 else 0.0)
			var y0 := 0.38 if a else -0.38
			p.yaw = lerpf(-y0, y0, u)
			p.roll = lerpf(0.10, -0.10, u) * (1.0 if a else -1.0)
			p.pos = Vector3(0, 0.05 * sin(u * PI), 0)
		"lulu":
			# ترسم بعصاها دائرة فوق رأسها وتدور
			var an := t * 8.5
			p.r = [Vector3(0.45 + cos(an) * 0.30, 0.95, sin(an) * 0.35).normalized(), Vector3(cos(an) * 0.55, 1.0, sin(an) * 0.55).normalized()]
			p.l = [Vector3(-1, -0.15, 0.1).normalized(), Vector3(-0.9, 0.35, -0.2).normalized()]
			p.yaw = _k(0.15, 1.0, t) * TAU
			p.pos = Vector3(0, 0.12 + 0.10 * sin(t * 5.0), 0) * _k(0.0, 0.3, t)
			p.roll = sin(t * 5.0) * 0.08
		"dino":
			# زئير ودوسات متناوبة
			var stp := sin(t * 11.0)
			var claw := sin(t * 22.0) * 0.12
			for s in [1.0, -1.0]:
				p["r" if s > 0.0 else "l"] = [Vector3(s * 0.85, 0.30 + claw, -0.45).normalized(), Vector3(s * 0.05, 0.75, -0.70 + claw).normalized()]
			for q in [["lr", 1.0], ["ll", -1.0]]:
				var lift := maxf(stp * q[1], 0.0)
				p[q[0]] = _mix([Vector3(q[1] * 0.22, -1, 0).normalized(), DOWN], [Vector3(q[1] * 0.35, -0.35, -0.9).normalized(), Vector3(0, -1, 0.1).normalized()], lift)
			p.roll = stp * 0.14
			p.pitch = -0.22 + 0.10 * sin(t * 30.0) * _k(0.3, 0.5, t) * 0.5
			p.pos = Vector3(0, absf(stp) * 0.06, 0)
		"bibo":
			# ثلاث قفزات أرنب ولفة في الأخيرة
			var h := t * 2.3
			var hop := absf(sin(h * PI))
			for s in [1.0, -1.0]:
				p["r" if s > 0.0 else "l"] = _mix([Vector3(s * 0.45, -0.75, -0.40).normalized(), Vector3(s * -0.1, 0.55, -0.85).normalized()], [Vector3(s * 0.75, 0.75, 0).normalized(), Vector3(s * 0.35, 1, 0).normalized()], hop * _k(1.7, 2.0, h))
			for q in [["lr", 1.0], ["ll", -1.0]]:
				p[q[0]] = _mix([Vector3(q[1] * 0.10, -1, 0).normalized(), DOWN], [Vector3(q[1] * 0.25, -0.7, -0.7).normalized(), Vector3(0, -0.6, 0.8).normalized()], hop)
			p.pos = Vector3(0, hop * (0.42 + 0.22 * _k(1.9, 2.1, h)), 0)
			p.yaw = _k(2.0, 3.0, h) * TAU
			p.roll = sin(h * PI) * 0.10
		"batboot":
			# تحية القبطان ثم إشارة إلى الأمام
			var g := _k(0.95, 1.15, t)
			var sal := _k(0.10, 0.28, t)
			p.r = _mix(_mix(_rest(1.0), [Vector3(0.95, 0.35, -0.2).normalized(), Vector3(-0.85, 0.50, -0.25).normalized()], sal), [Vector3(0.45, 0.45, -0.9).normalized(), Vector3(0.20, 0.40, -1).normalized()], g)
			p.l = _hip(-1.0)
			p.pitch = 0.10 * sal - 0.18 * g
			p.yaw = -0.18 * g
			p.pos = Vector3(0, sin(_k(0.10, 0.35, t) * PI) * 0.10, 0)
		"kung":
			# حركة تاي تشي ثم انحناءة القبضة والكف
			var c := t * 4.6
			var bow := _k(0.95, 1.20, t)
			p.r = _mix([Vector3(0.75, sin(c) * 0.55, -0.70).normalized(), Vector3(0.10, 0.35 + sin(c) * 0.7, -0.85).normalized()], [Vector3(0.45, -0.55, -0.70).normalized(), Vector3(-0.80, 0.35, -0.45).normalized()], bow)
			p.l = _mix([Vector3(-0.75, -sin(c) * 0.55, -0.70).normalized(), Vector3(-0.10, 0.35 - sin(c) * 0.7, -0.85).normalized()], [Vector3(-0.45, -0.55, -0.70).normalized(), Vector3(0.80, 0.35, -0.45).normalized()], bow)
			p.lr = [Vector3(0.42, -1, -0.12).normalized(), Vector3(0.0, -1, 0.10).normalized()]
			p.ll = [Vector3(-0.42, -1, -0.12).normalized(), Vector3(0.0, -1, 0.10).normalized()]
			p.yaw = sin(c * 0.5) * 0.35 * (1.0 - bow)
			p.pitch = -0.42 * bow * (1.0 - 0.6 * _k(1.45, 1.7, t))
			p.pos = Vector3(0, -0.07, 0)
		"sosu":
			# ترتفع وترفرف كطائر العنقاء
			var fl := sin(t * 13.0)
			var ri := _k(0.05, 0.6, t)
			for s in [1.0, -1.0]:
				p["r" if s > 0.0 else "l"] = [Vector3(s, 0.30 + fl * 0.55, 0.12).normalized(), Vector3(s, 0.55 + fl * 0.75, 0.05).normalized()]
			p.lr = _mix([Vector3(0.05, -1, 0), DOWN], [Vector3(0.12, -0.80, -0.55).normalized(), Vector3(0, -0.6, 0.8).normalized()], ri)
			p.ll = _mix([Vector3(-0.05, -1, 0), DOWN], [Vector3(-0.08, -1, 0.1).normalized(), Vector3(0, -0.9, 0.4).normalized()], ri)
			p.pos = Vector3(0, ri * 0.42 - fl * 0.05, 0)
			p.pitch = 0.08
		"zain":
			# هبوط البطل بقبضة على الأرض ثم قبضة إلى السماء
			var dr := _k(0.0, 0.16, t)
			var rise := _k(0.62, 0.82, t)
			var cr := dr * (1.0 - rise)
			p.pos = Vector3(0, (1.0 - dr) * 1.3 - 0.42 * cr + sin(rise * PI) * 0.25, 0)
			p.pitch = -0.55 * cr
			p.r = _mix([Vector3(0.25, -1, -0.45).normalized(), Vector3(0.02, -1, -0.15).normalized()], [Vector3(0.25, 1, -0.05).normalized(), UP], rise)
			p.l = _mix([Vector3(-0.8, 0.35, 0.75).normalized(), Vector3(-0.6, 0.6, 0.7).normalized()], _hip(-1.0), rise)
			p.lr = _mix([Vector3(0.18, -1, 0).normalized(), DOWN], [Vector3(0.45, -0.35, -0.8).normalized(), Vector3(0.05, -1, 0.35).normalized()], cr)
			p.ll = _mix([Vector3(-0.18, -1, 0).normalized(), DOWN], [Vector3(-0.35, -0.75, -0.15).normalized(), Vector3(-0.1, -0.35, 1).normalized()], cr)
			p.yaw = sin(t * 60.0) * 0.03 * rise
		"arthur":
			# عقد الذراعين بشموخ ثم بسط اليد فتهب العاصفة
			var op := _k(0.62, 0.85, t)
			var cross_r := [Vector3(0.55, -0.70, -0.50).normalized(), Vector3(-0.95, 0.18, -0.30).normalized()]
			var cross_l := [Vector3(-0.55, -0.70, -0.42).normalized(), Vector3(0.95, 0.05, -0.38).normalized()]
			p.r = _mix(cross_r, [Vector3(0.90, 0.35, -0.55).normalized(), Vector3(0.75, 0.60, -0.55).normalized()], op)
			p.l = _mix(cross_l, _hip(-1.0), op)
			p.pitch = 0.10
			p.yaw = lerpf(0.30, -0.20, op)
			p.lr = [Vector3(0.28, -1, 0).normalized(), Vector3(0.10, -1, 0).normalized()]
			p.ll = [Vector3(-0.28, -1, 0).normalized(), Vector3(-0.10, -1, 0).normalized()]
	return p


## تعابير مشتركة لكل الشخصيات (Extras.EMOTES). k من 1.
## الرأس كبير، فالذراع المرفوعة تنفتح إلى الجانب والأمام كي تُرى.
static func _open(s: float, up := 0.78) -> Array:
	return [Vector3(s * 0.95, 0.36, -0.22).normalized(), Vector3(s * 0.60, up, -0.30).normalized()]


static func shared(k: int, t: float) -> Dictionary:
	var p := {"r": _rest(1.0), "l": _rest(-1.0), "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "pos": Vector3.ZERO, "flip": 0.0, "arm": 1.18}
	match k:
		1:
			# تلويح باليد مع ميل خفيف
			var u := _k(0.0, 0.22, t)
			var sw := sin(t * 13.0) * 0.55
			p.r = _mix(_rest(1.0), [Vector3(0.97, 0.26, -0.28).normalized(), Vector3(0.62 + sw * 0.75, 0.80, -0.30).normalized()], u)
			p.l = _mix(_rest(-1.0), _hip(-1.0), u)
			p.roll = -0.10 * u + sin(t * 6.5) * 0.04
			p.pos = Vector3(0, absf(sin(t * 6.5)) * 0.05, 0)
		2:
			# تصفيق أمام الصدر
			var c := pow(0.5 + 0.5 * cos(t * 15.0), 2.0)
			for s in [1.0, -1.0]:
				p["r" if s > 0.0 else "l"] = _mix([Vector3(s * 0.92, -0.30, -0.50).normalized(), Vector3(s * 0.25, 0.25, -1.0).normalized()], [Vector3(s * 0.62, -0.50, -0.80).normalized(), Vector3(s * -0.62, 0.05, -0.80).normalized()], c)
			p.pos = Vector3(0, absf(sin(t * 7.5)) * 0.10, 0)
			p.yaw = sin(t * 3.7) * 0.22
		3:
			# ضحكة: يمسك بطنه ويهتز ثم يميل إلى الخلف
			var sh := sin(t * 26.0)
			var back := _k(0.8, 1.1, t) * (1.0 - _k(1.9, 2.2, t))
			for s in [1.0, -1.0]:
				p["r" if s > 0.0 else "l"] = [Vector3(s * 0.75, -0.75, -0.30).normalized(), Vector3(s * -0.78, -0.10, -0.62).normalized()]
			p.pitch = lerpf(-0.30, 0.26, back) + sh * 0.035
			p.pos = Vector3(0, absf(sh) * 0.035, 0)
			p.roll = sin(t * 5.0) * 0.07
		4:
			# رقصة النصر: ذراع إلى السماء بالتناوب مع نقلة قدم
			var b := t * 8.4
			var side := sin(b * 0.5)
			var up_ := smoothstep(-0.35, 0.35, side)
			p.r = _mix([Vector3(0.85, -0.35, -0.35).normalized(), Vector3(-0.35, 0.10, -0.95).normalized()], _open(1.0, 1.1), up_)
			p.l = _mix([Vector3(-0.85, -0.35, -0.35).normalized(), Vector3(0.35, 0.10, -0.95).normalized()], _open(-1.0, 1.1), 1.0 - up_)
			p.lr = _mix([Vector3(0.12, -1, 0).normalized(), DOWN], [Vector3(0.45, -0.70, -0.50).normalized(), Vector3(0.05, -1, 0.15).normalized()], 1.0 - up_)
			p.ll = _mix([Vector3(-0.12, -1, 0).normalized(), DOWN], [Vector3(-0.45, -0.70, -0.50).normalized(), Vector3(-0.05, -1, 0.15).normalized()], up_)
			p.yaw = side * 0.42
			p.roll = -side * 0.13
			p.pos = Vector3(side * 0.10, absf(sin(b)) * 0.10, 0)
		5:
			# لفة البطل: ثلاث لفات سريعة ثم وقفة مفتوحة الذراعين
			var sp := 1.0 - pow(1.0 - clampf(t / 1.25, 0.0, 1.0), 2.2)
			var en := _k(1.05, 1.30, t)
			p.yaw = sp * TAU * 3.0
			p.pos = Vector3(0, sin(clampf(t / 1.25, 0.0, 1.0) * PI) * 0.22, 0)
			p.r = _mix([Vector3(0.55, -0.55, -0.60).normalized(), Vector3(-0.85, 0.30, -0.45).normalized()], _open(1.0, 0.62), en)
			p.l = _mix([Vector3(-0.55, -0.55, -0.60).normalized(), Vector3(0.85, 0.30, -0.45).normalized()], _open(-1.0, 0.62), en)
			p.lr = [Vector3(0.10 + 0.22 * en, -1, 0).normalized(), Vector3(0.05, -1, 0.05).normalized()]
			p.ll = [Vector3(-0.10 - 0.22 * en, -1, 0).normalized(), Vector3(-0.05, -1, 0.05).normalized()]
			p.pitch = 0.10 * en
		6:
			# موجة تسري من يد إلى يد
			var w0 := t * 5.2
			var f := func(o: float) -> float: return sin(w0 - o) * 0.62
			var u2 := _k(0.0, 0.25, t)
			p.r = _mix(_rest(1.0), [Vector3(1, f.call(0.9), -0.12).normalized(), Vector3(1, f.call(0.0), -0.22).normalized()], u2)
			p.l = _mix(_rest(-1.0), [Vector3(-1, f.call(2.3), -0.12).normalized(), Vector3(-1, f.call(3.2), -0.22).normalized()], u2)
			p.roll = sin(w0 - 1.6) * 0.12 * u2
			p.pos = Vector3(sin(w0 - 1.6) * 0.06, 0.03 * sin(w0 * 2.0), 0)
			p.yaw = sin(w0 * 0.5) * 0.12
		7:
			# شقلبة خلفية ثم ذراعان مرفوعتان
			var cr := _k(0.0, 0.22, t) * (1.0 - _k(0.22, 0.34, t))
			var fl := _k(0.26, 0.92, t)
			var up2 := _k(0.90, 1.10, t)
			p.flip = fl * TAU
			p.pos = Vector3(0, sin(fl * PI) * 1.10 - 0.18 * cr + absf(sin(_k(1.1, 1.5, t) * PI)) * 0.12, 0)
			for s in [1.0, -1.0]:
				p["r" if s > 0.0 else "l"] = _mix(_mix(_rest(s), [Vector3(s * 0.35, 0.95, -0.2).normalized(), Vector3(s * 0.10, 1, -0.1).normalized()], _k(0.18, 0.32, t)), _open(s, 0.95), up2)
			var tk := sin(fl * PI)
			for q in [["lr", 1.0], ["ll", -1.0]]:
				p[q[0]] = _mix([Vector3(q[1] * 0.10, -1, 0).normalized(), DOWN], [Vector3(q[1] * 0.14, -0.30, -1).normalized(), Vector3(0, -0.8, 0.6).normalized()], maxf(tk, cr * 0.7))
	return p


## ساعد الروبوت يدور حول المرفق في مستوى أمامي (لا يمر عبر الجسم).
static func _swing(base: Array, u: float, a: bool, s: float) -> Array:
	var going_up := a == (s > 0.0)
	var ang := lerpf(-PI * 0.5, PI * 0.5, u) if going_up else lerpf(PI * 0.5, -PI * 0.5, u)
	return [base[0], Vector3(0.05 * s, sin(ang), -cos(ang)).normalized()]
