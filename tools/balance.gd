extends SceneTree
## يقيس متوسط زمن كل شخصية ويقترح TRIM. تشغيل: godot --headless -s tools/balance.gd -- جولات عيّنات [بذرة]
func _init():
	var a := OS.get_cmdline_user_args()
	RaceLogic.RACERS = 4      # 12 شخصية في ثلاث مجموعات
	TrackData.layout = int(a[3]) if a.size() > 3 else 4
	var rounds := int(a[0]) if a.size() > 0 else 1
	var n := int(a[1]) if a.size() > 1 else 24
	var base := int(a[2]) if a.size() > 2 else 0
	var ids: Array = Characters.LIST.keys()
	for id in ids: Runner.trim[id] = float(Runner.TRIM.get(id, 1.0))
	for rd in range(rounds):
		var T := {}; var W := {}; var Q := {}; var N := {}; var F := {}
		for id in ids: T[id] = 0.0; W[id] = 0; N[id] = 0; Q[id] = 0.0; F[id] = 0
		for g in range(n * 3):      # كل ثلاث سباقات = 12 شخصية
			var perm := ids.duplicate(); seed(base + rd * 1000 + g / 3); perm.shuffle()
			var four: Array = perm.slice((g % 3) * 4, (g % 3) * 4 + 4)
			var pr := Runner.new(TrackData.new()); pr.set_character(four[0])
			var lg := RaceLogic.new(pr, g % 4, base + g + 1)
			for i in range(4):
				lg.ais[i] = RacerAI.new(0.85, 0.5, base + g * 7 + i * 31)
				lg.runners[i].speed_scale = 1.0
			var k := 1
			for i in range(4):
				if i != g % 4: lg.runners[i].set_character(four[k]); k += 1
			lg.fair = true
			TrackData.gold = g % 4
			lg.start()
			var t := 0.0
			while t < 160.0:
				lg.step(1.0 / 60.0); t += 1.0 / 60.0
				if lg.runners.all(func(r): return r.state == Runner.State.FINISHED): break
			var best := 0
			for i in range(4):
				var r := lg.runners[i]; var id: String = r.ability
				var ft: float = r.finish_time if r.state == Runner.State.FINISHED else 160.0
				if ft > 159.0: print("NOT FINISHED ", id, " s=", r.s)
				T[id] += ft; Q[id] += ft * ft; N[id] += 1; F[id] += r.falls
				if ft < lg.runners[best].finish_time or lg.runners[best].finish_time <= 0.0: best = i
			W[lg.runners[best].ability] += 1
		var mean := 0.0
		for id in ids: mean += T[id] / N[id] / ids.size()
		var lo := 1e9; var hi := 0.0
		for id in ids:
			var m: float = T[id] / N[id]; lo = minf(lo, m); hi = maxf(hi, m)
			var sd := sqrt(maxf(Q[id] / N[id] - m * m, 0.0))
			print("%-8s t=%.2f ±%.2f win=%d%% falls=%.1f trim=%.3f" % [id, m, sd / sqrt(N[id]), roundi(100.0 * W[id] / N[id]), float(F[id]) / N[id], Runner.trim[id]])
		print("ROUND ", rd, " mean=%.2f spread=%.2f" % [mean, hi - lo])
		if rd < rounds - 1:
			for id in ids: Runner.trim[id] = snappedf(clampf(Runner.trim[id] * (1.0 + 0.8 * (T[id] / N[id] / mean - 1.0) + 0.00025 * (25.0 - 100.0 * W[id] / N[id])), 0.92, 1.08), 0.001)
	print("TRIM ", Runner.trim); quit()
