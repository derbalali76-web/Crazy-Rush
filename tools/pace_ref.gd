extends SceneTree
## أزمنة مرجعية لكل حلبة (بإيقاع «سريعة») لخادم الصدارة: الأسرع والمتوسط والطول وأعلى تقدم في ثانيتين.
func _init():
	var pc := Pace.new(2)
	RaceLogic.RACERS = 6
	TrackData.LAPS = 1
	var out := {}
	for tr in TrackSelect.TRACKS:
		TrackData.layout = int(tr.layout)
		var all := []
		var vmax := 0.0
		var step := 0.0
		var p0 := 1e9
		var len := 0.0
		for g in range(8):
			var pr := Runner.new(TrackData.new())
			pr.set_character(["sosu", "arthur", "ziko", "fox"][g % 4])
			var lg := RaceLogic.new(pr, 3, 100 + g)
			RaceLogic.level = 2
			for i in range(6):
				lg.ais[i] = RacerAI.new(1.0, 0.7, g * 7 + i * 31)
				lg.runners[i].speed_scale = 1.0
			lg.fair = true
			TrackData.gold = g % 4
			lg.start()
			var t := 0.0
			var hist := []
			for i in range(6): hist.append([])
			while t < 400.0:
				lg.step(1.0 / 60.0)
				t += 1.0 / 60.0
				for i in range(6):
					if lg.runners[i].state != Runner.State.FINISHED:
						hist[i].append([pc.real(t), lg.runners[i].prog()])
				if lg.runners.all(func(r): return r.state == Runner.State.FINISHED): break
			for i in range(6):
				if lg.runners[i].state == Runner.State.FINISHED: all.append(pc.real(lg.runners[i].finish_time))
				var h: Array = hist[i]
				p0 = minf(p0, h[0][1])
				len = maxf(len, h[-1][1])
				for k in range(120, h.size()):
					vmax = maxf(vmax, (h[k][1] - h[k - 120][1]) / (h[k][0] - h[k - 120][0]))
				for k in range(1, h.size()): step = maxf(step, h[k][1] - h[k - 1][1])
		all.sort()
		print("REF %s n=%d min=%.1f med=%.1f p0=%.1f len=%.1f v2=%.1f step=%.1f" % [tr.id, all.size(), all[0], all[all.size() / 2], p0, len, vmax, step])
	quit()
