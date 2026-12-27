extends SceneTree
## كم يُضرب اللاعب مقارنة بغيره؟ godot --headless -s tools/fair.gd
func _init() -> void:
	for lv in [0, 1, 2]:
		var pl := 0.0
		var ot := 0.0
		var secs := 0.0
		var gaps := []
		var worst := 0
		var ranks := []
		for lay in [4, 9, 8, 7, 5, 6]:
			TrackData.layout = lay
			TrackData.gold = -1
			for sd in range(3):
				RaceLogic.level = lv
				var c := [0, 0]
				var times := []
				var lg := RaceLogic.new(Runner.new(TrackData.new()), sd * 2 % 6, 100 + sd)
				var ap := RacerAI.new(0.75, 0.35, sd)
				var on := func(v: int):
					if v == lg.player:
						c[0] += 1
						times.append(lg.t_sim)
					else:
						c[1] += 1
				lg.racer_hit.connect(func(v, _b): on.call(v))
				if lg.items:
					lg.items.hit.connect(func(v, _b, _k): on.call(v))
				lg.start()
				for q in range(45 * 200):
					ap.update(1.0 / 45.0, lg.runners[lg.player], lg.runners)
					lg.step(1.0 / 45.0)
					if lg.runners[lg.player].state == Runner.State.FINISHED:
						break
				pl += c[0]
				ot += c[1] / 5.0
				secs += lg.runners[lg.player].time
				ranks.append(lg.rank_of(lg.player))
				for i in range(times.size()):
					if i > 0:
						gaps.append(times[i] - times[i - 1])
					var n := 0
					for t in times:
						if t >= times[i] and t < times[i] + 10.0:
							n += 1
					worst = maxi(worst, n)
		gaps.sort()
		print("FAIR level %d: player %.1f hits/min, others %.1f, gaps<2s %d/%d, worst 10s window %d, ranks %s" % [lv, pl / secs * 60.0, ot / secs * 60.0, gaps.filter(func(g): return g < 2.0).size(), gaps.size(), worst, ranks])
	quit()
