extends SceneTree
## قياس الازدحام والمنافسة: godot --headless -s tools/pack.gd -- RACERS LEVEL N
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	RaceLogic.RACERS = int(a[0])
	RaceLogic.level = int(a[1])
	TrackData.gold = 0
	for lay in [4, 7, 9]:
		TrackData.layout = lay
		var alone := 0
		var crowd := 0
		var n := 0
		var rk := 0.0
		var firsts := 0
		var fin := []
		var spread := 0.0
		var hits := 0
		var falls := 0
		for q in range(int(a[2])):
			var pl := Runner.new(TrackData.new())
			var lg := RaceLogic.new(pl, q % RaceLogic.RACERS, 100 + q)
			var ids := Characters.rivals_for("fox", RaceLogic.RACERS - 1, q)
			var k := 0
			for i in range(RaceLogic.RACERS):
				if i == lg.player:
					pl.set_character("fox")
				else:
					lg.runners[i].set_character(ids[k])
					k += 1
			var bot := RacerAI.new(0.93, 0.3, 7 + q)
			if a.size() > 3:      # لاعب بارع: لا يخطئ وأسرع قليلًا
				pl.speed_scale = float(a[3])
				bot = RacerAI.new(1.0, 0.3, 7 + q)
			lg.start()
			for f in range(60 * 200):
				bot.update(1.0 / 60.0, pl, lg.runners)
				lg.step(1.0 / 60.0)
				if pl.state == Runner.State.FINISHED:
					break
				if f % 30 == 0 and f > 300:
					n += 1
					var near := 99.0
					var c6 := 0
					var lo := 1e9
					var hi := -1e9
					for i in range(RaceLogic.RACERS):
						var g := lg.runners[i].prog() - pl.prog()
						lo = minf(lo, g)
						hi = maxf(hi, g)
						if i != lg.player:
							near = minf(near, absf(g))
							if absf(g) < 6.0:
								c6 += 1
					alone += int(near > 20.0)
					crowd += int(c6 >= 4)
					spread += hi - lo
					var r := lg.rank_of(lg.player)
					rk += r
					firsts += int(r == 1)
			fin.append(lg.rank_of(lg.player))
			hits += pl.times_hit
			falls += pl.falls + pl.stumbles
		print("PACK R%d lvl%d L%d alone %d%% crowd(4+ within 6m) %d%% avg rank %.1f first %d%% spread %.0fm finish %s hits/race %.1f slips %.1f" % [RaceLogic.RACERS, RaceLogic.level, lay, 100 * alone / n, 100 * crowd / n, rk / n, 100 * firsts / n, spread / n, fin, float(hits) / float(a[2]), float(falls) / float(a[2])])
	quit()
