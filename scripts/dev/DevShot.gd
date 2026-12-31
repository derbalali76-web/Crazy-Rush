extends Node3D
## أداة تطوير: تلتقط صورًا حقيقية من المشاهد (تُشغَّل بـ xvfb). لا تدخل في اللعبة الفعلية.
## الاستخدام: godot --path . res://scenes/DevShot.tscn -- --mode=fox --anim=run --out=/tmp/a.png

var args := {}


func _ready() -> void:
	if args_lang() != "":
		Loc.set_lang(args_lang())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	Toon.premium_enabled = args.get("premium", "0") == "1"
	NatureKit.enabled = args.get("n3d", "1") == "1"
	if args.has("costumes"):      # --costumes=fox:1,kung:3
		for ck in str(args["costumes"]).split(","):
			Race.forced_costumes[ck.get_slice(":", 0)] = int(ck.get_slice(":", 1))
	if args.has("trail"):
		Race.forced_trail = int(args["trail"])
	RaceLogic.RACERS = int(args.get("racers", str(RaceLogic.FULL)))
	RaceLogic.elim = args.has("elim")
	if args.has("rivals"):
		Race.forced_rivals = Array(str(args["rivals"]).split(","))
	if args.has("ql"):
		Settings.quality = int(args["ql"])
		Settings.auto_quality = false
		Settings.px = 0.0
		Settings.slow = args.has("slow")
	if args.has("pc"):
		Settings.selected_character = args["pc"]
	if args.has("coins"):
		Settings.total_coins = int(args.coins)
		Settings.gems = int(args.get("gems", "0"))
		Settings.xp = int(args.get("xp", "0"))
	if args.has("tr"):
		Settings.track = args.tr
	Toon.use_normal_maps = args.get("nrm", "1") == "1"
	TrackData.layout = int(args.get("layout", "0"))
	TrackData.LAPS = int(args.get("laps", "1"))
	Race.forced_gold = true
	Race.forced_time = int(args.get("time", "-1"))
	TrackData.gold = int(args.get("gold", "-1"))
	if args.has("lang"):
		Settings.language = args.lang
		Loc.set_lang(args.lang)
	if args.has("fakeghost"):      # طيف مصطنع يركض وسط الطريق، زمنه عند s هو s / القيمة
		var gd := TrackData.new()
		var gh := GhostRun.new()
		gh.id = str(args.get("gc", "lulu"))
		gh.time = 100.0
		var gs := TrackData.START_S
		while gs < TrackData.FINISH_S:
			var gf := gd.frame(gs)
			var gp := gd.world(gs, 1.5, gd.deck_h(gs, 1.5))
			var gq := gf.basis.orthonormalized().get_rotation_quaternion()
			gh.d.append_array([(gs - TrackData.START_S) / float(args.fakeghost), gs, gp.x, gp.y, gp.z, gq.x, gq.y, gq.z, gq.w, float(Foxy.Anim.RUN), 0.0])
			gs += 1.4
		gh.save("waterfalls")
	var mode: String = args.get("mode", "fox")
	var out: String = args.get("out", "/tmp/shot.png")
	var frames := int(args.get("frames", "20"))
	match mode:
		"fox":
			await _scene_fox()
		"sheet":
			await _scene_fox()
		"menu":
			if args.has("worn"):
				for w in str(args["worn"]).split(","):
					Rewards.unlock(w.get_slice(":", 0), int(w.get_slice(":", 1)))
					Rewards.wear(w.get_slice(":", 0), int(w.get_slice(":", 1)))
			var mn := Menu.new()
			add_child(mn)
			if args.get("sel", "") != "":
				await get_tree().process_frame
				mn._set_focus(int(args.get("sel", "0")))
			if args.has("pop"):
				await get_tree().process_frame
				if args.pop == "friends":
					mn._open_friends()
				elif args.pop == "hub":
					mn._open_hub()
				else:
					mn._open_ability(Menu.ORDER[mn._focus])
		"store":
			Ads.fake = args.has("ads")
			var sts := StoreScreen.new()
			add_child(sts)
			await get_tree().process_frame
			if args.has("buy"):
				Play.prices = {"gems_50": "0,99 $US", "gems_140": "2,49 $US", "gems_300": "4,99 $US", "gems_650": "9,99 $US", "gems_1400": "19,99 $US", "gems_3000": "39,99 $US"}
			sts._select(int(args.get("sel", "0")))
			if args.get("buy", "") == "done":
				sts._on_paid(650)
		"bell":
			var bm := Menu.new()
			add_child(bm)
			bm.ask_bell()
		"save":      # --view=ok|new|off|moved|found|code|look
			var vw2: String = args.get("view", "ok")
			Cloud.code = "" if vw2 in ["new", "found"] else "W2NFKKCNVXF9"
			Cloud.at = 0 if vw2 == "new" else int(Time.get_unix_time_from_system()) - 190
			Cloud.off = vw2 == "off"
			Cloud.moved = vw2 == "moved"
			var svs := SaveScreen.new()
			var sm := {"coins": 12850, "gems": 34, "stars": 41, "races": 126}
			if vw2 == "found":
				svs.found = sm
			add_child(svs)
			if vw2 == "code" or vw2 == "look":
				svs._entry = true
				svs._look = sm if vw2 == "look" else {}
				svs._draw()
		"track":
			var ts := TrackSelect.new()
			add_child(ts)
			await get_tree().process_frame
			ts._select(int(args.get("sel", "0")))
		"fx":
			var fr := Race.new()
			fr.skip_intro = true
			add_child(fr)
			while fr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			fr.hud.show_countdown(args.get("txt", "3"))
			if args.get("txt", "3") == "finish":
				fr.hud.show_banner("خط النهاية!")
		"cup":       # نتيجة سباق ضمن بطولة
			Ranking.reset_for_tests()
			Ranking.start_cup(1)
			var cr := Ranking.cup_rivals(1, "fox")
			for k in range(2):
				Ranking.report_race(1, 0)
				Ranking.report_cup([cr[k], "me", cr[2], cr[1 - k], cr[3], cr[4]])
			if args.get("sel", "0") == "1":
				var bs := BoardScreen.new()
				bs.char_id = args.get("char", "tour")
				if bs.char_id == "chal":
					Challenges.reset_for_tests()
					Challenges.tier = [1, 0, 3, 0, 2, 0]
					Challenges.best = [31, 3, 9, 4, 12, 0]
				add_child(bs)
			else:
				var rs := ResultsScreen.new()
				rs.data = {"cup": 1, "coins": 31, "standings": [cr[1], "fox", cr[0], cr[2], cr[3], cr[4]].map(func(id): return {"name": Characters.short_name(id), "player": id == "fox", "time_text": "01:31.20", "character": id})}
				add_child(rs)
		"upgrade":      # --tab=1 --sel=coconut --lv=3 --coins=5000
			Upgrades.reset_for_tests()
			Settings.total_coins = int(args.get("coins", "5000"))
			for k in (str(args.get("lv", "")) + ",").split(",", false):
				Upgrades._d[k.get_slice(":", 0)] = int(k.get_slice(":", 1))
			var us := UpgradeScreen.new()
			us.tab = int(args.get("tab", "0"))
			us.sel = args.get("sel", "fox")
			add_child(us)
		"boardrace":      # سباق صدارة كامل بلاعب آلي ضد خادم محلي: القائمة، الصدارة، السباق، النتيجة، ثم الصدارة. --track=forest --out=/tmp/br
			Settings.tutorial_done = true
			Settings.control_set = true
			Upgrades.reset_for_tests()
			Upgrades._d = {"fox": 5, "coconut": 5}
			Leader.id = ""
			Leader.cc = "DZ"
			print("JOIN '", await Leader.join(), "'")
			var mb: Node = load("res://scenes/Main.tscn").instantiate()
			add_child(mb)
			await get_tree().create_timer(1.0).timeout
			LeaderScreen.track = args.get("track", "forest")
			mb._show_menu("leader")
			print("BOARD ", (mb.current as Menu)._settings.get_script().get_global_name())
			await get_tree().create_timer(1.0).timeout
			(mb.current as Menu)._settings._race()
			while not mb.current is Race or mb.current.runner == null:
				await get_tree().process_frame
			var br: Race = mb.current
			while br.phase != Race.Phase.RACING:
				if br.intro:
					br.intro.done = true
				br.autopilot = RacerAI.new(1.0, 0.7, 5)
				await get_tree().process_frame
			print("GHOST ", Leader.day_ghost.count() if Leader.day_ghost else "none", " by ", Leader.day_by, " shown ", br._best_f != null)
			print("RACE board=", br.board, " up=", br.runner.up, " item=", br.logic.items.pw(br.logic.player, "coconut"), " laps=", TrackData.LAPS, " level=", RaceLogic.level)
			var res_: Dictionary = await Leader.run_done
			print("SENT ", res_)
			await get_tree().create_timer(5.0).timeout
			print("RESULT SCREEN ", br.find_children("*", "ResultsScreen", true, false).size())
			br.next_requested.emit()
			await get_tree().create_timer(2.0).timeout
			print("AFTER ", (mb.current as Menu)._settings.get_script().get_global_name(), " me=", (mb.current as Menu)._settings._d.get("me"), " upgrades back on: ", Upgrades.on)
			get_tree().quit()
			return
		"adventure":      # --w=0 --sheet=6 --lang=en
			if args.has("lang"):
				Loc.set_lang(args.lang)
			Adventure.reset_for_tests()
			for q in range(int(args.get("done", "11"))):
				Adventure._d[q] = [3, 2, 3, 1, 2, 3, 2][q % 7]
			AdventureScreen.world = int(args.get("w", "0"))
			AdventureScreen.seen = 9
			var av := AdventureScreen.new()
			add_child(av)
			if args.has("sheet"):
				av._sheet(int(args.sheet))
		"stageres":      # --n=6 --got=2
			var sst := Adventure.stage(int(args.get("n", "6")))
			var sr := ResultsScreen.new()
			sr.data = {"stage": sst, "stage_got": {"stars": int(args.get("got", "2")), "coins": 160}, "coins": 31, "prize": {"bonus": 120, "gems": 1, "xp": 80, "stars": 3}, "standings": ["fox", "robo", "ziko", "lulu", "dino", "kung"].slice(0, sst.racers).map(func(q): return {"name": Characters.short_name(q), "player": q == "fox", "time_text": "01:31.98", "character": q})}
			add_child(sr)
		"stages":      # كل المراحل بلاعب آلي بلا رسم: --from=0 --to=42   godot --headless
			Settings.tutorial_done = true
			Settings.control_set = true
			Adventure.reset_for_tests()
			for sn in range(int(args.get("from", "0")), int(args.get("to", "42"))):
				var mn := Node.new()
				mn.set_script(load("res://scripts/Main.gd") if ResourceLoader.exists("res://scripts/Main.gd") else load("res://scenes/Main.tscn").instantiate().get_script())
				add_child(mn)
				await get_tree().process_frame
				mn._start_stage(sn)
				while not mn.current is Race or mn.current.runner == null or mn.current.hud == null:
					await get_tree().process_frame
				var sr2: Race = mn.current
				while sr2.phase != Race.Phase.RACING:
					if sr2.intro:
						sr2.intro.done = true
					sr2.autopilot = RacerAI.new(0.8, 0.6, 5 + sn)
					await get_tree().process_frame
				var lim := Time.get_ticks_msec() + 200000
				while sr2.phase != Race.Phase.FINISHED and not sr2.runner.out and Time.get_ticks_msec() < lim:
					await get_tree().process_frame
				var mm := sr2._stage_result()
				var got_ = sr2.get_meta("stage", {})
				print("STAGE %d %s %s ok=%s rank=%d t=%.1f coins=%d hits=%d margin=%.2f stars=%s goals=%s" % [sn, sr2.track_id, sr2.stage.k, sr2.phase == Race.Phase.FINISHED or sr2.runner.out, mm.rank, mm.time, mm.coins, mm.hits, mm.margin, got_.get("stars", "?"), sr2.stage.goals])
				mn.queue_free()
				await get_tree().process_frame
				await get_tree().process_frame
			get_tree().quit()
			return
		"stageview":      # --n=6 --at=0.5,8,fin --out=/tmp/sv
			Settings.tutorial_done = true
			Settings.control_set = true
			Adventure.reset_for_tests()
			var vm := Node.new()
			vm.set_script(load("res://scripts/Main.gd"))
			add_child(vm)
			await get_tree().process_frame
			vm._start_stage(int(args.get("n", "6")))
			while not vm.current is Race or vm.current.runner == null:
				await get_tree().process_frame
			var vr: Race = vm.current
			while vr.phase != Race.Phase.RACING:
				if vr.intro:
					vr.intro.done = true
				vr.autopilot = RacerAI.new(0.9, 0.6, 5)
				await get_tree().process_frame
			for q in str(args.get("at", "0.5")).split(","):
				while (vr.phase != Race.Phase.FINISHED or vr._finish_t < 1.2) if q == "fin" else vr.runner.time < float(q):
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, q])
			get_tree().quit()
			return
		"boardres":      # نتيجة سباق الصدارة: --view=ok|net|wait|first --n=6
			var up_ := {"id": "x", "r": 41, "v": 91200, "a": 3, "b": 4, "n": 482}
			Leader.last = {"ok": {"better": true, "best": 91980, "total": 340, "me": {"r": 42, "v": 91980}, "up": up_}, "net": {"e": "net"}, "wait": {"wait": true}, "first": {"better": false, "best": 90000, "total": 3, "me": {"r": 1, "v": 90000}, "up": null}}[args.get("view", "ok")]
			var bres := ResultsScreen.new()
			bres.data = {"board": true, "coins": 31, "rival_hits": 2, "prize": {"bonus": 120, "gems": 1, "xp": 80, "stars": 3}, "standings": ["fox", "robo", "ziko", "lulu", "dino", "kung"].slice(0, int(args.get("n", "6"))).map(func(q): return {"name": Characters.short_name(q), "player": q == "fox", "time_text": "01:31.98", "character": q})}
			add_child(bres)
		"leader":      # --view=join|board|profile|land --track=all --scope=world (خادم محلي: CR_BOARD=http://127.0.0.1:8787/b/)
			var v := str(args.get("view", "join"))
			if args.has("lang"):
				Loc.set_lang(args.lang)
			Leader.id = ""
			Leader.cc = str(args.get("cc", "DZ"))
			if v != "join" and v != "land":
				print("JOIN '", await Leader.join(), "' ", Leader.id)
			LeaderScreen.track = args.get("track", "all")
			LeaderScreen.scope = args.get("scope", "world")
			var ls := LeaderScreen.new()
			add_child(ls)
			await get_tree().create_timer(1.6).timeout
			if v == "profile":
				ls._profile()
			elif v == "land":
				ls._countries()
		"about":
			add_child(AboutScreen.new())
		"help":
			add_child(HelpScreen.new())
		"account":
			add_child(AccountScreen.new())
		"costumes":
			if args.get("fill", "") != "":
				for k in ["races", "wins", "coins", "ability", "hits"]:
					Missions.add(k, 999)
				Missions.report_race(1, 30.0)
				for i in range(6):
					Missions.claim("day", i)
			var cid := str(args.get("char", "fox"))
			if cid.begins_with("m_") or cid.begins_with("r_") or cid in ["tour", "chal"]:
				var bz := BoardScreen.new()
				bz.char_id = cid
				add_child(bz)
			else:
				Settings.total_coins = int(args.get("money", "12500"))
				if args.has("own"):
					for ok in str(args["own"]).split(","):
						Rewards.unlock(cid, int(ok))
				if args.has("worn"):
					Rewards.wear(cid, int(args["worn"]))
				var cz := CostumeStoreScreen.new()
				cz.char_id = cid
				add_child(cz)
				if args.has("tab"):      # --tab=1 آثار، 2 تعابير
					Rewards.unlock_extra("trail", 2)
					Rewards.unlock_extra("emote", 1)
					cz._go_tab(int(args["tab"]))
					cz._pick_x(int(args.get("x", "5")))
				if args.has("sel"):
					cz._pick(int(args["sel"]))
		"control":      # شاشة اختيار طريقة القيادة: --t=1.2
			var cp := ControlPick.new()
			add_child(cp)
			cp._t = float(args.get("t", "0.6"))
			for w in range(int(args.get("frames", "3"))):
				await get_tree().process_frame
			if args.has("pick"):
				cp.pick(int(args.pick))
				for w in range(int(args.get("after", "5"))):
					await get_tree().process_frame
		"room":      # شاشة غرفة الواي فاي: --view=home|find|none|room|guest|pick
			var vw: String = args.get("view", "home")
			var rm := RoomScreen.new()
			rm.web = args.has("web")
			if vw in ["room", "guest", "pick"]:
				Net.host()
				Net.players[7] = {"name": "عمر", "char": "kung", "costume": 2, "trail": 0, "emote": 0, "at": "room"}
				Net.players[9] = {"name": "SARA", "char": "lulu", "costume": 0, "trail": 0, "emote": 0, "at": "pick" if vw == "guest" else "room"}
				Net.set_opt("track", args.get("track", "forest"))
				Net.set_opt("max", int(args.get("max", "4")))
				Net.set_opt("elim", args.has("elim"))
				Net.hosting = vw != "guest"
			if rm.web and vw in ["room", "guest", "pick"]:
				Net.web = true
				Net.code = "48213"
			add_child(rm)
			await get_tree().process_frame
			if vw == "code":
				rm._code = args.get("code", "482")
				rm._go("code")
			elif vw == "wait":
				rm._go("wait")
			if vw in ["find", "none"]:
				rm._go("find")
				if vw == "find":
					for q in [["ALI", "fox", 2, false, 1, "forest"], ["عمر", "kung", 4, false, 1, "snow"], ["YAS", "robo", 1, true, 1, "city"]]:
						Net.rooms["192.168.43.%d" % Net.rooms.size()] = {"ip": "192.168.43.%d" % Net.rooms.size(), "v": q[4], "name": q[0], "n": q[2], "busy": q[3], "char": q[1], "track": q[5], "t": Time.get_ticks_msec() + 99999}
				else:
					rm._find_t = 8.0
				rm._draw_view()
			elif vw == "pick":
				rm._open_pick()
		"obaudit":      # كل نوع عائق مع حجمه المنطقي (أحمر) فوق مجسمه: --layout=4 --out=/tmp/ob_4 (ملف لكل نوع)
			await _scene_obaudit(out)
			return
		"peek":      # لقطة من خلف كل موضع: --at=469,30107 --t=0 --out=/tmp/pk
			var pr2 := Race.new()
			pr2.skip_intro = true
			add_child(pr2)
			while pr2.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			pr2.set_process(false)
			for c in pr2.find_children("*", "CanvasLayer", true, false):
				c.visible = false
			for q in str(args.get("at", "50")).split(","):
				var ps := float(q)
				pr2.view.update_visibility(ps, 200.0)
				pr2.view.update_hammers(float(args.get("t", "0")))
				pr2.cam.fov = 60
				pr2.cam.global_position = pr2.data.world(maxf(ps - 7.0, TrackData.BR * floorf(ps / TrackData.BR)), 0.0, pr2.data.base_h(ps, 0.0) + 2.6)
				if args.has("side"):      # من الجانب ومن أعلى: --side=9 --up=6 --back=4
					pr2.cam.global_position = pr2.data.world(ps - float(args.get("back", "0")), 0.0, pr2.data.base_h(ps, 0.0)) + pr2.data.right_flat(ps) * float(args.side) + Vector3.UP * float(args.get("up", "5"))
				pr2.cam.look_at(pr2.data.world(ps, 0.0, pr2.data.base_h(ps, 0.0) + 0.8), Vector3.UP)
				pr2.sun.global_position = pr2.cam.global_position + Vector3(0, 30, 0)
				for w in range(4):
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, q])
			get_tree().quit()
			return
		"solid":      # هل يخترق جسم المتسابق أي مجسم في أي موضع يستطيع الوصول إليه؟ فحص تصادم حقيقي مثلثًا مثلثًا
			await _scene_solid()
		"camblock":      # أي مجسم بين الكاميرا والمتسابق؟ --layout=4
			await _scene_camblock()
		"intrude":      # أي مجسم داخل مجال الركض وليس عائقًا؟ --layout=4
			await _scene_intrude()
			return
		"netapp":      # اللعبة نفسها كما يستعملها اللاعب: القائمة، الغرفة، سباقان متتاليان، ثم الخروج
			await _scene_net_app()
			return
		"net":      # عدة هواتف على جهاز واحد: --role=host --n=3  أو  --role=join --ip=127.0.0.1
			await _scene_net()
			return
		"uitest":      # يبني الشاشات الجديدة ويضغط أزرارها. godot --headless res://scenes/DevShot.tscn -- --mode=uitest
			var check := func(ok: bool, s: String): print("PASS  " if ok else "FAIL  ", s)
			for id in ["fox", "robo", "arthur"]:      # من يُضرب يسمع الأصوات الثلاثة بالتناوب
				var heard := []
				for q in range(6):
					heard.append(Snd.ow_of(id))
					Snd._v_last.erase(id)
					if not Snd.voice(id, "hurt"):
						heard.append(-1)
				check.call(heard.slice(0, 3) == heard.slice(3) and heard.has(1) and heard.has(2) and heard.has(3) and not heard.has(-1), "%s: three pain sounds take turns %s" % [id, heard])
			# تغيير الاسم: لوحة المفاتيح تصغّر النافذة، والنافذة الصغيرة يجب أن تبقى ثم يُحفظ الاسم
			var was_done := Settings.tutorial_done
			var was_name := Settings.player_name
			Settings.tutorial_done = false
			var mn2: Node = load("res://scenes/Main.tscn").instantiate()
			add_child(mn2)
			await get_tree().process_frame
			var menu0: Menu = mn2.current
			menu0._open_account()
			await get_tree().process_frame
			var acc: AccountScreen = menu0._settings
			acc._rename()
			await get_tree().process_frame
			menu0.custom_minimum_size += Vector2(300, 0)      # كأن اللوحة غيّرت المقاس
			mn2._on_resize()
			await get_tree().create_timer(0.5).timeout
			check.call(is_instance_valid(menu0) and mn2.current == menu0 and acc._dialog != null, "rename: the keyboard does not send the player back to the menu")
			var box2: LineEdit = null
			for q in acc.find_children("*", "LineEdit", true, false):
				box2 = q
			check.call(box2.position.y + 180.0 < 330.0, "rename: the box and its buttons sit above the keyboard")
			box2.text = "NOUR"
			box2.text_submitted.emit("NOUR")
			check.call(Settings.player_name == "NOUR" and acc._dialog == null, "rename: the keyboard's Done key saves the name")
			await get_tree().create_timer(1.2).timeout
			check.call(mn2.current is Menu and mn2.current != menu0, "rename: a real size change is still applied afterwards")
			var m3: Menu = mn2.current      # زر الرجوع: يغلق الشاشات ولا يخرج من اللعبة
			m3.open_room(true)
			await get_tree().process_frame
			m3._settings._go("code")
			mn2.go_back()
			check.call(is_instance_valid(m3._settings) and m3._settings.view == "home", "back button: code screen goes to the room screen")
			mn2.go_back()
			await get_tree().process_frame
			check.call(m3._settings == null and mn2.current == m3, "back button: the room screen goes to the menu")
			var put := func(t: String):
				var fw := FileAccess.open(Share.INVITE, FileAccess.WRITE)
				fw.store_string(t)
				fw.close()
			var now_s := int(Time.get_unix_time_from_system())
			put.call("48213 %d" % now_s)
			check.call(Share.invite() == "48213" and Share.invite() == "", "invite link: the code is read once")
			var none := []
			for bad in ["48213 %d" % (now_s - 4000), "4821 %d" % now_s, "48x13 %d" % now_s, "", "48213"]:
				put.call(bad)
				none.append(Share.invite())
			check.call(none.all(func(v): return v == ""), "invite link: old or broken invitations are ignored")
			await _test_lobby(mn2, check)
			mn2.queue_free()
			Settings.player_name = was_name
			Settings.tutorial_done = was_done
			Settings.save_settings()
			# الشاشات تُبنى وتعمل بلا أخطاء
			for id in ["fox", "ziko", "arthur"]:
				var cs := CostumeStoreScreen.new()
				cs.char_id = id
				add_child(cs)
				await get_tree().process_frame
				cs._pick(4)
				cs._refresh()
				check.call(cs._view.heroes.size() >= 1 and cs._view.foxy(cs._view.heroes.size() - 1).costume == 4, "%s store shows the picked costume in 3D" % id)
				cs.queue_free()
			var rs := RewardsScreen.new()
			add_child(rs)
			await get_tree().process_frame
			var pp := RewardPopup.open(rs, [{"t": "coins", "n": 10}, {"t": "costume", "id": "robo", "k": 2}], "x", true)
			pp._press()
			for i in range(200):
				pp._process(1.0 / 60.0)
			check.call(pp._phase == 3 and pp._btn.visible, "the chest opens and shows its loot")
			rs.queue_free()
			var res := ResultsScreen.new()
			res.data = {"coins": 5, "prize": Rewards.race(1, 5), "standings": [{"name": "a", "player": true, "character": "fox", "costume": 2}, {"name": "b", "character": "robo"}, {"name": "c", "character": "dino", "costume": 6}]}
			add_child(res)
			await get_tree().process_frame
			res.queue_free()
			for tb in [1, 2]:
				var ct := CostumeStoreScreen.new()
				ct.char_id = "bombo"
				add_child(ct)
				ct._go_tab(tb)
				for xk in range(8):
					ct._pick_x(xk)
					ct._try_x()
					await get_tree().process_frame
				Settings.total_coins = 9000
				ct._asked = true
				Rewards.buy_extra(ct._kind(), 4)
				ct._reset()
				ct._step(1)
				await get_tree().process_frame
				check.call(ct.tab == tb and Rewards.equipped(ct._kind()) == 4, "store tab %d buys, equips and survives a character change" % tb)
				var rp := RewardPopup.open(ct, [{"t": "trail", "k": 5}, {"t": "emote", "k": 7}, {"t": "coins", "n": 50}], "x", true)
				rp._press()
				for fr in range(200):
					rp._process(1.0 / 60.0)
				check.call(rp._phase == 3, "chest with a trail and an emote")
				ct.queue_free()
			_test_leader(check)
			Upgrades.reset_for_tests()
			Settings.total_coins = 1000
			var us2 := UpgradeScreen.new()
			add_child(us2)
			us2.sel = "ziko"
			us2._buy()
			us2._buy()
			await get_tree().process_frame
			check.call(Upgrades.level("ziko") == 2 and Settings.total_coins == 600, "upgrade screen: buys one level, then says what is missing (%d left)" % Settings.total_coins)
			us2.tab = 1
			for ik in Upgrades.ITEMS:
				us2.sel = ik
				us2._draw()
			us2.queue_free()
			Upgrades.reset_for_tests()
			Upgrades.save()
			for id in Characters.LIST:
				for k in range(7):
					check.call(CostumeStoreScreen.costume_name(id, k) != "", "name")
			Rewards.reset_for_tests()
			Rewards.save()
			get_tree().quit()
			return
		"uitour":      # فيديو: القائمة ثم المتجر والشراء ثم المكافآت
			if args.has("two"):
				_ui_tour2()
			else:
				_ui_tour()
		"results":     # --rank=1 --chests=0
			Rewards.reset_for_tests()
			Rewards._d.stars = int(args.get("stars", "4"))
			Rewards._d.chests = int(args.get("chests", "0"))
			var pr := Rewards.race(int(args.get("rank", "1")), 46, 1, true)
			Ads.fake = args.has("ads")
			var rz := ResultsScreen.new()
			rz.data = {"online": args.get("online", "0") == "1", "coins": 46, "prize": pr, "new_best": true, "best": 92.4, "rival_hits": 5, "times_hit": 2, "stumbles": 3, "falls": 1, "standings": [
				{"name": "أنت (فوكسي)", "player": true, "time_text": "01:32.40", "character": "fox", "costume": 1},
				{"name": "كونغ", "time_text": "01:33.10", "character": "kung", "costume": 3},
				{"name": "لولو", "time_text": "01:34.02", "character": "lulu", "costume": 0},
				{"name": "روبو", "time_text": "01:36.77", "character": "robo", "costume": 5}]}
			add_child(rz)
		"rewards":     # --day=3 --stars=7 --chests=1 --lvl=4 --pop=daily|chest|level|costume
			Rewards.reset_for_tests()
			if args.has("box"):      # يوم من دورة صندوق اليوم: 0..6
				Rewards.now_override = 86400.0 * (21000 - 21000 % 7 + int(args.box)) + 40000.0
			Rewards._d.box_got = Rewards.today() if args.has("boxgot") else -1
			Rewards._d.streak = int(args.get("day", "2"))
			Rewards._d.day = Rewards.today() - (0 if args.has("claimed") else 1)
			Rewards._d.stars = int(args.get("stars", "6"))
			Rewards._d.chests = int(args.get("chests", "0"))
			Settings.xp = int(args.get("xp", "760"))
			Settings.total_coins = 4380
			Settings.gems = int(args.get("gems", "14"))
			var rs := RewardsScreen.new()
			add_child(rs)
			match str(args.get("pop", "")):
				"chest": RewardPopup.open(self, [{"t": "costume", "id": "lulu", "k": 5}, {"t": "coins", "n": 240}, {"t": "gems", "n": 3}], Loc.t("صندوق النجوم"), true)._press()
				"wait": RewardPopup.open(self, [{"t": "coins", "n": 240}], Loc.t("صندوق النجوم"), true)
				"costume": RewardPopup.open(self, [{"t": "costume", "id": "ziko", "k": 3}], Loc.t("مبروك!"), false)
				"daily": RewardPopup.open(self, [{"t": "coins", "n": 250}], Loc.t("هدية اليوم"), false)
		"tracks":     # --sel=4 --lv=1
			Settings.track = TrackSelect.TRACKS[int(args.get("sel", "0"))].id
			Settings.difficulty = int(args.get("lv", "1"))
			var tsl := TrackSelect.new()
			add_child(tsl)
			if args.has("play"):      # تشغيل المعاينة
				await get_tree().process_frame
				for bt in tsl._layer.get_children():
					if bt is Button and (bt as Button).position.distance_to(Vector2(366, 376)) < 2.0:
						(bt as Button).pressed.emit()
		"tutorial":   # السباق التدريبي بلاعب آلي حتى الموضع --s
			var tr := Race.new()
			tr.tutorial = true
			tr.skip_intro = true
			add_child(tr)
			while tr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			if args.get("auto", "0") == "1":
				tr.autopilot = RacerAI.new(1.0, 0.6, 5)
		"tap":      # --tap=0.32,0.645,0.83,0.875: لمسات على اللعبة الحقيقية من شاشتها الأولى
			Ads.fake = args.has("ads")
			add_child((load("res://scenes/Main.tscn") as PackedScene).instantiate())
			await get_tree().create_timer(2.0).timeout
			var tp := str(args.get("tap", "0.32,0.645")).split(",")
			var tz := get_viewport().get_visible_rect().size
			for ti in range(0, tp.size(), 2):
				var at := Vector2(float(tp[ti]), float(tp[ti + 1])) * tz
				for dn in [true, false]:
					var ev := InputEventMouseButton.new()
					ev.button_index = MOUSE_BUTTON_LEFT
					ev.pressed = dn
					ev.position = at * get_viewport().get_screen_transform().get_scale()
					ev.global_position = ev.position
					Input.parse_input_event(ev)
					await get_tree().process_frame
				print("TAP ", at, " t ", Time.get_ticks_msec())
				await get_tree().create_timer(2.5).timeout
				print("ALIVE ", Time.get_ticks_msec())
		"legend":      # --pc=zain --step=2 --got=1 --until=5
			Legends.reset_for_tests()
			Legends.now_override = Time.get_unix_time_from_system()
			var lp: String = args.get("pc", "zain")
			Legends._d.step[lp] = int(args.get("step", "0"))
			Legends._d.got[lp] = int(args.get("got", "0"))
			Legends._d.until[lp] = Legends.now() + float(args.get("until", "0")) * 3600.0
			Ads.fake = true
			LegendPanel.open_for(self, lp)
		"select":
			var cs := CharacterSelect.new()
			add_child(cs)
			if args.get("tab", "") != "":
				await get_tree().process_frame
				cs._set_tab(int(args.get("tab", "0")))
			if args.get("sel", "") != "":
				await get_tree().process_frame
				cs._set_focus(int(args.get("sel", "0")))
		"kit":     # معاينة عناصر الوادي: --k=tree_a,rock_a --gap=6
			_env()
			var ks: Array = str(args.get("k", "tree_a")).split(",")
			var gp := float(args.get("gap", "6"))
			for i in range(ks.size()):
				ValleyKit.node(ks[i], Transform3D(Basis(Vector3.UP, float(args.get("yaw", "0"))), Vector3((i - (ks.size() - 1) * 0.5) * gp, 0, 0)), self)
			var kc := Camera3D.new()
			kc.fov = 40.0
			add_child(kc)
			var kd := float(args.get("dist", "20"))
			kc.position = Vector3(0, float(args.get("h", "3")) + kd * 0.12, kd)
			kc.look_at(Vector3(0, float(args.get("h", "3")), 0))
		"emote":     # ورقة: 4 لحظات من حركة كل شخصية  --ch=
			_env()
			var ids: Array = str(args.get("ch", "fox")).split(",")
			for r0 in range(ids.size()):
				for c0 in range(5):
					var ef := Foxy.create(true, ids[r0])
					ef.position = Vector3(c0 * 2.3 - 4.6, -r0 * 3.0, 0)
					add_child(ef)
					ef.start_emote()
					ef._em_w = 1.0
					ef.emote_t = [0.22, 0.5, 0.8, 1.1, 1.4][c0]
					ef.set_process(false)
					ef.gtree.advance(0.3)
					ef._apply_emote(0.001)
			var ec := Camera3D.new()
			ec.projection = Camera3D.PROJECTION_ORTHOGONAL
			ec.size = 3.05 * ids.size()
			add_child(ec)
			ec.position = Vector3(0.0, 1.2 - (ids.size() - 1) * 1.5, -9.0)
			ec.rotation = Vector3(0, PI, 0)
		"propicons":  # يرسم أيقونات الجوائز بخلفية شفافة إلى /tmp/chars
			for pn in [["coin", 0.34, 0.5, 0.0], ["gem", 0.32, 0.25, 0.03], ["star", 0.34, 0.4, 0.0], ["chest", 0.78, 0.55, 0.0]]:
				var hv := HeroView.new()
				add_child(hv)
				hv.setup(Rect2(0, 0, 256, 256), pn[1])
				hv.vp.size = Vector2i(256, 256)
				var h0 := hv.add_prop(pn[0], 0.0, float(pn[1]) * 0.5 - 0.06 + float(pn[3]) if pn[0] != "chest" else 0.0, 1.0, float(pn[2]))
				if pn[0] == "chest":
					var ld := CharMeshes.prop("lid")
					ld.position = Vector3(0, 0.26, 0.15)
					h0.add_child(ld)
					hv.cam.position.y = 0.62
					hv.cam.rotation.x = -0.05
					hv.cam.look_at(Vector3(0, 0.19, 0))
				hv.cam.make_current()
				for k in 6:
					await get_tree().process_frame
				hv.vp.get_texture().get_image().save_png("/tmp/chars/icon_%s.png" % pn[0])
				hv.queue_free()
		"emoteicons":      # فوكسي في ذروة كل تعبير -> /tmp/chars/emote_<k>.png
			for ek in range(Extras.EMOTES.size()):
				var hv3 := HeroView.new()
				add_child(hv3)
				hv3.setup(Rect2(0, 0, 512, 512), [2.0, 2.0, 2.0, 2.0, 2.1, 2.0, 2.05, 2.75][ek])
				hv3.vp.msaa_3d = Viewport.MSAA_4X
				var ef := hv3.add_hero(str(args.get("ch", "fox")), 0, 0.0, 0.0, 1.0, [0.2, 0.1, 0.35, 0.5, 0.1, 0.15, 0.0, 1.25][ek])
				ef.emote_id = ek
				ef.start_emote()
				for q3 in int([36, 26, 38, 20, 17, 48, 24, 15][ek]):
					await get_tree().process_frame
				hv3.vp.get_texture().get_image().save_png("/tmp/chars/emote_%d.png" % ek)
				hv3.queue_free()
				await get_tree().process_frame
		"costumeshots":      # صور الشخصيات بأزيائها للواجهة (بلا خلفية) إلى /tmp/chars/shot_<id>_<k>.png
			var ids2 := str(args.get("ch", ",".join(PackedStringArray(Characters.LIST.keys())))).split(",")
			for pid in ids2:
				for pk in range(int(args.get("k0", "1")), int(args.get("k1", "7"))):
					var hv2 := HeroView.new()
					add_child(hv2)
					hv2.setup(Rect2(0, 0, 400 * float(args.get("px", "1")), 480 * float(args.get("px", "1"))), 2.2)
					hv2.vp.msaa_3d = Viewport.MSAA_4X
					var hf2 := hv2.add_hero(pid, pk, 0.0, 0.0, 1.0, float(args.get("yaw", "0.62")))
					hf2.anim = Foxy.Anim.RUN
					hf2.run_speed = 11.0
					for q in int(args.get("fr", "18")):
						await get_tree().process_frame
					hv2.vp.get_texture().get_image().save_png("/tmp/chars/shot_%s_%d.png" % [pid, pk])
					hv2.queue_free()
					await get_tree().process_frame
		"lineup":     # صف شخصيات واقفة: --ch= --yaw= --tight=1 (وجه)
			_env()
			var lids: Array = str(args.get("ch", "fox")).split(",")
			var per := int(args.get("per", "6"))
			var tight: bool = args.get("tight", "0") == "1"
			var gx := 1.25 if tight else float(args.get("gx", "1.02"))
			var gy := 1.25 if tight else float(args.get("gy", "2.3"))
			var rows := ceili(float(lids.size()) / per)
			for li in range(lids.size()):
				var spec: PackedStringArray = str(lids[li]).split("@")
				var lf := Foxy.create(true, spec[0], int(spec[1]) if spec.size() > 1 else 0)
				lf.position = Vector3(((per - 1) * 0.5 - li % per) * -gx, -float(li / per) * gy, 0)
				add_child(lf)
				lf.rotation.y = deg_to_rad(float(spec[2]) if spec.size() > 2 else float(args.get("yaw", "0")))
				lf.anim = {"idle": Foxy.Anim.IDLE, "run": Foxy.Anim.RUN}.get(args.get("an", "idle"), Foxy.Anim.IDLE)
				lf.run_speed = 14.0
				if args.has("glance"):
					lf.face.can_glance = true
					get_tree().process_frame.connect(func(): lf.face._gl_t = 0.5)
				if args.has("talk"):      # --talk=4: يتكلمون، --an2=cheer|dash|fall بعد نصف المدة
					lf.face.talk(float(args.talk) * randf_range(0.7, 1.0))
					if args.has("an2"):
						get_tree().create_timer(float(args.talk)).timeout.connect(func(): lf.anim = {"cheer": Foxy.Anim.CHEER, "dash": Foxy.Anim.DASH, "fall": Foxy.Anim.FALL}[args.an2])
				if args.has("open"):      # --open=0..1.6 --lid= --brow= : وجه ثابت
					lf.animated = false
					lf.face.open = float(args.open)
					lf.face.lid = float(args.get("lid", "0"))
					lf.face.brow = float(args.get("brow", "0"))
					lf.face.tilt = float(args.get("tilt", "0"))
					lf.face.smile = float(args.get("smile", "0.25"))
					lf.face.apply()
			get_viewport().mesh_lod_threshold = float(args.get("lod", "1"))
			var lc := Camera3D.new()
			lc.projection = Camera3D.PROJECTION_ORTHOGONAL
			lc.size = gy * rows * float(args.get("zoom", "1"))
			add_child(lc)
			lc.position = Vector3(0.0, (1.42 if tight else float(args.get("cy", "0.98"))) - (rows - 1) * gy * 0.5, -9.0)
			lc.rotation = Vector3(0, PI, 0)
		"drawlog":      # حمل الرسم أثناء سباق: --layout=4 --every=25
			await _scene_drawlog()
		"sharp":      # مقارنة الجودة: المشهد نفسه بإعدادات مختلفة --layout=4 --s=120 → /tmp/sh_*.png
			var sr := Race.new()
			sr.skip_intro = true
			pass
			add_child(sr)
			while sr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			sr.set_process(false)
			sr._countdown_t = 99.0
			sr.phase = Race.Phase.RACING
			sr.logic.start()
			var sa := RacerAI.new(1.0, 0.0, 11)
			_warp_routes(sa, sr)
			sr.autopilot = sa
			sr.sharp.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			while sr.runner.s < float(args.get("s", "120")):
				sr._process(1.0 / 60.0)
			var shp: Sharp = sr.sharp
			shp.set_process(false)
			shp.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var gv := get_viewport()
			if args.has("dbg"):
				var ev: Environment = sr.find_children("*", "WorldEnvironment", true, false)[0].environment
				for st in ["base", "nofog", "noglow", "nomsaa", "adj", "cambg", "nosh", "root"]:
					match st:
						"nofog": ev.fog_enabled = false
						"noglow": ev.glow_enabled = false
						"nomsaa": gv.msaa_3d = Viewport.MSAA_DISABLED
						"adj": ev.adjustment_enabled = false
						"cambg": ev.background_mode = Environment.BG_COLOR
						"nosh": sr.sun.shadow_enabled = false
						"root": gv.disable_3d = false
					if st != "root":
						shp.follow()
					for k in 3:
						await RenderingServer.frame_post_draw
					var im: Image = (gv if st == "root" else shp.vp).get_texture().get_image()
					im.save_png("/tmp/db_%s.png" % st)
				get_tree().quit()
				return
			for c in [["full", 1.0, 2, 0.0, false], ["high", 0.705, 2, 0.17, false], ["hd", 0.88, 2, 0.17, false], ["low", 0.6, 2, 0.17, true]]:
				Lite.refresh(c[4])
				gv.scaling_3d_scale = c[1]
				gv.msaa_3d = Viewport.MSAA_2X
				shp.follow()
				(shp.material as ShaderMaterial).set_shader_parameter("amount", c[3])
				var tt := 0
				for k in range(3):
					tt = Time.get_ticks_msec()
					await RenderingServer.frame_post_draw
				print("SHARP %s %d ms" % [c[0], Time.get_ticks_msec() - tt])
				gv.get_texture().get_image().save_png("/tmp/sh_%s.png" % c[0])
			get_tree().quit()
			return
		"race":
			await _scene_race()
		"replay":      # --layout=4 --s=200 --do=parry|photo --n=8: أجمل لقطة بعد سباق حقيقي
			var rr2 := Race.new()
			rr2.skip_intro = true
			add_child(rr2)
			while rr2.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			rr2.set_process(false)
			rr2._countdown_t = 99.0
			rr2.phase = Race.Phase.RACING
			rr2.logic.start()
			Settings.parry_tip = true
			var ai2 := RacerAI.new(1.0, 0.0, 11)
			_warp_routes(ai2, rr2)
			rr2.autopilot = ai2
			var ph: bool = args.get("do", "parry") == "photo"
			while rr2.runner.s < float(args.get("s", "200")) and not ph or ph and (rr2.phase != Race.Phase.FINISHED or rr2._finish_t < 1.5):
				Engine.time_scale = 1.0
				rr2._slow_t = 0.0
				rr2._process(1.0 / 60.0)
			if not ph:
				var vj := 0 if rr2.logic.player != 0 else 1
				var vq: Runner = rr2.logic.runners[vj]
				vq.s = rr2.runner.s - 1.6
				vq.x = rr2.runner.x + 0.9
				vq.y = vq.track.deck_h(vq.s, vq.x)
				vq.speed = rr2.runner.speed
				vq.state = Runner.State.RUN
				vq.t_punch_cd = 0.0
				vq.t_invuln = 0.0
				rr2.runner.t_invuln = 0.0
				vq.wind_up(0.38)
				for w in range(130):
					if vq.punching():
						vq.s = rr2.runner.s - 1.6
						vq.x = rr2.runner.x + 0.9
						if vq.t_wind <= 0.0 or w > 18:
							rr2.runner.input.punch = true
					rr2._slow_t = 0.0
					rr2._process(1.0 / 60.0)
			Engine.time_scale = 1.0
			print("TOPS ", rr2.replay._tops, " best ", rr2.replay.best(), " frames ", rr2.replay._fr.size())
			rr2.replay.play(args.has("film"))
			var sh2: Array[Image] = []
			var rp := rr2.replay
			for w in range(int(args.get("n", "8"))):
				var goal: float = float(rp._top[0]) - Replay.BEFORE + (Replay.BEFORE + Replay.AFTER) * (w + 0.5) / int(args.get("n", "8"))
				while rp._p < goal:
					rp._advance(1.0 / 60.0)
					for f3 in rr2.find_children("*", "Node3D", true, false):
						if f3 is Foxy:
							(f3 as Foxy)._process(1.0 / 60.0)
				await RenderingServer.frame_post_draw
				var im3 := get_viewport().get_texture().get_image()
				im3.convert(Image.FORMAT_RGB8)
				im3.resize(792, 360)
				sh2.append(im3)
			var sheet2 := Image.create(792 * 2, 360 * ceili(sh2.size() / 2.0), false, Image.FORMAT_RGB8)
			for w in range(sh2.size()):
				sheet2.blit_rect(sh2[w], Rect2i(0, 0, 792, 360), Vector2i(w % 2 * 792, w / 2 * 360))
			sheet2.save_png(args["out"])
			rp.stop()
			print("AFTER s=", rr2.runner.s, " hud=", rr2.hud.visible, " scale=", Engine.time_scale)
			get_tree().quit()
			return
		"camlog":      # قياس الكاميرا بلا رسم: --layout=4 --s=60 --secs=60 --jit=1
			await _scene_camlog()
		"intro":     # شاشة التحميل + المقدمة + العدّ
			var ir := Race.new()
			ir.short_intro = args.get("short", "0") == "1"
			add_child(ir)
			if args.get("auto", "0") == "1":
				ir.autopilot = RacerAI.new(1.0, 0.9, 11)
			if args.has("rocket"):      # لمسة عند زمن معيّن من العد (GO = 2.7 ث)
				while ir.phase != Race.Phase.COUNTDOWN or ir._countdown_t < float(args.rocket):
					await get_tree().process_frame
					if ir.phase == Race.Phase.RACING and ir._countdown_t >= float(args.rocket):
						break
				var rt := InputEventScreenTouch.new()
				rt.pressed = true
				rt.position = Vector2(300, 300)
				ir.runner.trick.connect(func(k): print("TRICK ", k, " at ", ir._countdown_t))
				Input.parse_input_event(rt)
				for w in range(20):
					await get_tree().process_frame
				print("AFTER phase=", ir.phase, " speed=", ir.runner.speed)
			if args.get("tap", "0") == "1":
				while ir.phase != Race.Phase.INTRO:
					await get_tree().process_frame
				for w in range(20):
					await get_tree().process_frame
				var te := InputEventScreenTouch.new()
				te.pressed = true
				te.position = Vector2(400, 300)
				Input.parse_input_event(te)
				var nf := 0
				while ir.phase == Race.Phase.INTRO:
					nf += 1
					await get_tree().process_frame
				print("SKIP frames=", nf, " phase=", ir.phase, " hud=", ir.hud.visible, " cam=", ir.cam.global_position.distance_to(ir._cam_pos))
		"touch":
			await _touch_test()
		"measure":
			await _measure()
		"cpu":      # زمن السكربت في الإطار أثناء سباق كامل (بلا رسم): --headless --fixed-fps 60
			var cr := Race.new()
			cr.skip_intro = true
			add_child(cr)
			while cr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			cr.autopilot = RacerAI.new(1.0, 0.3, 5)
			while cr.phase != Race.Phase.RACING:
				await get_tree().process_frame
			cr.set_process(false)
			var ms: Array = []
			while cr.phase == Race.Phase.RACING and ms.size() < int(args.get("n", "1500")):
				if ms.size() % 8 == 0:
					await get_tree().process_frame
				var t0 := Time.get_ticks_usec()
				cr._process(1.0 / 60.0)
				ms.append((Time.get_ticks_usec() - t0) / 1000.0)
				if ms[-1] > 3.5:
					print("SPIKE %.1f ms s=%.0f t=%.2f msg=%s item=%s" % [ms[-1], cr.runner.s, cr.runner.time, cr.hud.banner.text, cr.runner.item])
			if cr.phase == Race.Phase.FINISHED:      # حتى شاشة النتائج
				for k in range(420):
					if k % 8 == 0:
						await get_tree().process_frame
					cr._process(1.0 / 60.0)
				print("FINISHED rank=%d t=%.1f overlay=%s falls=%d" % [cr._final_rank, cr.runner.finish_time, cr.hud.overlay != null, cr.runner.falls])
			var sum := 0.0
			for v in ms:
				sum += v
			ms.sort()
			var parts := {}
			for nm in ["foxes", "sync", "sim", "hud", "fx", "cam", "guide", "vis", "ham"]:
				var t1 := Time.get_ticks_usec()
				for k in range(200):
					match nm:
						"foxes":
							for q in [cr.foxy] + cr.rivals.map(func(v): return v.foxy):
								q.anim_every = 1
								q._process(1.0 / 60.0)
						"sync": cr._sync_foxy(0.016)
						"sim": cr._run_sim(0.016)
						"hud":
							cr._hud_n = 0
							cr._update_hud()
						"fx": cr._update_fx(0.016)
						"cam": cr._update_camera(0.016)
						"guide": cr._guide(0.016)
						"vis": cr.view.update_visibility(cr.runner.s, 150.0)
						"ham": cr.view.update_hammers(1.0)
				parts[nm] = snappedf((Time.get_ticks_usec() - t1) / 200000.0, 0.01)
			print("PARTS ", parts)
			print("CPU layout=%d frames=%d mean=%.2f p95=%.2f p99=%.2f max=%.1f ms" % [TrackData.layout, ms.size(), sum / ms.size(), ms[int(ms.size() * 0.95)], ms[int(ms.size() * 0.99)], ms[-1]])
		"load":      # حمل الرسم طوال السباق: --ql=0 --layout=7 (نافذة صغيرة: العدّ لا يتأثر)
			var lr := Race.new()
			lr.skip_intro = true
			add_child(lr)
			while lr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			lr.autopilot = RacerAI.new(1.0, 0.3, 5)
			while lr.phase != Race.Phase.RACING:
				await get_tree().process_frame
			var dr: Array = []
			var pr3: Array = []
			var cv: Array = []
			var cpu := 0.0
			var cn := 0
			if args.has("nolite"):
				Lite.refresh(false)
			if args.has("lite"):
				Lite.refresh(true)
			var lvp := get_viewport()
			if args.has("sc"):
				lvp.scaling_3d_scale = float(args.sc)
			if args.has("msaa"):
				lvp.msaa_3d = {"0": Viewport.MSAA_DISABLED, "2": Viewport.MSAA_2X, "4": Viewport.MSAA_4X}[args.msaa]
			if args.has("lod"):
				lvp.mesh_lod_threshold = float(args.lod)
			if args.has("noshadow"):
				lr.sun.shadow_enabled = false
			if args.has("noglow"):
				(lr.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment.glow_enabled = false
			print("LOADCFG sc=%.2f msaa=%d lod=%.1f" % [lvp.scaling_3d_scale, lvp.msaa_3d, lvp.mesh_lod_threshold])
			var w0 := Time.get_ticks_usec()
			while lr.phase == Race.Phase.RACING and cn < int(args.get("n", "99999")):
				await get_tree().process_frame
				cpu += Performance.get_monitor(Performance.TIME_PROCESS)
				cn += 1
				if cn % 20 == 0:
					dr.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
					cv.append(RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
					pr3.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0))
			print("LOADWALL %.2f ms/frame lite=%s slow=%s" % [(Time.get_ticks_usec() - w0) / 1000.0 / cn, Lite.on, Settings.slow])
			dr.sort()
			cv.sort()
			print("LOADCANVAS med=%d max=%d" % [cv[cv.size() / 2], cv[-1]])
			pr3.sort()
			print("LOAD layout=%d q=%d draws med=%d p95=%d max=%d | ktris med=%d p95=%d max=%d | script %.2f ms | tex %.0f MB buf %.0f MB" % [TrackData.layout, Settings.quality, dr[dr.size() / 2], dr[int(dr.size() * 0.95)], dr[-1], pr3[pr3.size() / 2], pr3[int(pr3.size() * 0.95)], pr3[-1], cpu / cn * 1000.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])
			get_tree().quit()
			return
		"props":
			await _scene_props()
		"trees":
			await _scene_trees()
		"settings":
			var sp := SettingsPanel.new()
			add_child(sp)
			if args.has("langs"):
				await get_tree().process_frame
				sp._languages()
			if str(args.get("adv", "0")) == "1":
				await get_tree().process_frame
				sp._adv.visible = true
		"result":
			var rr := Race.new()
			rr.skip_intro = true
			add_child(rr)
			while rr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			var nn := int(args.get("n", "4"))
			var rows: Array = []
			var nm := ["أنت", "بومبو", "زيكو", "روبو", "لولو", "دينو", "بيبو", "بطبوط"]
			for i in range(nn):
				rows.append({"name": nm[i], "player": i == int(args.get("rank", "1")) - 1, "time_text": "01:%02d.%02d" % [28 + i, 36 + i * 7], "character": Characters.id_from_short(nm[i])})
			rr.hud.show_result({"rank": int(args.get("rank", "1")), "total": nn, "time": 88.4, "coins": 23, "coins_total": 60, "best": 79.9, "rival_hits": 4, "times_hit": 2, "stumbles": 1, "falls": 1, "new_best": true, "standings": rows, "avg_fps": 28.0, "p95_ms": 41.0, "quality": "عالية"})
		"pause":
			var pr := Race.new()
			pr.skip_intro = true
			add_child(pr)
			while pr.phase == Race.Phase.LOADING:
				await get_tree().process_frame
			pr.hud.show_pause(args.get("online", "0") == "1")
			if args.has("open"):      # الإعدادات من نافذة الإيقاف
				pr.hud._open_settings()
			if args.has("hint"):
				pr.hud.overlay.visible = false
				pr.set_process(false)
				for q in range(3):
					pr.hud.swipe_hint(int(args.hint), Vector2(792, 300), 0.08)
	for i in range(frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("saved ", out, " size=", img.get_size())
	get_tree().quit()


func _env(sky_top := Color("4a90e8"), sky_hor := Color("cfe6ff")) -> void:
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = sky_top
	pm.sky_horizon_color = sky_hor
	pm.ground_horizon_color = sky_hor
	pm.ground_bottom_color = Color("9fb6d8")
	sky.sky_material = pm
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b8a8e8")
	e.ambient_light_energy = 0.30
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 0.8
	sun.light_color = Color("fff2dc")
	sun.shadow_enabled = true
	add_child(sun)


func _scene_fox() -> void:
	_env()
	Foxy.use_rig = args.get("classic", "0") != "1"
	if args.has("glb"):
		FoxyGLB.GLB_PATH = args["glb"]
	var fox := Foxy.create(true, args.get('ch','fox'))
	add_child(fox)
	await get_tree().process_frame
	if args.has("clip") and fox is FoxyGLB:
		fox.gtree.active = false
		fox.gplayer.play(args["clip"])
		fox.gplayer.seek(float(args.get("t", "0.2")), true)
		fox.gplayer.pause()
	if args.get("plain", "0") == "1":
		var pm := StandardMaterial3D.new()
		pm.vertex_color_use_as_albedo = true
		pm.cull_mode = BaseMaterial3D.CULL_BACK
		for mi in fox._meshes:
			mi.material_override = pm
	var a: String = args.get("anim", "idle")
	match a:
		"run": fox.anim = Foxy.Anim.RUN; fox.run_speed = 13.0
		"jump": fox.anim = Foxy.Anim.JUMP; fox.vy = 5.0
		"fall": fox.anim = Foxy.Anim.JUMP; fox.vy = -5.0
		"slide": fox.anim = Foxy.Anim.SLIDE
		"stumble": fox.anim = Foxy.Anim.STUMBLE
		"cheer": fox.anim = Foxy.Anim.CHEER
		"dash": fox.anim = Foxy.Anim.DASH; fox.run_speed = 16.0
		_: fox.anim = Foxy.Anim.IDLE
	if a == "punch":
		fox.anim = Foxy.Anim.RUN
		fox.run_speed = 13.0
	fox.debug_pose(float(args.get("phase", "0.0")))
	fox.set_process(not args.has("phase"))
	if a == "punch":
		fox.punch_t = float(args.get("pt", "0.16"))
		fox._apply_pose()
	var cam := Camera3D.new()
	var view: String = args.get("view", "front")
	var yaw := 0.0
	match view:
		"back": yaw = 180.0
		"side": yaw = 90.0
		"q": yaw = 28.0
		"qback": yaw = 155.0
	var dist := float(args.get("dist", "4.2"))
	var h := float(args.get("h", "1.15"))
	cam.fov = float(args.get("fov", "40"))
	add_child(cam)
	var yr := deg_to_rad(yaw)
	cam.position = Vector3(sin(yr) * dist, h + 0.25, -cos(yr) * dist)
	cam.look_at(Vector3(0, h, 0), Vector3.UP)
	# أرضية
	var floor_mesh := MeshBuilder.new()
	floor_mesh.add_cylinder(3.0, 3.0, 0.1, Color("8e6bd8"), Transform3D(Basis(), Vector3(0, -0.1, 0)), 40)
	Toon.mesh_instance(floor_mesh.build(), Toon.solid(), self)


## يشغّل السباق فعليًا: يبدأ مباشرة ويقفز الزمن إلى موضع s المطلوب بمحاكاة حقيقية.
func _scene_camlog() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r.set_process(false)
	r._countdown_t = 99.0
	r.phase = Race.Phase.RACING
	r.logic.start()
	var ai := RacerAI.new(0.92, 0.3, 11)
	ai.press = true
	for q in r.data.branches.size():
		ai._routes[r.data.branches[q].id + "*"] = str(q) in str(args.get("br", "-"))
	_warp_routes(ai, r)
	r.autopilot = ai
	r.logic.items.auto_player = true
	r.rig.calm = args.has("still")
	r._reset_camera()
	var t := 0.0
	var i := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	print("CAM t s x y yaw pitch roll fov px py cx cy cz st lat vis")
	while t < float(args.get("secs", "60")) and r.phase == Race.Phase.RACING:
		var dt := 1.0 / 60.0
		if args.has("jit"):      # هاتف يتذبذب بين 30 و60 إطارًا
			dt = [1.0 / 60.0, 1.0 / 60.0, 1.0 / 45.0, 1.0 / 30.0][rng.randi() % 4]
		r._process(dt)
		t += dt
		i += 1
		var b := r.cam.global_basis
		var f := -b.z
		var p := r.cam.unproject_position(r.foxy.global_position + Vector3.UP * 0.9) / get_viewport().get_visible_rect().size
		var c := r.cam.global_position
		print("CAM %.4f %.3f %.3f %.3f %.4f %.4f %.4f %.3f %.5f %.5f %.4f %.4f %.4f %d %.2f" % [t, r.runner.s, r.runner.x, r.runner.y, rad_to_deg(atan2(-f.x, -f.z)), rad_to_deg(asin(f.y)), rad_to_deg(b.get_euler().z), r.cam.fov, p.x, p.y, c.x, c.y, c.z, r.runner.state, r.runner.side_v()])
		if i % 60 == 0:
			await get_tree().process_frame
	get_tree().quit()


func _scene_drawlog() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r._countdown_t = 99.0
	r.phase = Race.Phase.RACING
	r.logic.start()
	r.hud.controls.enabled = true
	r.autopilot = RacerAI.new(1.0, 0.3, 5)
	r.set_process(false)
	r._reset_camera()
	var n := 0
	var hold := args.has("hold")
	while n < int(args.get("n", "40")) and r.phase == Race.Phase.RACING:
		for i in range(int(args.get("every", "90"))):
			r._process(1.0 / 60.0)
		if hold:
			r.hud.controls._down(3, Vector2(900, 300))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var t0 := Time.get_ticks_usec()
		for k in range(3):
			r._process(0.0001)
			await RenderingServer.frame_post_draw
		if args.has("dump") and n == int(args.dump):
			_dump_draws(r)
			_mem("race")
			await _hud_cost(r)
		print("DRAW s=%.0f calls=%d prim=%dk obj=%d ms=%.1f" % [r.runner.s, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), (Time.get_ticks_usec() - t0) / 3000.0])
		n += 1
	get_tree().quit()


func _scene_race() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r._countdown_t = 99.0
	r.phase = Race.Phase.RACING
	r.logic.start()
	r.hud.controls.enabled = true
	var target_s := float(args.get("s", "30"))
	if args.has("elim"):      # --elim=0 (رقم البوابة) --before=40: على بعد أمتار منها، و--last=1 اللاعب آخرهم
		target_s = RaceLogic.spot_of(r.logic.gates[int(args.elim)]).y - float(args.get("before", "40"))
	var act: String = args.get("act", "")
	var guard := 0
	var pai := RacerAI.new(1.0, float(args.get("aggr", "0.0")), 11)
	if args.has("route"):
		var rt: String = args.get("route", "HH")
		pai._routes = {"A": rt[0] == "H", "B": rt[1] == "H"}
	for q in r.data.branches.size():      # --br=رقم الطريق البديل الذي يسلكه اللاعب
		pai._routes[r.data.branches[q].id + "*"] = str(q) in str(args.get("br", "-"))
	_warp_routes(pai, r)
	while (r.runner.s < target_s or r.runner.s >= TrackData.BR and target_s < TrackData.BR) and guard < 60000:
		pai.update(1.0 / 120.0, r.runner, r.logic.runners)
		r.logic.step(1.0 / 120.0)
		guard += 1
	if args.has("swipe"):      # --swipe=-1: سحبة عند أول إطار، بلا قيادة آلية
		r.runner.input.steer = 0.0
		r.runner.input.swipe = int(args.swipe)
		pai = null
	if args.has("last"):
		var q2 := 0
		for v in r.logic.runners:
			if v != r.runner:
				v.s = r.runner.s + 7.0 + q2 * 3.0
				v.x = -4.0 + q2 * 1.8
				v.y = v.track.deck_h(v.s, v.x)
				q2 += 1
		if args.has("words"):
			r.logic.eliminated.connect(func(i: int, _k: int):
				if i == r.logic.player:
					r.hud.show_spectate(Race.SAY.map(func(t): return Loc.t(t)), func(_q): pass)
					r.net = {"slots": r.logic.runners.map(func(v): return {"name": "", "char": v.ability, "bot": true, "peer": 1})})
	r.autopilot = pai
	if pai != null and r.logic.items:
		r.logic.items.auto_player = true
	if args.has("splat"):      # --splat=ash: لطخة الأداة على الشاشة
		get_tree().create_timer(1.2).timeout.connect(func(): r.hud.splat(args.splat))
	if args.has("item"):        # --item=coconut: أداة في يد اللاعب، و--use=1 يطلقها فورًا، و--foe=1 يطلقها عليه خصم
		var who: int = r.logic.player
		if args.has("foe"):
			who = r.logic.standings().filter(func(q): return q != r.logic.player)[-1]
			if args.item in ["cloud", "bees"]:
				r.logic.runners[who].s = r.runner.s - 9.0
			elif args.item in ItemLogic.TRAPS:      # يتركها أمام اللاعب مباشرة
				r.logic.runners[who].s = r.runner.s + 16.0
				r.logic.runners[who].x = r.runner.x + 1.5
			else:
				r.logic.runners[who].s = r.runner.s - 7.0
				r.logic.runners[who].x = r.runner.x
		r.logic.runners[who].item = args.item
		if args.has("use"):
			r.logic.items.use(who)
	match act:
		"jump": r.runner.input.jump = true
		"plain":      # بلا قيادة ولا مساعد، على خط مستقيم: كل عائق في الطريق يوقفه
			r.autopilot = null
			r.runner.assist = 0
			r.runner._aim(float(args.get("px", "0")))
			r.runner.x = float(args.get("px", "0"))
			if args.has("lean"):      # --lean=1: يضغط نحو الجدار طوال اللقطة
				for o in r.data.obstacles:
					o.alive = false
				get_tree().process_frame.connect(func(): r.runner.input.hold = float(args.lean))
			if args.has("chase"):
				_chase_hammer(r)
		"free": r.autopilot = null      # بلا قيادة: يسقط في أول حفرة (اختبار فقاعة الإنقاذ)
		"slide": r.runner.input.slide = true
		"touch":      # قيادة بلمس جانبي الشاشة، والإصبع ظاهر
			_show_touch(r)
		"thumb":      # قيادة عادية مع إظهار الإصبع
			_show_thumb(r)
		"fork":       # --late=6: إصبع يقرر بعد خط المفترق بستة أمتار، و--back=1 يتراجع إلى الطريق الرئيسي
			r.autopilot = null
			for o in r.data.obstacles:
				o.alive = false
			_late_fork(r, float(args.get("late", "6")), args.has("back"))
		"weave":      # إصبع مكتوب مسبقًا يُرى على الشاشة: كيف يستجيب المتسابق لسحبات طويلة وقصيرة
			r.autopilot = null
			for q in [r.data.obstacles, r.data.pits]:
				for o in q:
					if q == r.data.obstacles:
						o.alive = false
			_weave(r)
		"hop", "parry":      # شريط لقطات: وثبتا بيبو، أو تصدي اللاعب (--late=1 يضغط متأخرًا) --n=8 --every=4
			Settings.parry_tip = true
			for w in range(45):
				await get_tree().process_frame
			var vi2 := 0 if r.logic.player != 0 else 1
			var v2: Runner = r.logic.runners[vi2]
			for q in r.logic.runners:
				q.t_invuln = 0.0
				q.t_punch_cd = 9.0
				if q != r.runner:
					q.s = r.runner.s + 26.0
			if act == "parry":
				v2.s = r.runner.s - 1.5
				v2.x = r.runner.x + 0.9
				v2.y = v2.track.deck_h(v2.s, v2.x)
				v2.speed = r.runner.speed
				v2.state = Runner.State.RUN
				v2.t_punch_cd = 0.0
				v2.wind_up(0.38)
			else:
				r.runner.t_dash_cd = 0.0
				r.runner.input.special = true
			var shots: Array[Image] = []
			for w in range(int(args.get("n", "8")) * int(args.get("every", "4"))):
				if act == "parry" and r.runner.threat == 2 and w >= int(args.get("tap", "9")):
					r.runner.input.punch = true
				await get_tree().process_frame
				if w % int(args.get("every", "4")) == 0:
					await RenderingServer.frame_post_draw
					var im2 := get_viewport().get_texture().get_image()
					im2.convert(Image.FORMAT_RGB8)
					im2.resize(792, 360)
					shots.append(im2)
			var sheet := Image.create(792 * 2, 360 * ceili(shots.size() / 2.0), false, Image.FORMAT_RGB8)
			for w in range(shots.size()):
				sheet.blit_rect(shots[w], Rect2i(0, 0, 792, 360), Vector2i(w % 2 * 792, w / 2 * 360))
			sheet.save_png(args["out"])
			get_tree().quit()
			return
		"punch": r.runner.input.punch = true
		"fallin":     # سقوط اللاعب في ثغرة الجسر (اختبار الكاميرا)
			for w in range(40):
				await get_tree().process_frame
			r.runner.s = 250.8
			r.runner.x = 0.0
			r.runner.y = -0.65
			r.runner._grounded = false
			r.runner.vy = 0.0
		"duel", "duel_in":   # خصم بجانب اللاعب: لكمة من اللاعب (duel) أو من الخصم (duel_in)
			for w in range(45):
				await get_tree().process_frame
			r.logic.traps.clear()
			var vi := 0 if r.logic.player != 0 else 1
			var v: Runner = r.logic.runners[vi]
			for q in r.logic.runners:
				q.t_invuln = 0.0
				q.t_punch_cd = 9.0
				if q != r.runner and q != v:
					q.s = r.runner.s + 9.0
			v.s = r.runner.s + float(args.get("ds", "1.0")) * (1.0 if act == "duel" else -1.0)
			v.x = r.runner.x + float(args.get("dx", "1.4"))
			v.y = v.track.deck_h(v.s, v.x)
			v.speed = r.runner.speed
			v.state = Runner.State.RUN
			var p: Runner = r.runner if act == "duel" else v
			p.t_punch_cd = 0.0
			p.input.punch = true
		"clash":      # لكمتان متقابلتان: مرة يسبق اللاعب، ومرة يسبقه الخصم (--gap إطارات)
			var ci := 0 if r.logic.player != 0 else 1
			var cv: Runner = r.logic.runners[ci]
			for rep in range(int(args.get("reps", "2"))):
				for w in range(40):
					await get_tree().process_frame
				for q in r.logic.runners:
					q.t_invuln = 0.0
					q.t_punch_cd = 9.0
					if q != r.runner and q != cv:
						q.s = r.runner.s + 14.0 + 3.0 * r.logic.runners.find(q)
				r.runner._aim(-0.9)
				r.runner.x = -0.9
				cv.s = r.runner.s + 0.35
				cv.x = 0.9
				cv.y = cv.track.deck_h(cv.s, cv.x)
				cv.speed = r.runner.speed
				cv.state = Runner.State.RUN
				var fst: Runner = r.runner if rep % 2 == 0 else cv
				var snd: Runner = cv if rep % 2 == 0 else r.runner
				fst.t_punch_cd = 0.0
				snd.t_punch_cd = 0.0
				fst.input.punch = true
				for w in range(int(args.get("gap", "3"))):
					await get_tree().process_frame
				snd.input.punch = true
				for w in range(50):
					await get_tree().process_frame
		"special":
			for w in range(int(args.get("settle", "45"))):
				await get_tree().process_frame
			r.runner.t_dash_cd = 0.0
			r.runner.input.special = true
	r.runner.input.steer = float(args.get("steer", "0"))
	if args.get("nofar","0") == "1":
		r.view.far_nodes.visible = false
	if args.get("nomtn","0") == "1":
		for n2 in r.view.far_nodes.get_children():
			if (n2 as MeshInstance3D).get_aabb().size.x > 100.0:
				n2.visible = false
	if args.get("dbg","0") == "1":
		for n in r.view.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.get_aabb().size.x > 30.0 and mi.get_parent().name == "Far":
				print("BIG ", mi.name, " parent=", mi.get_parent().name, " size=", mi.get_aabb().size, " pos=", mi.global_position, " mat=", mi.material_override)
	if args.get("nohud", "0") == "1":
		r.hud.visible = false
	if args.has("cs"):
		var cs := float(args.get("cs", "0"))
		r.set_process(false)
		r.view.update_visibility(cs, 260.0)
		var cc2: Vector3 = r.view.data.center(cs)
		var fw: Vector3 = r.view.data.forward(cs)
		var rt2: Vector3 = r.view.data.right(cs)
		r.cam.global_position = cc2 + rt2 * float(args.get("cx", "0")) + Vector3(0, float(args.get("cy", "5")), 0) - fw * float(args.get("cz", "20"))
		r.cam.look_at(cc2 + Vector3(0, float(args.get("cly", "4")), 0), Vector3.UP)
		r.cam.fov = float(args.get("cfov", "60"))
		await get_tree().process_frame
	if args.has("wf"):
		var best: MeshInstance3D = null
		var bd := 1e9
		var cc: Vector3 = r.view.data.center(float(args.get("wf", "0")))
		for n3 in r.view.far_nodes.get_children():
			var m3 := n3 as MeshInstance3D
			if m3 and m3.material_override is ShaderMaterial and (m3.material_override as ShaderMaterial).shader.resource_path.contains("waterfall"):
				var dd := m3.global_position.distance_to(cc)
				if dd < bd:
					bd = dd
					best = m3
		r.set_process(false)
		var tgt := best.global_position
		var dir := (cc - tgt)
		dir.y = 0
		dir = dir.normalized()
		r.cam.global_position = tgt + dir * float(args.get("wfd", "40")) + Vector3(0, float(args.get("wfh", "8")), 0)
		r.cam.look_at(tgt + Vector3(0, 4, 0), Vector3.UP)
		r.cam.fov = 60.0
		print("WF dist=", bd)
		await get_tree().process_frame
	print("race s=", r.runner.s, " state=", r.runner.state, " coins=", r.runner.coins_got)


func _touch_test() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r._countdown_t = 99.0
	r.phase = Race.Phase.RACING
	r.runner.start_race()
	r.hud.controls.enabled = true
	await get_tree().process_frame
	print("controls size=", r.hud.controls.size, " input_set=", r.hud.controls.input != null)
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(700, 300)
	t.pressed = true
	Input.parse_input_event(t)
	await get_tree().process_frame
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = Vector2(760, 300)
	Input.parse_input_event(d)
	await get_tree().process_frame
	print("steer after drag right=", r.runner.input.steer)
	for i in range(30):
		await get_tree().process_frame
	print("x=", r.runner.x, " steer=", r.runner.input.steer)
	var d2 := InputEventScreenDrag.new()
	d2.index = 0
	d2.position = Vector2(760, 230)
	Input.parse_input_event(d2)
	var peak := 0.0
	for i in range(40):
		await get_tree().process_frame
		peak = maxf(peak, r.runner.y)
	print("swipe up -> peak y=", peak)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = Vector2(760, 230)
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	print("steer after release=", r.runner.input.steer)
	var pb := InputEventScreenTouch.new()
	pb.index = 1
	pb.position = Vector2(1280 - 120, 720 - 120)
	pb.pressed = true
	Input.parse_input_event(pb)
	print("punch flag=", r.runner.input.punch, " state=", r.runner.state)
	for i in range(3):
		await get_tree().process_frame
	print("punch cd=", r.runner.t_punch_cd, " flag=", r.runner.input.punch)


## قياس كلفة المشهد (مضلعات/نداءات رسم) على البرمجيات؛ لا يمثل FPS الهاتف. الاستخدام: --mode=measure --q=0|1|2
func _measure() -> void:
	Settings.quality = int(args.get("q", "1"))
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r._countdown_t = 99.0
	r.phase = Race.Phase.RACING
	r.logic.start()
	var pai := RacerAI.new(1.0, 0.0, 11)
	for b in r.data.branches:
		pai._routes[b.id + "*"] = false
	for s_target in [float(args.get("m1", "20")), float(args.get("m2", "120")), float(args.get("m3", "260"))]:
		var guard := 0
		while r.runner.s < s_target and guard < 60000:
			pai.update(1.0 / 120.0, r.runner, r.logic.runners)
			r.logic.step(1.0 / 120.0)
			guard += 1
		r.autopilot = pai
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if args.get("brk", "0") == "1":
			var cam_p: Vector3 = r.cam.global_position
			var agg := {}
			for n in r.view.find_children("*", "MultiMeshInstance3D", true, false):
				var mmi := n as MultiMeshInstance3D
				var mm := mmi.multimesh
				if mm == null or mm.mesh == null or not mmi.is_visible_in_tree():
					continue
				var tri := 0
				for si in range(mm.mesh.get_surface_count()):
					var arr := mm.mesh.surface_get_arrays(si)
					var idx = arr[Mesh.ARRAY_INDEX]
					tri += (idx.size() / 3) if idx != null else (arr[Mesh.ARRAY_VERTEX].size() / 3)
				var vis := 0
				for i in range(mm.instance_count):
					var d := mm.get_instance_transform(i).origin.distance_to(cam_p)
					if d >= mmi.visibility_range_begin and (mmi.visibility_range_end <= 0.0 or d < mmi.visibility_range_end) and d < 160.0:
						vis += 1
				var key := "%s tri=%d" % [mm.mesh.resource_path.get_file() if mm.mesh.resource_path != "" else mm.mesh.get_class(), tri]
				agg[key] = agg.get(key, 0) + vis * tri
			var ks := agg.keys()
			ks.sort_custom(func(a, b): return agg[a] > agg[b])
			for k in ks.slice(0, 12):
				print("  BRK ", k, " => ", agg[k])
		print("MEASURE q=%d s=%.0f prims=%d draws=%d objs=%d" % [Settings.quality, r.runner.s,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])


## عرض مقرّب لمجسمات الديكور المبنية (للتحقق البصري): صخور بـ LOD0/1/2 وسراخس ونباتات.
func _scene_props() -> void:
	_env()
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.0, 1.6, 5.2)
	cam.look_at(Vector3(0.0, 0.6, 0.0))
	cam.current = true
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30, 14)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("5a7a45")
	var fl := MeshInstance3D.new()
	fl.mesh = floor_mesh
	fl.material_override = fm
	add_child(fl)
	var xs := -4.2
	for lod in range(3):
		var m := PropLib.mesh("rock%d" % (lod + 1), lod)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = PropLib.material("rock", true)
		mi.position = Vector3(xs + lod * 1.4, 0.0, 0.0)
		mi.scale = Vector3.ONE * 0.8
		add_child(mi)
	var k := 0
	for kind in ["fern", "anthurium", "calathea"]:
		for lod in range(3):
			var m2 := PropLib.mesh(kind, lod)
			var mi2 := MeshInstance3D.new()
			mi2.mesh = m2
			mi2.material_override = PropLib.material(kind, true)
			mi2.position = Vector3(-0.2 + lod * 1.0 + k * 3.2 - 1.0, 0.0, 1.6)
			mi2.scale = Vector3.ONE * 1.4
			add_child(mi2)
		k += 1


func _scene_trees() -> void:
	_env()
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0.0, 3.0, 12.0)
	cam.look_at(Vector3(0.0, 1.5, 0.0))
	cam.current = true
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 30)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("5a7a45")
	var fl := MeshInstance3D.new()
	fl.mesh = floor_mesh
	fl.material_override = fm
	add_child(fl)
	var i := 0
	for kind in PropLib.TREE_PROPS:
		var mi := MeshInstance3D.new()
		mi.mesh = PropLib.mesh(kind, 0)
		mi.material_override = PropLib.material(kind, true)
		mi.position = Vector3(-10.0 + float(i) * 2.9, 0.0, 0.0)
		add_child(mi)
		print("TREE ", kind, " aabb=", mi.get_aabb().size)
		i += 1
	for k in range(2):
		var tn := "tree_%s" % ["a", "b"][k]
		var ti := MeshInstance3D.new()
		ti.mesh = PropLib.mesh(tn, 0)
		PropLib.apply_tree_materials(ti, true)
		ti.position = Vector3(-4.0 + k * 7.0, 0.0, -4.0)
		add_child(ti)


## بوابات الصحراء: اسلك الفروع المذكورة في --br، وإلا فالبوابة الوسطى.
func _warp_routes(pai: RacerAI, r: Race) -> void:
	if not TrackData.has_warps():
		return
	for i in range(r.data.choices.size()):
		var c: Dictionary = r.data.choices[i]
		var pk := "w%.0f" % float(c.s0)
		if str(int(c.k)) in str(args.get("br", "-")):
			pai._routes[pk] = i
		elif not pai._routes.has(pk):
			pai._routes[pk] = -1


func args_lang() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			return a.substr(7)
	return ""


func _ui_tour() -> void:
	var w := func(s: float): await get_tree().create_timer(s).timeout
	Rewards.reset_for_tests()
	Rewards._d.streak = 2
	Rewards._d.day = Rewards.today() - 1
	Rewards._d.stars = 0
	Rewards._d.chests = 1
	Rewards._d.level = 3
	Settings.xp = 1720
	Settings.total_coins = 9850
	Settings.gems = 6
	Settings.selected_character = "kung"
	var m := Menu.new()
	add_child(m)
	await w.call(1.6)
	m._open_costumes()
	var cs: CostumeStoreScreen = m._settings
	await w.call(0.8)
	for k in [1, 2, 6, 5, 3]:
		cs._pick(k)
		await w.call(0.85)
	cs._view.emote(cs._view.foxy())
	await w.call(2.2)
	Rewards.buy("kung", 3)
	var p := RewardPopup.open(cs, [{"t": "costume", "id": "kung", "k": 3}], Loc.t("مبروك!"), false)
	p.finished.connect(cs._reset)
	await w.call(3.0)
	p._press()
	await w.call(1.2)
	cs._switch("lulu")
	for k in [3, 5, 6]:
		cs._pick(k)
		await w.call(0.9)
	cs._switch("arthur")
	for k in [1, 5]:
		cs._pick(k)
		await w.call(0.9)
	cs._close()
	await w.call(1.6)
	m.open_rewards()
	var rs: RewardsScreen = m._settings
	await w.call(1.4)
	rs._pop(Rewards.claim_daily(), Loc.t("هدية اليوم"), false)
	await w.call(2.0)
	(rs.get_child(rs.get_child_count() - 1) as RewardPopup)._press()
	await w.call(0.8)
	Rewards._d.chests = 0
	Rewards.unlock("zain", 5)
	var q := RewardPopup.open(rs, [{"t": "costume", "id": "zain", "k": 5}, {"t": "coins", "n": 240}, {"t": "gems", "n": 3}], Loc.t("صندوق النجوم"), true)
	q.finished.connect(rs._rebuild)
	await w.call(1.2)
	q._press()
	await w.call(4.0)
	q._press()
	await w.call(1.0)


## الجولة الثانية: الآثار والتعابير ومعاينة الحلبات.
func _ui_tour2() -> void:
	var w := func(s: float): await get_tree().create_timer(s).timeout
	Rewards.reset_for_tests()
	Rewards.unlock("zain", 5)
	Rewards._d.worn["zain"] = 5
	Rewards._d.day = Rewards.today()
	Settings.xp = 1720
	Settings.total_coins = 9850
	Settings.gems = 6
	Settings.selected_character = "zain"
	var m := Menu.new()
	add_child(m)
	await w.call(1.8)
	m._open_costumes()
	var cs: CostumeStoreScreen = m._settings
	await w.call(0.9)
	cs._go_tab(1)
	for k in [6, 5, 3, 4, 7]:
		cs._pick_x(k)
		await w.call(1.5)
	cs._go_tab(2)
	for k in [4, 5, 2, 7]:
		cs._pick_x(k)
		await w.call(2.3 if k != 2 else 1.5)
	cs._close()
	await w.call(0.8)
	m.queue_free()
	Settings.track = "city"
	var ts := TrackSelect.new()
	add_child(ts)
	await w.call(0.7)
	for bt in ts._layer.get_children():
		if bt is Button and (bt as Button).position.distance_to(Vector2(366, 376)) < 2.0:
			(bt as Button).pressed.emit()
	await w.call(4.0)


## سباق حقيقي بين عدة نسخ من اللعبة. يطبع حالته كي يقارنها سكربت الاختبار.
func _scene_net() -> void:
	var tag := "[%s]" % args.get("name", "P")
	Settings.player_name = args.get("name", "P")
	Settings.lane_mode = args.get("lanes", "1") == "1"
	Settings.control = int(args.get("control", "0"))
	var said := func(s: String): print("%s %.2f %s" % [tag, Net.clock(), s])
	Net.closed.connect(func(w: String): said.call("CLOSED " + w))
	Net.host_lost.connect(func(): said.call("HOST_LOST"))
	Net.racer_left.connect(func(i: int, w: String): said.call("LEFT %d %s" % [i, w]))
	if args.get("role", "host") == "host":
		said.call("HOST %s" % Net.host())
		Net.set_opt("track", args.get("track", "waterfalls"))
		Net.set_opt("bots", args.get("bots", "1") == "1")
		Net.set_opt("pace", int(args.get("pace", "1")))
		Net.set_opt("laps", int(args.get("laps", "1")))
		while Net.players.size() < int(args.get("n", "2")):
			await get_tree().process_frame
		await get_tree().create_timer(1.0).timeout
	else:
		var ip: String = args.get("ip", "")
		if ip == "":
			var t0 := Time.get_ticks_msec()
			Net.search(true)
			while Net.rooms.is_empty():
				await get_tree().process_frame
			ip = Net.rooms.keys()[0]
			said.call("FOUND %s in %d ms %s" % [ip, Time.get_ticks_msec() - t0, Net.rooms[ip]])
		Net.join(ip)
	var got := [{}]
	Net.race_starting.connect(func(c: Dictionary): got[0] = c)
	if Net.hosting:
		said.call("PLAYERS %s" % [Net.players.values().map(func(p): return p.name + ":" + p.char)])
		Net.start()
	while got[0].is_empty():
		await get_tree().process_frame
	var c: Dictionary = got[0]
	RaceLogic.RACERS = c.slots.size()
	RaceLogic.level = int(c.level)
	var r := Race.new()
	r.net = c
	r.track_id = c.track
	TrackData.layout = TrackSelect.layout_of(c.track)
	TrackData.LAPS = int(c.get("laps", 1))
	r.short_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	var me := r.logic.player
	said.call("LOADED slot=%d gold=%d rtt=%.1fms" % [me, TrackData.gold, Net.rtt * 1000.0])
	if args.get("auto", "1") == "1":
		r.autopilot = RacerAI.new(float(args.get("skill", "0.8")), 0.7, 5 + me)
		r.autopilot.lane_x = r.runner.x
		if r.logic.items:
			r.logic.items.auto_player = true
	r.logic.racer_hit.connect(func(v: int, a: int): said.call("PUNCH %d<-%d" % [v, a]))
	r.logic.items.hit.connect(func(v: int, a: int, k: String): said.call("ITEM %d<-%d %s" % [v, a, k]))
	r.logic.ability_used.connect(func(i: int): said.call("ABILITY %d" % i))
	var t_next := 0.0
	var t_quit := float(args.get("quit", "-1"))
	while hud_open(r) == false:
		await get_tree().process_frame
		if r.phase == Race.Phase.RACING and r.logic.t_sim >= t_next:
			t_next = floorf(r.logic.t_sim / 0.5 + 1.0) * 0.5
			var row := []
			for i in range(RaceLogic.RACERS):
				var q := r.logic.runners[i]
				row.append("%.2f/%.2f/%.2f/%d" % [q.prog(), q.x, q.y, q.state])
			print("%s POS t=%.3f real=%.3f %s" % [tag, r.logic.t_sim, r.curve.sim(Net.clock() - r._go_at), " ".join(row)])
		if t_quit > 0.0 and r.logic.t_sim > t_quit:
			said.call("QUIT")
			Net.leave()
			get_tree().quit()
			return
	var st := []
	for i in r.logic.standings():
		st.append("%d:%s=%.3f" % [i, r._name_of(i), r.logic.runners[i].finish_time])
	said.call("RESULT %s rank=%d" % [" ".join(st), r._final_rank])
	if args.has("out"):
		for q in range(40):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(args["out"])
	await get_tree().create_timer(1.5).timeout
	get_tree().quit()


func hud_open(r: Race) -> bool:
	return r.phase == Race.Phase.FINISHED and r.hud.overlay != null


## يقود الحاسوب بلمسات حقيقية على جانبي الشاشة.
func _show_touch(r: Race) -> void:
	r.autopilot.press = true
	var c := r.hud.controls
	c.scheme = TouchControls.SIDES
	var dot := _dot(r)
	var vp := get_viewport().get_visible_rect().size
	var was := 0
	var jump := 0.0
	var at := Vector2.ZERO
	var up := 1.0
	r.runner.jumped.connect(func():
		jump = 0.24
		up = 1.0)
	r.runner.slid.connect(func():
		jump = 0.24
		up = -1.0)
	while is_instance_valid(r):
		var d: int = r.autopilot._pr_dir
		if d != was:
			c._up(9, at)
			if d != 0:
				at = Vector2(vp.x * (0.88 if d > 0 else 0.12), vp.y * 0.56)
				c._down(9, at)
			was = d
		dot.visible = d != 0 or jump > 0.0
		dot.position = at - Vector2(40, 40)
		if jump > 0.0:
			jump -= 1.0 / 30.0
			dot.position = Vector2(vp.x * (0.12 if at.x > vp.x * 0.5 else 0.80), vp.y * (0.52 - up * 0.10 + up * 0.8 * jump)) - Vector2(40, 40)
		await get_tree().process_frame


const WEAVE := [[0.5, 0.16, 1.0], [1.5, 0.16, -1.0], [2.4, 0.12, -0.5], [3.1, 0.12, -0.5], [4.0, 0.9, 2.0], [5.4, 0.5, -1.6], [6.3, 0.14, 0.9]]


func _late_fork(r: Race, late: float, back: bool) -> void:
	var c := r.hud.controls
	c.scheme = TouchControls.SIDES
	var dot := _dot(r)
	var vp := get_viewport().get_visible_rect().size
	var ch: Dictionary = r.data.choices[r.data.choice_at(r.runner.s + 30.0)]
	var was := 0
	r.runner._aim(float(ch.sg) * 3.4 if back else 0.0)
	r.runner.x = r.runner.side_goal()
	while is_instance_valid(r):
		var s := r.runner.s
		var m: float = s - float(ch.s0) if s < TrackData.BR else fposmod(s, TrackData.BR)
		var d := 0
		if m > late and m < late + 25.0 and (s >= TrackData.BR) == back:
			d = int(ch.sg) * (-1 if back else 1)
		if d != was:
			var at := Vector2(vp.x * (0.88 if d > 0 else 0.12), vp.y * 0.56)
			c._up(9, at)
			if d != 0:
				c._down(9, at)
				dot.position = at - Vector2(40, 40)
			was = d
		dot.visible = d != 0
		await get_tree().process_frame


func _weave(r: Race) -> void:
	var dot := _dot(r)
	var vp := get_viewport().get_visible_rect().size
	var t := 0.0
	while is_instance_valid(r):
		dot.visible = false
		for w in WEAVE:
			var u: float = (t - w[0]) / w[1]
			if u >= 0.0 and u < 1.0 + 0.25 / w[1]:
				var k0 := smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0))
				var k1 := smoothstep(0.0, 1.0, clampf(u + (1.0 / 30.0) / w[1], 0.0, 1.0))
				r.runner.input.drag += (k1 - k0) * w[2]
				dot.visible = true
				dot.position = Vector2(vp.x * 0.24 + (k0 - 0.5) * w[2] * 125.0 - 40, vp.y * 0.68 - 40)
		print("W %.3f goal=%.2f x=%.2f v=%.2f head=%.1f" % [t, r.runner.side_goal(), r.runner.x, r.runner._ln_v, rad_to_deg(r.foxy.heading)])
		await get_tree().process_frame
		t += 1.0 / 30.0


## --lock=1..N --locks=N: عدة نسخ تتقدم إطارًا بإطار معًا أثناء تسجيل الفيديو (الرسم أبطأ من الزمن الحقيقي).
func _process(_d: float) -> void:
	if not args.has("lock"):
		return
	var f := Engine.get_process_frames()
	var w := FileAccess.open("/tmp/lk_%s" % args.lock, FileAccess.WRITE)
	w.store_string(str(f))
	w.close()
	for i in range(1, int(args.get("locks", "2")) + 1):
		var t0 := Time.get_ticks_msec()
		while str(i) != str(args.lock) and Time.get_ticks_msec() - t0 < 60000:
			var q := FileAccess.get_file_as_string("/tmp/lk_%d" % i)
			if q == "end" or q != "" and int(q) >= f - 1:
				break
			OS.delay_msec(2)


func _scene_net_app() -> void:
	var tag := "[%s]" % args.get("name", "P")
	var said := func(t: String): print("%s %.2f %s" % [tag, Time.get_ticks_msec() / 1000.0, t])
	var until := func(ok: Callable, what: String, sec := 200.0) -> bool:
		var t0 := Time.get_ticks_msec()
		while not ok.call():
			await get_tree().process_frame
			if Time.get_ticks_msec() - t0 > sec * (12000.0 if args.has("lock") else 1000.0):
				said.call("FAIL timeout: " + what)
				return false
		said.call("PASS " + what)
		return true
	Settings.player_name = args.get("name", "P")
	Settings.tutorial_done = true
	if args.has("lock"):
		Net.fake_now = func() -> float: return Engine.get_process_frames() / 30.0
	var beat := float(args.get("beat", "0"))      # وقفة تُرى فيها كل شاشة
	var n := int(args.get("n", "2"))
	var host: bool = args.get("role", "host") == "host"
	Net.racer_left.connect(func(i: int, w: String): said.call("LEFT %d %s" % [i, w]))
	Net.host_lost.connect(func(): said.call("HOST LOST"))
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	if main.current._settings:      # الهدية اليومية تفتح وحدها
		main.current._settings._close()
		await get_tree().process_frame
	await get_tree().create_timer(beat + 0.01).timeout
	var wb := args.has("web")
	if wb:
		RoomPeer.url = args["web"] if str(args["web"]).begins_with("ws") else RoomPeer.URL
	main.current.open_room(wb)
	await get_tree().create_timer(beat + 0.01).timeout
	var rs: RoomScreen = main.current._settings
	if host:
		rs._create()
		if wb:
			await until.call(func(): return Net.phase == Net.ROOM and Net.code.length() == 5, "internet room open", 20.0)
			var cw := FileAccess.open("/tmp/room_code", FileAccess.WRITE)
			cw.store_string(Net.code)
			cw.close()
		Net.set_opt("track", args.get("track", "waterfalls"))
		Net.set_opt("bots", args.get("bots", "1") == "1")
		Net.set_opt("max", int(args.get("max", "4")))
		Net.set_opt("elim", args.has("elim"))
		Net.set_opt("pace", 2)
		if not await until.call(func(): return Net.players.size() == n, "%d players in the room" % n, 60.0):
			get_tree().quit()
			return
	else:
		await get_tree().create_timer(beat * 0.5 + 0.01).timeout
		if wb:
			await until.call(func(): return FileAccess.file_exists("/tmp/room_code"), "got the code", 40.0)
			rs._go("code")
			rs._code = FileAccess.get_file_as_string("/tmp/room_code")
			rs._join_code()
		else:
			rs._go("find")
			await until.call(func(): return not Net.rooms.is_empty(), "room found", 30.0)
			await get_tree().create_timer(beat + 0.01).timeout
			rs._join(Net.rooms.keys()[0])
		await until.call(func(): return Net.phase == Net.ROOM and rs.view == "room", "joined", 20.0)
		await get_tree().create_timer(beat + 0.01).timeout
		rs._open_pick()
		await get_tree().create_timer(0.6 + beat).timeout
		rs._choose(args.get("pc", "robo"))
	await get_tree().create_timer(1.0).timeout
	said.call("CHARS %s" % [Net.players.values().map(func(p): return "%s:%s:%s" % [p.name, p.char, p.at])])
	for k in range(int(args.get("races", "2"))):
		if host:
			await until.call(func(): return Net.can_start(), "everyone back, race %d can start" % (k + 1), 60.0)
			await get_tree().create_timer(beat * 3.2 + 0.01).timeout
			await until.call(func(): return Net.can_start(), "ready", 60.0)
			Net.start()
		if not await until.call(func(): return main.current is Race and main.current.phase == Race.Phase.RACING, "race %d started" % (k + 1), 60.0):
			break
		var r: Race = main.current
		r.autopilot = RacerAI.new(0.85, 0.5, 3 + k)
		if r.logic.items:
			r.logic.items.auto_player = true
		if RaceLogic.elim:
			r.logic.eliminated.connect(func(i: int, k: int):
				said.call("OUT gate %d %s" % [k + 1, r._name_of(i)])
				if i == r.logic.player:
					Net.send_ev(i, ["say", 2]))
			r.logic.said.connect(func(i: int, k: int): said.call("SAID %s %s" % [r._name_of(i), Race.SAY[k]]))
		if int(args.get("jump_s", "0")) > 0:      # اختبار سريع: كل لاعب ينقل متسابقه إلى آخر الحلبة
			await get_tree().create_timer(float(args.get("show", "2"))).timeout
			r.runner.s = TrackData.FINISH_S - float(args.jump_s)
			r.runner._respawn_s = r.runner.s
		await until.call(func(): return not is_instance_valid(r) or r.hud.overlay != null, "race %d results" % (k + 1))
		var st := []
		for i in r.logic.standings():
			st.append("%s=%.2f" % [r._name_of(i), r.logic.runners[i].finish_time])
		said.call("RESULT %s rank=%d prize=%s" % [" ".join(st), r._final_rank, r.get_meta("prize", {})])
		if args.has("out"):
			await get_tree().create_timer(2.5).timeout
			get_viewport().get_texture().get_image().save_png(args["out"])
		await get_tree().create_timer(1.0).timeout
		r.hud.next_pressed.emit()
		await until.call(func(): return main.current is Menu and main.current._settings is RoomScreen and main.current._settings.view == "room", "back in the room", 10.0)
	await get_tree().create_timer(2.0 if host else 0.5).timeout
	if not host:
		main.current._settings._home()
		said.call("PASS left the room, phase %d" % Net.phase)
	else:
		said.call("PASS room after they left: %d player(s), can start %s" % [Net.players.size(), Net.can_start()])
		main.current._settings._home()
	await get_tree().process_frame
	if args.has("lock"):
		var w := FileAccess.open("/tmp/lk_%s" % args.lock, FileAccess.WRITE)
		w.store_string("end")
		w.close()
	get_tree().quit()


func _dot(r: Race) -> Panel:
	var dot := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.35)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(40)
	dot.add_theme_stylebox_override("panel", sb)
	dot.size = Vector2(80, 80)
	dot.visible = false
	r.hud.root.add_child(dot)
	return dot


## يقود المتسابق عمدًا إلى المعلقة المتأرجحة: هل توقفه؟
func _chase_hammer(r: Race) -> void:
	for q in r.logic.runners:
		if q != r.runner:
			q.s += 34.0
	r.runner.t_invuln = 0.0
	var got := [false]
	r.runner.stumbled.connect(func(k: String): got[0] = got[0] or k == "hammer")
	while is_instance_valid(r) and not got[0]:
		for o in r.data.obstacles:
			var d := float(o.s) - r.runner.s
			if o.type == "hammer" and d > 0.0 and d < 26.0:
				r.runner._aim(r.runner.hammer_head(o, r.runner.time + d / maxf(r.runner.speed, 4.0)).y)
				break
		await get_tree().process_frame


func _show_thumb(r: Race) -> void:
	var dot := _dot(r)
	var vp := get_viewport().get_visible_rect().size
	var from := 0.0
	var hold := 0.0
	var was := 0.0
	while is_instance_valid(r) and r.autopilot:
		var t: float = r.autopilot._th_t
		if t > 0.0 and was <= 0.0:
			from = -r.autopilot._th_left * 0.5
			hold = 0.0
		var y := 0.0
		if r.runner.state == Runner.State.AIR and r.runner.vy > 6.0:
			y = -70.0
		if t > 0.0:
			dot.position = Vector2(vp.x * 0.24 + (from + (1.0 - t / 0.2) * -2.0 * from) * 125.0 - 40, vp.y * 0.66 - 40)
			dot.visible = true
			dot.modulate.a = 1.0
		else:
			hold += 1.0 / 30.0
			dot.modulate.a = clampf(1.0 - hold * 5.0, 0.0, 1.0)
		was = t
		await get_tree().process_frame


func _scene_obaudit(out: String) -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r.set_process(false)
	r.hud.visible = false
	for c in r.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	for rv in r.rivals:
		rv.foxy.visible = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0, 0.1, 0.38)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var seen := {}
	for o in r.data.obstacles:
		var key := str(o.type) + ("_car" if o.has("car") else "")
		if seen.has(key):
			continue
		seen[key] = true
		var t := 1.35
		var mi := MeshInstance3D.new()
		mi.material_override = m
		var so: float = o.s
		var xo := 0.5 * (float(o.x0) + float(o.x1))
		var yo := 0.5 * (float(o.y0) + float(o.y1))
		if o.type in ["hammer", "roller", "ball", "meteor"] and not o.has("car"):
			var sp := SphereMesh.new()
			sp.radius = r.runner.hit_radius(o)
			sp.height = sp.radius * 2.0
			mi.mesh = sp
			if o.type == "hammer":
				var h := r.runner.hammer_head(o, t)
				xo = h.y
				yo = h.z
			elif o.type == "roller":
				xo = r.runner.roller_x(o, t)
				yo = float(o.radius)
			elif o.type == "ball":
				so = TrackData.ball_s(o, t)
				xo = o.x
				yo = float(o.radius)
		else:
			var bx := BoxMesh.new()
			bx.size = Vector3(float(o.x1) - float(o.x0), float(o.y1) - float(o.y0), float(o.s1) - float(o.s0))
			if o.has("car"):
				so = TrackData.ball_s(o, t)
				bx.size = Vector3(2.2, 1.4, 2.7)
				yo = 0.7
			elif o.type == "tram":
				xo = CityTrack.tram_x(o, t)
				bx.size.x = Runner.TRAM_HALF * 2.0
			elif o.type == "door":
				xo = DesertTrack.door_x(o, t)
				bx.size.x = Runner.DOOR_GAP * 2.0
			elif o.type == "devil":
				xo = DesertTrack.devil_x(o, t)
				bx.size.x = 3.4
			mi.mesh = bx
		var f := r.data.frame_at(so, xo)
		var base := r.data.base_h(so, xo) if TrackData.is_kit() else 0.0
		mi.global_transform = Transform3D(f.basis, r.data.world(so, xo, base + yo))
		add_child(mi)
		r.view.update_visibility(so - 5.0, 120.0)
		r.view.update_hammers(t)
		var px := clampf(xo + 1.0, -4.0, 4.0)
		r.runner.s = so - 1.2
		r.runner.x = px
		r.runner.y = r.data.deck_h(so - 1.2, px)
		r.foxy.global_transform = Transform3D(r.data.frame_at(so - 1.2, px).basis, r.data.world(so - 1.2, px, r.runner.y))
		r.foxy.visible = true
		r.cam.global_position = r.data.world(so - 7.0, xo * 0.6, base + 2.6)
		r.cam.look_at(r.data.world(so, xo, base + 1.0), Vector3.UP)
		r.cam.fov = 50
		for q in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, key])
		mi.queue_free()
	print("AUDIT ", seen.keys())
	get_tree().quit()


func _scene_solid() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r.set_process(false)
	var d := r.data
	var names := {}
	for k in ValleyKit._mesh:
		names[ValleyKit._mesh[k]] = k
	var space := get_viewport().world_3d.space
	var who := {}
	var shapes := {}      # Mesh -> Shape
	var stack: Array = [r.view]
	var n_inst := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label3D or n is CPUParticles3D or n is GPUParticles3D:
			continue
		stack.append_array(n.get_children())
		var xfs: Array = []
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = n.mesh
			xfs = [n.global_transform]
		elif n is MultiMeshInstance3D and n.multimesh:
			mesh = n.multimesh.mesh
			for i in range(n.multimesh.instance_count):
				xfs.append(n.global_transform * n.multimesh.get_instance_transform(i))
		if mesh == null or mesh is QuadMesh or mesh == TrackProtos.get_mesh("coin"):
			continue
		var nm: String = names.get(mesh, "")
		if nm == "":
			var q: Node = n
			var path := String(n.name)
			while q.get_parent() != null and q.get_parent() != r.view:
				q = q.get_parent()
				path = String(q.name) + "/" + path
			nm = "~" + path
			var sm: Material = n.material_override
			if sm == null and mesh.get_surface_count() > 0:
				sm = mesh.surface_get_material(0)
			if sm is ShaderMaterial and sm.shader:
				nm += ":" + sm.shader.resource_path.get_file().get_basename()
			if sm is BaseMaterial3D and (sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or sm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD):
				continue      # ضوء أو ضباب
			if sm is ShaderMaterial and sm.shader and (sm.shader.code.contains("blend_add") or sm.shader.code.contains("ALPHA =")):
				continue
			nm += "(%s %d)" % [mesh.get_class(), mesh.get_faces().size() / 3]
		var ck := -1
		var up_n: Node = n
		while up_n != null and up_n != r.view:
			if r.view.chunks.has(up_n):
				ck = r.view.chunks.find(up_n)
			up_n = up_n.get_parent()
		if not shapes.has(mesh):
			shapes[mesh] = mesh.create_trimesh_shape()
		if shapes[mesh] == null:
			continue
		for xf in xfs:
			if absf(xf.basis.determinant()) < 0.0001:
				continue
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_space(body, space)
			# المقياس غير المنتظم لا تقبله الفيزياء في التحويل: يُخبز في الشكل
			var bs: Basis = xf.basis
			if not (bs.get_scale().is_equal_approx(Vector3.ONE)):
				var f: PackedVector3Array = (shapes[mesh] as ConcavePolygonShape3D).get_faces()
				var g := PackedVector3Array()
				g.resize(f.size())
				for i in range(f.size()):
					g[i] = bs * f[i]
				var cs := ConcavePolygonShape3D.new()
				cs.backface_collision = true
				cs.set_faces(g)
				who[body] = [nm, xf.origin, cs, ck]
				PhysicsServer3D.body_add_shape(body, cs.get_rid())
				PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), xf.origin))
			else:
				(shapes[mesh] as ConcavePolygonShape3D).backface_collision = true
				who[body] = [nm, xf.origin, shapes[mesh], ck]
				PhysicsServer3D.body_add_shape(body, shapes[mesh].get_rid())
				PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
			n_inst += 1
	for i in range(3):
		await get_tree().physics_frame
	print("SOLID bodies ", n_inst)
	var ds := get_viewport().world_3d.direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.15
	var pq := PhysicsShapeQueryParameters3D.new()
	pq.shape = cap
	var ss: Array = []
	var s := 4.0
	while s < TrackData.FINISH_S + 14.0:
		ss.append(s)
		s += 0.6
	for k in range(d.branches.size()):
		s = 0.5
		while s < float(d.branches[k].len) - 0.2:
			ss.append(TrackData.br_s(k, s))
			s += 0.6
	var found := {}
	for q in ss:
		var rl := d.rails(q)
		var xs: Array = [rl.x, rl.y]
		var x := ceilf(rl.x / 0.6) * 0.6
		while x < rl.y:
			xs.append(x)
			x += 0.6
		for x2 in xs:
			if not d.solid_at(q, x2):
				continue
			var up := d.deck_h(q, x2)
			var by_wall := false      # بجانب جدار الممشى يقف الجسم على بعد WALL_X
			for dir in [-1.0, 1.0]:
				var pw: float = x2 + dir * (Runner.WALL_X - 0.01)
				if d.has_heights and TrackData.col_of(pw) != TrackData.col_of(x2) and d.solid_at(q, pw) and d.deck_h(q, pw) - up > 0.7:
					by_wall = true
			if by_wall:
				continue
			var o := d.world(q, x2, up + 1.02)
			pq.transform = Transform3D(Basis(), o)
			for h in ds.intersect_shape(pq, 24):
				var w: Array = who.get(h.rid, ["?", Vector3.ZERO, null, -1])
				var skip := false
				if TrackData.is_volcano() and int(w[3]) >= 0:      # نسخ اللفات الأخرى مخفية
					var rg: Vector2 = r.view._ranges[w[3]]
					var pr := d.prog(q)
					skip = d.prog(rg.y - 0.1) < pr - 62.0 or d.prog(rg.x) > pr - 62.0 + VolcTrack.L - 56.0
				for ob in d.obs_near(q):
					if q > float(ob.s0) - 1.2 and q < float(ob.s1) + 1.2:
						skip = true
				if skip:
					continue
				var key := "%s@%.0f,%.0f" % [w[0], w[1].x, w[1].z] if not String(w[0]).begins_with("~") else "%s#%d" % [w[0], int(q / 6.0)]
				if not found.has(key):
					found[key] = [w[0], q, q, x2, x2, 0, w[1]]
				var e: Array = found[key]
				e[1] = minf(e[1], q)
				e[2] = maxf(e[2], q)
				e[3] = minf(e[3], x2)
				e[4] = maxf(e[4], x2)
				e[5] += 1
	var keys := found.keys()
	keys.sort_custom(func(a, b): return found[a][1] < found[b][1])
	for k in keys:
		var e: Array = found[k]
		print("SOLID %s s %.1f..%.1f x %.1f..%.1f n=%d org %.2f %.2f %.2f" % [e[0], e[1], e[2], e[3], e[4], e[5], e[6].x, e[6].y, e[6].z])
	print("SOLID done ", keys.size())


func _scene_camblock() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r.set_process(false)
	var d := r.data
	var names := {}
	for k in ValleyKit._mesh:
		names[ValleyKit._mesh[k]] = k
	# مسار الكاميرا الحقيقي: كل طريق، كل مسار، ومعها وضع المطاردة
	var grid := {}
	var routes := [[0.0, TrackData.FINISH_S, Runner.LANE_W]]
	for k in range(d.branches.size()):
		routes.append([TrackData.br_s(k, 0.5), TrackData.br_s(k, float(d.branches[k].len) - 1.0), Runner.LANE_BR])
	var ru := r.runner
	ru.speed = 18.0
	ru.state = Runner.State.RUN
	for rt in routes:
		for x in rt[2]:
			for ch in [0.0, 1.0]:
				var rig := RaceCam.new()
				rig.d = d
				rig.chase = ch
				rig.calm = true
				var s: float = rt[0]
				var n := 0
				while s < rt[1]:
					ru.s = s
					ru.x = x
					ru.y = d.deck_h(s, x)
					var xf := rig.update(ru, 1.0 / 30.0)
					n += 1
					if n > 25 and n % 2 == 0 and d.solid_at(s, x):
						var foot := d.world(s, x, ru.y)
						var tg := [foot + Vector3.UP * 0.5, foot + Vector3.UP * 1.7, d.world(s + (7.0 if s + 7.0 < rt[1] else 0.0), x, ru.y + 0.6)]
						for w in [-2.2, 2.2]:
							tg.append(foot + d.right_flat(s) * w + Vector3.UP * 1.0)
						for nx in [-0.8, -0.4, 0.0, 0.4, 0.8]:      # ما يملأ الشاشة قرب العدسة
							for ny in [-0.6, 0.0, 0.5]:
								tg.append(xf * (Vector3(nx * 1.27, ny * 0.577, -1.0) * 5.5))
						var kk := Vector2i(int(floorf(xf.origin.x / 10.0)), int(floorf(xf.origin.z / 10.0)))
						if not grid.has(kk):
							grid[kk] = []
						grid[kk].append([xf.origin - xf.basis.z * 1.0, tg, s, x, ch])
					s += 0.6
	var found := {}
	var stack: Array = [r.view]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var xfs: Array = []
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = n.mesh
			xfs = [n.global_transform]
		elif n is MultiMeshInstance3D and n.multimesh:
			mesh = n.multimesh.mesh
			for i in range(n.multimesh.instance_count):
				xfs.append(n.global_transform * n.multimesh.get_instance_transform(i))
		if mesh == null:
			continue
		var ab := mesh.get_aabb()
		var tm: TriangleMesh = null
		for xf in xfs:
			var wa: AABB = (xf * ab).grow(0.1)
			if absf(xf.basis.determinant()) < 0.0001 or wa.size.length() < 1.2:
				continue
			var hit := [0, 0, 0]
			var at := ""
			var big := 0
			var big_at := ""
			var g := wa.grow(18.0)
			for gx in range(int(floorf(g.position.x / 10.0)), int(floorf(g.end.x / 10.0)) + 1):
				for gz in range(int(floorf(g.position.z / 10.0)), int(floorf(g.end.z / 10.0)) + 1):
					for e in grid.get(Vector2i(gx, gz), []):
						var ncov := 0
						for ti in range(20):
							if not wa.intersects_segment(e[0], e[1][ti]):
								continue
							if tm == null:
								tm = mesh.generate_triangle_mesh()
							if tm == null:
								break
							var iv: Transform3D = xf.affine_inverse()
							var h := tm.intersect_segment(iv * e[0], iv * e[1][ti])
							if h.is_empty():
								continue
							if ti >= 5:
								ncov += 1
								if ncov > big:
									big = ncov
									big_at = "s=%.0f x=%.1f ch=%d" % [e[2], e[3], e[4]]
								continue
							hit[0 if ti < 2 else 1 if ti == 2 else 2] += 1
							if at == "":
								at = "s=%.0f x=%.1f ch=%d" % [e[2], e[3], e[4]]
			if hit[0] + hit[1] + hit[2] > 0 or big > 0:
				var nm: String = names.get(mesh, "%s/%s" % [mesh.get_class(), n.name])
				print("BLOCK %d %s %.2f %.2f %d %d %d cover=%d %s | %s" % [TrackData.layout, nm, xf.origin.x, xf.origin.z, hit[0], hit[1], hit[2], big, big_at, at])
	print("BLOCK done L%d" % TrackData.layout)
	get_tree().quit()


func _scene_intrude() -> void:
	var r := Race.new()
	r.skip_intro = true
	add_child(r)
	while r.phase == Race.Phase.LOADING:
		await get_tree().process_frame
	r.set_process(false)
	var d := r.data
	var known := {}
	for list in [r.view.crate_nodes.values(), [r.view.roller_nodes.map(func(q): return q.node)], [r.view.hammer_pivots.map(func(q): return q.node)]]:
		for arr in list:
			for n in arr:
				known[n] = true
	for q in r.view.meteors:
		for v in q.values():
			if v is Node:
				known[v] = true
	var names := {}
	for k in ValleyKit._mesh:
		names[ValleyKit._mesh[k]] = k
	# نقاط الطريق في شبكة
	var grid := {}
	var ss: Array = []
	var s := 0.0
	while s < TrackData.FINISH_S + 20.0:
		ss.append(s)
		s += 0.8
	for k in range(d.branches.size()):
		s = 1.0
		while s < float(d.branches[k].len) - 1.0:
			ss.append(TrackData.br_s(k, s))
			s += 0.8
	for q in ss:
		var c := d.world(q, 0.0, d.base_h(q, 0.0))
		var key := Vector2i(int(floorf(c.x / 8.0)), int(floorf(c.z / 8.0)))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var kk := key + Vector2i(dx, dz)
				if not grid.has(kk):
					grid[kk] = []
				grid[kk].append([q, c, d.right_flat(q), d.forward(q)])
	var found := {}
	var stack: Array = [r.view]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if known.has(n):
			continue
		stack.append_array(n.get_children())
		var xfs: Array = []
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = n.mesh
			xfs = [n.global_transform]
		elif n is MultiMeshInstance3D and n.multimesh:
			mesh = n.multimesh.mesh
			for i in range(n.multimesh.instance_count):
				xfs.append(n.global_transform * n.multimesh.get_instance_transform(i))
		if mesh == null:
			continue
		var ab := mesh.get_aabb()
		var verts := PackedVector3Array()
		for xf in xfs:
			var wa: AABB = xf * ab
			if wa.size.y < 0.35 or wa.size.length() > 400.0:
				continue
			if verts.is_empty():
				for sf in range(mesh.get_surface_count()):
					verts.append_array(mesh.surface_get_arrays(sf)[Mesh.ARRAY_VERTEX])
			var hit := 0
			var top := 0.0
			var at := ""
			for v in verts:
				var p: Vector3 = xf * v
				var cell: Array = grid.get(Vector2i(int(floorf(p.x / 8.0)), int(floorf(p.z / 8.0))), [])
				for e in cell:
					var rel: Vector3 = p - e[1]
					if absf(rel.dot(e[3])) < 0.45 and rel.y > 0.40 and rel.y < 1.6:
						var x := rel.dot(e[2])
						var rl := d.rails(e[0])
						if x > rl.x + 0.25 and x < rl.y - 0.25 and d.solid_at(e[0], x) and rel.y - (d.deck_h(e[0], x) - d.base_h(e[0], 0.0)) > 0.4:
							hit += 1
							top = maxf(top, rel.y)
							if at == "":
								at = "s=%.0f x=%.1f y=%.1f" % [e[0], x, rel.y]
							break
			if hit > 0:
				var nm: String = names.get(mesh, "%s/%s" % [mesh.get_class(), n.name])
				if not found.has(nm):
					found[nm] = []
				found[nm].append("%s(%d)" % [at, hit])
				print("CUT %d %s %.2f %.2f %.2f" % [TrackData.layout, nm, xf.origin.x, xf.origin.z, top])
	for k in found:
		print("INTRUDE L%d %s x%d: %s" % [TrackData.layout, k, found[k].size(), ", ".join(found[k].slice(0, 7))])
	print("INTRUDE done L%d" % TrackData.layout)
	get_tree().quit()


## --dump=N: ما المرسوم الآن، مجمعًا حسب المجسم والمسافة.
func _dump_draws(r: Race) -> void:
	var c := r.cam.global_position
	var fr := r.cam.get_frustum()
	var by := {}
	for q in r.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = q
		if not g.is_visible_in_tree():
			continue
		var ab: AABB = g.global_transform * g.get_aabb()
		var out := false
		for p in fr:
			var v := ab.get_support(-(p as Plane).normal)
			if (p as Plane).distance_to(v) > 0.0:
				out = true
				break
		if out:
			continue
		var nm := g.get_class()
		var sz := ab.size.length()
		var surf := 1
		if g is MultiMeshInstance3D:
			var m: Mesh = g.multimesh.mesh
			nm = "MM " + (m.resource_path.get_file() if m.resource_path != "" else m.resource_name) + " n%d" % 0
			surf = m.get_surface_count()
			sz = m.get_aabb().size.length()
		elif g is MeshInstance3D and g.mesh:
			nm = "MI " + (g.mesh.resource_path.get_file() if g.mesh.resource_path != "" else String(g.get_parent().name).rstrip("0123456789") + "/" + String(g.name).rstrip("0123456789"))
			surf = g.mesh.get_surface_count()
		var d := ab.get_center().distance_to(c)
		var k := nm
		if not by.has(k):
			by[k] = [0, 0, 0, sz]
		by[k][0 if d < 40.0 else 1 if d < 80.0 else 2] += surf
	var ks := by.keys()
	ks.sort_custom(func(a, b): return by[a][0] + by[a][1] + by[a][2] > by[b][0] + by[b][1] + by[b][2])
	for k in ks.slice(0, 45):
		print("DUMP %3d  (<40:%d <80:%d >80:%d) size %.1f  %s" % [by[k][0] + by[k][1] + by[k][2], by[k][0], by[k][1], by[k][2], by[k][3], k])


func _mem(tag: String) -> void:
	print("MEMORY %s tex %.0f MB buf %.0f MB static %.0f MB" % [tag, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])


func _calls() -> int:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


## كم أمر رسم تكلّف كل قطعة من الواجهة.
func _hud_cost(r: Race) -> void:
	var base: int = await _calls()
	print("HUDCOST all %d" % base)
	r.hud.root.visible = false
	print("HUDCOST without hud %d" % (await _calls()))
	r.hud.root.visible = true
	for c in r.hud.root.get_children():
		if c is CanvasItem and c.visible:
			c.visible = false
			var n: int = await _calls()
			c.visible = true
			if base - n > 1:
				print("HUDCOST %3d %s %s" % [base - n, c.name, c.get_class()])


func _test_leader(check: Callable) -> void:
	var L := Leader
	check.call(L.good_id("0123456789abcdef") != "" and L.good_id("0123456789abcdeg") == "" and L.good_id("12") == "", "leaderboard: only real ids are kept")
	var was := Loc.lang
	var ok := true
	for l in Loc.LANGS:
		Loc.set_lang(l)
		var seen := {}
		for i in range(20):
			for j in range(20):
				seen[L.name_of({"a": i, "b": j, "n": 7})] = 1
		ok = ok and seen.size() == 400 and Countries.name_of("DZ") != ""
	Loc.set_lang(was)
	check.call(ok and L.NOUNS.size() == 20 and L.ADJ.size() == 20, "leaderboard: 400 different ready-made names in every language")
	check.call(Countries.sorted().all(func(c): return Countries.flag(c) != null) and Countries.flag("DZ").region.position == Vector2(13 * 60, 3 * 40) , "leaderboard: every country has its flag %s" % [Countries.flag("DZ").region])
	var g := GhostRun.new()
	for k in range(1000):
		g.record(k * 0.1001, k * 1.5, Transform3D.IDENTITY, 0, 0.0)
	var rec: Array = L.pack(g, 100.2, 1510.0)
	var up := true
	for k in range(2, rec.size(), 2):
		up = up and rec[k] > rec[k - 2] and rec[k] - rec[k - 2] < 120
	check.call(up and rec[-2] == 10020 and rec[-1] == 15100 and rec.size() > 300 and rec.size() < 500, "leaderboard: the recording is short and complete (%d)" % rec.size())


## لمسة حقيقية عند نقطة من لوحة الواجهة: تكشف أي عنصر يحجب زرًا.
func _tap(m: Menu, p: Vector2) -> void:
	var q := m._root.get_global_transform_with_canvas() * p
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = q
		e.global_position = q
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	await get_tree().process_frame


func _test_lobby(mn: Node, check: Callable) -> void:
	var m: Menu = mn.current
	var keep := [Settings.track, Settings.selected_character, Settings.total_coins, Settings.gems]
	Settings.tutorial_done = true
	var w := m.W
	var h := m.H
	var c := h * 0.5
	var mid := w * 0.5
	var sg := 1.0 if Loc.rtl() else -1.0
	# [اسم، لمسات متتابعة، الشاشة المتوقعة]
	var spots := [
		["account", [Vector2(200, 80)], "AccountScreen"], ["settings", [Vector2(w - 72, 64)], "SettingsPanel"],
		["coins", [Vector2(w - 400, 64)], "StoreScreen"], ["gems", [Vector2(w - 200, 64)], "StoreScreen"],
		["adventure", [Vector2(104, 420)], "AdventureScreen"], ["store", [Vector2(104, h - 100)], "StoreScreen"],
		["characters", [Vector2(262, h - 100)], "CharacterSelect"], ["costumes", [Vector2(420, h - 100)], "CostumeStoreScreen"],
		["ranking", [Vector2(578, h - 100)], "LeaderScreen"], ["tracks", [Vector2(w - 300, h - 310)], "TrackSelect"],
		["missions", [Vector2(104, 260), Vector2(mid + 340 * sg, c + 40)], "BoardScreen"],
		["tournaments", [Vector2(104, 260), Vector2(mid, c + 40)], "BoardScreen"],
		["rewards", [Vector2(104, 260), Vector2(mid - 340 * sg, c + 40)], "RewardsScreen"],
		["friends wifi", [Vector2(w - 300, h - 466), Vector2(mid + 220 * sg, c + 40)], "RoomScreen"],
		["friends internet", [Vector2(w - 300, h - 466), Vector2(mid - 220 * sg, c + 40)], "RoomScreen"],
		["ability upgrade", [Vector2(m.hx, h - 60), Vector2(mid, c + 140)], "UpgradeScreen"],
	]
	for s in spots:
		for p in s[1]:
			await _tap(m, p)
		var got := "none"
		if is_instance_valid(m._settings) and m._settings.get_script():
			got = str(m._settings.get_script().get_global_name())
		var extra := true
		if got == "RoomScreen":
			extra = m._settings.web == (s[0] == "friends internet")
		check.call(got == s[2] and extra, "lobby tap: %s opens %s (%s)" % [s[0], s[2], got])
		for i in range(4):
			if m._settings != null:
				mn.go_back()
				await get_tree().process_frame
		check.call(m._settings == null and mn.current == m, "lobby tap: %s, back returns to the lobby" % s[0])
		m._settings = null
	m._open_friends()
	await get_tree().process_frame
	mn.go_back()
	await get_tree().process_frame
	check.call(not is_instance_valid(m.sheet) and mn.current == m, "back button closes the small window, not the game")
	# الشراء والترقية والأزياء والحلبة تظهر في الواجهة عند العودة
	var f0 := m._focus
	await _tap(m, Vector2(m.hx + 240, h - 380))
	check.call(m._focus == posmod(f0 + 1, Menu.ORDER.size()), "lobby tap: arrow changes the character")
	m._set_focus(0)
	Settings.total_coins = 5000
	var lv0 := Upgrades.level("fox")
	m.open_upgrades()
	await get_tree().process_frame
	m._settings._buy()
	mn.go_back()
	await get_tree().process_frame
	check.call(Upgrades.level("fox") == lv0 + 1 and Settings.total_coins < 5000 and m._coins_l.text == str(Settings.total_coins), "upgrade bought from the lobby, coins shown %s" % m._coins_l.text)
	Rewards.unlock("fox", 2)
	Rewards.wear("fox", 2)
	m._open_costumes()
	await get_tree().process_frame
	mn.go_back()
	await get_tree().process_frame
	var hv: Array = m._dyn.get_children().filter(func(n): return n is HeroView and not n.is_queued_for_deletion())
	check.call(hv.size() == 1 and hv[0].foxy(0).costume == 2, "costume chosen in the shop is worn in the lobby")
	Rewards.wear("fox", 0)
	for tr in TrackSelect.TRACKS:
		Settings.track = tr.id
		m._refresh_track()
		check.call(m._bg.texture.resource_path.contains("lobby/" + tr.id), "lobby background follows the track: " + tr.id)
	var hit := [0]
	for k in m.play_pressed.get_connections():
		m.play_pressed.disconnect(k.callable)
	m.play_pressed.connect(func(): hit[0] += 1)
	await _tap(m, Vector2(w - 300, h - 120))
	check.call(hit[0] == 1, "lobby tap: play starts the race")
	Settings.track = keep[0]
	Settings.selected_character = keep[1]
	Settings.total_coins = keep[2]
	Settings.gems = keep[3]
