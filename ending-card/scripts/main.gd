extends Node3D
## 카메라, 마우스, 그리고 규칙(game)과 화면을 잇는 곳

const S := preload("res://scripts/settings.gd")
const Game := preload("res://scripts/game.gd")
const Room := preload("res://scripts/room.gd")
const Pile := preload("res://scripts/pile.gd")
const Stage := preload("res://scripts/stage.gd")
const Ui := preload("res://scripts/ui.gd")
const Models := preload("res://scripts/models.gd")
const Sound := preload("res://scripts/sound.gd")
const LENS := 0.36
const COIL := 0.2
const BITS := [Color(0.85, 0.83, 0.76), Color(0.25, 0.8, 0.55), Color(0.75, 0.4, 1.0), Color(1.0, 0.75, 0.15), Color.WHITE]

var game := Game.new()
var room := Room.new()
var pile := Pile.new()
var stage := Stage.new()
var ui := Ui.new()
var sound := Sound.new()
var cam := Camera3D.new()
var lens := Node3D.new()
var coil := Node3D.new()
var saving := true
var trial := false ## 시험용 팩 수로 하는 중
var mouse := Vector2(-50, -50)
var down := false
var from := Vector2.ZERO
var grab := false ## 손에 든 팩을 끌고 있음
var rake := false
var rake_y := 0.1
var hand := Vector3.INF
var hand_old := Vector3.INF
var trail := [] ## 최근 마우스 자리 [시각, 자리]
var t := 0.0
var pour := 0.0
var auto_bank := 0.0
var auto_sound := 0.0
var save_t := 0.0
var lost_t := -1.0
var raked := false ## 한 번이라도 헤집어 봤는지
var thrown := 0
var beep_t := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().auto_accept_quit = false
	S.setup()
	add_child(sound)
	add_child(room)
	add_child(pile)
	cam.position = Vector3(0, 2.34, 2.02)
	cam.rotation_degrees.x = -44
	cam.fov = 56
	cam.near = 0.1
	add_child(cam)
	cam.add_child(stage)
	stage.sound = sound
	lens = Models.make(1)
	lens.scale = Vector3.ONE * LENS
	coil = Models.make(2)
	coil.scale = Vector3.ONE * COIL
	add_child(lens)
	add_child(coil)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui.main = self
	layer.add_child(ui)
	stage.turned.connect(func(v: int): if v > 0: sound.play("coin" if v < 400 else "cash"))
	stage.burst.connect(_burst)
	stage.ending.connect(_found)
	var o: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://options.json")) if FileAccess.file_exists("user://options.json") else null
	if o is Dictionary and saving:
		sound.mute = o.get("mute", false)
		trial = o.get("trial", false)
	load_game()


# ---------- 저장 ----------

func size_now() -> int: return S.whole("시험용 팩 수" if trial else "전체 팩 수")
func path() -> String: return "user://save_%s.json" % ("test" if trial else "main")


func load_game() -> void:
	_clear()
	var ok := false
	if saving and FileAccess.file_exists(path()):
		ok = game.restore(JSON.parse_string(FileAccess.get_file_as_string(path())))
	if not ok: game.start(size_now())
	room.set_full(float(game.hidden) / game.total)
	if game.over == "found": _found()
	elif game.over == "lost": lost_t = 2.2
	room.burst = 160


func save() -> void:
	save_t = 0.0
	if not saving: return
	_write(path(), game.dump())
	_write("user://options.json", {mute = sound.mute, trial = trial})


func _write(p: String, d: Dictionary) -> void:
	var f := FileAccess.open(p + ".new", FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(p + ".new"), ProjectSettings.globalize_path(p))


func _clear() -> void:
	stage.clear()
	pile.clear()
	room.clear()
	ui.close()
	ui.news.visible = false
	lost_t = -1.0
	auto_bank = 0.0
	pour = 0.0
	down = false
	grab = false
	rake = false


func restart() -> void:
	_clear()
	game.start(size_now())
	room.set_full(1.0)
	room.burst = 160
	save()


func switch_mode() -> void:
	save()
	trial = not trial
	load_game()
	save()


func set_mute(m: bool) -> void:
	sound.mute = m
	save()


func quit() -> void:
	save()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: quit()


# ---------- 상점 ----------

func cash() -> int: return game.money - stage.unseen()


func press_tool(i: int) -> void:
	if game.over: return
	if game.tools > i:
		game.off[i] = not game.off[i]
		sound.play("click")
	elif game.buy(i, cash()):
		sound.play("jack")
		sound.play("pour1")
		room.burst += [150, 260, 400, 600][i]
		room.kick = [0.15, 0.25, 0.35, 0.6][i]
	else: sound.play("no")
	save()


# ---------- 마우스 ----------

func ray() -> Array: return [cam.project_ray_origin(mouse), cam.project_ray_normal(mouse)]


func spot() -> String:
	var r := ray()
	var q := PhysicsRayQueryParameters3D.create(r[0], r[0] + r[1] * 9.0, 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.collider.get_meta("id") if h else ""


func pack_at() -> RigidBody3D:
	var r := ray()
	var h := pile.under(r[0], r[1])
	return h.collider if h and h.collider is RigidBody3D else null


func on_plane(y: float) -> Vector3:
	var r := ray()
	if r[1].y > -0.05: return Vector3.INF
	return r[0] + r[1] * ((y - r[0].y) / r[1].y)


## 무대의 z만큼 앞에서 화면 1점이 몇 m인지
func per_px(z: float) -> float: return 2.0 * tan(deg_to_rad(cam.fov / 2)) * z / get_viewport().get_visible_rect().size.y


func on_held() -> bool:
	for i in stage.held.size():
		var at := stage.place(i).origin
		var o := cam.unproject_position(cam.global_transform * at)
		var px := per_px(-at.z)
		if absf(mouse.x - o.x) < 0.14 / px and absf(mouse.y - o.y) < 0.21 / px: return true
	return false


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse = e.position
		_move()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = e.position
		if e.pressed: _press()
		else: _release()
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			if ui.open == "menu" or ui.open == "ask": ui.close()
			elif ui.open == "":
				if stage.held: put_back()
				else: ui.show_menu()
		elif e.keycode == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _press() -> void:
	if ui.open or game.over: return
	down = true
	from = mouse
	trail = [[t, mouse]]
	if stage.busy(): return
	if stage.held:
		if on_held():
			grab = true
			return
		var s := spot()
		if s:
			throw(s)
			down = false
			return
		put_back()
	var r := ray()
	var h := pile.under(r[0], r[1])
	if h: rake_y = clampf(h.position.y, 0.02, 0.5)
	hand = on_plane(rake_y)
	hand_old = hand


func _move() -> void:
	if not down: return
	trail.append([t, mouse])
	while trail.size() > 2 and t - trail[0][0] > 0.1: trail.pop_front()
	var far := mouse.distance_to(from) > 8.0
	if grab:
		if far: stage.dragging = true
		if stage.dragging: stage.drag = (mouse - from) * per_px(0.95) * Vector2(1, -1)
	elif far and not stage.busy() and stage.held.is_empty():
		if not rake: hand_old = on_plane(rake_y)
		rake = true


func _release() -> void:
	if not down: return
	down = false
	if rake:
		rake = false
		raked = true
		return
	if grab:
		grab = false
		if not stage.dragging:
			stage.turn()
			sound.play("swish")
			return
		stage.dragging = false
		var w := get_viewport().get_visible_rect().size
		var v: Vector2 = (mouse - trail[0][1]) / maxf(0.016, t - trail[0][0])
		var at := mouse.x / w.x
		if absf(v.x) > 700.0 and absf(v.x) > absf(v.y) * 0.8: throw("sell" if v.x < 0 else "open")
		elif at < 0.27: throw("sell")
		elif at > 0.73: throw("open")
		elif stage.drag.y < -0.24: put_back()
		return
	if stage.busy() or game.over or ui.open or mouse.distance_to(from) > 8.0: return
	var b := pack_at()
	if b: pick(b)


func pick(b: RigidBody3D) -> void:
	var n := S.whole("큰 손이 집는 팩") if game.has(0) else 1
	var list := []
	for x in pile.near(b, n):
		var at: Transform3D = cam.global_transform.affine_inverse() * x.global_transform
		var fold: float = x.get_meta("fold")
		list.append({x = at, fold = fold, p = pile.take(x)})
	stage.hold(list)
	sound.play("paper", 6.0)


func put_back() -> void:
	for i in stage.held.size():
		var p: Dictionary = stage.held[i].p
		var b := pile.drop(p, Vector3(clampf(stage.held[i].x.origin.x, -1, 1), 0.55 + i * 0.05, 0.1), Vector3(0, -0.5, 0))
		b.set_meta("lit", p.get("lit", false))
	stage.held.clear()
	stage.drag = Vector2.ZERO
	sound.play("paper")


## 손에 든 팩을 까기 자리나 팔기 상자로 던진다
func throw(where: String) -> void:
	var open := where == "open"
	thrown += 1
	for p in stage.throw((Room.OPEN if open else Room.SELL) + Vector3(0, 0.05, 0), open):
		if open: game.open(p)
		else: game.sell(p)
	if game.over == "lost": lost_t = 0.0
	save()


# ---------- 일어나는 일 ----------

func _burst(g: int) -> void:
	if g >= 3:
		room.kick = 1.0
		room.flash.light_energy = 14.0
		pile.jump(1.0)
	else: room.flash.light_energy = 2.0


func _found() -> void:
	game.over = "found"
	room.rate = 0.0
	sound.play("off", 4.0)
	stage.finale()
	pile.float_up()
	save()


func _auto(dt: float) -> void:
	auto_bank += dt * S.num("자동 개봉기 1초에 까는 팩") * room.auto_speed
	auto_sound -= dt
	while auto_bank >= 1.0:
		auto_bank -= 1.0
		var p := game.draw()
		if p.is_empty(): # 더미가 비면 상자에 남은 팩을 깐다
			if pile.bodies.is_empty(): return
			p = pile.take(pile.bodies[0])
		room.feed(p.look)
		game.open(p)
		if game.over == "found":
			_found()
			return
		var c := []
		for x in p.cards: c.append(BITS[Game.grade(x)])
		var g := Game.grade(p.cards[4])
		for i in [1, 1, 5, 60][g]: c.append(Room.COIN)
		room.spit(c)
		if auto_sound <= 0.0:
			auto_sound = 0.1
			sound.play("clink", 4.0)
		if g == 3:
			for k in ["big", "pour2", "quake"]: sound.play(k, -2.0)
			room.kick = maxf(room.kick, 0.4)
			room.flash.light_energy = maxf(room.flash.light_energy, 5.0)


func _refill(dt: float) -> void:
	var need := mini(int(S.at_level("화면의 팩 수", game.tools)) - pile.bodies.size() - stage.held.size(), game.hidden)
	need = mini(need, 180 - pile.bodies.size())
	if need <= 0:
		pour = 0.0
		return
	pour += dt * maxf(8.0, need * 1.6)
	while pour >= 1.0 and need > 0:
		pour -= 1.0
		need -= 1
		# 저장에서 이어 할 때는 이미 나와 있던 팩부터 내려놓는다
		var p := _waiting()
		if p.is_empty(): p = game.draw()
		if p.is_empty(): return
		var b := pile.drop(p)
		b.set_meta("lit", p.get("lit", false))
		if randf() < 0.3: sound.play("paper", -4.0, randf_range(0.8, 1.2))


func _waiting() -> Dictionary:
	if game.out.size() <= pile.bodies.size() + stage.held.size(): return {}
	var seen := []
	for b in pile.bodies: seen.append(b.get_meta("p"))
	for h in stage.held: seen.append(h.p)
	for p in game.out:
		if not seen.any(func(q): return is_same(p, q)): return p
	return {}


func _physics_process(dt: float) -> void:
	if not rake: return
	var now := on_plane(rake_y)
	if now == Vector3.INF or hand_old == Vector3.INF: return
	var v := (now - hand_old) / dt
	var n := 0
	var cuts := clampi(ceili(now.distance_to(hand_old) / 0.12), 1, 4)
	for i in cuts: n = maxi(n, pile.rake(hand_old.lerp(now, (i + 1.0) / cuts), v))
	hand_old = now
	hand = now
	sound.scratch(clampf(v.length() * 0.25, 0, 1) if n else 0.0)


func _process(dt: float) -> void:
	t += dt
	var playing := ui.open == "" and not game.over
	if not rake: sound.scratch(0.0)
	stage.fast = down and stage.busy() and not grab
	room.auto.visible = game.tools > 3
	room.auto_on = playing and game.has(3) and game.left() - stage.held.size() > 0
	room.rate = S.at_level("쏟아지는 팩(1초에)", game.tools) if not game.over else 0.0
	if playing:
		game.time += dt
		_refill(dt)
		if game.has(3): _auto(dt)
		save_t += dt
		if save_t > 3.0: save()
	room.set_full(float(game.hidden) / game.total)
	_tools(dt, playing)
	# 끝
	if game.over == "found": room.dark = move_toward(room.dark, 1.0, dt * 0.8)
	if stage.final_t > 1.0 and stage.final_t - dt <= 1.0: sound.play("fan4", 3.0)
	if stage.final_t > 5.0 and ui.open == "": ui.show_end(true)
	if lost_t >= 0.0 and ui.open == "":
		lost_t += dt
		if lost_t > 1.3 and not ui.news.visible:
			ui.news.visible = true
			sound.play("news", 4.0)
		if lost_t > 4.2:
			sound.play("down", 3.0)
			ui.show_end(false)
	room.dark = move_toward(room.dark, 0.75, dt * 0.5) if game.over == "lost" and lost_t > 1.0 else room.dark
	# 흔들림
	var k := room.kick * room.kick
	cam.h_offset = k * 0.05 * sin(t * 61.0)
	cam.v_offset = k * 0.05 * sin(t * 73.0 + 1.0)
	cam.rotation.z = k * 0.018 * sin(t * 47.0)
	ui.white.color.a = stage.flash * 0.55
	for c in [ui.shop, ui.money, ui.top, ui.menu_b]: c.modulate.a = move_toward(c.modulate.a, 0.0 if stage.final_t >= 0.0 else 1.0, dt * 2.0)
	ui.shop.visible = ui.shop.modulate.a > 0.0
	ui.refresh(cash())
	ui.say(_hint() if playing else "")


func _tools(dt: float, playing: bool) -> void:
	var free := playing and stage.held.is_empty() and not stage.busy()
	pile.hot.clear()
	pile.ring.clear()
	room.hot = spot() if playing and not stage.busy() and stage.held else ""
	if stage.dragging:
		var w := get_viewport().get_visible_rect().size.x
		room.hot = "sell" if mouse.x < w * 0.27 else "open" if mouse.x > w * 0.73 else ""
	var at := on_plane(0.1)
	var over := free and at != Vector3.INF and absf(at.x) < Pile.WIDE + 0.15 and at.z < Pile.NEAR + 0.1 and at.z > Pile.FAR - 0.1
	if free and not rake:
		var b := pack_at()
		if b: for x in pile.near(b, S.whole("큰 손이 집는 팩") if game.has(0) else 1): pile.hot[x] = true
	lens.visible = over and game.has(1)
	coil.visible = over and game.has(2)
	if lens.visible:
		lens.position = at + Vector3(0, 0.22, 0.0)
		var o := cam.global_position
		for b in pile.bodies:
			if b.get_meta("p").look == 0: continue
			# 화면에서 알 안에 들어온 팩
			var q := b.global_position
			var hit := o + (q - o) * ((lens.position.y - o.y) / (q.y - o.y))
			if hit.distance_to(lens.position) < LENS * 1.15: pile.ring[b] = true
	beep_t -= dt
	var lamp: StandardMaterial3D = coil.get_node("Lamp").material_override
	lamp.emission_energy_multiplier = move_toward(lamp.emission_energy_multiplier, 0.2, dt * 12.0)
	if coil.visible:
		var r := ray()
		var top := pile.under(r[0], r[1])
		if top: at = top.position # 팩이 쌓인 높이에 맞춘다
		coil.position = at + Vector3(0, 0.07, 0)
		if beep_t <= 0.0:
			for b in pile.bodies:
				if b.get_meta("lit") or not b.get_meta("p").beep: continue
				var d := b.global_position - at
				if Vector2(d.x, d.z).length() < COIL:
					b.set_meta("lit", true)
					b.get_meta("p")["lit"] = true
					sound.play("beep")
					lamp.emission_energy_multiplier = 6.0
					beep_t = 0.12
					break


func _hint() -> String:
	if stage.busy(): return "누르고 있으면 빨라져요" if game.opened < 12 else ""
	if stage.held: return "눌러서 뒤집기   ·   끌어서 왼쪽은 팔기, 오른쪽은 까기" if thrown < 8 else ""
	if not raked: return "팩 위를 누른 채 움직이면 더미를 헤집어요"
	if thrown < 3: return "팩을 한 번 누르면 집어요"
	return ""
