class_name Runner
extends RefCounted
## محاكاة العدّاء على مساحة المسار (s, x, y). منطق بحت بلا رسوم، قابل للاختبار آليًا.
## القيم الابتدائية من وثيقة التصميم (تُضبط بالاختبار): مدى الضرب 1.8م، تعثّر 0.6ث، حماية 1.5ث، عودة بعد السقوط 1.5ث.

signal jumped
signal landed(hard: bool)
signal slid
signal stumbled(kind: String)
signal punch_started
signal punch_hit(target: Dictionary)
signal winding(t: float)          # يرفع قبضته بوضوح قبل أن يضرب من الخلف (إنذار للاعب)
signal parry_started              # رفع درعه: ضربة تصل الآن تُصد
signal gate_passed(combo: int, i: int)
signal punch_strike
signal punch_cancelled            # سبقه خصمه باللكمة: لكمته تُلغى
signal punch_missed
signal coin_collected(index: int)
signal boosted
signal fell
signal respawned
signal finished(time: float)
signal lap_started(lap: int)
signal route_picked(choice: int, take: bool)   # اختار اللاعب بسحبة قبل المفترق
signal rerouted(branch: int, dy: float)   # دخل طريقًا بديلًا (رقمه) أو عاد إلى الرئيسي (-1)
signal dashed
signal trick(kind: String)      # start | draft | near | jump: مكافآت السباق

enum State { WAIT, RUN, AIR, SLIDE, STUMBLE, FALLING, FINISHED }

# ---- معاملات التوازن
const BASE_SPEED := 14.6
const MAX_LAT := 8.0
const LAT_ACCEL := 46.0
const GRAVITY := 29.0
const JUMP_V := 10.8
const SNAP := 1.25                # القفزة العادية: الارتفاع نفسه بزمن أقصر، فلا تبدو عائمة مع السرعة الهادئة
const CURVE_DRIFT := 48.0       # م/ث لكل وحدة انحناء (منعطف نصف قطره 28 م يدفع 1.7 م/ث)
const ROUTE_X := 1.8           # أبعد من هذا عن المنتصف عند المفترق = دخول الطريق البديل
const COYOTE := 0.13
const JUMP_BUFFER := 0.20         # ضغطة مبكرة قليلًا تُحسب عند الهبوط
const SLIDE_TIME := 0.80
const STUMBLE_TIME := 0.60
const DOWN_TIME := 1.15          # يسقط ويتدحرج ثم ينهض (لكمة أو أداة على الأرض)
const DOWN_ROLL := 0.45          # منها: يتدحرج بزخمه قبل أن يهمد
const INVULN_TIME := 1.50
const FALL_RESPAWN := 0.55      # زمن السقوط قبل أن تلتقطه فقاعة الإنقاذ
const PUNCH_RANGE := 2.3
const KICK_MORE := 0.5            # الركلة في الهواء أبعد قليلًا من اللكمة
const PUNCH_WIDTH := 1.25
const PUNCH_HIT_AT := 0.20      # لحظة وصول القبضة (ذروة المدّ في مقطع اللكمة ≈ 0.22 ث)
## التصدي: زر اللكم نفسه حين يكون خلفك من يهمّ بضربك
const PARRY_WIN := 0.40          # مدة بقاء الدرع مرفوعًا بعد الضغطة
const PARRY_CD := 3.0
const WIND := [0.46, 0.38, 0.30] # كم يرفع المنافس قبضته قبل لكمته حسب الصعوبة (تضاف إلى PUNCH_HIT_AT)
const PUNCH_REACH_X := 2.0      # أقصى بُعد جانبي للإصابة (م)
const KNOCK_V := 9.5             # ≈ مترين جانبًا
const SHOVE_DECAY := 18.0
const RIVAL_COOLDOWN := 2.5      # انتظار بعد إصابة منافس فعليًا
const HIT_COOLDOWN := 1.8        # من أصابته لكمة لا يستطيع الرد قبلها (التعثر وحده 0.6)
const BLOCK_COOLDOWN := 1.0      # ومن صدّها بدرع أو فقاعة لا يرد في اللحظة نفسها
const WON_TIME := 1.6            # من أصاب منافسًا لا يستهدفه الآليون مباشرة بعدها
const PUNCH_COOLDOWN := 0.55     # دورة التأرجح (الانتظار 2.5ث يخص ضرب المنافسين لاحقًا)
const DASH_TIME := 1.0
const DASH_COOLDOWN := 7.0
const BOOST_TIME := 1.8
## قدرة كل شخصية: زمن المفعول، الانتظار، مضاعف السرعة أثناء المفعول.
## fox اندفاع طويل مع نسخ وهمية | ziko اندفاع خاطف مع مراوغة جانبية أسرع | robo قفزة صاروخية | bombo لكمة خارقة
const ABILITIES := {
	"fox": {"time": 1.0, "cd": 7.0, "mul": 1.38},
	"ziko": {"time": 0.65, "cd": 5.0, "mul": 1.55},
	"robo": {"time": 1.0, "cd": 7.0, "mul": 1.18},
	"bombo": {"time": 0.60, "cd": 7.0, "mul": 1.22},
	"lulu": {"time": 0.70, "cd": 6.5, "mul": 1.22},     # فخ زلق خلفها
	"dino": {"time": 0.60, "cd": 7.5, "mul": 1.14},     # دوسة تبطئ القريبين
	"bibo": {"time": 1.60, "cd": 6.0, "mul": 1.12},     # وثبتان متتاليتان: قصيرة ثم أعلى وأبعد
	"batboot": {"time": 0.90, "cd": 7.0, "mul": 1.30},  # انزلاق صاروخي لا يُدفع أثناءه
	"kung": {"time": 1.80, "cd": 8.0, "mul": 1.04},     # يرد الضربة على صاحبها
	"sosu": {"time": 0.85, "cd": 6.5, "mul": 1.38},     # اندفاع ناري
	"zain": {"time": 0.90, "cd": 8.5, "mul": 1.22},     # يعبر PHASE_TYPES دون تعثر
	"arthur": {"time": 0.60, "cd": 8.5, "mul": 1.05},   # عاصفة تبطئ القريبين
}
## موازنة دقيقة للسرعة، مضبوطة بالمحاكاة (tools/balance.gd) حتى تتساوى متوسطات أزمنة الجميع.
static var trim := {}
const TRIM_L := {8: {"arthur": 0.990, "ziko": 1.006, "lulu": 1.008, "kung": 1.008}}      # تصحيح خاص بحلبة
const TRIM := {"fox": 1.0018, "bombo": 1.0053, "ziko": 0.9967, "robo": 1.0111, "lulu": 1.0045, "dino": 1.0007, "bibo": 0.9944, "batboot": 0.9994, "kung": 1.0050, "sosu": 0.9935, "zain": 1.0053, "arthur": 1.0002}
const SHIELD_CD := 13.0        # تجدد درع آرثر
const FOCUS_T := 9.0           # ثوانٍ حتى يكتمل تركيز كونغ
const ROCKET_V := 15.5
const PHASE_TYPES := ["log", "vine", "crate"]   # ما يعبره زين؛ المطارق والأسطوانات تصيبه
const SLOW_MUL := 0.62
const SLIP_ACCEL := 9.0        # تحكم جانبي ضعيف فوق الفخ (الطبيعي LAT_ACCEL)
const SUPER_RANGE := 4.2
const SUPER_REACH_X := 2.8
const SUPER_SHOVE := 13.0
const STAND_H := 1.55
const SLIDE_H := 0.70
const HALF_D := 0.38
const HALF_X := 0.36
const RAIL := TrackData.HALF_W - 0.45

var track: TrackData
var input := RunnerInput.new()
var ability := "fox"            # انظر ABILITIES
## معاملات الشخصية من إحصاءاتها (فوكسي = 1.0 في الكل)
var k_speed := 1.0
var k_accel := 1.0
var k_control := 1.0
var k_power := 1.0              # قوة الدفع باللكمة وسرعة شحن القدرة
# مكافآت السباق (متساوية للاعب والمنافسين)
const COIN_SPEED := 0.0035     # كل عملة ترفع السرعة القصوى، حتى COIN_CAP عملة
const COIN_CAP := 12
const DRAFT_TIME := 0.9        # ثوانٍ خلف خصم حتى تكتمل دفعة السحب الهوائي
var draft := 0.0               # 0..1
var t_draft_cd := 0.0
var t_near_cd := 0.0
var _pit_jump := false
var _jump_rw_t := -99.0         # آخر مكافأة قفز: لا تتكرر إلا كل 9 ثوانٍ
# ---- التزلج (قمة الثلج)
const GATE_W := 1.75
const RIDE_LAT := 9.4            # أسرع جانبيًا لكن بزخم: يبدأ وينتهي ببطء
const RIDE_ACCEL := 27.0
const TRICK_TIME := 0.52         # مدة الشقلبة الهوائية
var riding := false
var t_trick := -1.0              # ≥0 شقلبة جارية
var trick_n := 0                 # كم شقلبة اكتملت في هذه القفزة
var flying := false              # فوق هاوية بعد منصة إطلاق: لا تصيبه ضربة (كانت توقفه في الجو فيسقط ظلمًا)
var _air_big := false            # طيران من منحدر أو منصة (المكافأة كاملة)
var gate_combo := 0
var _gate_i := 0
const CART_HOP := 0.26           # زمن الانتقال بين سكتين
var carting := false             # داخل عربة المنجم
var cart_lane := 1               # 0 يسار، 1 وسط، 2 يمين
var t_hop := 0.0
var _lane_arm := true
var _hop_x := 0.0
const DOOR_GAP := 2.05           # نصف فتحة الباب الحجري
const TRAM_HALF := 3.36
const CAR_HALF := Vector2(1.10, 1.36)      # نصف عرض السيارة الطائرة وطولها
const BODY_H := 1.72             # أعلى الرأس: للعوائق المعلقة والمتدحرجة التي تلامسه من أعلى أو من الجانب
const BODY_X := 0.40
const WALL_X := 0.70              # بُعد الجسم عن جدار الممشى الجانبي
var mounted := false             # على ظهر النعامة
var flutters := 0                # رفرفة ثانية في الهواء
var hopping := false             # يقفز بين قبعات الفطر
var hop_i := 0
var hop_row := -1                # الصف الذي انطلق منه (-1 = حافة الوادي)
var _hop_a := 0.0
var _hop_b := 0.0
var _hop_ax := 0.0
var _hop_dy := 0.0
var hop_big := false             # قفزة مثالية (ضغطة لحظة الهبوط)
var _hop_tap := 0                # 0 لم يضغط، 1 مبكر، 2 في وقته
var swing := -1                  # رقم الكرمة
var swing_x := 0.0
var _sw_dy := 0.0
var _sw_tap := 0
var boating := false             # في قارب الورقة
var in_flow := false
var _whirl_cd := 0.0
var glow := 0.0                  # أثر درب اليراعات 0..1
# ---- يتبع الإصبع: الهدف الجانبي يتحرك بقدر السحبة ويبقى حيث تُرك، والمتسابق يركض إليه بتسارع طبيعي. المنعطفات تلقائية.
# lane (0..2) يُستنتج من الهدف: للمفترق والسكك والقبعات فقط
const LANE_W := [-4.0, 0.0, 4.0]
const LANE_BR := [-2.6, 0.0, 2.6]
# (بالزمن الحقيقي لا بزمن السباق: استجابته للإصبع واحدة مهما كان إيقاع السباق)
const SIDE_K := 11.0             # يلحق الإصبع خلال عُشر ثانية تقريبًا، ويهدأ كلما اقترب
const SIDE_A := 34.0             # نعومة بداية الحركة ونهايتها
const SIDE_MAX := 9.0            # م/ث: السحبة الطويلة ركضة مائلة لا قفزة
var lanes := false
var _lane := 1
var lane: int:
	get:
		return _lane
	set(v):
		_lane = v
		_side = float(v - 1)
var _side := 0.0                 # الهدف الجانبي بوحدة «مسار»
var _cart_drag := 0.0
var _ln_v := 0.0
var rate := 1.0                  # سرعة مرور زمن السباق الآن (Pace)
var glide_k := 1.0               # من إعداد الحساسية: أبطأ أو أسرع
var winging := false             # يطير بالأجنحة
var wing_lv := 1                 # 0 منخفض، 1 وسط، 2 عالٍ
var ring_combo := 0
var _ring_i := 0
const GRIND_X := 1.0
var grind := -1                  # رقم السكة التي ينزلق فوقها
var trick_k := 0                 # 0 شقلبة، 1 دوران 360، 2 برغي
var t_surf := 0.0                # يحمله الانهيار الثلجي
var surfed := false
var t_shield := 0.0             # درع آرثر: جاهز عند 0
var focus := 0.0                # تركيز كونغ 0..1
var item := ""                  # الأداة في اليد (ItemLogic)
var next_item := ""
var t_roll := 0.0
var t_bubble := 0.0             # فقاعة واقية
var t_chili := 0.0
var t_item_safe := 0.0
var super_punch := false        # اللكمة الجارية خارقة (بومبو)

var state: int = State.WAIT
var s := TrackData.START_S
var lap := 0                   # كم مرة أكمل الحلبة
var x := 0.0
var y := 0.0
var vy := 0.0
var _ground_dy := 0.0          # تغيّر ارتفاع السطح في آخر خطوة أرضية (لإقلاع المنحدرات)
var lat_v := 0.0
var pick := 0                  # قرار المفترق القادم: 1 ادخل، -1 ابقَ، 0 لم يقرر
var pick_i := -1
var t_glide := 0.0             # تحول تلقائي سلس إلى glide_x
var glide_x := 0.0
var shove_v := 0.0             # دفع جانبي يتلاشى (من لكمة خصم)
var speed := 0.0
var time := 0.0
var finish_time := 0.0
var speed_scale := 1.0     # للمتسابقين الآليين (مستوى المهارة والتعويض)
var rival_hits := 0
var times_hit := 0
var rival_hit_now := false
var coins_got := 0
var stumbles := 0
var falls := 0
var crates_broken := 0

var t_slide := 0.0
var t_stumble := 0.0
var down := false                # ساقط على الأرض (جزء من STUMBLE)
var kicking := false             # لكم وهو في الهواء: ركلة
var t_invuln := 0.0
var t_halt := 0.0               # اصطدم بشيء صلب: يتوقف لحظة عنده ثم يتخطاه، ولا يخترقه
var _held := 0.0
var rail_k := 1.0               # عربة خلف عربة على السكة نفسها
var t_fall := 0.0
var t_punch := -1.0
var t_punch_cd := 0.0
var t_wind := 0.0                # يرفع قبضته الآن (لنسخة متسابق بعيد: كم بقي حتى تصل ضربته)
var t_parry := 0.0               # درعه مرفوع
var t_parry_cd := 0.0
var parry_win := PARRY_WIN       # أطول في غرفة الأصدقاء
var threat := 0                  # 2 = من خلفه رفع قبضته، 1 = صديق خلفه في مدى الضرب
var human := false               # يقوده لاعب
var t_won := 0.0
var t_dash := 0.0
var t_dash_cd := 0.0
var t_boost := 0.0
var t_slow := 0.0               # إبطاء من دوسة دينو أو عاصفة آرثر
var t_slip := 0.0               # انزلاق فوق فخ لولو
var hops := 0                   # وثبات بيبو المتبقية: تنطلق الثانية وحدها عند ملامسة الأرض أو فوق حفرة
var t_coyote := 0.0
var t_jump_buf := 0.0
var _punch_resolved := true
var _queued_slide := false
var _grounded := true
var coin_alive: PackedByteArray = PackedByteArray()
var _respawn_s := 0.0


func _init(p_track: TrackData) -> void:
	track = p_track
	coin_alive.resize(track.coins.size())
	coin_alive.fill(1)


const LEGEND_POWER := 1.10


func set_character(id: String) -> void:
	ability = id if ABILITIES.has(id) else "fox"
	var st := Characters.stats(ability)      # [السرعة، التسارع، التحكم، الطاقة] من 6
	k_speed = (1.0 + (float(st[0]) - 5.0) * 0.010) * float(trim.get(ability, TRIM.get(ability, 1.0))) * float(TRIM_L.get(TrackData.layout, {}).get(ability, 1.0))
	k_accel = 1.0 + (float(st[1]) - 5.0) * 0.18
	k_control = 1.0 + (float(st[2]) - 5.0) * 0.10
	k_power = (1.0 + (float(st[3]) - 5.0) * 0.10) * (LEGEND_POWER if Legends.is_legend(ability) else 1.0)


func start_race() -> void:
	state = State.RUN
	speed = BASE_SPEED * 0.55


func height() -> float:
	return 1.0 if winging else SLIDE_H if state == State.SLIDE else STAND_H


func is_grounded() -> bool:
	return _grounded


func is_invulnerable() -> bool:
	return t_invuln > 0.0


func dash_ready() -> bool:
	return t_dash_cd <= 0.0 and state != State.FINISHED and state != State.FALLING


func punch_ready() -> bool:
	return t_punch_cd <= 0.0


# ------------------------------------------------------------------ الخطوة
func step(dt: float) -> void:
	if out:
		input.clear_events()
		return
	if state == State.WAIT:
		input.clear_events()
		return
	if state == State.FINISHED:
		speed = move_toward(speed, 0.0, 9.0 * dt)
		s += speed * dt
		_physics_vertical(dt)
		input.clear_events()
		return
	time += dt
	track.now = time
	_tick_timers(dt)

	if state == State.FALLING and rescue:
		_rescue_step(dt)
		input.clear_events()
		return
	if state == State.FALLING:
		vy -= GRAVITY * dt
		y += vy * dt
		s += speed * 0.25 * dt
		speed = move_toward(speed, 0.0, 6.0 * dt)
		if t_fall <= 0.0 or y < track.deck_h(s, x) - 2.3:      # تلتقطه الفقاعة قبل أن يغيب عن الشاشة
			_begin_rescue()
		input.clear_events()
		return

	if carting and (input.jump or input.slide or input.route != 0 or input.swipe != 0):
		_saves = 0
	if carting and lanes and input.route != 0:
		cart_shift(input.route)
	elif carting and lanes and (input.hold != 0.0 or _cart_hold != 0):
		_cart_held(dt)
	elif carting and lanes and input.drag != 0.0:
		_cart_drag = clampf(_cart_drag + input.drag, -0.8, 0.8)
		if absf(_cart_drag) > 0.42 and t_hop <= 0.06 and state != State.STUMBLE:
			cart_shift(int(signf(_cart_drag)))
			_cart_drag = 0.0
		_idle_t = 0.0
		_saves = 0
	elif carting and input.swipe != 0 and (lanes or track.choice_at(s) < 0):
		cart_shift(input.swipe)
	elif carting and lanes:
		_cart_assist(dt)
	elif lanes:
		if input.route != 0:
			lane_to(2 if input.route > 0 else 0)
		elif input.swipe != 0:
			lane_to(lane + clampi(input.swipe, -2, 2))
			_idle_t = 0.0
		if input.jump or input.slide or input.punch or input.swipe != 0:
			_saves = 0
		if assist > 0:
			_assist(dt)
		if input.drag != 0.0:
			_drag(input.drag)
		if input.hold != 0.0:
			_idle_t = 0.0
			_saves = 0
			_as_x = NAN
			if hopping:      # فوق قبعات الفطر: الضغط يختار القبعة، والقفزة تحمله إليها
				_drag(input.hold * HOLD_V1 * 0.8 * dt / rate / lane_x(2))
	elif input.swipe != 0:
		choose_route(track.choice_at(s), input.swipe)
	_handle_actions()
	if TrackData.is_volcano():
		_volcano_step(dt)
	elif TrackData.is_city():
		_wing_step(dt)
	elif TrackData.is_desert():
		_mount_step()
	elif TrackData.is_forest():
		_forest_step(dt)
	if grind >= 0:
		_grind_step(dt)
	elif carting:
		_cart_steer(dt)
	elif swing >= 0:
		x = move_toward(x, swing_x, 9.0 * dt)
		_aim(x)
		lat_v = 0.0
		shove_v = 0.0
	elif lanes:
		_route_guide(dt)
		_lane_steer(dt)
	else:
		_steer(dt)
	_speed_update(dt)
	var s_was := s
	s += speed * dt * line_gain() * (0.08 if t_halt > 0.0 else 1.0) * rail_k
	if TrackData.is_snow():
		_ride_step(dt, s_was)
	_check_launch(s_was)
	_check_route(s_was)
	_cross_roads()
	if winging:
		_check_rings(s_was)
	elif TrackData.is_forest() and _air_path(dt, s_was):
		pass
	elif grind < 0:
		_physics_vertical(dt)
	_punch_update(dt)
	_check_pads()
	_check_coins()
	_check_near(dt)
	if state != State.FALLING and state != State.FINISHED:
		_check_obstacles()
	if s >= TrackData.FINISH_S and s < TrackData.BR and state != State.FINISHED and lap < TrackData.LAPS - 1:
		_next_lap()
	elif s >= TrackData.FINISH_S and s < TrackData.BR and state != State.FINISHED:
		state = State.FINISHED
		finish_time = time
		y = maxf(y, track.deck_h(s, x))
		finished.emit(finish_time)
	input.clear_events()


func _tick_timers(dt: float) -> void:
	t_invuln = maxf(t_invuln - dt, 0.0)
	if t_halt > 0.0:
		t_halt = maxf(t_halt - dt, 0.0)
		_held += dt
	else:
		_held = maxf(_held - dt * 0.5, 0.0)
	t_punch_cd = maxf(t_punch_cd - dt, 0.0)
	t_won = maxf(t_won - dt, 0.0)
	t_dash_cd = maxf(t_dash_cd - dt, 0.0)
	t_dash = maxf(t_dash - dt, 0.0)
	t_boost = maxf(t_boost - dt, 0.0)
	t_slow = maxf(t_slow - dt, 0.0)
	t_slip = maxf(t_slip - dt, 0.0)
	t_draft_cd = maxf(t_draft_cd - dt, 0.0)
	t_near_cd = maxf(t_near_cd - dt, 0.0)
	t_shield = maxf(t_shield - dt, 0.0)
	if ability == "kung" and state != State.STUMBLE and state != State.FALLING:
		var was := focus
		focus = minf(focus + dt / FOCUS_T, 1.0)
		if was < 1.0 and focus >= 1.0:
			trick.emit("trait")
	if t_dash <= 0.0:
		hops = 0
	t_parry = maxf(t_parry - dt, 0.0)
	t_parry_cd = maxf(t_parry_cd - dt, 0.0)
	if t_wind > 0.0:
		t_wind -= dt
		if t_wind <= 0.0:
			t_wind = 0.0
			if state != State.STUMBLE and state != State.FALLING:
				_punch_now()
	t_coyote = maxf(t_coyote - dt, 0.0)
	t_jump_buf = maxf(t_jump_buf - dt, 0.0)
	t_fall = maxf(t_fall - dt, 0.0)
	if state == State.SLIDE:
		t_slide -= dt
		if t_slide <= 0.0:
			state = State.RUN if _grounded else State.AIR
	if state == State.STUMBLE:
		t_stumble -= dt
		if t_stumble <= 0.0:
			down = false
			state = State.RUN if _grounded else State.AIR
			_rise()


func _handle_actions() -> void:
	if hopping or swing >= 0:      # ضغطة القفز = توقيت
		if input.jump:
			if hopping and _hop_tap == 0:
				_hop_tap = 2 if hop_u() > 0.74 else 1
			elif swing >= 0 and _sw_tap == 0:
				_sw_tap = 2 if swing_u() > 0.70 else 1
				trick.emit("swing_ok" if _sw_tap == 2 else "swing_early")
		input.jump = false
		input.slide = false
		t_jump_buf = 0.0
	if winging:      # أعلى/أسفل = تغيير الارتفاع
		if input.jump or input.slide:
			var to := clampi(wing_lv + (1 if input.jump else -1), 0, 2)
			if to != wing_lv:
				wing_lv = to
				trick.emit("wing_up" if input.jump else "wing_down")
		input.jump = false
		input.slide = false
	if input.jump:
		t_jump_buf = JUMP_BUFFER
	if t_jump_buf > 0.0 and (_grounded or t_coyote > 0.0) and state != State.STUMBLE:
		_leap(1.17 if mounted else 1.0)
		flutters = 1 if mounted else 0
		y = maxf(y, track.deck_h(s, x) + 0.001)
		_grounded = false
		t_coyote = 0.0
		t_jump_buf = 0.0
		state = State.AIR
		jumped.emit()
	elif input.jump and mounted and flutters > 0 and not _grounded and state == State.AIR:
		flutters = 0
		_leap(9.0 / JUMP_V)
		_queued_slide = false
		trick.emit("flutter")
	elif input.jump and riding and not _grounded and state == State.AIR and t_trick < 0.0 and trick_n < 2:
		t_trick = 0.0          # سحبة ثانية لأعلى في الهواء: شقلبة، ومع التوجيه يمينًا أو يسارًا دوران، والثانية برغي
		trick_k = 2 if trick_n > 0 else (1 if absf(input.steer) > 0.4 else 0)
		trick.emit("spin")
	if input.slide:
		if _grounded and state != State.STUMBLE:
			state = State.SLIDE
			t_slide = SLIDE_TIME
			slid.emit()
		elif not _grounded:
			vy = minf(vy, -17.0)
			_queued_slide = true
	if input.punch and threat > 0 and t_parry_cd <= 0.0 and state != State.STUMBLE and state != State.FALLING:
		t_parry = parry_win
		t_parry_cd = PARRY_CD
		parry_started.emit()
	elif input.punch and t_punch_cd <= 0.0 and state != State.STUMBLE:
		_punch_now()
	if hops > 0 and t_dash > 0.0 and state != State.STUMBLE and state != State.FALLING:
		if _grounded and not (hopping or winging or boating or carting or swing >= 0) or not _grounded and state == State.AIR and vy < -3.0 and not track.solid_at(s + speed * 0.05, x):
			_hop2()
	if input.special and dash_ready():
		_use_ability()


## قفزة عادية، لا طيران ولا مركب: لكمته فيها ركلة.
func can_kick() -> bool:
	return not _grounded and state == State.AIR and not (hopping or winging or boating or riding or carting or mounted or swing >= 0 or grind >= 0) and rel_y() > 0.25


func _punch_now() -> void:
	kicking = can_kick()
	t_punch = 0.0
	t_punch_cd = PUNCH_COOLDOWN
	_punch_resolved = false
	punch_started.emit()


## لكمة منافس من خلف لاعب: يرفع قبضته أولًا كي يراها اللاعب ويقدر على صدها أو تفاديها.
func wind_up(t: float) -> void:
	if t_punch_cd > 0.0 or t_wind > 0.0:
		return
	t_wind = t
	t_punch_cd = t + PUNCH_COOLDOWN
	winding.emit(t)


## صد ضربة: دفعة سرعة صغيرة وحماية قصيرة.
func parry_ok() -> void:
	t_parry = 0.0
	t_boost = maxf(t_boost, 0.7)
	t_invuln = maxf(t_invuln, 0.5)
	trick.emit("parry")


func ability_def() -> Dictionary:
	return ABILITIES.get(ability, ABILITIES["fox"])


var up := 1.0                    # ترقية القدرة (Upgrades): شحن أسرع، للاعب وحده


## ثوانٍ حتى تعود القدرة.
func ability_cd() -> float:
	return float(ability_def().cd) / k_power / up


func _use_ability() -> void:
	# القفزة تحتاج أرضًا، واللكمة لا تبدأ أثناء التعثر: لا نستهلك الانتظار هباءً
	if ability == "robo" and not (_grounded or t_coyote > 0.0):
		return
	if (ability == "dino" or ability == "batboot") and not _grounded:
		return
	if ability in ["robo", "bombo", "bibo", "batboot", "dino"] and state == State.STUMBLE:
		return
	var d := ability_def()
	t_dash = float(d.time)
	t_dash_cd = ability_cd()
	if ability == "robo":
		vy = ROCKET_V
		_snap = false
		y = maxf(y, track.deck_h(s, x) + 0.001)
		_grounded = false
		t_coyote = 0.0
		t_jump_buf = 0.0
		_queued_slide = false
		state = State.AIR
		jumped.emit()
	elif ability == "bombo":
		super_punch = true
		kicking = false
		t_punch = 0.0
		t_punch_cd = PUNCH_COOLDOWN
		_punch_resolved = false
		punch_started.emit()
	elif ability == "bibo":
		# على الأرض: وثبة قصيرة ثم الثانية وحدها. في الهواء: الثانية فورًا
		if _grounded or t_coyote > 0.0:
			hops = 1
			_leap(0.80)
			y = maxf(y, track.deck_h(s, x) + 0.001)
			_grounded = false
			t_coyote = 0.0
			t_jump_buf = 0.0
			state = State.AIR
			jumped.emit()
		else:
			_hop2()
	elif ability == "batboot":
		state = State.SLIDE
		t_slide = t_dash
		slid.emit()
	dashed.emit()


var _snap := false


func _leap(k := 1.0) -> void:
	_snap = not riding and grind < 0      # على اللوح والسكة: طيران كامل يتسع للشقلبات
	vy = JUMP_V * k * (sqrt(SNAP) if _snap else 1.0)


## وثبة بيبو الثانية: أعلى وأبعد، ومعها دفعة سرعة.
func _hop2() -> void:
	hops = 0
	_leap(1.12)
	y = maxf(y, track.deck_h(s, x) + 0.001) if track.solid_at(s, x) else y
	_grounded = false
	t_coyote = 0.0
	t_boost = maxf(t_boost, 0.75)
	trick.emit("hop2")
	t_jump_buf = 0.0
	_queued_slide = false
	state = State.AIR
	jumped.emit()


func guarding() -> bool:
	return ability == "kung" and t_dash > 0.0


func shove_proof() -> bool:
	return ability == "batboot" and t_dash > 0.0 or time < peace


var peace := 0.0      # لا يُضرب اللاعب في أول ثوانٍ من السباق (أطول في السباق التدريبي)


func phasing() -> bool:
	return ability == "zain" and t_dash > 0.0


func punch_range() -> float:
	return SUPER_RANGE if super_punch else PUNCH_RANGE + (KICK_MORE if kicking and t_punch >= 0.0 else 0.0)


func punch_reach_x() -> float:
	return SUPER_REACH_X if super_punch else PUNCH_REACH_X


func _steer(dt: float) -> void:
	var lim := (RIDE_LAT if riding or boating else MAX_LAT) * k_control * (0.5 if state == State.STUMBLE else (1.45 if ability == "ziko" and t_dash > 0.0 else 1.0))
	var target := clampf(input.steer, -1.0, 1.0) * lim
	t_glide = maxf(t_glide - dt, 0.0)
	var aim := _route_aim()
	if not is_nan(aim) and state != State.STUMBLE:      # التحول إلى الطريق المختار يكمل وحده
		target = clampf((aim - x) * 2.2, -1.0, 1.0) * lim * (1.2 + 0.12 * maxf(absf(aim - x) - 4.0, 0.0))
		if absf(aim - x) < 0.5:
			t_glide = 0.0
	lat_v = move_toward(lat_v, target, (SLIP_ACCEL if t_slip > 0.0 else (RIDE_ACCEL if riding or boating else LAT_ACCEL) * k_control) * dt)
	shove_v = move_toward(shove_v, 0.0, SHOVE_DECAY * dt)
	var rl := lims()
	# المنعطف يدفعك إلى الخارج: عليك أن تتمسك بالداخل
	var drift := 0.0
	if TrackData.is_kit() and state != State.STUMBLE:
		drift = clampf(-track.curve_at(s) * CURVE_DRIFT, -1.7, 1.7) * (speed / BASE_SPEED)
		if TrackData.is_city():
			drift = drift * (1.0 - 0.7 * track.wing_k(s)) - x * 0.42 * track.curl(s) * CityTrack.TUBE_R      # الجاذبية تعيدك إلى قاع الأنبوب
	var nx := clampf(x + (lat_v + shove_v + drift) * dt, rl.x, rl.y)
	var up := track.deck_h(s, nx) - y if track.has_heights and track.solid_at(s, nx) else 0.0
	if up > 0.7 and up < 3.2 and t_glide > 0.0 and absf(glide_x) > 3.0 and s < TrackData.BR:
		y += up      # قفزة صغيرة إلى الممشى العلوي في أوله
		vy = maxf(vy, 3.0)
	elif up > 0.7:
		# جدار: العمود المجاور أعلى من قدميك (لا تسلق جانبي)
		nx = x
		lat_v = 0.0
		shove_v = 0.0
	x = _wall_stop(nx)
	if (x >= rl.y - 0.001 and lat_v > 0.0) or (x <= rl.x + 0.001 and lat_v < 0.0):
		lat_v = 0.0


## حدود الحركة؛ أثناء التحول بين طريقين متلاصقين تتسع لموضع المتسابق الحالي.
func lims() -> Vector2:
	var rl := track.rails(s)
	return Vector2(minf(rl.x, x), maxf(rl.y, x)) if t_glide > 0.0 or x < rl.x - 0.3 or x > rl.y + 0.3 else rl


func _glide(to: float) -> void:
	if lanes:
		return
	glide_x = to
	t_glide = 1.6


## موضع المسار i على الطريق الحالي (في الأنبوب والجو أوسع، وعلى الطرق البديلة أضيق).
func lane_x(i: int) -> float:
	if s >= TrackData.BR:
		return LANE_BR[i]
	var v: float = LANE_W[i]
	if TrackData.is_city():
		v *= lerpf(1.0, 1.55, clampf(track.curl(s) * CityTrack.TUBE_R, 0.0, 1.0)) * lerpf(1.0, 1.08, track.wing_k(s))
	return v


func near_lane(px: float) -> int:
	var b := 1
	for i in range(3):
		if absf(lane_x(i) - px) < absf(lane_x(b) - px):
			b = i
	return b


func lane_to(i: int) -> void:
	i = clampi(i, 0, 2)
	if i == lane and absf(_side - float(i - 1)) < 0.05 or state == State.FALLING or swing >= 0:
		return
	var was := lane
	lane = i
	_lane_moved(was)


func _lane_moved(was: int) -> void:
	var c := track.choice_at(s)
	if lane != was and c >= 0 and s < float(track.choices[c].s0):
		route_picked.emit(c, lane_takes(track.choices[c]))


## هل يقود المسار الحالي إلى هذا الطريق؟
func lane_takes(c: Dictionary) -> bool:
	if _lock_s == float(c.s0) and _lock_sg == float(c.sg):
		return true
	return lane == (2 if float(c.sg) > 0.0 else 0)


# ---- الطريق المختار يبقى مختارًا: من وصل إلى جهته لا يخسره بانزياح صغير أو لكمة، بل بعبوره إلى الجهة الأخرى
var _lock_s := -1.0
var _lock_sg := 0.0
var lock_k := -1                 # رقم الطريق البديل المختار (للكاميرا)، -1 لا شيء
var _settle := 0.0
var _forced_t := 0.0
const GUIDE_LEAD := 24.0         # متر قبل المفترق: يقوده بنعومة إلى مدخله


func _route_guide(dt: float) -> void:
	join_off *= exp(-7.0 / rate * dt)
	if not lanes or carting or hopping or winging or swing >= 0 or grind >= 0 or state == State.FALLING:
		_lock_s = -1.0
		lock_k = -1
		return
	var against := 0.0
	if _settle > 0.0:      # بعد الدخول: ينساب نحو وسط طريقه الجديد ما لم توجّهه
		_settle -= dt / rate
		if absf(input.hold) < 0.05 and _hv_dir == 0 and input.drag == 0.0 and absf(side_goal()) > 1.5:
			_aim(move_toward(side_goal(), signf(side_goal()) * 1.5, 3.4 / rate * dt))
	var i := track.choice_at(s) if s < TrackData.BR and not TrackData.has_warps() else -1
	if i < 0 or s >= float(track.choices[i].s0):
		_lock_s = -1.0
		lock_k = -1
		return
	var c: Dictionary = track.choices[i]
	var sg := float(c.sg)
	if _lock_s != float(c.s0):
		if x * sg > 2.0 and input.hold * sg > -0.05:
			_lock_s = float(c.s0)
			_lock_sg = sg
			lock_k = int(c.k)
		return
	against = -input.hold * sg
	# حفرة على جهة الطريق قبل المفترق تضطره إلى الوسط: لا يُسحب إليها ولا يخسر اختياره بسببها
	var forced := false
	var q := s
	while q < float(c.s0) + 1.0 and not forced:
		forced = not track.solid_at(q, sg * 3.4)
		q += 1.0
	if forced:
		_forced_t = 0.7
	else:
		_forced_t = maxf(_forced_t - dt / rate, 0.0)
	if x * sg < (-1.6 if _forced_t > 0.0 else 0.2) or against > 0.3 and x * sg < 1.4 and _forced_t <= 0.0:
		_lock_s = -1.0
		lock_k = -1
		return
	var left := float(c.s0) - s
	if left < GUIDE_LEAD and not forced and against < 0.05 and _hv_dir == 0 and x * sg < 3.4:
		_idle_t = 0.0
		_aim(move_toward(side_goal(), sg * 3.4, 5.5 / rate * dt))


## الهدف الجانبي بالمتر على الطريق الحالي.
func side_goal() -> float:
	return _side * lane_x(2)


## اجعل الهدف عند m (متر) دون شدّ إلى منتصف مسار.
func _aim(m: float) -> void:
	_side = m / lane_x(2)
	_lane = near_lane(m)


## الإصبع تحرك: الهدف يتحرك معه، ولا يتجاوز حافة الطريق كي يستجيب فورًا عند الرجوع.
func _drag(d: float) -> void:
	if state == State.FALLING or swing >= 0 or grind >= 0:
		return
	_idle_t = 0.0
	_saves = 0
	_as_x = NAN
	var was := lane
	var rl := track.rails(s)
	_aim(clampf(side_goal() + d * lane_x(2), rl.x, rl.y))
	_lane_moved(was)


# ---- مساعد القيادة: حين يرتاح الإصبع يميل بلطف بعيدًا عما سيصدمه، وفي المستوى السهل يقفز وينزلق وحده إن تأخر اللاعب
var assist := 0                  # 0 بلا، 1 تفادٍ، 2 تفادٍ + قفز وانزلاق في آخر لحظة
var _idle_t := 0.0
var _saves := 0
var _as_x := NAN
const ASSIST_V := 4.2            # م/ث حقيقية
const SAVES_MAX := 2             # بعد إنقاذين بلا لمسة واحدة يتوقف: اللعبة لا تلعب وحدها
const LATE_K := 0.75             # من أنقذه المساعد يتباطأ: اللعب بنفسك أسرع دائمًا


## كم مترًا يبقى حتى يصدمه شيء لو بقي على العمود x (INF = لا شيء). ما يُقفز فوقه أو يُنزلق تحته بعرض الطريق لا يُحسب.
func danger_at(px: float, look: float) -> float:
	var best := INF
	var v := maxf(speed, 6.0)
	for o in track.obs_ahead(s):
		if not o.alive:
			continue
		var d: float = float(o.s0) - s
		var at := 99.0           # بُعد مركزه الجانبي عند وصولي
		var hw := 0.0
		match o.type:
			"crate", "drone":
				at = float(o.x) - px
				hw = (float(o.x1) - float(o.x0)) * 0.5
			"roller":
				at = roller_x(o, time + maxf(d, 0.0) / v) - px
				hw = 1.0
			"hammer":
				var h := hammer_head(o, time + maxf(float(o.s) - s, 0.0) / v)
				if h.z > 2.7:
					continue
				at = h.y - px
				hw = 1.0
			"ball":
				if s >= TrackData.BR or s < float(o.a) - 20.0 or s > float(o.b):
					continue
				d = TrackData.ball_s(o, time) - s
				d *= v / maxf(v - float(o.v), 3.0)
				at = float(o.x) - px
				hw = 1.4
			"meteor":
				var md := VolcTrack.meteor_dt(o, time + maxf(float(o.s) - s, 0.0) / v)
				if md > 0.4 and md < float(o.period) - 0.7:
					continue
				at = float(o.x) - px
				hw = 1.6
			"log", "vine", "spikes":
				if float(o.x0) <= -4.2 and float(o.x1) >= 4.2:
					continue
				at = (float(o.x0) + float(o.x1)) * 0.5 - px
				hw = (float(o.x1) - float(o.x0)) * 0.5
			"door":
				at = 0.0 if absf(DesertTrack.door_x(o, time + maxf(d, 0.0) / v) - px) > DOOR_GAP - 0.5 else 99.0
			"tram":
				at = CityTrack.tram_x(o, time + maxf(d, 0.0) / v) - px
				hw = TRAM_HALF
			_:
				continue
		if d > -1.0 and d < look and d < best and absf(at) < hw + BODY_X + 0.18:
			best = maxf(d, 0.0)
	var hole := track.clear_ahead(s, px, look)
	return minf(best, hole) if hole < look else best


func _assist(dt: float) -> void:
	_idle_t += dt
	if assist <= 0 or carting or hopping or swing >= 0 or grind >= 0 or state in [State.FALLING, State.STUMBLE, State.WAIT, State.FINISHED]:
		return
	if assist >= 2:
		_last_moment()
	if _idle_t < 0.22 or flying:      # الإصبع يقود
		_as_x = NAN
		return
	var g := side_goal()
	var look := maxf(speed, 8.0) * 1.15
	if is_nan(_as_x):
		var now_d := danger_at(g, look)
		if now_d == INF or now_d < 1.0:
			return
		var c := track.choice_at(s)
		var rl := track.rails(s)
		var best := NAN
		var cost := 1e9
		for q in range(1, 19):
			for sg in [-1.0, 1.0]:
				var px: float = g + sg * 0.45 * q
				if px < rl.x + 0.2 or px > rl.y - 0.2:
					continue
				if c >= 0 and near_lane(px) != lane:      # لا يغيّر الطريق الذي اختاره اللاعب
					continue
				if danger_at(px, look + 3.0) == INF and 0.45 * q < cost:
					cost = 0.45 * q
					best = px
			if not is_nan(best):
				break
		if is_nan(best) or cost > maxf(now_d, 1.0) / maxf(speed, 1.0) * ASSIST_V / rate * 1.35 + 0.6:
			return
		if assist == 1 and cost > 1.1:      # خارج المستوى السهل: تصحيح صغير فقط، فلا يتحرك المتسابق من تلقاء نفسه مسافة تُلحظ
			return
		_as_x = best
	var was := lane
	_aim(move_toward(g, _as_x, ASSIST_V / rate * dt))
	_lane_moved(was)
	if absf(side_goal() - _as_x) < 0.02:
		_as_x = NAN


## في العربة: إن كانت السكة أمامك مقطوعة ولم تلمس الشاشة، ينتقل بك إلى السكة السليمة المجاورة قبل أن تصل.
func _cart_assist(dt: float) -> void:
	_idle_t += dt
	if assist <= 0 or _idle_t < 0.22 or t_hop > 0.0 or not _grounded or state == State.STUMBLE or _saves >= SAVES_MAX + 1:
		return
	var here := danger_at(lane_pos(cart_lane), 22.0)
	if here > speed * 0.62:
		return
	var best := cart_lane
	var far := here + 3.0
	for q in [cart_lane - 1, cart_lane + 1]:
		if q >= 0 and q <= 2:
			var d := danger_at(lane_pos(q), 22.0)
			if d > far:
				far = d
				best = q
	if best != cart_lane:
		_saves += 1
		cart_shift(best - cart_lane)


## المستوى السهل: يقفز فوق الحفرة أو الجذع، وينزلق تحت الحاجز، إن لم يفعلها اللاعب حتى آخر لحظة.
func _last_moment() -> void:
	if not _grounded or state == State.SLIDE or _saves >= SAVES_MAX:
		return
	var lead := speed * 0.12 + 0.45
	var pit := track.pit_at(s + lead, x)
	if not pit.is_empty() and not pit.get("hop", false):
		input.jump = true
		_saves += 1
		speed *= LATE_K
		return
	for o in track.obs_ahead(s):
		if not o.alive or not o.type in ["log", "vine", "crate", "spikes"]:
			continue
		var d := float(o.s0) - s
		if d < -0.1 or d > lead + 0.5 or x < float(o.x0) - HALF_X or x > float(o.x1) + HALF_X:
			continue
		if o.type == "vine":
			input.slide = true
		elif o.type != "crate" or int(o.levels) == 1:
			input.jump = true
		else:
			return
		_saves += 1
		speed *= LATE_K
		return


## ما الذي ينتظره على خطه خلال t ثانية (زمن السباق): 1 قفز، -1 انزلاق، 0 لا شيء. لسهم الإرشاد.
func next_move(t: float) -> int:
	if state != State.RUN or not _grounded or carting or hopping or winging or swing >= 0 or grind >= 0:
		return 0
	var far := speed * t
	var q := 1.2
	while q < far:
		var p := track.pit_at(s + q, x)
		if not p.is_empty() and not p.get("hop", false):
			return 1
		q += 1.0
	for o in track.obs_ahead(s):
		if o.alive and o.type in ["log", "vine", "spikes"]:
			var d := float(o.s0) - s
			if d > 0.3 and d < far and x > float(o.x0) - HALF_X and x < float(o.x1) + HALF_X:
				return -1 if o.type == "vine" else 1
	return 0


func _lane_goal() -> float:
	var base := side_goal()
	if hopping:      # الهبوط في وسط القبعة
		var rows: Array = track.hops[hop_i].rows
		if hop_row + 1 < rows.size():
			var cx := ForestTrack.nearest_cap(rows[hop_row + 1], base, time + maxf(_hop_b - s, 0.0) / maxf(speed, 1.0))
			return cx if absf(cx - base) < 2.3 else base
	return base


## سرعته الجانبية الحقيقية (م/ث): لالتفات الجسم.
func side_v() -> float:
	return _nv.y if puppet else _ln_v + shove_v if lanes else lat_v


## الركض نحو الهدف: يتسارع، ثم يعبر بسرعة محدودة، ثم يهدأ قبل أن يصل. على الأرض وفي الجو وأثناء الانزلاق، بلا انجراف في المنعطف.
func _lane_steer(dt: float) -> void:
	var rl := track.rails(s)
	if not hopping and _hold_steer(dt, rl):
		return
	var raw := _lane_goal()
	var goal := clampf(raw, rl.x, rl.y)
	if goal != raw and not hopping:
		_aim(goal)
	var grip := glide_k * (0.55 if t_slip > 0.0 else 1.0) * (0.75 if state == State.STUMBLE else 1.0) * lerpf(1.0, k_control, 0.5)
	var top := SIDE_MAX / rate * grip * (1.3 if hopping or winging else 1.0)
	var nx := x
	var n := maxi(ceili(dt * 120.0), 1)      # خطوات صغيرة: الحركة نفسها مهما كان عدد الإطارات
	var h := dt / n
	for q in range(n):
		var want := clampf((goal - nx) * SIDE_K / rate * grip, -top, top)
		_ln_v = want + (_ln_v - want) * exp(-SIDE_A / rate * grip * h)
		nx += _ln_v * h
	if shove_v != 0.0:      # الدفع ينقل الهدف أيضًا: يبقى حيث دُفع ولا يرتد
		nx += shove_v * dt
		_aim(clampf(side_goal() + shove_v * dt, rl.x, rl.y))
		shove_v = move_toward(shove_v, 0.0, SHOVE_DECAY * dt)
	if x >= rl.x and x <= rl.y:
		nx = clampf(nx, rl.x, rl.y)
	var up := track.deck_h(s, nx) - y if track.has_heights and track.solid_at(s, nx) else 0.0
	if up > 0.7:      # جدار بجانبك: توقف عنده
		nx = x
		_ln_v = 0.0
		shove_v = 0.0
		_aim(x)
	var wl := _wall_stop(nx)
	if wl != nx:
		_ln_v = 0.0
		shove_v = 0.0
		nx = wl
	x = nx
	lat_v = clampf(_ln_v * 0.8, -8.0, 8.0)


# ---- القيادة بالضغط: يميل ما دمت ضاغطًا، يبدأ بلطف ويزداد، ويتوقف بنعومة حيث رفعت إصبعك. لا مسارات تشدّه ولا سحب
const HOLD_V0 := 6.4             # م/ث في أول الضغطة: تعديل دقيق
const HOLD_V1 := 10.2            # بعد أن تطول: عبور الطريق كله في نحو ثانية
const HOLD_T := 0.28
const HOLD_K := 15.0             # نعومة البداية والتوقف
const TAP_X := 1.15              # النقرة الواحدة
var _hv_dir := 0
var _hv_t := 0.0
var _hv_x0 := 0.0
var _hv_tap := false
var _cart_hold := 0
var _cart_rep := 0.0


## الحساسية 50%..160% -> سرعة الميل واستجابته: من 0.6 إلى 1.55 (كان الفرق كله 12% فلا يُحس).
static func sense(v: float) -> float:
	return remap(clampf(v, 0.5, 1.0), 0.5, 1.0, 0.6, 1.0) if v < 1.0 else remap(minf(v, 1.6), 1.0, 1.6, 1.0, 1.55)


func _hold_steer(dt: float, rl: Vector2) -> bool:
	var h := input.hold
	if absf(h) < 0.04 or state == State.FALLING:
		h = 0.0
	var amt := absf(h)
	var rt := dt / rate
	if h != 0.0:
		var d := int(signf(h))
		if d != _hv_dir:
			_hv_dir = d
			_hv_t = 0.0
			_hv_x0 = x
		_hv_tap = input.hold_tap
	elif _hv_dir == 0:
		return false
	if input.hold_cut:
		_hv_tap = false
	_hv_t += rt
	if h == 0.0 and _hv_tap and _hv_t < 0.5 and (x - _hv_x0) * _hv_dir + absf(_ln_v) * rate / HOLD_K < TAP_X:
		amt = 1.0      # نقرة: يكمل خطوته
	var grip := glide_k * (0.55 if t_slip > 0.0 else 1.0) * (0.6 if state == State.STUMBLE else 1.0) * lerpf(1.0, k_control, 0.5)
	var wide := clampf(lane_x(2) / 4.0, 0.8, 1.6) * (1.2 if winging else 1.0)
	var want := _hv_dir * amt * lerpf(HOLD_V0, HOLD_V1, smoothstep(0.0, HOLD_T, _hv_t)) * grip * wide / rate
	var k := HOLD_K / rate * clampf(glide_k, 0.75, 1.4) * (0.6 if t_slip > 0.0 else 1.0)
	var e := exp(-k * dt)      # الحل الدقيق: الحركة نفسها مهما كان عدد الإطارات
	var nx := x + want * dt + (_ln_v - want) * (1.0 - e) / k
	_ln_v = want + (_ln_v - want) * e
	if shove_v != 0.0:
		nx += shove_v * dt
		shove_v = move_toward(shove_v, 0.0, SHOVE_DECAY * dt)
	if x >= rl.x and x <= rl.y:
		if nx < rl.x or nx > rl.y:
			_ln_v = 0.0
		nx = clampf(nx, rl.x, rl.y)
	else:      # الطريق ضاق: يعود إلى حدّه بنعومة
		nx = lerpf(nx, clampf(nx, rl.x, rl.y), 1.0 - exp(-9.0 * dt))
	if track.has_heights and track.solid_at(s, nx) and track.deck_h(s, nx) - y > 0.7:
		nx = x
		_ln_v = 0.0
		shove_v = 0.0
	var wl := _wall_stop(nx)
	if wl != nx:
		_ln_v = 0.0
		shove_v = 0.0
		nx = wl
	x = nx
	var was := lane
	_aim(clampf(x, rl.x, rl.y))
	_lane_moved(was)
	if amt == 0.0 and absf(_ln_v) < 0.25:
		_hv_dir = 0
	lat_v = clampf(_ln_v * 0.8, -8.0, 8.0)
	return true


## في العربة: كل ضغطة سكة، ومن يبقى ضاغطًا ينتقل إلى التالية بعد لحظة.
func _cart_held(dt: float) -> void:
	var d := 0 if absf(input.hold) < (0.35 if _cart_hold != 0 else 0.5) else int(signf(input.hold))
	if d == 0:
		_cart_hold = 0
		return
	_idle_t = 0.0
	_saves = 0
	_cart_rep -= dt / rate
	if d != _cart_hold or _cart_rep <= 0.0:
		var was := cart_lane
		cart_shift(d)
		if cart_lane != was or t_hop <= 0.06:
			_cart_rep = 0.40
			_cart_hold = d


## للجسم عرض: يقف بجانب جدار الممشى العالي ولا يغوص كتفه فيه.
func _wall_stop(nx: float) -> float:
	if not track.has_heights:
		return nx
	for dir in [-1.0, 1.0]:
		var p: float = nx + dir * WALL_X
		if TrackData.col_of(p) != TrackData.col_of(nx) and track.deck_h(s, p) - y > 0.7:      # حتى عند فجوة الممشى: لا يدخل من تحته إلى حفرته
			var edge := 2.0 if absf(p - 2.0) < WALL_X + 0.01 else -2.0
			return edge - dir * WALL_X
	return nx


## إلى أين يقود التحول التلقائي (NAN = القيادة للاعب).
func _route_aim() -> float:
	if t_glide > 0.0:
		return glide_x
	if pick != 0 and pick_i >= 0:
		var c: Dictionary = track.choices[pick_i]
		var rem := float(c.s0) - s
		if rem > 0.0 and rem < (24.0 if TrackData.has_warps() else 12.0):
			if pick > 0:
				return c.hx
			if TrackData.has_warps():
				return 0.0
			if x * float(c.sg) > 0.8:
				return 0.0
	return NAN


## سحبة واحدة نحو طريق = دخوله، والسحبة المعاكسة = البقاء. تعمل قبل المفترق وبعده بقليل.
func choose_route(i: int, dir: int) -> void:
	if i < 0 or state == State.FALLING or lanes:
		return
	if TrackData.has_warps():      # ثلاث بوابات: كل سحبة تنقلك بوابة واحدة
		var cur := float(track.choices[pick_i].sg) if pick > 0 and pick_i >= 0 else 0.0 if pick < 0 else (signf(x) if absf(x) > ROUTE_X else 0.0)
		var to := clampf(cur + signf(dir), -1.0, 1.0)
		for j in range(track.choices.size()):
			if is_equal_approx(float(track.choices[j].s0), float(track.choices[i].s0)) and (to == 0.0 or float(track.choices[j].sg) == to):
				pick_i = j
				pick = 0 if to == 0.0 else 1
				if to == 0.0:
					pick = -1
				route_picked.emit(j, to != 0.0)
				return
		return
	var c: Dictionary = track.choices[i]
	var take := signf(dir) == float(c.sg)
	if s < float(c.s0):
		pick = 1 if take else -1
		pick_i = i
		route_picked.emit(i, take)
		return
	# بعد المفترق لا رجوع: كان السحب المتأخر ينقل المتسابق عبر الجدار إلى الطريق الآخر
	return


## خط السباق: داخل المنعطف أقصر، فمن يلتصق به يكسب مسافة.
func line_gain() -> float:
	if not TrackData.is_kit():
		return 1.0
	return clampf(1.0 / maxf(1.0 - track.curve_at(s) * x, 0.5), 0.86, 1.18)


## موضعه داخل اللفة الحالية (على الطريق الرئيسي).
func lap_prog() -> float:
	return track.prog(s)


## ما قطعه من السباق كله.
func prog() -> float:
	return track.prog(s) + lap * TrackData.lap_len()


## عبر قوس النهاية وبقيت لفات: يخرج من قوس البداية في الموضع والسرعة نفسيهما، وتعود الصناديق والعملات.
func _next_lap() -> void:
	var rel := y - track.deck_h(s, x)
	lap += 1
	s -= TrackData.lap_len()
	var rl := track.rails(s)
	x = clampf(x, rl.x, rl.y)
	_aim(clampf(side_goal(), rl.x, rl.y))
	y = track.deck_h(s, x) + maxf(rel, 0.0)
	_respawn_s = s
	pick = 0
	pick_i = -1
	t_glide = 0.0
	_gate_i = 0
	_ring_i = 0
	_gorge_falls.clear()
	surfed = false
	for o in track.obstacles:
		o.alive = true
	coin_alive.fill(1)
	lap_started.emit(lap)


## المفترق: من يعبر خطه وهو على جانب الطريق البديل يدخله، ومن يبلغ نهاية البديل يعود إلى الرئيسي.
func _check_route(s_was: float) -> void:
	if track.branches.is_empty():
		return
	var h0 := track.center(s).y + track.deck_h(s, x)
	if s < TrackData.BR:
		for w in track.warps:
			if s_was < float(w) and s >= float(w):
				var k2 := -1
				for k in range(track.branches.size()):
					if is_equal_approx(float(track.branches[k].s0), float(w)) and _wants(k):
						k2 = k
				var y0 := y - track.deck_h(s_was, x)
				if k2 >= 0:
					s = TrackData.br_s(k2, s - float(w))
				_arrive(y0)
				rerouted.emit(k2, 0.0)
				trick.emit("warp")
				return
		for k in range(track.branches.size()):
			var b: Dictionary = track.branches[k]
			if s_was < float(b.s0) and s >= float(b.s0) and _wants(k):
				h0 = track.deck_h(s, x)
				var g0 := side_goal()
				_was_x = x
				var w0 := track.world(s, x, y)
				s = TrackData.br_s(k, s - float(b.s0))
				x -= float(b.x0)
				_aim(g0 - float(b.x0))
				_glide(clampf(x, -1.5, 1.5))
				_reroute(k, h0)
				join_off = (w0 - track.world(s, x, y)).limit_length(1.5)
				return
		if pick_i >= 0 and s >= float(track.choices[pick_i].s0):
			if pick > 0 and int(track.choices[pick_i].k) < 0:
				_glide(track.choices[pick_i].hx)
			pick = 0
			pick_i = -1
	else:
		var b2: Dictionary = track.branches[TrackData.br_of(s)]
		var l := fposmod(s, TrackData.BR)
		if l >= float(b2.len) and b2.warp:
			var y1 := y - track.deck_h(s_was, x)
			s = float(b2.s1) + l - float(b2.len)
			_arrive(y1)
			rerouted.emit(-1, 0.0)
			trick.emit("warp")
			return
		if l >= float(b2.len):
			h0 = track.deck_h(s, x)
			var g1 := side_goal()
			_was_x = x
			var w1 := track.world(s, x, y) + track.forward(s) * (l - float(b2.len))
			s = float(b2.s1) + l - float(b2.len)
			x = clampf(x + float(b2.x1), -RAIL, RAIL)
			_aim(clampf(g1 + float(b2.x1), -RAIL, RAIL))
			_reroute(-1, h0)
			join_off = (w1 - track.world(s, x, y)).limit_length(1.5)


## بعد خط المفترق لا يُغلق الباب: ما دام الطريقان متلاصقين يعبر المتسابق بينهما بمجرد أن توجّهه، في الاتجاهين.
func _cross_roads() -> void:
	if not lanes or carting or hopping or winging or swing >= 0 or grind >= 0 or state == State.FALLING or track.branches.is_empty() or TrackData.has_warps():
		return
	var i := track.choice_at(s)
	if i < 0 or int(track.choices[i].k) < 0 or s < float(track.choices[i].s0):
		return
	var way := signf(input.hold) if absf(input.hold) > 0.05 else float(_hv_dir) if _hv_dir != 0 else (signf(side_goal() - x) if absf(side_goal() - x) > 0.25 else 0.0)
	var sg := float(track.choices[i].sg)
	var on := s >= TrackData.BR
	if way != (-sg if on else sg):
		return
	var k: int = track.choices[i].k
	var to := track.across(k, s, x)
	# البعد عن وسط الطريق الحالي مقارنة بالبعد عن وسط الآخر: من صار أقرب إلى الآخر فهو عليه
	if absf(to.y) > absf(x) - 0.3 and absf(x) < (TrackData.BR_RAIL if on else TrackData.HALF_W - 0.62) - 0.1 or not track.can_cross(s, x, to):
		return
	var h0 := track.deck_h(s, x)
	var w0 := track.world(s, x, y)
	var g := side_goal() - x
	_was_x = x
	s = to.x
	var rl := track.rails(s)
	x = clampf(to.y, rl.x, rl.y)
	_aim(clampf(x + g, rl.x, rl.y))
	_reroute(-1 if on else k, h0)
	join_off = join_off + w0 - track.world(s, x, y)
	join_off = join_off.limit_length(1.5)


## هل ما زال الانتقال بين الطريقين ممكنًا هنا (للافتة)؟
func door_open(i: int) -> bool:
	var c: Dictionary = track.choices[i]
	if s < float(c.s0):
		return true
	if not lanes or int(c.k) < 0:
		return false
	var edge := (TrackData.HALF_W - 0.7) * float(c.sg) if s < TrackData.BR else -TrackData.BR_RAIL * float(c.sg)
	return track.can_cross(s, edge, track.across(int(c.k), s, edge))


## خرج من بوابة في مكان آخر: في منتصف الطريق وبالسرعة نفسها.
func _arrive(rel: float) -> void:
	pick = 0
	pick_i = -1
	var rl := track.rails(s)
	x = 0.0 if lanes else clampf(x * 0.6, rl.x, rl.y)
	lane = 1
	t_glide = 0.0
	y = track.deck_h(s, x) + maxf(rel, 0.0)
	_respawn_s = s
	t_invuln = maxf(t_invuln, 0.5)


## هل يدخل الطريق البديل k؟ قرار السحبة أولًا، ثم موضعه أو اتجاه إصبعه.
func _wants(k: int) -> bool:
	if lanes:
		var b0: Dictionary = track.branches[k]
		return lane_takes({"s0": float(b0.s0), "sg": signf(float(b0.x0))})
	if TrackData.has_warps() and pick != 0 and pick_i >= 0 and is_equal_approx(float(track.choices[pick_i].s0), float(track.branches[k].s0)) and int(track.choices[pick_i].k) != k:
		return false
	if pick != 0 and pick_i >= 0 and int(track.choices[pick_i].k) == k:
		return pick > 0
	var sg := signf(track.branches[k].x0)
	return x * sg > ROUTE_X or (x * sg > 0.0 and input.steer * sg > 0.35)


var _was_x := 0.0
var join_off := Vector3.ZERO      # فرق صغير بين طرفي الطريقين عند الالتقاء: يذوب في لحظة (للعرض فقط)


func _reroute(k: int, h0: float) -> void:
	if carting:                      # تبديل السكة أثناء الركوب: يبدأ الانتقال من موضعه الجديد
		cart_lane = 1 if absf(x) < 1.5 else (2 if x > 0.0 else 0)
		_hop_x = x
		t_hop = CART_HOP
	pick = 0
	pick_i = -1
	var dy := track.deck_h(s, x) - h0
	y += dy
	_respawn_s = s
	_lock_s = -1.0
	lock_k = -1
	_settle = 1.2
	_hv_x0 += x - _was_x
	rerouted.emit(k, dy)


## منصة إطلاق: طيران عالٍ مضمون فوق الفجوة لكل من يعبرها.
func _check_launch(s_was: float) -> void:
	for l in track.launches:
		if s_was < float(l.s) and s >= float(l.s):
			speed = maxf(speed, BASE_SPEED * 1.22)
			t_boost = maxf(t_boost, 1.2)
			vy = float(l.v)
			_snap = false
			y = maxf(y, track.deck_h(s, x)) + 0.05
			_grounded = false
			t_coyote = 0.0
			t_jump_buf = 0.0
			state = State.AIR
			_air_big = true
			flying = true
			trick.emit("launch")
			return


## التزلج: منحدرات القفز، الشقلبات، وبوابات التعرج.
## الغابة: القارب والتيارات والدوامات ودرب اليراعات.
func _forest_step(dt: float) -> void:
	var on := track.is_boat(s) and state != State.FALLING
	if on != boating:
		boating = on
		trick.emit("boat_on" if on else "boat_off")
	_whirl_cd = maxf(_whirl_cd - dt, 0.0)
	in_flow = false
	if boating and _grounded:
		for f in track.flows:
			if s > float(f.s0) and s < float(f.s1) and absf(x - float(f.x)) < 1.5:
				in_flow = true
	var was := glow
	var near := false
	for q in track.trails:
		if s > float(q[0]) and s < float(q[1]) and absf(x - ForestTrack.trail_x(q, s)) < 1.6 and rel_y() < 2.6:
			near = true
	glow = clampf(glow + (dt / 1.6 if near else -dt / 1.3), 0.0, 1.0)
	if was < 1.0 and glow >= 1.0:
		trick.emit("glow")


func hop_u() -> float:
	return clampf((s - _hop_a) / maxf(_hop_b - _hop_a, 0.1), 0.0, 1.0)


func swing_u() -> float:
	var q: Array = track.swings[swing]
	return clampf((s - float(q[0])) / (float(q[1]) - float(q[0])), 0.0, 1.0)


## مسار الجو المرسوم: قفزات الفطر والكروم. يعيد true إن كان يقود الارتفاع بدل الجاذبية.
var _step_dt := 1.0 / 60.0


func _air_path(dt: float, s_was: float) -> bool:
	_step_dt = dt
	if s >= TrackData.BR or state == State.FALLING or state == State.FINISHED:
		return false
	if not hopping and swing < 0:
		for i in range(track.hops.size()):
			var h: Dictionary = track.hops[i]
			if s_was < float(h.s0) and s >= float(h.s0):
				hop_i = i
				_start_hop(-1, float(h.s0), rel_y())
				trick.emit("bounce")
		for i in range(track.swings.size()):
			var q: Array = track.swings[i]
			if s_was < float(q[0]) and s >= float(q[0]):
				swing = i
				_sw_tap = 0
				_sw_dy = clampf(rel_y(), 0.0, 4.0)
				swing_x = 0.0
				for vx in ForestTrack.SWING_X:
					if absf(float(vx) - x) < absf(swing_x - x):
						swing_x = vx
				trick.emit("grab")
	if hopping:
		return _hop_step()
	if swing >= 0:
		var u := swing_u()
		var y0 := y
		y = track.deck_h(s, x) + ForestTrack.swing_y(u) + _sw_dy * smoothstep(0.45, 0.0, u)
		vy = clampf((y - y0) / maxf(dt, 0.001), -12.0, 12.0)
		_airborne()
		if u >= 1.0:
			swing = -1
			vy = 8.0 if _sw_tap == 2 else 2.5
			if _sw_tap == 2:
				t_boost = maxf(t_boost, 0.95)
			trick.emit("swing_perfect" if _sw_tap == 2 else "swing_off")
			return false
		return true
	return false


func _airborne() -> void:
	_grounded = false
	flying = true
	t_coyote = 0.0
	if state != State.STUMBLE:
		state = State.AIR


func _start_hop(row: int, from: float, dy: float) -> void:
	var h: Dictionary = track.hops[hop_i]
	hopping = true
	hop_row = row
	_hop_a = from
	_hop_ax = x
	_hop_dy = clampf(dy, 0.0, 4.0)
	_hop_b = float(h.rows[row + 1].s) if row + 1 < h.rows.size() else float(h.s1) + 1.0
	_hop_tap = 0


func _hop_step() -> bool:
	var h: Dictionary = track.hops[hop_i]
	var u := hop_u()
	var last: bool = hop_row + 1 >= h.rows.size()
	var y0 := y
	y = track.deck_h(s, x) + ForestTrack.hop_y(u, 1.0 if hop_big else 0.0) + (_hop_dy * (1.0 - u) if hop_row < 0 else 0.0) - (ForestTrack.CAP_Y * u if last else 0.0)
	vy = clampf((y - y0) / maxf(_step_dt, 0.001), -14.0, 14.0)
	_airborne()
	if u < 1.0:
		return true
	hop_big = _hop_tap == 2
	if last:
		hopping = false
		flying = false
		if hop_big:
			t_boost = maxf(t_boost, 0.8)
		hop_big = false
		return false
	var row: Dictionary = h.rows[hop_row + 1]
	var hit := -1
	for i in range(row.xs.size()):
		if absf(x - ForestTrack.cap_x(row, i, time)) < ForestTrack.CAP_R:
			hit = i
	if hit >= 0:
		if hop_big:
			t_boost = maxf(t_boost, 0.75)
		_start_hop(hop_row + 1, float(row.s), 0.0)
		trick.emit("bounce_perfect" if hop_big else "bounce")
		return true
	hopping = false      # أخطأ القبعة
	hop_big = false
	flying = false
	state = State.FALLING
	t_fall = FALL_RESPAWN * (0.6 if ability == "batboot" else 1.0)
	focus = 0.0
	falls += 1
	_hop_back = true
	fell.emit()
	return true


var _hop_back := false


func _ride_step(dt: float, s_was: float) -> void:
	riding = track.is_ride(s)
	t_surf = maxf(t_surf - dt, 0.0)
	if t_trick >= 0.0:
		t_trick += dt
		if t_trick >= TRICK_TIME:
			t_trick = -1.0
			trick_n += 1
	if grind < 0 and riding and state in [State.RUN, State.AIR, State.SLIDE]:
		for i in range(track.rails_ice.size()):
			var q: Dictionary = track.rails_ice[i]
			if s < float(q.s0) or s > float(q.s1) - 2.0 or absf(x - float(q.x)) > GRIND_X:
				continue
			var ry := track.base_h(s, x) + TrackData.rail_y(q, s)
			# من الأرض: عند بدايتها فقط. ومن الجو: حين يهبط عليها في أي موضع
			if (_grounded and s_was < float(q.s0)) or (not _grounded and vy <= 0.0 and y <= ry + 0.35 and y > ry - 0.7):
				if not _grounded:
					_land_trick()
				grind = i
				_grounded = true
				t_trick = -1.0
				vy = 0.0
				state = State.RUN
				trick.emit("grind")
				break
	for k in track.kickers:
		if s_was < float(k.s) and s >= float(k.s) and _grounded and absf(x - float(k.x)) < TrackData.KICK_W:
			vy = float(k.v)
			y = maxf(y, track.deck_h(s_was, x)) + 0.05
			_grounded = false
			_air_big = true
			t_coyote = 0.0
			t_jump_buf = 0.0
			state = State.AIR
			trick.emit("kick")
	while _gate_i < track.gates.size():
		var g: Dictionary = track.gates[_gate_i]
		if s >= TrackData.BR and float(g.s) < TrackData.BR or s < TrackData.BR and float(g.s) >= TrackData.BR:
			var j := _gate_i
			while j < track.gates.size() and (float(track.gates[j].s) >= TrackData.BR) != (s >= TrackData.BR):
				j += 1
			_gate_i = j
			continue
		if s < float(g.s):
			break
		if s_was < float(g.s) and absf(x - float(g.x)) < GATE_W:
			gate_combo += 1
			t_boost = maxf(t_boost, 0.30 + 0.09 * mini(gate_combo, 5))
			gate_passed.emit(gate_combo, _gate_i)
		elif s_was < float(g.s) or s - float(g.s) < 1.0:
			gate_combo = 0
		_gate_i += 1


## النعامة: تصعد إليها عند المحطة وتنزل عند المعبد.
func _mount_step() -> void:
	var on := track.is_ride(s)
	if on != mounted:
		mounted = on
		trick.emit("mount_on" if on else "mount_off")


## الطيران: الأجنحة تنفتح بعد منصة الإقلاع، والارتفاع يتبع المستوى المختار بنعومة.
func _wing_step(dt: float) -> void:
	var on := track.is_wing(s) and state != State.FALLING
	if on != winging:
		winging = on
		if on:
			wing_lv = 1
			ring_combo = 0
			flying = false
			_air_big = false
			vy = 0.0
			trick.emit("wing_on")
		else:
			_grounded = false
			vy = -1.0
			state = State.AIR if state != State.STUMBLE else state
			trick.emit("wing_off")
	if not winging:
		return
	var goal: float = track.deck_h(s, 0.0) + float(CityTrack.LV[wing_lv]) + sin(time * 2.3) * 0.10
	for q in track.wings:
		if s > float(q[1]) - 16.0 and s < float(q[1]):      # اقتراب من منصة الهبوط
			goal = lerpf(goal, track.deck_h(s, 0.0) + 0.6, smoothstep(float(q[1]) - 16.0, float(q[1]) - 2.0, s))
	var was := y
	y = lerpf(y, goal, 1.0 - exp(-dt * 7.5))
	vy = (y - was) / maxf(dt, 0.0001)
	_grounded = true
	_respawn_s = s
	if state == State.AIR or state == State.SLIDE:
		if ability in ["robo", "bibo", "batboot"] and t_dash > 0.0 and state != State.RUN:      # قدرات القفز والانزلاق تصبح دفعة في الجو
			t_boost = maxf(t_boost, t_dash)
		state = State.RUN


func _check_rings(s_was: float) -> void:
	while _ring_i < track.rings.size() and s >= float(track.rings[_ring_i].s):
		var g: Dictionary = track.rings[_ring_i]
		if s_was < float(g.s) and absf(x - float(g.x)) < 1.75 and absf(y - track.deck_h(s, 0.0) + 0.6 - float(g.y)) < 1.5:
			ring_combo += 1
			t_boost = maxf(t_boost, 0.42 + 0.07 * mini(ring_combo, 5))
			gate_passed.emit(ring_combo, _ring_i)
		else:
			ring_combo = 0
		_ring_i += 1


## العربة على ثلاث سكك: سحبة أو دفعة توجيه = سكة واحدة، بلا انزلاق حر.
func cart_shift(dir: int) -> void:
	if t_hop > 0.06 or state == State.STUMBLE:
		return
	var to := clampi(cart_lane + (1 if dir > 0 else -1), 0, 2)
	if to == cart_lane:
		return
	cart_lane = to
	_hop_x = x
	t_hop = CART_HOP
	_lane_arm = false
	trick.emit("rail")


func lane_pos(i: int) -> float:
	return TrackData.COLX[i] if s < TrackData.BR else [-2.8, 0.0, 2.8][i]


func _cart_steer(dt: float) -> void:
	_hv_dir = 0
	if absf(input.steer) < 0.28:
		_lane_arm = true
	elif _lane_arm and absf(input.steer) > 0.55 and track.choice_at(s) < 0:
		cart_shift(int(signf(input.steer)))
	shove_v = move_toward(shove_v, 0.0, SHOVE_DECAY * dt)
	if absf(shove_v) > 5.0:          # لكمة تقذف العربة إلى السكة المجاورة
		var d := int(signf(shove_v))
		shove_v = 0.0
		cart_shift(d)
	lane = cart_lane
	var goal := lane_pos(cart_lane)
	var was := x
	if t_hop > 0.0:
		t_hop = maxf(t_hop - dt, 0.0)
		x = lerpf(_hop_x, goal, smoothstep(0.0, 1.0, 1.0 - t_hop / CART_HOP))
	else:
		x = lerpf(x, goal, 1.0 - exp(-dt * 16.0))
	lat_v = (x - was) / maxf(dt, 0.0001)


## البركان: ركوب العربة والنزول منها، ومدّ الحمم.
func _volcano_step(_dt: float) -> void:
	var on := track.is_ride(s)
	if on != carting:
		carting = on
		if on:
			cart_lane = 1 if absf(x) < 1.9 else (2 if x > 0.0 else 0)
			_hop_x = x
			t_hop = CART_HOP
			_lane_arm = false
		trick.emit("cart_on" if on else "cart_off")
	for f in track.floods:
		if s > float(f.s0) and s < float(f.s1) and t_invuln <= 0.0 and track.solid_at(s, x):
			if y < VolcTrack.flood_h(f, time) and state != State.FALLING:
				burn()


## فطر نطّاط: يُقذف إلى أعلى. من يركب عربة أو قاربًا يهتز فقط.
func bounce(v: float) -> void:
	if carting or boating or riding or winging or not state in [State.RUN, State.SLIDE]:
		return
	vy = v
	y = maxf(y, track.deck_h(s, x) + 0.02)
	_grounded = false
	state = State.AIR
	speed *= 0.8


## لسعة حمم: قفزة مضحكة وبطء قصير، بلا سقوط.
func burn() -> void:
	vy = 9.0
	y = maxf(y, track.deck_h(s, x) + 0.02)
	_grounded = false
	state = State.AIR
	t_slow = maxf(t_slow, 1.3)
	t_invuln = 1.6
	stumbles += 1
	trick.emit("burn")


## فوق السكة: الموضع مثبت عليها، والقفز ينهيها بطيران كامل، ونهايتها تقذفك.
func _grind_step(dt: float) -> void:
	var q: Dictionary = track.rails_ice[grind]
	if not _grounded:                # قفز عنها
		grind = -1
		_air_big = true
		return
	if state == State.STUMBLE or absf(shove_v) > 3.0:
		grind = -1
		_grounded = false
		return
	lat_v = 0.0
	x = lerpf(x, float(q.x), 1.0 - exp(-dt * 14.0))
	_aim(x)
	y = track.base_h(s, x) + TrackData.rail_y(q, s)
	_respawn_s = s
	if s >= float(q.s1):
		grind = -1
		_grounded = false
		_air_big = true
		vy = 7.5
		t_coyote = 0.0
		state = State.AIR
		reward("grind_end", 0.7)


## الهبوط: شقلبة مكتملة = دفعة، وشقلبة ناقصة = ترنح.
func _land_trick() -> void:
	if t_trick > 0.10:
		speed *= 0.82
		trick.emit("wobble")
	elif trick_n > 0:
		coins_got += 2 * trick_n          # نقاط الأسلوب: عملتان لكل حركة
		reward("flip", (0.9 if _air_big else 0.30) + 0.25 * (trick_n - 1))
	t_trick = -1.0
	trick_n = 0
	grind = -1
	_air_big = false


## دفعة قصيرة مع إشارة للعرض.
func reward(kind: String, secs: float) -> void:
	t_boost = maxf(t_boost, secs)
	trick.emit(kind)


## انطلاقة صاروخية: لمسة في لحظة «انطلق!».
func rocket_start() -> void:
	speed = BASE_SPEED * 1.15
	reward("start", 1.1)


## السحب الهوائي: يستدعيه RaceLogic كل خطوة (behind = خلف خصم مباشرة).
func draft_step(behind: bool, dt: float) -> void:
	if behind and t_draft_cd <= 0.0 and state != State.STUMBLE and state != State.FALLING:
		draft = minf(draft + dt / (DRAFT_TIME * (0.6 if ability == "lulu" else 1.0)), 1.0)
		if draft >= 1.0:
			draft = 0.0
			t_draft_cd = 3.0
			reward("draft", 1.4 if ability == "lulu" else 1.0)
	else:
		draft = maxf(draft - dt * 2.0, 0.0)


## إفلات خطير: مرور ملاصق لعائق دون لمسه، وقفزة كاملة فوق ثغرة.
func _check_near(dt: float) -> void:
	if not _grounded and state == State.AIR and not track.solid_at(s, x):
		var jp := track.pit_at(s, x)
		if not jp.is_empty() and float(jp.s1) - float(jp.s0) < 11.0 and float(jp.s1) - float(jp.s0) >= 4.0:
			_pit_jump = true
	elif _grounded:
		if _pit_jump and state != State.FALLING and state != State.STUMBLE and time - _jump_rw_t > (1.0 if ability == "bibo" else 9.0):
			_jump_rw_t = time
			reward("jump", 0.80 if ability == "bibo" else 0.45)
		_pit_jump = false
	if t_near_cd > 0.0 or t_invuln > 0.0 or state == State.STUMBLE or state == State.FALLING:
		return
	var step_s := speed * dt
	for o in track.obs_near(s):
		if not o.alive or s < float(o.s) or s - step_s >= float(o.s):
			continue
		var gap := 99.0
		match o.type:
			"crate":
				gap = absf(x - float(o.x)) - 0.65 - HALF_X
			"hammer":
				var h := hammer_head(o, time)
				gap = Vector2(h.y - x, h.z - (rel_y() + 0.8)).length() - float(o.radius) - 0.5
			"roller":
				gap = absf(roller_x(o, time) - x) - float(o.radius) - HALF_X
		if gap > 0.0 and gap < (0.80 if ability == "ziko" else 0.55):
			t_near_cd = 1.2
			reward("near", 1.0 if ability == "ziko" else 0.55)
			return


func _speed_update(dt: float) -> void:
	var tgt := BASE_SPEED * speed_scale * k_speed * (1.0 + COIN_SPEED * mini(coins_got, COIN_CAP))
	if t_dash > 0.0:
		tgt *= float(ability_def().mul)
	if t_boost > 0.0:
		tgt *= 1.30
	if ability == "kung":
		tgt *= 1.0 + 0.05 * focus
	elif ability == "batboot" and track.is_wet(s):
		tgt *= 1.10
	if riding:
		tgt *= track.ride_mul(s)
	if t_surf > 0.0:
		tgt *= 1.12
	if carting:
		tgt *= 1.16
	elif TrackData.is_volcano():
		tgt *= 1.05
	if mounted:
		tgt *= 1.15
	elif TrackData.is_desert():
		tgt *= 1.02
	if TrackData.is_forest():
		tgt *= 1.0 + 0.10 * glow
		if boating:
			tgt *= 1.24 if in_flow else 1.06
		elif hopping:
			tgt *= 1.04
		elif swing >= 0:
			tgt *= 1.0 + 0.24 * sin(PI * swing_u())
	if winging:
		tgt *= 1.14
	elif TrackData.is_city():
		tgt *= 1.03
	if grind >= 0:
		tgt *= 1.13
	if s >= TrackData.BR:
		tgt *= float(track.branches[TrackData.br_of(s)].mul)
	if t_slow > 0.0:
		tgt *= SLOW_MUL
	if t_slip > 0.0:
		tgt *= 0.80
	if state == State.STUMBLE and down:
		tgt *= 0.62 if t_stumble > DOWN_TIME - DOWN_ROLL else 0.12 if t_stumble > 0.30 else 0.45
	elif state == State.STUMBLE:
		tgt *= 0.35
	elif state == State.SLIDE:
		tgt *= 1.04
	var rate := 14.0 * k_accel if tgt > speed else 22.0
	speed = move_toward(speed, tgt, rate * dt)


func _physics_vertical(dt: float) -> void:
	var solid := track.solid_at(s, x)
	var fh := track.deck_h(s, x)   # ارتفاع سطح العمود (0 في الحلبات المستقرة)
	if _grounded and state != State.FINISHED:
		if solid and y - fh <= 0.5:
			var dy := fh - y
			y = fh
			vy = 0.0
			_ground_dy = dy
			_respawn_s = s
		else:
			# غادر حافة الألواح (أو انخفض السطح فجأة): مهلة قصيرة ثم سقوط
			_grounded = false
			if solid:
				t_coyote = 0.0                 # نزول إلى عمود أخفض: لا مهلة قفز
			else:
				t_coyote = COYOTE
				# إقلاع من منحدر صاعد: احتفظ بسرعة الصعود (قفزة طبيعية من المنحدر)
				if track.has_heights and _ground_dy > 0.0:
					vy = clampf(_ground_dy / maxf(dt, 0.0001), 0.0, 9.0)
			if state == State.RUN or state == State.SLIDE:
				state = State.AIR
	if not _grounded:
		vy -= GRAVITY * (SNAP if _snap else 1.0) * dt
		y += vy * dt
		var rise_ok := (vy <= 0.0) if not track.has_heights else (vy <= 5.0)
		if y <= fh and y > fh - 0.6 and solid and rise_ok:
			var hard := vy < -12.0
			y = fh
			vy = 0.0
			_grounded = true
			_snap = false
			if state == State.AIR:
				state = State.RUN
			landed.emit(hard)
			flying = false
			if TrackData.is_snow():
				_land_trick()
			if _queued_slide:
				_queued_slide = false
				state = State.SLIDE
				t_slide = SLIDE_TIME
				slid.emit()
			elif t_jump_buf > 0.0:
				pass
		elif y < track.abyss_y(s, x):   # حتى لو صار تحت ألواح صلبة: كان يعلق أسفل الجسر دون أن يُحسب سقوطًا
			if state != State.FALLING and state != State.FINISHED:
				state = State.FALLING
				t_fall = FALL_RESPAWN * (0.6 if ability == "batboot" else 1.0)
				focus = 0.0
				falls += 1
				fell.emit()


# ---- فقاعة الإنقاذ: تحمل الساقط فوق الحفرة وتنزله بعدها، فلا يعود إليها أبدًا
var rescue := false
var _rs := {}                   # s0 x0 h0 -> s1 x1، t، T، hop: صف القبعة التي يهبط عليها أو -1
var _gorge_falls := {}          # رقم الوادي -> كم مرة سقط فيه


## أول أرض صلبة بعد الحفرة، في أقرب مسار.
func _rescue_target() -> Vector2:
	var from := s
	var p := track.pit_at(s, x)
	if p.is_empty():
		p = track.pit_at(s - 1.5, x)
	if not p.is_empty() and float(p.s1) - float(p.s0) < 90.0:
		from = maxf(from, float(p.s1) + 1.5)
	var lim := TrackData.FINISH_S - 2.0
	if s >= TrackData.BR:
		var k := TrackData.br_of(s)
		lim = TrackData.br_s(k, float(track.branches[k].len) - 1.5)
	for w in track.warps:
		if s < TrackData.BR and float(w) > s:
			lim = minf(lim, float(w) - 1.5)
	var best := Vector2(minf(from, lim), 0.0)
	var bc := 1e9
	for i in range(3):
		var lx := lane_pos(i) if carting else lane_x(i)
		var t := from
		var moved := true
		while moved:
			moved = false
			for q in track.pits:
				if (int(q.mask) & (1 << TrackData.col_of(lx))) != 0 and t > float(q.s0) - 1.0 and t < float(q.s1) + 1.5:
					t = float(q.s1) + 1.5
					moved = true
		var cost := t - from + absf(lx - x) * 0.6
		if t <= lim and cost < bc:
			bc = cost
			best = Vector2(t, lx)
	return best


func _begin_rescue() -> void:
	var to := _rescue_target()
	var row := -1
	if _hop_back:      # وادي الفطر: إلى القبعة التالية، ومن يسقط ثانية تعبر به الفقاعة الوادي كله
		_hop_back = false
		_gorge_falls[hop_i] = int(_gorge_falls.get(hop_i, 0)) + 1
		var rows: Array = track.hops[hop_i].rows
		if int(_gorge_falls[hop_i]) < 2 and hop_row + 1 < rows.size():
			row = hop_row + 1
			to = Vector2(float(rows[row].s), ForestTrack.nearest_cap(rows[row], x, time + 0.8))
	rescue = true
	vy = 0.0
	var pt := track.pit_at(s, x)      # يبتعد عن حافة الحفرة وهو يصعد كي لا يخترق خشبها
	_rs = {"s0": s, "sb": s if pt.is_empty() else clampf(float(pt.s1) - 1.7, s - 1.6, s), "x0": x, "h0": maxf(y - track.deck_h(s, x), -6.0), "s1": maxf(to.x, s + 0.5), "x1": to.y, "t": 0.0, "T": maxf(1.0, 0.30 + (to.x - s) / 14.0), "hop": row}
	speed = (float(_rs.s1) - s) / float(_rs.T)
	trick.emit("rescue")


func _rescue_step(dt: float) -> void:
	_rs.t += dt
	var u := clampf(float(_rs.t) / float(_rs.T), 0.0, 1.0)
	s = lerpf(lerpf(_rs.s0, _rs.sb, smoothstep(0.0, 0.2, float(_rs.t))), _rs.s1, smoothstep(0.0, 1.0, clampf((float(_rs.t) - 0.26) / (float(_rs.T) - 0.26), 0.0, 1.0)))      # يرتفع أولًا ثم يعبر
	x = lerpf(_rs.x0, _rs.x1, smoothstep(0.0, 0.9, u))
	var rise := smoothstep(0.0, minf(0.40, 0.32 / float(_rs.T)), u)
	var drop := smoothstep(1.0, 1.0 - minf(0.35, 0.4 / float(_rs.T)), u)
	y = track.deck_h(s, x) + lerpf(_rs.h0, 1.5 * drop + 0.12 * sin(time * 5.0) * drop, rise)
	if u >= 1.0:
		rescue = false
		_respawn_s = s
		_respawn()


func _respawn() -> void:
	s = maxf(_respawn_s, TrackData.from_s())
	# اختر عمودًا صلبًا على نفس المسافة (الأقرب إلى موضع السقوط)
	if not track.solid_at(s, x):
		var best := 0.0
		var bd := 1e9
		for cx in [-4.0, 0.0, 4.0]:
			if track.solid_at(s, cx) and absf(cx - x) < bd:
				bd = absf(cx - x)
				best = cx
		x = best
	y = track.deck_h(s, x)
	vy = 0.0
	lat_v = 0.0
	speed = BASE_SPEED * 0.85
	_pit_jump = false
	t_trick = -1.0
	trick_n = 0
	_air_big = false
	flying = false
	grind = -1
	_grounded = true
	state = State.RUN
	t_invuln = INVULN_TIME
	_rise()
	_aim(x)
	_ln_v = 0.0
	winging = false
	swing = -1
	if int(_rs.get("hop", -1)) >= 0:      # يواصل القفز من القبعة التي وُضع عليها
		_start_hop(int(_rs.hop), s, 0.0)
		state = State.AIR
	elif carting:
		cart_lane = 1 if absf(x) < 1.5 else (2 if x > 0.0 else 0)
		t_hop = 0.0
	_rs = {}
	respawned.emit()


# ------------------------------------------------------------------ الضرب
func _punch_update(dt: float) -> void:
	if t_punch < 0.0:
		return
	t_punch += dt
	if not _punch_resolved and t_punch >= PUNCH_HIT_AT:
		_punch_resolved = true
		var hit_any := false
		rival_hit_now = false
		punch_strike.emit()
		if rival_hit_now:
			hit_any = true
		for o in track.obs_near(s):
			if not o.alive or o.type != "crate":
				continue
			var ds: float = o.s - s
			if ds > -0.2 and ds < punch_range() and absf(o.x - x) < (SUPER_REACH_X if super_punch else PUNCH_WIDTH):
				o.alive = false
				crates_broken += 1
				hit_any = true
				punch_hit.emit(o)
		if not hit_any:
			punch_missed.emit()
		super_punch = false
	if t_punch > 0.50:
		t_punch = -1.0
		kicking = false


# ------------------------------------------------------------------ مسرّعات وعملات
func _check_pads() -> void:
	if not _grounded:
		return
	for p in track.pads_near(s):
		if p.has("ramp"):      # منصة الإطلاق تعطي دفعتها وحدها
			continue
		var near: bool = absf(p.s - s) < 1.6 and absf(p.x - x) < 1.8
		if near and p.has("per") and not CityTrack.lit(p, time):      # مسرّع إيقاعي منطفئ
			continue
		if near and not p.get("hit_now", false):
			t_boost = BOOST_TIME * (1.45 if ability == "robo" else 1.0)
			p["hit_now"] = true
			boosted.emit()
		elif not near and absf(p.s - s) > 3.0:
			p["hit_now"] = false


func _check_coins() -> void:
	for i in track.coins_near(s):
		if coin_alive[i] == 0:
			continue
		var c: Vector3 = track.coins[i]
		if absf(c.x - s) > 0.9:
			continue
		if absf(c.y - x) > (2.4 if ability == "fox" else 1.35 if lanes else 1.0):
			continue
		var py0 := y - (track.deck_h(c.x, c.y) if TrackData.is_kit() else 0.0)      # العملات نسبةً لسطح الطريق عندها
		if c.z + 0.3 < py0 or c.z - 0.3 > py0 + height():
			continue
		coin_alive[i] = 0
		coins_got += 1
		if ability == "zain":
			t_dash_cd = maxf(t_dash_cd - 0.30, 0.0)
		coin_collected.emit(i)


# ------------------------------------------------------------------ العقبات
func hammer_head(o: Dictionary, t: float) -> Vector3:
	var th: float = o.amp * sin(o.omega * t + o.phase)
	return Vector3(o.s, o.px + o.len * sin(th), o.pivot_y - o.len * cos(th))   # (s, x, y)


func _check_ball(o: Dictionary) -> bool:
	if s >= TrackData.BR or s < float(o.a) - 2.0 or s > float(o.b) + 2.0:
		return false
	var ds := TrackData.ball_s(o, time) - s
	if absf(ds) > 2.6:
		return false
	if o.has("car"):
		return absf(ds) < CAR_HALF.y + HALF_D and absf(float(o.x) - x) < CAR_HALF.x + HALF_X and y - track.base_h(s, x) < 1.35
	return _touches(o, ds, float(o.x) - x, float(o.radius))


## نصف قطر الإصابة لعائق كروي: بحجم مجسمه المرئي.
func hit_radius(o: Dictionary) -> float:
	return float(o.radius) * 0.95


## هل يلامس جسم المتسابق كرة على بعد (ds، dx) ومركزها على ارتفاع cy؟
func _touches(o: Dictionary, ds: float, dx: float, cy: float) -> bool:
	var y0 := rel_y()
	var h := height() if state == State.SLIDE or winging else BODY_H
	return Vector3(maxf(absf(ds) - HALF_D, 0.0), maxf(absf(dx) - BODY_X, 0.0), cy - clampf(cy, y0, y0 + h)).length() < hit_radius(o)


func roller_x(o: Dictionary, t: float) -> float:
	return o.cx + o.amp * sin(o.omega * t + o.phase)


## الارتفاع فوق سطح الطريق (بعد القفزات الكبيرة ينخفض السطح أمتارًا، والعوائق تقاس منه).
func rel_y() -> float:
	return y - track.base_h(s, x) if TrackData.is_kit() else y


func _check_obstacles() -> void:
	if t_invuln > 0.0:
		_pass_solid()
		return
	var h := height()
	var ps0 := s - HALF_D
	var ps1 := s + HALF_D
	var px0 := x - HALF_X
	var px1 := x + HALF_X
	var py0 := rel_y()
	var py1 := py0 + h
	for o in track.obs_near(s):
		if not o.alive or (phasing() and o.type in PHASE_TYPES):
			continue
		if o.type == "hammer":
			if absf(o.s - s) > 3.0:
				continue
			var head := hammer_head(o, time)
			if _touches(o, head.x - s, head.y - x, head.z):
				_knock("hammer", hammer_head(o, time + 0.04).y - head.y, x - head.y)
				return
			continue
		if o.type == "meteor":
			if absf(float(o.s) - s) < 2.2 and absf(float(o.x) - x) < float(o.radius) + 0.2:
				var md := VolcTrack.meteor_dt(o, time)
				if md <= 0.0 and md > -0.45 and y - track.deck_h(s, x) < 1.6:
					_knock("meteor", 0.0, x - float(o.x))
					return
			continue
		if o.type == "spikes":
			if ps1 > float(o.s0) and ps0 < float(o.s1) and px1 > float(o.x0) and px0 < float(o.x1) and py0 < 0.75 and DesertTrack.spike_k(o, time) > 0.42:
				_stumble("spikes")
				_vault()
				return
			continue
		if o.type == "door":
			if absf(float(o.s) - s) < 0.75 and absf(DesertTrack.door_x(o, time) - x) > DOOR_GAP - HALF_X * 0.7:
				_stumble("door")
				_block(DesertTrack.door_x(o, time) - x)
				return
			continue
		if o.type == "devil":
			if absf(float(o.s) - s) < 1.5 and absf(DesertTrack.devil_x(o, time) - x) < 1.7 and py0 < 2.0 and not flying:
				vy = 15.0
				y = maxf(y, track.deck_h(s, x) + 0.02)
				_grounded = false
				flying = true
				flutters = 1 if mounted else 0
				state = State.AIR
				t_boost = maxf(t_boost, 1.1)
				trick.emit("devil")
				return
			continue
		if o.type == "whirl":
			if _whirl_cd <= 0.0 and boating and absf(float(o.s) - s) < 1.6 and absf(float(o.x) - x) < 1.6 and py0 < 0.4:
				_whirl_cd = 1.2
				t_slow = maxf(t_slow, 0.75)
				var wd := signf(x - float(o.x))
				shove_v = (wd if wd != 0.0 else 1.0) * 9.0
				trick.emit("whirl")
			continue
		if o.type == "tram":
			if absf(float(o.s) - s) < 1.5 and absf(CityTrack.tram_x(o, time) - x) < TRAM_HALF + HALF_X * 0.7 and py0 < 3.0:
				_stumble("roller")
				_block(0.0)
				return
			continue
		if o.type == "ball":
			if _check_ball(o):
				_knock("ball", 0.0, x - float(o.x))
				return
			continue
		if o.type == "roller":
			if absf(o.s - s) > 2.5:
				continue
			if _touches(o, float(o.s) - s, roller_x(o, time) - x, float(o.radius)):
				_knock("roller", roller_x(o, time + 0.04) - roller_x(o, time), x - roller_x(o, time))
				return
			continue
		if ps1 < o.s0 or ps0 > o.s1:
			continue
		if o.type == "vine" and py0 < 2.6:      # قائمة الحاجز الواقفة على الطريق تعيق المنزلق أيضًا
			for px in o.posts:
				if absf(float(px) - x) < HALF_X + 0.2 and absf(float(o.s) - s) < 0.6:
					_stumble("log")
					t_halt = 0.12
					shove(1.0 if x >= float(px) else -1.0, 6.0)
					return
		if px1 < o.x0 or px0 > o.x1:
			continue
		if py1 < o.y0 or py0 > o.y1:
			continue
		if o.type == "crate":
			o.alive = false
			crates_broken += 1
			punch_hit.emit(o)
			if t_punch >= 0.0 and t_punch < 0.45:      # القبضة مرفوعة: تحطم الصندوق بلا تعثر
				continue
			if ability == "dino":
				speed *= 0.92
				trick.emit("trait")
				continue
		_stumble(o.type)
		if o.type == "log":
			_vault()
		elif o.type == "vine":
			t_halt = 0.12
		return


## تعثر بجذع أو أشواك: يتوقف لحظة ثم يتشقلب فوقها.
func _vault() -> void:
	if state != State.STUMBLE or carting or boating or hopping:
		return
	t_halt = 0.13
	vy = 9.0
	y = maxf(y, track.deck_h(s, x) + 0.002)
	_grounded = false


## باب أو ترام يسد الطريق: يقف عنده ويُدفع نحو الفتحة حتى يخلو الطريق.
func _block(side: float) -> void:
	if _held < 0.9:
		t_halt = maxf(t_halt, 0.10)
		if absf(side) > 0.05:
			shove_v = signf(side) * 9.0


## محمي بعد تعثر أو إصابة: لا يخسر مرة ثانية، لكنه لا يخترق شيئًا أيضًا — يقفز وينحني ويكسر ما أمامه من تلقاء نفسه.
func _pass_solid() -> void:
	if carting or boating or hopping or winging or flying or swing >= 0 or grind >= 0 or t_dash > 0.0 and phasing():
		return
	for o in track.obs_near(s):
		if not o.alive:
			continue
		if o.type == "door":
			if absf(float(o.s) - s) < 0.75 and absf(DesertTrack.door_x(o, time) - x) > DOOR_GAP - HALF_X * 0.7:
				_block(DesertTrack.door_x(o, time) - x)
			continue
		if o.type == "tram":
			if absf(float(o.s) - s) < 1.5 and absf(CityTrack.tram_x(o, time) - x) < TRAM_HALF + HALF_X * 0.7 and rel_y() < 3.0:
				_block(0.0)
			continue
		if not o.type in ["log", "vine", "crate", "spikes"] or x + HALF_X < float(o.x0) or x - HALF_X > float(o.x1):
			continue
		var d := float(o.s0) - s
		if d < -1.3 or d > speed * 0.15 + 0.5:
			continue
		if o.type == "crate":
			if d < HALF_D and rel_y() < float(o.y1):
				o.alive = false
				punch_hit.emit(o)
		elif o.type == "vine":
			if _grounded and state != State.STUMBLE:
				state = State.SLIDE
				t_slide = maxf(t_slide, 0.22)
		elif d > 0.0 and _grounded and (o.type == "log" or DesertTrack.spike_k(o, time + 0.15) > 0.2):
			vy = 8.6
			y = maxf(y, track.deck_h(s, x) + 0.002)
			_grounded = false
			if state != State.STUMBLE:
				state = State.AIR


## متعثر تحت حاجز معلق: ينحني (للعرض).
func ducking() -> bool:
	if state != State.STUMBLE or rel_y() > 0.5:
		return false
	for o in track.obs_near(s):
		if o.type == "vine" and o.alive and absf(float(o.s) - s) < 1.7 and x > float(o.x0) - HALF_X and x < float(o.x1) + HALF_X:
			return true
	return false


## إصابة من منافس: تعثّر قصير ثم حماية مؤقتة (لا تُصاب مرتين متتاليتين).
var last_hit := -99.0
var _hit_was := -99.0             # الضربة التي قبلها
var out := false                  # خرج في سباق الإقصاء


## ضُرب مرتين قبل قليل: يتركه الحاسوب وشأنه حتى يلتقط أنفاسه.
func battered() -> bool:
	return time - _hit_was < 11.0


func got_hit() -> void:
	_hit_was = last_hit
	last_hit = time
	t_item_safe = maxf(t_item_safe, 2.0)      # لا أداة فوق اللكمة مباشرة


## أُقصي عند بوابة: يختفي من السباق.
func eliminate() -> void:
	out = true
	state = State.FINISHED
	finish_time = time
	speed = 0.0
	lat_v = 0.0
	shove_v = 0.0
	item = ""
	t_roll = 0.0
	t_dash = 0.0
	t_boost = 0.0
	t_bubble = 0.0
	t_chili = 0.0

func is_down() -> bool:
	return down and state == State.STUMBLE and t_stumble > 0.12


## على قدميه فوق الطريق. على اللوح أو العربة أو القارب يترنح فقط، وبومبو أثقل من أن يسقط.
func can_fall() -> bool:
	return ability != "bombo" and not (flying or riding or carting or boating or mounted or hopping or winging or swing >= 0 or grind >= 0)


func take_hit() -> bool:
	if time < peace:
		return false
	if flying or t_invuln > 0.0 or state == State.FALLING or state == State.FINISHED or state == State.WAIT or shove_proof():
		return false
	if t_bubble > 0.0:
		t_bubble = 0.0
		t_invuln = 0.6
		cancel_punch()
		t_punch_cd = maxf(t_punch_cd, BLOCK_COOLDOWN)
		trick.emit("bubble")
		return false
	if ability == "arthur" and t_shield <= 0.0:
		_stumble("hit")
		cancel_punch()
		t_punch_cd = maxf(t_punch_cd, BLOCK_COOLDOWN)
		return false
	times_hit += 1
	got_hit()
	t_punch_cd = maxf(t_punch_cd, HIT_COOLDOWN)
	_stumble("down" if can_fall() else "hit")
	stumbles -= 1   # لا تُحسب ضمن عثرات المسار
	return true


## دفع جانبي معتدل (≈1 م بقوة 6): dir_sign = ±1 (+ لليمين).
func shove(dir_sign: float, strength := 6.0) -> void:
	if not shove_proof():
		shove_v = signf(dir_sign) * strength


func mark_rival_hit() -> void:
	rival_hit_now = true
	rival_hits += 1
	t_won = WON_TIME
	t_punch_cd = RIVAL_COOLDOWN


## سوسو: دفعة نارية بعد النهوض
func _rise() -> void:
	if ability == "sosu":
		t_boost = maxf(t_boost, 1.1)
		trick.emit("trait")


## لكمة رُفعت ولم تصل بعد.
func punching() -> bool:
	return t_wind > 0.0 or t_punch >= 0.0 and not _punch_resolved


## اللكمة الأسبق تفوز: من أُصيب أو تعثر قبل أن تصل قبضته تُلغى لكمته.
func cancel_punch() -> void:
	if not punching():
		return
	t_punch = -1.0
	t_wind = 0.0
	_punch_resolved = true
	super_punch = false
	punch_cancelled.emit()


## كتلة ثقيلة تصدمه: توقفه تقريبًا وتقذفه جانبًا مع حركتها، فلا يبدو كأنه مرّ من خلالها.
func _knock(kind: String, swing_v: float, side: float) -> void:
	var was := stumbles
	_stumble(kind)
	if stumbles == was:      # درعه صدّها
		return
	speed *= 0.5
	var dir := signf(swing_v) if absf(swing_v) > 0.05 else signf(side) if absf(side) > 0.05 else 1.0
	shove(dir, KNOCK_V)


func _stumble(kind: String) -> void:
	if ability == "arthur" and t_shield <= 0.0:
		t_shield = SHIELD_CD
		t_invuln = 0.9
		trick.emit("shield")
		return
	cancel_punch()
	focus = 0.0
	state = State.STUMBLE
	down = kind == "down"
	t_stumble = DOWN_TIME if down else STUMBLE_TIME * (0.5 if ability == "bombo" else 1.0)
	t_invuln = DOWN_TIME + 1.1 if down else INVULN_TIME
	t_slide = 0.0
	stumbles += 1
	speed *= 0.8 if down else 0.5      # الساقط يتدحرج بزخمه أمام من ضربه، فيراه كل من خلفه
	stumbled.emit(kind)


## يستعمل في الاختبارات: هل النقطة خالية من العقبات عند وقت معيّن؟
func hammer_clear(o: Dictionary, t: float, xx: float, yy: float, hh: float) -> bool:
	var head := hammer_head(o, t)
	return Vector2(maxf(absf(head.y - xx) - BODY_X, 0.0), head.z - clampf(head.z, yy, yy + hh)).length() >= hit_radius(o) + 0.02


# ------------------------------------------------------------------ نسخة متسابق يحاكيه هاتف آخر
## تصل حالته ~30 مرة في الثانية؛ بينها نتوقع موضعه من سرعته، والفرق عند وصول الحالة التالية يذوب بنعومة.
var puppet := false
var _np := Vector3.ZERO          # الموضع المتوقع: (s، x، y)
var _nv := Vector3.ZERO          # سرعته الفعلية على المحاور الثلاثة
var _ne := Vector3.ZERO          # خطأ العرض الذي يذوب
var _n_age := 0.0                # عمر آخر حالة
var _n_was := Vector3(-99, 0, 0)
const NET_KEEP := 0.35           # أقصى زمن نتوقع فيه قبل أن نبطئه
const NET_SNAP := 7.0            # فرق أكبر من هذا يُصحَّح فورًا
const NET_F := ["s", "x", "y", "vy", "speed", "lat_v", "shove_v", "t_dash", "t_boost", "t_invuln", "t_slow", "t_slip", "t_bubble", "t_chili", "t_stumble", "t_surf", "t_shield", "focus", "glow", "t_trick", "t_hop", "t_roll", "swing_x", "finish_time"]
const NET_I := ["state", "lap", "lane", "cart_lane", "wing_lv", "swing", "grind", "hop_i", "hop_row", "trick_k", "trick_n", "coins_got"]
const NET_B := ["riding", "flying", "carting", "mounted", "hopping", "boating", "winging", "rescue", "super_punch", "_grounded", "hop_big", "surfed", "_snap"]


## سرعته الفعلية في هذه الخطوة (تشمل المسارات والدفع والجسور).
func net_track(dt: float) -> void:
	var now := Vector3(s, x, y)
	var d := now - _n_was
	if dt > 0.0001 and absf(d.x) < 4.0:      # الانتقال بين طريقين ليس حركة
		_nv = _nv.lerp(d / dt, 0.6)
	_n_was = now


func net_pack(t: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([t, _nv.x, _nv.y, _nv.z])
	for k in NET_F:
		out.append(float(get(k)))
	for k in NET_I:
		out.append(float(get(k)))
	var bits := 0
	for q in range(NET_B.size()):
		if get(NET_B[q]):
			bits |= 1 << q
	out.append(float(bits))
	return out


func net_apply(p: PackedFloat32Array, t_now: float) -> void:
	if out:
		return
	if p.size() != 5 + NET_F.size() + NET_I.size() or not is_finite(p[4]) or not is_finite(p[5]) or not is_finite(p[6]):
		return
	var seen := Vector3(s, x, y)
	var q := 4
	for k in NET_F:
		set(k, p[q])
		q += 1
	for k in NET_I:
		set(k, int(p[q]))
		q += 1
	var bits := int(p[q])
	for b in range(NET_B.size()):
		set(NET_B[b], (bits & (1 << b)) != 0)
	state = clampi(state, 0, State.size() - 1)
	s = clampf(s, 0.0, TrackData.BR * (track.branches.size() + 2.0))
	_np = Vector3(s, x, y)
	_nv = Vector3(clampf(p[1], -5.0, 60.0), clampf(p[2], -20.0, 20.0), clampf(p[3], -40.0, 40.0))
	_n_age = 0.0
	_net_ahead(clampf(t_now - p[0], 0.0, NET_KEEP))
	_ne = seen - _np
	if absf(_ne.x) > NET_SNAP or absf(_ne.y) > NET_SNAP or absf(_ne.z) > NET_SNAP:
		_ne = Vector3.ZERO
	_net_show()


func _net_free() -> bool:
	return not _grounded and not (hopping or winging or rescue or boating or swing >= 0 or grind >= 0)


func _net_ahead(dt: float) -> void:
	_n_age += dt
	if _n_age > NET_KEEP:      # انقطع الإرسال: يتباطأ بدل أن ينطلق بلا نهاية
		_nv *= exp(-2.5 * dt)
	_np.x += _nv.x * dt
	_np.y += _nv.y * dt
	_nv.y *= exp(-5.0 * dt)
	if _net_free():
		_nv.z -= GRAVITY * (SNAP if _snap else 1.0) * dt
	_np.z += _nv.z * dt
	if _np.x >= TrackData.BR:      # بلغ نهاية الطريق البديل
		var k := TrackData.br_of(_np.x)
		if k < track.branches.size():
			var b: Dictionary = track.branches[k]
			var l := fposmod(_np.x, TrackData.BR)
			if l >= float(b.len):
				_np.x = float(b.s1) + l - float(b.len)
				_np.y += float(b.x1)


func _net_show() -> void:
	s = _np.x + _ne.x
	x = _np.y + _ne.y
	if _np.x >= TrackData.BR:
		s = maxf(s, TrackData.BR * floorf(_np.x / TrackData.BR))
	elif s >= TrackData.BR:
		s = _np.x
	if _grounded and state != State.FALLING:
		y = track.deck_h(s, x)
		_np.z = y
		_ne.z = 0.0
	else:
		y = _np.z + _ne.z
		if state != State.FALLING and track.solid_at(s, x):
			y = maxf(y, track.deck_h(s, x))


func net_step(dt: float) -> void:
	if out:
		return
	time += dt
	track.now = time
	for k in ["t_wind", "t_dash", "t_boost", "t_invuln", "t_slow", "t_slip", "t_bubble", "t_chili", "t_stumble", "t_surf", "t_hop"]:
		set(k, maxf(float(get(k)) - dt, 0.0))
	if t_trick >= 0.0:
		t_trick = minf(t_trick + dt, TRICK_TIME)
	shove_v = move_toward(shove_v, 0.0, SHOVE_DECAY * dt)
	_net_ahead(dt)
	_ne *= exp(-9.0 * dt)
	_net_show()


func net_place(ps: float, px: float) -> void:
	if is_finite(ps) and is_finite(px) and absf(ps - s) < NET_SNAP:
		_ne.x += ps - s
		_ne.y += px - x
		_net_show()


## يعود متسابقًا كاملًا يحاكيه هذا الهاتف: إن كان في وضع خاص (جو، كرمة، سكة) تحمله فقاعة الإنقاذ إلى أرض صلبة.
func net_release() -> void:
	puppet = false
	lanes = false
	input.clear_events()
	if state == State.FINISHED or state == State.WAIT:
		return
	var easy := _grounded and state in [State.RUN, State.SLIDE, State.STUMBLE] and not (hopping or winging or boating or swing >= 0 or grind >= 0) and track.solid_at(s, x)
	t_punch = -1.0
	_punch_resolved = true
	_respawn_s = s
	if easy:
		state = State.RUN
		return
	hopping = false
	swing = -1
	grind = -1
	flying = false
	_hop_back = false
	state = State.FALLING
	_begin_rescue()
