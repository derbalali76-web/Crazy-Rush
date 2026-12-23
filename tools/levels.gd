extends SceneTree
## متوسط زمن المنافسين الآليين في كل مستوى صعوبة. تشغيل: godot --headless -s tools/levels.gd -- الحلبة عدد_السباقات
func _init():
	var a := OS.get_cmdline_user_args()
	TrackData.layout = int(a[0]); var n := int(a[1])
	for lv in range(3):
		RaceLogic.level = lv
		var T := 0.0; var F := 0; var K := 0
		for g in range(n):
			var pr := Runner.new(TrackData.new())
			var lg := RaceLogic.new(pr, g % 4, 500 + g * 17)
			TrackData.gold = g % 4
			lg.ais[g % 4] = RacerAI.new(0.8, 0.3, g)
			lg.start()
			var t := 0.0
			while t < 170.0 and not lg.runners.all(func(r): return r.state == Runner.State.FINISHED):
				lg.step(1.0 / 60.0); t += 1.0 / 60.0
			for i in range(4):
				if i != g % 4:
					T += lg.runners[i].finish_time if lg.runners[i].state == Runner.State.FINISHED else 170.0; F += lg.runners[i].falls; K += 1
		print("LEVEL ", lv, " t=%.1f falls=%.2f" % [T / K, float(F) / K])
	quit()
