extends Node3D
## 카메라, 빛, 마우스, 한 판의 순서

const K := preload("res://scripts/kit.gd")
const Game := preload("res://scripts/game.gd")
const Machine := preload("res://scripts/machine.gd")
const Money := preload("res://scripts/money.gd")
const Ui := preload("res://scripts/ui.gd")
const Sound := preload("res://scripts/sound.gd")
const AT := Vector3(0, 0, -1.8)
const EYE := Vector3(0, 3.0, 4.4)
const LOOK := Vector3(0, 1.05, -1.0)
const SAVE := "user://save.json"

var saving := true
var game := Game.new()
var machine := Machine.new()
var money := Money.new()
var ui := Ui.new()
var sound := Sound.new()
var cam := Camera3D.new()
var env := Environment.new()
var key := SpotLight3D.new()
var tint := OmniLight3D.new()
var rays: MeshInstance3D
var confetti := CPUParticles3D.new()
var dust := CPUParticles3D.new()
var wind := CPUParticles3D.new()
var busy := false ## 릴이 돌거나 결과를 보여 주는 중
var out := {}
var revealed := false ## 이번 판의 결과를 화면에 보였는지
var mouse := Vector2.ZERO
var held := false
var over_floor := false
var broom_at := Vector3(0, 0, 0)
var broom_speed := 0.0
var kick := 0.0
var zoom := 0.0
var bad := 0.0
var good := 0.0
var count_from := 0.0
var count_to := 0
var count_t := -1.0
var told_sweep := false
var told_keep := false
var heart_t := 0.0
var coin_run := 0 ## 이어서 담은 조각 수: 소리가 점점 높아진다
var coin_t := 0.0
var last_step := 0
var t := 0.0


func _ready() -> void:
	_room()
	machine.position = AT
	add_child(machine)
	money.mouth = AT + Machine.MOUTH
	add_child(money)
	_effects()
	add_child(sound)
	add_child(ui)
	ui.spin_pressed.connect(spin)
	ui.bet_pressed.connect(set_bet)
	ui.restart_pressed.connect(restart)
	ui.option.connect(_option)
	machine.stopped.connect(_stopped)
	money.got.connect(_got)
	money.clinked.connect(func(k): sound.play("clink", minf(0.0, k * 2.0 - 8.0)))
	_load()
	machine.show_at(game.stops)
	machine.goal = game.stops.duplicate()
	money.lay(game.ground, game.bet)
	ui.shown = game.ground
	idle_board()
	get_window().title = "슬롯 머신"


func _room() -> void:
	var floor_tile := K.tex("floor", 0.55, 0.0, 0.6, Color(0.75, 1.0, 1.05))
	K.box(self, Vector3(14, 0.2, 9), floor_tile, Vector3(0, -0.1, -0.5)) 
	var wall := K.tex("wall", 0.4, 0.0, 0.9, Color(0.34, 0.5, 0.56))
	K.box(self, Vector3(14, 7, 0.2), wall, Vector3(0, 3.5, -2.98))
	for x in [-5.0, 5.0]: K.box(self, Vector3(0.2, 7, 9), wall, Vector3(x, 3.5, -0.5))
	K.box(self, Vector3(14, 0.3, 0.06), K.tex("wood", 0.8, 0, 0.7, Color(0.7, 0.55, 0.5)), Vector3(0, 0.15, -2.86))
	# 돈이 굴러 나가지 않는 나무 턱과 앞쪽 돈통
	var wood := K.tex("wood", 0.9, 0.0, 0.7)
	for x in [-1, 1]: K.box(self, Vector3(0.1, 0.16, 2.5), wood, Vector3(x * (Money.SIDE + 0.05), 0.08, Money.LINE - 1.2))
	K.box(self, Vector3(Money.SIDE * 2, 0.006, 0.07), K.flat(Color("ffcc2e"), 0, 0.8), Vector3(0, 0.003, Money.LINE - 0.06))
	K.box(self, Vector3(Money.SIDE * 2 + 0.2, 0.01, 0.5), K.flat(Color("0b0709"), 0, 1), Vector3(0, 0.004, Money.LINE + 0.24))
	K.box(self, Vector3(Money.SIDE * 2 + 0.2, 0.08, 0.06), wood, Vector3(0, 0.04, Money.LINE + 0.5))
	var l := K.label(self, "내 돈통", 0.17, Color("ffe08a"), Vector3(0, 0.014, Money.LINE + 0.19), Vector3(-90, 0, 0))
	l.outline_size = 0
	K.spot(self, "floor", Vector3(Money.SIDE * 2 + 0.6, 0.02, 3.2), Vector3(0, -0.01, -0.45))
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.8)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	key.position = Vector3(-1.4, 5.0, 2.6)
	key.light_color = Color(1.0, 0.9, 0.75)
	key.light_energy = 9.0
	key.spot_range = 12.0
	key.spot_angle = 38.0
	key.spot_angle_attenuation = 0.6
	key.shadow_enabled = true
	key.shadow_blur = 1.4
	add_child(key)
	key.look_at(Vector3(0, 0.7, -1.3))
	tint.position = Vector3(0, 2.6, 0.2)
	tint.omni_range = 7.0
	tint.light_energy = 0.0
	add_child(tint)
	var side := OmniLight3D.new()
	side.position = Vector3(3.2, 2.4, 0.2)
	side.light_color = Color(0.4, 0.75, 1.0)
	side.light_energy = 1.3
	side.omni_range = 6.5
	add_child(side)
	cam.fov = 46
	cam.position = EYE
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.look_at(LOOK)


func _effects() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/party.gdshader")
	rays = K.plane(self, Vector2(9, 9), m, Vector3(0, 1.9, -2.84))
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.vertex_color_use_as_albedo = true
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = cm
	confetti.mesh = q
	confetti.emitting = false
	confetti.one_shot = true
	confetti.explosiveness = 0.75
	confetti.lifetime = 3.4
	confetti.position = Vector3(0, 2.7, -1.6)
	confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	confetti.emission_box_extents = Vector3(1.3, 0.2, 0.1)
	confetti.direction = Vector3(0, 1, 0.5)
	confetti.spread = 65
	confetti.initial_velocity_min = 2.0
	confetti.initial_velocity_max = 5.5
	confetti.gravity = Vector3(0, -3.2, 0)
	confetti.damping_min = 0.6
	confetti.damping_max = 1.4
	confetti.angular_velocity_min = -400
	confetti.angular_velocity_max = 400
	confetti.particle_flag_rotate_y = true
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = [0, 0.2, 0.4, 0.6, 0.8]
	g.colors = [Color("ffd23c"), Color("ff4b5c"), Color("4cc9f0"), Color("7ae582"), Color("ffffff")]
	confetti.color_initial_ramp = g
	add_child(confetti)
	# 입으로 빨려 드는 바람 줄기
	var s := BoxMesh.new()
	s.size = Vector3(0.012, 0.34, 0.012)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(1, 0.75, 0.68, 0.45)
	s.material = wm
	wind.mesh = s
	wind.amount = 130
	wind.lifetime = 0.55
	wind.emitting = false
	wind.local_coords = true
	wind.position = money_mouth()
	wind.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	wind.emission_sphere_radius = 1.9
	wind.gravity = Vector3.ZERO
	wind.radial_accel_min = -13
	wind.radial_accel_max = -10
	wind.initial_velocity_min = 0.1
	wind.initial_velocity_max = 0.2
	wind.particle_flag_align_y = true
	add_child(wind)
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 0.06
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("6b5a58")
	b.material = dm
	dust.mesh = b
	dust.amount = 40
	dust.lifetime = 1.1
	dust.one_shot = true
	dust.explosiveness = 1.0
	dust.emitting = false
	dust.position = money_mouth()
	dust.direction = Vector3(0, 0.5, 1)
	dust.spread = 50
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 3.4
	dust.gravity = Vector3(0, -3, 0)
	dust.scale_amount_min = 0.3
	add_child(dust)


func money_mouth() -> Vector3: return AT + Machine.MOUTH


func idle_board() -> void:
	var k := Game.step_of(game.ground, game.bet)
	machine.step = k
	machine.say("%d배" % Game.STEPS[k][1], "다음 당첨금", Machine.STEP_COLOR[k])


func can_act() -> bool: return not busy and not money.busy() and ui.open == "" and game.over == ""


## 화면에 보여 줄 바닥 돈: 결과가 나오기 전에는 돌리기 전의 돈, 빨려 들어가는 동안은 남은 돈
func visible_ground() -> int:
	if not busy: return game.ground
	return money.total() if money.suck_t >= 0.0 or revealed else int(out.get("had", 0))


func set_bet(v: int) -> void:
	if not can_act() or v > game.purse: return
	game.bet = v
	sound.play("click")
	last_step = Game.step_of(game.ground, v)
	idle_board()


func spin() -> void:
	if not can_act(): return
	if not game.can_spin():
		sound.play("no")
		return
	busy = true
	revealed = false
	held = false
	count_t = -1.0
	good = 0.0
	machine.set_mood("")
	var had := game.ground
	out = game.spin()
	out.had = had
	save()
	sound.play("latch", -12.0)
	sound.play("spin")
	machine.say("%d배" % out.mult, "이번 당첨금", Machine.STEP_COLOR[machine.step])
	machine.start(game.stops, had > 0)


func _stopped(r: int) -> void:
	sound.play("stop", 3.0, 1.0 + r * 0.12)
	sound.play("thunk", -14.0)
	kick = maxf(kick, 0.12)
	if r == 1 and machine.tense: sound.play("beep" if machine.tense == "good" else "siren", -4.0)
	if r == 2: _result.call_deferred()


func _result() -> void:
	var mine := out
	await _wait(0.28)
	if out != mine: return
	if out.drain:
		await _drain()
		if out != mine: return
		machine.clear_marks()
	if out.win > 0: _win()
	elif not out.drain: sound.play("blank")
	if out.win == 0: idle_board()
	busy = false
	_step_sound()
	fit()
	save()


func _wait(s: float) -> void: await get_tree().create_timer(s, true, true).timeout


## 당첨: 클수록 더 많은 돈, 더 큰 빛과 소리
func _win() -> void:
	var ratio: float = float(out.win) / game.bet
	var lv := 0
	for x in [5, 30, 100]: lv += int(ratio >= x)
	machine.mark(out.lines, false)
	machine.set_mood("win", lv)
	var time := money.pour(out.win, ratio)
	count_from = 0
	count_to = out.win
	count_t = 0.0
	var l := ui.get_meta("calm", false) as bool
	good = [0.0, 0.35, 0.7, 1.0][lv] * (0.45 if l else 1.0)
	kick = maxf(kick, [0.1, 0.25, 0.5, 0.9][lv] * (0.4 if l else 1.0))
	sound.play(["hit", "big", "fan3", "fan4"][lv])
	if lv >= 2: sound.play("jack")
	sound.play("pour%d" % mini(2, lv))
	if lv >= 1:
		confetti.amount = [1, 40, 130, 320][lv] / (3 if l else 1)
		confetti.restart()
	var mine := out
	get_tree().create_timer(maxf(1.6, time + [0.6, 1.0, 2.0, 3.5][lv])).timeout.connect(func():
		if out == mine and not busy and game.over == "": _calm())


func _calm() -> void:
	count_t = -1.0
	good = 0.0
	machine.set_mood("")
	machine.clear_marks()
	idle_board()


## 청소기 셋: 바닥 돈이 모두 빨려 들어간다
func _drain() -> void:
	machine.mark([] as Array[int], true)
	machine.set_mood("bad")
	machine.say("청소기!", "바닥 돈이 빨려 들어가요", Color("ff6a50"))
	sound.play("siren")
	if out.gone == 0:
		machine.say("빈 바닥", "잃은 돈이 없어요", Color("fff0c8"))
		await _wait(1.0)
		machine.set_mood("")
		return
	var size := clampf(float(out.gone) / game.bet / 30.0, 0.35, 1.0)
	bad = 1.0
	await _wait(0.75)
	revealed = true
	sound.play("wind", 2.0)
	sound.play("down", -2.0)
	wind.emitting = true
	zoom = size
	money.suck()
	count_from = 0
	count_to = -int(out.gone)
	count_t = 0.0
	while money.suck_t >= 0.0:
		kick = maxf(kick, 0.3 * size)
		await get_tree().physics_frame
	wind.emitting = false
	sound.play("slam", 2.0)
	sound.play("off", -6.0)
	dust.restart()
	kick = 1.0 * size
	zoom = 0.0
	machine.say(Game.won(-out.gone), "청소기가 가져갔어요", Color("ff6a50"))
	count_t = -1.0
	await _wait(1.3)
	bad = 0.0
	machine.set_mood("")


func _step_sound() -> void:
	var k := Game.step_of(game.ground, game.bet)
	if k > last_step: sound.play("up", 0.0, 0.8 + k * 0.15)
	last_step = k


func _got(v: int) -> void:
	game.take(v)
	coin_run = coin_run + 1 if coin_t > 0 else 0
	coin_t = 0.5
	if coin_run % 2 == 0: sound.play("coin", -3.0, 1.0 + minf(coin_run, 60) * 0.012)
	told_sweep = true
	if machine.mood == "": idle_board()
	last_step = Game.step_of(game.ground, game.bet)


func fit() -> void:
	var b := game.bet
	game.fit_bet()
	if b != game.bet and machine.mood == "": idle_board()
	last_step = Game.step_of(game.ground, game.bet)


func _finish() -> void:
	game.check()
	if game.over == "": return
	held = false
	save()
	if game.over == "win":
		machine.set_mood("win", 3)
		machine.say("목표 달성", Game.won(Game.GOAL))
		good = 1.0
		sound.play("fan4")
		confetti.amount = 320
		confetti.restart()
		await _wait(1.8)
	else:
		sound.play("off")
		await _wait(0.8)
	if game.over: ui.show_end(game)


func restart() -> void:
	out = {}
	busy = false
	held = false
	bad = 0.0
	good = 0.0
	zoom = 0.0
	count_t = -1.0
	wind.emitting = false
	machine.spin_t = -1.0
	for m in machine.mats: m.set_shader_parameter("blur", 0.0)
	machine.goal = game.stops.duplicate()
	money.clear()
	game.restart()
	machine.set_mood("")
	machine.clear_marks()
	last_step = 0
	idle_board()
	ui.close()
	save()


func _option(k: String) -> void:
	match k:
		"mute":
			sound.mute = not sound.mute
			ui.set_meta("mute", sound.mute)
		"calm":
			ui.set_meta("calm", not ui.get_meta("calm", false))
			machine.calm = ui.get_meta("calm")
		"full": _full()
		"quit":
			save()
			get_tree().quit()
	save()


func _full() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and can_sweep():
			if _spot() == "spin": spin()
			else: held = true
		elif not e.pressed: held = false
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_ENTER: spin()
			KEY_F11: _full()
			KEY_ESCAPE:
				if ui.open == "menu": ui.close()
				else: ui.show_menu()


## 릴이 도는 동안에는 쓸 수 없다. 멈춘 뒤 돈이 쏟아지는 중에는 된다
func can_sweep() -> bool: return not busy and ui.open == "" and game.over == ""


func _spot() -> String:
	var from := cam.project_ray_origin(mouse)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(mouse) * 20.0, 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.collider.get_meta("id") if h else ""


func _physics_process(dt: float) -> void:
	if not can_sweep(): held = false
	if held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not has_meta("test"): held = false
	var n := cam.project_ray_normal(mouse)
	var aim := broom_at
	over_floor = n.y < -0.05 and can_sweep()
	if over_floor:
		var p := cam.global_position + n * (-cam.global_position.y / n.y)
		over_floor = p.z > Money.BACK - 0.1
		aim = Vector3(clampf(p.x, -Money.SIDE + Money.BRUSH / 2, Money.SIDE - Money.BRUSH / 2), 0, clampf(p.z, Money.BACK + 0.12, Money.LINE + 0.22))
	money.sweeping = held
	if held:
		var was := broom_at
		broom_at = broom_at.move_toward(aim, 7.0 * dt)
		var vel := (broom_at - was) / dt
		var parts := maxi(1, ceili(was.distance_to(broom_at) / 0.1))
		for i in parts: money.sweep(was.lerp(broom_at, (i + 1.0) / parts), vel)
		broom_speed = lerpf(broom_speed, vel.length() / 5.0, 0.3)
	else:
		broom_at = aim
		broom_speed = 0.0
	sound.scratch(clampf(broom_speed, 0, 1))
	if can_act() and not held and money.falling.is_empty(): _finish_check()


func _finish_check() -> void:
	if game.purse >= Game.GOAL or (game.purse < Game.BETS[0] and game.ground == 0): _finish()


func _process(dt: float) -> void:
	t += dt
	coin_t -= dt
	if count_t >= 0.0:
		count_t += dt
		var v := int(count_to * (1.0 - pow(1.0 - clampf(count_t / (1.5 if count_to > 0 else 2.0), 0, 1), 2.5)))
		machine.say(Game.won(v), _win_text() if count_to > 0 else "청소기가 빨아들이는 중", Color("ffd84a") if count_to > 0 else Color("ff6a50"))
	# 세 번째 릴을 기다릴 때
	if machine.waiting():
		if machine.tense == "bad": machine.say("위험!", "청소기 하나만 더 나오면 다 사라져요", Color("ff6a50"))
		else: machine.say("하나만 더!", "%d배 짜리가 둘 맞았어요" % machine.hope, Color("ffd84a"))
		heart_t -= dt
		if heart_t <= 0:
			heart_t = 0.46
			sound.play("heart", 4.0)
	else: heart_t = 0.0
	var wait_bad := machine.waiting() and machine.tense == "bad"
	var wait_good := machine.waiting() and machine.tense == "good"
	env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.14 if bad > 0 or wait_bad or wait_good else 0.42, 1.0 - exp(-dt * 6.0))
	key.light_energy = lerpf(key.light_energy, 2.2 if bad > 0 else 3.6 if wait_bad or wait_good else 9.0, 1.0 - exp(-dt * 6.0))
	var c := Color("ff2010") if bad > 0 or wait_bad else Color("ffc23c")
	if good >= 0.7: c = Color.from_hsv(fposmod(t * 0.3, 1.0), 0.6, 1.0)
	tint.light_color = c
	tint.light_energy = lerpf(tint.light_energy, 3.2 if bad > 0 else 1.6 if wait_bad or wait_good else good * 2.4, 1.0 - exp(-dt * 7.0))
	var m: ShaderMaterial = rays.material_override
	m.set_shader_parameter("power", lerpf(m.get_shader_parameter("power") if m.get_shader_parameter("power") != null else 0.0, good * 0.55, 1.0 - exp(-dt * 5.0)))
	m.set_shader_parameter("spin", t * 1.5)
	m.set_shader_parameter("hole", 0.18)
	m.set_shader_parameter("rainbow", 1.0 if good >= 0.7 else 0.0)
	m.set_shader_parameter("hue", t * 0.2)
	ui.flash_edge(c, lerpf(ui.edge.material.get_shader_parameter("power") if ui.edge.material.get_shader_parameter("power") != null else 0.0, 0.85 if bad > 0 else 0.5 if wait_bad else 0.0, 1.0 - exp(-dt * 6.0)))
	# 카메라
	kick = move_toward(kick, 0.0, dt * 1.6)
	var near := zoom * 0.5 if bad > 0 else 0.22 if wait_bad or wait_good else 0.0
	var goal := EYE.lerp(Vector3(0, 1.7, 1.4), near * 0.55)
	set_meta("eye", (get_meta("eye", EYE) as Vector3).lerp(goal, 1.0 - exp(-dt * 4.0)))
	cam.position = get_meta("eye") + Vector3(sin(t * 61.0), cos(t * 53.0), 0) * kick * kick * 0.06
	cam.look_at(LOOK + Vector3(sin(t * 47.0), cos(t * 59.0), 0) * kick * kick * 0.03)
	# 빗자루
	money.broom.visible = can_sweep() and over_floor and (held or game.ground > 0)
	money.broom.position = broom_at + Vector3(0, 0.0 if held else 0.16, 0)
	money.broom.rotation.x = clampf(broom_speed, 0, 1) * 0.12
	ui.sync(game, visible_ground(), can_act(), dt)
	_hint()


func _win_text() -> String:
	return "거는 돈의 %d배" % out.pay if out.mult == 1 else "%d배 × 바닥 돈 %d배" % [out.pay, out.mult]


func _hint() -> void:
	var s := ""
	if ui.open or game.over: pass
	elif busy or money.busy():
		pass
	elif not game.can_spin(): s = "걸 돈이 모자라요.\n바닥 돈을 쓸어 담으세요" if game.ground > 0 else ""
	elif game.ground > 0 and not told_sweep: s = "바닥 돈은 아직 내 돈이\n아니에요. 마우스를 누른 채\n아래로 쓸어 담으세요"
	elif game.ground > 0 and not told_keep:
		s = "쓸지 않고 돌리면\n다음 당첨금이 커져요.\n대신 청소기 셋이면\n다 사라져요"
		if game.mult() >= 3 or game.spins > 25: told_keep = true
	elif game.spins == 0: s = "스페이스나 돌리기 단추를\n누르세요"
	ui.say(s)


func save() -> void:
	if not saving: return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		var d := game.pack()
		d.mute = sound.mute
		d.calm = ui.get_meta("calm", false)
		d.told = told_sweep and told_keep
		f.store_string(JSON.stringify(d))


func _load() -> void:
	if not saving or not FileAccess.file_exists(SAVE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary: return
	game.unpack(d)
	sound.mute = bool(d.get("mute", false))
	ui.set_meta("mute", sound.mute)
	ui.set_meta("calm", bool(d.get("calm", false)))
	machine.calm = ui.get_meta("calm")
	told_sweep = bool(d.get("told", false))
	told_keep = told_sweep
	last_step = Game.step_of(game.ground, game.bet)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: save()
