extends SceneTree
## قياس مقاطع المراحل: زمن لاعب متوسط (بإيقاع سريعة) وعملاته، لكل مستوى منافسين.
const S := {"waterfalls": [[0, 330], [0, 825], [750, 1425]], "forest": [[0, 750], [395, 1035], [730, 1465], [1020, 1560]], "desert": [[0, 520], [490, 1090], [900, 1560]],
	"city": [[0, 1050], [800, 1580], [1035, 1585]], "snow": [[0, 560], [0, 940], [890, 1500], [0, 1500]], "volcano": [[0, 610], [600, 1240], [600, 1555], [925, 1860], [1230, 1865]]}
func _init():
	var pc := Pace.new(2)
	RaceLogic.RACERS = 4
	TrackData.LAPS = 1
	for id in S:
		TrackData.layout = {"waterfalls": 4, "forest": 9, "desert": 8, "city": 7, "snow": 5, "volcano": 6}[id]
		for sg in S[id]:
			TrackData.start_s = sg[0]
			TrackData.short_end = sg[1]
			var T := []; var C := []; var W := [0, 0, 0]; var falls := 0; var bad := 0; var hits := []
			for g in range(9):
				TrackData.gold = g % 4
				RaceLogic.level = g % 3
				var pr := Runner.new(TrackData.new())
				pr.set_character(["fox", "robo", "lulu"][g % 3])
				var lg := RaceLogic.new(pr, g % 4, 50 + g)
				lg.ais[lg.player] = RacerAI.new(0.72, 0.5, 9 + g)
				lg.start()
				var t := 0.0
				while t < 200.0 and pr.state != Runner.State.FINISHED:
					lg.step(1.0 / 60.0); t += 1.0 / 60.0
				if t >= 199.0: bad += 1
				T.append(pc.real(pr.finish_time)); C.append(pr.coins_got); falls += pr.falls; hits.append(pr.rival_hits)
				if lg.rank_of(lg.player) == 1: W[g % 3] += 1
			T.sort(); C.sort(); hits.sort()
			print("SEG %s %s t=%.1f/%.1f/%.1f coins=%d/%d/%d total=%d hits=%s wins=%s falls=%d bad=%d" % [id, sg, T[1], T[4], T[7], C[1], C[4], C[7], TrackData.new().coins.size(), [hits[2], hits[4], hits[8]], W, falls, bad])
	quit()
