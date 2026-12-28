extends SceneTree
## مواضع تصلح لبداية مرحلة قصيرة (S) أو نهايتها (F): طريق كامل مستوٍ بلا مفترق ولا مقطع خاص.
func _init():
	for tr in TrackSelect.TRACKS:
		TrackData.layout = int(tr.layout)
		TrackData.short_end = -1.0
		var d := TrackData.new()
		var ok := func(a: float, b: float) -> bool:
			var s := a
			while s <= b:
				for br in d.branches:
					if s > float(br.s0) - 8.0 and s < float(br.s1) + 6.0: return false
				for x in [-4.2, -2.0, 0.0, 2.0, 4.2]:
					if not d.solid_at(s, x): return false
				if d.is_ride(s) or d.is_boat(s) or d.is_wing(s) or d.is_wet(s) or absf(d.curl(s)) > 0.01: return false
				for q in d.hops + d.floods:
					if s > float(q.s0) - 4.0 and s < float(q.s1) + 4.0: return false
				for q in d.swings:
					if s > float(q[0]) - 4.0 and s < float(q[1]) + 4.0: return false
				for q in d.launches:
					if s > float(q.s) - 8.0 and s < float(q.s) + 50.0: return false
				s += 1.0
			return true
		var S := []; var F := []
		for q in range(0, int(TrackData.FINISH_S), 5):
			if ok.call(q - 4.0, q + 16.0) or q == 0: S.append(q)
			if ok.call(q - 14.0, q + 30.0): F.append(q)
		var fmt := func(l): 
			var out := ""; var a = null; var p = null
			for v in l:
				if p == null or v - p > 5:
					if a != null: out += "%d-%d " % [a, p]
					a = v
				p = v
			return out + ("%d-%d" % [a, p] if a != null else "")
		print("Z %s len=%d\n  S %s\n  F %s\n  br %s" % [tr.id, TrackData.FINISH_S, fmt.call(S), fmt.call(F), d.branches.map(func(b): return [int(b.s0), int(b.s1)])])
	quit()
