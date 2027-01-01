extends Node3D
## 장면을 모으고 마우스 조작을 맡는다. 규칙은 game.gd, 숫자는 data.gd에 있다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Room := preload("res://scripts/room.gd")
const Pack := preload("res://scripts/pack.gd")
const Card := preload("res://scripts/card.gd")
const Money := preload("res://scripts/money.gd")
const Party := preload("res://scripts/party.gd")
const Sound := preload("res://scripts/sound.gd")
const UI := preload("res://scripts/ui.gd")
const Crisp := preload("res://scripts/crisp.gd")
const Bot := preload("res://scripts/bot.gd")
const SAVE := "user://save.dat"
const CAM := Vector3(0, 1.72, 1.45)
const FOV := 54.0
const NEAR := 0.62 ## 집어 든 팩까지의 거리
const REST := {loupe = Vector3(-1.03, 0.775, -0.43), metal = Vector3(-0.77, 0.775, -0.43), light = Vector3(-0.55, 0.78, -0.43), scale = Vector3(-0.22, 0.775, -0.43), stamp = Vector3(0.2, 0.78, -0.43)}
const TABLE_N := 20

var game := Game.new()
var room := Room.new()
var money := Money.new()
var party := Party.new()
var sound := Sound.new()
var ui := UI.new()
var cam := Camera3D.new()
var crisp := Crisp.new()
var post := ColorRect.new()
var front := OmniLight3D.new() ## 집어 든 것을 비추는 등
var quality := 1

var view := 0
var yaw := 0.0
var mode := "" ## "" 평소, look 팩을 집어 듦, reveal 뜯는 중, scene 완성 장면
var packs := {} ## 팩 번호 -> 팩 모형
var held: Pack
var own := false
var tools := {}
var grip := "" ## 손에 쥔 도구
var mouse := Vector2.ZERO
var over: Node3D
var over_id := ""
var dwell := 0.0
var drag := ""
var drag_x := 0.0
var tear := 0.0
var tear_dir := 1.0
var busy := false
var cards: Array[Node3D] = []
var turn := 0 ## 지금 맨 앞에 보이는 카드
var res := {} ## 뜯은 결과 (game.open)
var pull := Vector2.ZERO ## 카드를 끌기 시작한 자리
var fling := Vector2.ZERO ## 끄는 빠르기
var rush := false
var toy: Node3D
var run := 0 ## 새 게임을 시작하면 하던 연출을 멈춘다
var shown := 0.0
var shake := 0.0
var flash := 0.0
var save_t := 0.0
var saving := true
var testing := false
var backup := {}
var speed := 1
var auto := false
var auto_t := 0.0
var hint := "?"
var lens_fov := FOV
var nag := 0.0


func _ready() -> void:
	get_window().title = "써치팩"
	get_window().min_size = Vector2i(960, 540)
	get_tree().auto_accept_quit = false
	add_child(room)
	money.from = Room.CHUTE
	add_child(money)
	add_child(sound)
	cam.position = CAM
	cam.fov = FOV
	cam.near = 0.04
	var at := CameraAttributesPractical.new()
	at.dof_blur_far_distance = 0.95
	at.dof_blur_far_transition = 0.5
	at.dof_blur_amount = 0.045
	cam.attributes = at
	add_child(cam)
	cam.make_current()
	front.position = Vector3(-0.3, 0.42, 0.05)
	front.light_specular = 0.25
	front.omni_range = 1.9
	front.light_color = Color(1.0, 0.95, 0.86)
	front.light_volumetric_fog_energy = 0.0
	cam.add_child(front)
	party.room = room
	party.cam = cam
	add_child(party)
	for id in REST:
		var n := Node3D.new()
		add_child(n)
		Room.gadget(n, id)
		n.visible = false
		n.position = REST[id]
		tools[id] = n
		K.spot(self, "tool", Vector3(0.22 if id != "scale" else 0.28, 0.08, 0.3), REST[id] + Vector3(0, 0.0, 0.02)).set_meta("i", id)
	var lens := tools.loupe.get_node("Glass") as MeshInstance3D
	var q := QuadMesh.new()
	q.size = Vector2(0.176, 0.176)
	var lm := ShaderMaterial.new()
	lm.shader = preload("res://shaders/lens.gdshader")
	var big := K.mesh(tools.loupe, q, lm, Vector3(0, 0.05, 0.004))
	big.name = "Lens"
	big.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	big.visible = false
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam := SpotLight3D.new()
	beam.name = "Beam"
	beam.rotation_degrees.x = 90
	beam.position.y = 0.09
	beam.spot_angle = 11
	beam.spot_range = 4.0
	beam.light_energy = 5.0
	beam.light_color = Color(0.85, 0.95, 1.0)
	beam.light_volumetric_fog_energy = 4.0
	beam.visible = false
	tools.light.add_child(beam)

	var c1 := CanvasLayer.new()
	c1.layer = 0
	add_child(c1)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/screen.gdshader")
	sm.set_shader_parameter("tone", 0.6)
	post.material = sm
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c1.add_child(post)
	crisp.cam = cam
	crisp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crisp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c1.add_child(crisp)
	crisp.watch(room)
	var c2 := CanvasLayer.new()
	c2.layer = 1
	add_child(c2)
	ui.main = self
	c2.add_child(ui)
	money.clinked.connect(sound.play.bind("clink"))
	get_viewport().size_changed.connect(_fit)
	_fit()
	_load()


# ── 화면 ──
func _fit() -> void:
	var real := Vector2(get_window().size)
	var a := real.x / maxf(1.0, real.y)
	lens_fov = FOV if a >= 1.7 else rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV) / 2.0) * 1.7 / a))
	var k := clampf([480.0, 720.0, 1440.0][quality] / real.y, 0.25, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	get_viewport().scaling_3d_scale = k
	post.material.set_shader_parameter("grid", (real * k).round())
	post.material.set_shader_parameter("dither", 0.0 if quality == 2 else 1.0)


func set_quality(q: int) -> void:
	quality = q
	room.env.volumetric_fog_enabled = q > 0
	room.env.ssao_enabled = q > 0
	money.most = 160 if q == 0 else 300
	_fit()


func full() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


# ── 저장 ──
func _store() -> void:
	if not saving or testing: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_var({s = game.s, vol = sound.vol, soft = party.soft, quality = quality})
	var ok := f.get_error() == OK
	f.close()
	if ok: DirAccess.rename_absolute(SAVE + ".tmp", SAVE)


func _load() -> void:
	if saving and FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		var d: Variant = f.get_var() if f else null
		if f: f.close()
		if d is Dictionary and game.restore(d.get("s")):
			var v: Variant = d.get("vol")
			for k in sound.vol: if v is Dictionary and v.get(k) is float: sound.vol[k] = clampf(v[k], 0, 1)
			party.soft = d.get("soft") == true
			set_quality(clampi(int(d.get("quality", 1)), 0, 2))
		else:
			DirAccess.copy_absolute(SAVE, SAVE + ".bad")
	begin()
	if not game.s.intro: ui.show_panel("intro")
	else: check()


func quit() -> void:
	_store()
	get_tree().quit()


func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: quit()


## 게임 상태에 맞춰 모두 다시 놓는다
func begin() -> void:
	run += 1
	busy = false
	_clear_cards()
	for id in packs: packs[id].queue_free()
	packs.clear()
	held = null
	mode = ""
	grip = ""
	view = 0
	party.calm()
	refresh()
	for id in packs: packs[id].jump()
	money.sync(game.s.m, true)
	shown = game.s.m
	_acts()


func restart() -> void:
	game.reset()
	game.s.intro = true
	begin()
	ui.close()


func closed() -> void:
	game.s.intro = true
	check()


func begin_test() -> void:
	_store()
	backup = game.s.duplicate(true)
	testing = true
	ui.close()


func end_test() -> void:
	testing = false
	auto = false
	set_speed(1)
	game.s = backup
	begin()
	ui.close()
	ui.say("하던 게임으로 돌아왔어요")


func set_speed(k: int) -> void:
	speed = k
	Engine.time_scale = k
	Engine.physics_ticks_per_second = 60 * mini(k, 4)


func auto_on(yes: bool) -> void:
	auto = yes
	ui.say("알아서 하고 있어요" if yes else "멈췄어요")


func cheat(k: String) -> void:
	var s := game.s
	if mode != "": put_down(true)
	match k:
		"money": s.m += 100000
		"tools": for t in D.TOOLS: s.tools[t.id] = true
		"box": s.packs.append_array(D.mk_box(s.q))
		"g0", "g1", "g2": s.packs.push_front(D.mk_pack(randi_range(0, 2), int(k[1]), s.q))
		"mult": s.mult = [3.0, 3.0, 3.0]
		"pins":
			s.packs = []
			for c in D.FX_OF: s.inv[c] = maxi(1, s.inv[c])
		"cards":
			for c in D.N - 1: s.inv[c] = maxi(1, s.inv[c])
			s.inv[D.N - 1] = 0
		"poor":
			s.m = 0
			s.packs = []
			s.pin = []
			s.inv = s.inv.map(func(_x): return 0)
	refresh()
	ui.close()


# ── 팩의 자리 ──
func _shelf_at(i: int) -> Transform3D: return Room.hang(i, 0)


func _table_at(i: int) -> Transform3D:
	var b := Basis(Vector3.RIGHT, deg_to_rad(-62)).scaled(Vector3.ONE * 0.58)
	return Transform3D(b, Vector3(-0.95 + (i % 10) * 0.18, Room.TABLE + 0.064, -0.105 + (i / 10) * 0.29))


func _hold_at() -> Transform3D:
	return cam.global_transform * Transform3D(Basis().scaled(Vector3.ONE * 0.86), Vector3(0, 0.05, -NEAR))


func _node(p: Dictionary, from: Transform3D, wait := 0.0) -> Pack:
	if not packs.has(p.id):
		var n := Pack.new(p)
		add_child(n)
		n.global_transform = from
		n.wait = wait
		n.visible = wait <= 0
		packs[p.id] = n
		crisp.watch(n)
	return packs[p.id]


func refresh() -> void:
	room.refresh(game)
	if mode != "reveal":
		var list := []
		for c in D.N: for i in maxi(0, game.s.inv[c] - 1): list.append(c)
		room.set_dups(list, game.dup_v())
	room.fever_on = game.s.fever.max() > 0
	party.fever = room.fever_on
	var keep := {}
	for i in game.s.wall.size():
		var h: Dictionary = game.s.wall[i]
		if h.left < 1: continue
		var n := _node(h.p, Room.hang(i, 1)) # 앞의 팩이 팔리면 뒤의 팩이 앞으로 나온다
		n.to = Room.hang(i, 0)
		n.refresh(false, n == held, 0)
		_tag(n, false)
		keep[h.p.id] = true
	var fresh_n := 0
	for i in mini(TABLE_N, game.s.packs.size()):
		var p: Dictionary = game.s.packs[i]
		if not packs.has(p.id): fresh_n += 1
		var far: bool = not packs.has(p.id)
		var n := _node(p, Transform3D(Basis().scaled(Vector3.ONE * 0.3), Room.BOX_AT if game.s.packs.size() < TABLE_N + 1 or i < 1 else Room.WAIT), fresh_n * 0.05 if far else 0.0)
		n.to = _table_at(i)
		n.refresh(true, n == held, game.sealed(p))
		_tag(n, true)
		keep[p.id] = true
	for id in packs.keys():
		if not keep.has(id) and packs[id] != held and not packs[id].has_meta("bye"):
			packs[id].queue_free()
			packs.erase(id)
	var more: int = game.s.packs.size() - TABLE_N
	room.wait_box.visible = more > 0
	room.wait_text.text = "%d팩 더" % more
	for id in tools: tools[id].visible = game.s.tools.has(id) or (id == "stamp" and game.s.packs.size() > 0)
	if grip != "" and not tools[grip].visible: grip = ""


func _tag(n: Pack, mine: bool) -> void:
	for i in 3:
		var l: Label3D = n.tags[i]
		l.pixel_size = (0.058 if mine and i == 0 else 0.041) / 60.0
		l.position = Vector3(0, -Pack.H / 2 + [0.0, 0.056, 0.1][i], 0.035) if mine else Vector3(0, -Pack.H / 2 + 0.09 - i * 0.05, 0.035)


# ── 집어 보기 ──
func pick_up(n: Pack) -> void:
	if busy: return
	held = n
	own = n.p in game.s.packs
	mode = "look"
	tear = 0.0
	grip = ""
	n.spin = Vector2.ZERO
	sound.play("paper")
	refresh()
	_acts()


func put_down(quiet := false) -> void:
	if busy and not quiet: return
	if mode == "reveal":
		_dismiss()
	if held:
		held.spin = Vector2.ZERO
		held.setp("tear", 0.0)
		tear = 0.0
		held = null
	mode = ""
	refresh()
	_acts()
	if not quiet: check()


func next_pack() -> void:
	if busy or game.s.packs.is_empty(): return
	if mode == "reveal": _dismiss()
	mode = ""
	held = null
	refresh()
	pick_up(packs[game.s.packs[0].id])


func _acts() -> void:
	match mode:
		"look":
			var p := held.p
			var list := []
			var why := ""
			for t in D.TOOLS:
				if game.s.tools.has(t.id) and not p.seen.has(t.id):
					var no := game.why_not(p, t.id)
					if no: why = no
					list.append([t.n, _use.bind(held, t.id), "white", no == ""])
			var l: Dictionary = D.LINES[p.line]
			if own:
				list.append(["안 뜯고 팔기 %s" % D.won(game.sealed(p)), _sell_held, "yellow"])
			else:
				list.append(["%s에 사기" % D.won(l.cost), _buy_held, "red", game.s.m >= l.cost])
			list.append(["내려놓기", put_down, ""])
			var t: String = l.n
			if p.mark: t += "  ·  %s 표시" % ("당첨" if p.mark == 1 else "꽝")
			if p.seen.has("loupe"): t += "  ·  띠 %s, 별 %s" % ["아래" if p.f[0] else "위", "오른쪽" if p.f[1] else "왼쪽"]
			if p.seen.has("scale"): t += "  ·  %.2fg" % D.weight(p)
			if p.seen.has("metal"): t += "  ·  %s" % ("삑!" if D.beeps(p) else "조용")
			if p.seen.has("light"): t += "  ·  맨 뒤 카드는 %s" % D.GR[D.gr(p.cards[-1])]
			if why: t += "\n" + why
			ui.set_acts("", t + ("\n윗부분을 누른 채 옆으로 그으면 뜯어져요" if own else ""), list)
			_heat(p.line)
		"":
			ui.set_acts("", "", [])
			ui.heat("", "", false)
			hint = "?"


## 위쪽의 큰 배수 글씨
func _heat(l: int) -> void:
	var f: int = game.s.fever[l]
	ui.heat(D.times(game.s.mult[l]), "%s 피버 %d팩 남음" % [D.LINES[l].n, f] if f else "%s 배수" % D.LINES[l].n, f > 0)


func _buy_held() -> void:
	if not game.buy_pack(held.p): return
	own = true
	sound.play("cash")
	refresh()
	_acts()


func _sell_held() -> void:
	var n := held
	put_down(true)
	_sell(n)


func _sell(n: Pack) -> void:
	var v := game.sell_pack(n.p)
	if v <= 0: return
	sound.play("thunk")
	n.set_meta("bye", true)
	n.to = Transform3D(Basis(Vector3.RIGHT, -1.4).scaled(Vector3(0.9, 0.9, 0.9)), Room.SLOT + Vector3(0, 0, 0.05))
	n.quick = 7.0
	for l in n.tags: l.text = ""
	ui.say("안 뜯은 팩을 %s에 팔았어요" % D.won(v))
	refresh()
	var id: int = n.p.id
	get_tree().create_timer(0.55).timeout.connect(func():
		if packs.get(id) == n:
			packs.erase(id)
			n.queue_free())
	check()


## 팩 하나에 도구를 쓴다
func _use(n: Pack, id: String) -> void:
	if not is_instance_valid(n) or n.p.seen.has(id): return
	var no := game.why_not(n.p, id)
	if no:
		ui.say(no)
		return
	if not game.use(n.p, id): return
	match id:
		"loupe": sound.play("lens")
		"scale":
			sound.play("weigh")
			_weigh(n)
		"metal":
			sound.play("beep" if D.beeps(n.p) else "none")
			if D.beeps(n.p): n.jig = 0.7
			var led: StandardMaterial3D = tools.metal.get_node("Led").material_override
			led.emission_energy_multiplier = 7.0 if D.beeps(n.p) else 0.3
			get_tree().create_timer(0.35).timeout.connect(func(): led.emission_energy_multiplier = 0.15)
		"light": sound.play("click")
	n.refresh(n.p in game.s.packs, n == held, game.sealed(n.p))
	if mode == "look": _acts()
	elif n.p in game.s.packs: room.refresh(game)


func _weigh(n: Pack) -> void:
	var l: Label3D = tools.scale.get_node("Read")
	l.text = "%.2f" % D.weight(n.p)
	if mode == "look": return
	var home := n.to
	n.to = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-86)).scaled(Vector3.ONE * 0.55), REST.scale + Vector3(0, 0.075, -0.035))
	n.quick = 16.0
	get_tree().create_timer(0.42).timeout.connect(func():
		if is_instance_valid(n) and n != held:
			n.quick = 9.0
			if not n.has_meta("bye"): n.to = home
			refresh())


# ── 뜯기와 마지막 카드 ──
func _stage(p: Vector2, z: float) -> Vector3: # 화면의 점을 눈앞 평면의 점으로
	var d := cam.global_basis.inverse() * cam.project_ray_normal(p)
	return d * (z / -d.z)


func _tear_to(x: float) -> void:
	var w := Pack.W * 0.86
	tear = clampf(maxf(tear, (x * tear_dir + w / 2) / w), 0.0, 1.0)
	held.setp("dir", tear_dir)
	held.setp("tear", tear)
	if tear >= 0.97: open_pack()


func open_pack() -> void:
	if busy or not held or not own: return
	busy = true
	mode = "reveal"
	drag = ""
	sound.scratch(0)
	sound.play("tear")
	var me := run
	var n := held
	var p := n.p
	res = game.open(p)
	res.line = p.line
	_store()
	n.set_meta("bye", true)
	n.spin = Vector2.ZERO
	n.setp("tear", 1.0)
	ui.set_acts("", "", [])
	var tw := create_tween() # 윗부분이 날아간다
	tw.tween_property(n.strip, "position", Vector3(0.34 * tear_dir, 0.22, 0.1), 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n.strip, "rotation", Vector3(1.5, 1.0, -2.0 * tear_dir), 0.42)
	tw.parallel().tween_property(n.strip, "scale", Vector3.ONE * 0.4, 0.42)
	tw.tween_callback(n.strip.hide)
	_clear_cards()
	for i in p.cards.size():
		var c := Card.new(p.cards[i])
		cam.add_child(c)
		c.position = Vector3(0, 0.03, -NEAR + 0.006 - i * 0.0016)
		c.scale = Vector3.ONE * 0.72
		cards.append(c)
	var up := create_tween() # 카드 뭉치가 봉투에서 쑥 올라온다
	up.tween_interval(0.1)
	up.set_parallel()
	for i in cards.size(): up.tween_property(cards[i], "position:y", 0.24, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK).set_delay(0.1 + i * 0.006)
	await up.finished
	if me != run: return
	n.to = cam.global_transform * Transform3D(Basis(Vector3.BACK, 0.4).scaled(Vector3.ONE * 0.8), Vector3(0.05, -0.75, -NEAR))
	n.quick = 6.0
	held = null
	get_tree().create_timer(0.6).timeout.connect(func():
		if is_instance_valid(n):
			packs.erase(n.p.id)
			n.queue_free())
	sound.play("paper")
	var out := create_tween().set_parallel()
	for i in cards.size():
		out.tween_property(cards[i], "position", _deck_at(i), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		out.tween_property(cards[i], "scale", Vector3.ONE * BIG, 0.28)
	await out.finished
	if me != run: return
	turn = 0
	rush = false
	_shown()


const BIG := 0.92
func _deck_at(i: int) -> Vector3: return Vector3(0, 0.045, -NEAR - (i - turn) * 0.003)


## 맨 앞 카드를 끄는 대로 움직인다. 넉넉히 밀거나 휙 던지면 넘어간다
func _slide(d: Vector2) -> void:
	sound.scratch(clampf(fling.length() * 12.0, 0.0, 0.5))
	var c := cards[turn]
	d.y = maxf(d.y, -0.03)
	c.rotation = Vector3(d.y * 1.2, d.x * 0.9, -d.x * 1.1)
	c.position = Vector3(d.x, 0.045 + d.y + absf(d.x) * 0.06, -NEAR + 0.004 + _lift(c.rotation))
	if absf(d.x) > 0.15 or d.y > 0.14: flip(d)


## 기운 카드의 모서리가 뒤 카드를 뚫지 않을 만큼 앞으로
func _lift(r: Vector3) -> float: return BIG * (0.125 * absf(sin(r.y)) + 0.175 * absf(sin(r.x)))


## 맨 앞 카드를 dir 쪽으로 넘긴다
func flip(dir: Vector2) -> void:
	if busy or mode != "reveal" or turn >= cards.size() - 1: return
	drag = ""
	sound.scratch(0)
	sound.play("swish", 0.0, 0.92 + turn * 0.03)
	var c := cards[turn]
	var k := turn
	turn += 1
	dir = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	var away := Vector3(dir.x * 0.42, 0.045 + maxf(dir.y, 0.1) * 0.3, -NEAR + 0.01 + _lift(Vector3(dir.y * 0.4, dir.x * 0.7, 0)))
	var side := Vector3(-0.505 + (k % 3) * 0.097, 0.135 - (k / 3) * 0.137, -NEAR)
	var tw := create_tween()
	tw.tween_property(c, "position", away, 0.13).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "rotation", Vector3(dir.y * 0.4, dir.x * 0.7, -dir.x * 0.5), 0.13)
	tw.tween_property(c, "position", side, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "rotation", Vector3.ZERO, 0.22)
	tw.parallel().tween_property(c, "scale", Vector3.ONE * 0.35, 0.22)
	if toy: # 튀어나온 숫자는 카드로 되돌아간다
		var old := toy
		toy = null
		var tt := create_tween()
		tt.tween_property(old, "scale", Vector3.ONE * 0.01, 0.15)
		tt.tween_callback(old.queue_free)
		c.mat.set_shader_parameter("hole", 0.0)
	for i in range(turn, cards.size()): create_tween().tween_property(cards[i], "position", _deck_at(i), 0.12)
	_shown()


## 새로 드러난 카드의 등급만큼 터뜨린다
func _shown() -> void:
	busy = true
	var me := run
	var k := turn
	var card := cards[k]
	var g := D.gr(card.c)
	var last := k == cards.size() - 1
	var main_one: bool = res.win and k == res.at
	ui.set_acts("", "", [])
	_heat_was()
	if g:
		await get_tree().create_timer(0.1).timeout
		if me != run: return
		var at := card.global_position
		sound.play(["", "hit", "big", "jack"][g])
		if g == 3 and not party.soft: sound.play("fan4" if main_one else "fan3")
		party.win([0, 2, 3, 4][g], at, D.GC[g])
		flash = [0.0, 0.08, 0.35, 0.8][g]
		shake = [0.0, 0.0, 0.22, 0.55][g]
		front.light_color = D.GC[g].lightened(0.35)
		card.mat.set_shader_parameter("flash", 1.0)
		var pop := create_tween()
		pop.tween_property(card, "scale", Vector3.ONE * BIG * [1.0, 1.06, 1.12, 1.16][g], 0.1).set_ease(Tween.EASE_OUT)
		pop.tween_property(card, "scale", Vector3.ONE * BIG, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.parallel().tween_method(func(v): if is_instance_valid(card): card.mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.5)
		if g == 3: # 카드에서 금빛 숫자가 튀어나온다
			toy = Card.number(card.c + 1)
			card.mat.set_shader_parameter("hole", 1.0)
			cam.add_child(toy)
			toy.position = Vector3(0, 0.052, -NEAR + 0.03)
			toy.scale = Vector3.ONE * 0.05
			var tt := create_tween()
			tt.tween_property(toy, "scale", Vector3.ONE * 0.62, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tt.parallel().tween_property(toy, "position", Vector3(0, 0.052, -NEAR + 0.1), 0.6).set_ease(Tween.EASE_OUT)
			tt.parallel().tween_property(toy, "rotation:y", TAU + 0.14, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if g or last:
		await get_tree().create_timer([0.15, 0.2, 0.6, 1.2][g]).timeout
		if me != run: return
	busy = false
	front.light_color = Color(1.0, 0.95, 0.86)
	if last:
		rush = false
		_finish()
		return
	var t := "%d / %d  ·  누른 채 옆이나 위로 밀어 넘기세요" % [k + 1, cards.size()]
	if res.fresh[k]: t = "새 카드!  " + t
	ui.set_acts(["", "레어!", "초레어!", "대박!"][g], _calc() + "\n" + t if main_one and res.bonus else t, [["한 번에 넘기기", _rush, "yellow"]])


func _calc() -> String: return "%s × %s  ·  배수 상금 +%s" % [D.won(res.base), D.times(res.m0), D.won(res.bonus)]


## 넘기는 동안에는 뜯기 전의 배수를 보여 준다
func _heat_was() -> void:
	var n: String = D.LINES[res.line].n
	ui.heat(D.times(res.m0), "%s 피버!" % n if res.in_fever else "%s 배수" % n, res.in_fever)


func _rush() -> void:
	rush = true
	var me := run
	while rush and me == run and mode == "reveal" and turn < cards.size() - 1:
		if not busy: flip(Vector2(1, 0.3) if turn % 2 else Vector2(-1, 0.3))
		await get_tree().create_timer(0.09).timeout


func _finish() -> void:
	_heat(res.line)
	var list := []
	if game.s.packs.size(): list.append(["다음 팩 (스페이스)", next_pack, "red"])
	list.append(["카드 챙기기", put_down, "" if list.size() else "red"])
	var g := D.gr(res.c)
	var big := ""
	var t := []
	if res.win:
		big = "%s × %s" % [D.won(res.base), D.times(res.m0)] if res.bonus else "%s!" % D.GR[g]
		if res.bonus: t.append("%s  ·  카드 값을 뺀 배수 상금 +%s" % [D.nm(res.c), D.won(res.bonus)])
		else: t.append("%s  ·  아직 1.0배라 배수 상금은 없어요" % D.nm(res.c))
	else: big = "꽝" if res.in_fever else "꽝  ·  %s → %s" % [D.times(res.m0), D.times(res.m1)] if res.m1 > res.m0 else "꽝  ·  %s (최고)" % D.times(res.m1)
	if res.extra: t.append("꽂은 카드 효과로 +%s" % D.won(res.extra))
	if res.started: t.append("피버! 다음 %d팩도 %s" % [res.fever, D.times(res.m1)])
	elif res.ended: t.append("피버가 끝나 %s로 돌아갔어요" % D.times(res.m1))
	elif res.in_fever: t.append("피버 %d팩 남음" % res.fever)
	var n: int = res.fresh.count(true)
	if n: t.append("새 카드 %d장" % n)
	ui.set_acts(big, "  ·  ".join(t), list)
	room.fever_on = game.s.fever.max() > 0
	party.fever = room.fever_on


## 다 본 카드는 새 카드면 왼쪽 카드첩으로, 겹친 카드면 테이블 더미로 간다
func _dismiss() -> void:
	party.stop()
	rush = false
	if toy: toy.queue_free()
	toy = null
	for i in cards.size():
		var c := cards[i]
		if not is_instance_valid(c): continue
		c.reparent(self)
		var left: bool = not res.fresh[i]
		var to: Vector3 = Room.DUPS + Vector3(0, 0.1, 0) if left else cam.global_transform * Vector3(-1.3, 0.15, -1.1)
		var tw := create_tween()
		tw.tween_property(c, "global_position", to, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if left: tw.parallel().tween_property(c, "rotation", Vector3(-PI / 2, 0, 0), 0.34)
		tw.tween_callback(c.queue_free)
	cards.clear()
	sound.play("paper")


func _clear_cards() -> void:
	for c in cards: if is_instance_valid(c): c.queue_free()
	cards.clear()
	rush = false
	if toy: toy.queue_free()
	toy = null


# ── 가게에서 하는 일 ──
func buy_box() -> void:
	if game.s.packs.size() > D.MAX_PACKS: 
		ui.say("팩이 너무 많아요. 먼저 뜯거나 파세요")
		return
	if not game.buy_box():
		sound.play("no")
		ui.say("새 상자는 %s이에요. %s 모자라요" % [D.won(game.box_cost()), D.won(game.box_cost() - game.s.m)])
		return
	sound.play("pop")
	sound.play("cash")
	party.win(1, Room.BOX_AT)
	refresh()


func ride_bus() -> void:
	if busy: return
	if game.s.m < game.bus_cost():
		sound.play("no")
		ui.say("%s이 있어야 가요" % D.won(game.bus_cost()))
		return
	busy = true
	grip = ""
	var me := run
	sound.play("shutter")
	var tw := create_tween()
	tw.tween_property(room, "shut", 1.0, 0.55).set_ease(Tween.EASE_IN)
	await tw.finished
	if me != run: return
	game.bus()
	refresh()
	await get_tree().create_timer(0.25).timeout
	if me != run: return
	tw = create_tween()
	tw.tween_property(room, "shut", 0.0, 0.5).set_ease(Tween.EASE_OUT)
	busy = false
	ui.say("다른 가게에 왔어요. 오늘은 %s 카드가 유행이에요" % D.hot_name(game.s.hot))
	check()


func sell_dups() -> void:
	var n := game.dup_n()
	if not n: return
	var v := game.sell_dups()
	sound.play("thunk")
	_to_slot(room.dup_node.get_children(), true)
	ui.say("겹친 카드 %d장을 %s에 팔았어요" % [n, D.won(v)])
	if v >= 3000: party.win(1, Room.DUPS)
	refresh()
	check()


## 카드들이 구멍으로 날아간다
func _to_slot(list: Array, copy := false) -> void:
	for i in mini(list.size(), 14):
		var a: Node3D = list[i]
		var c := Card.new(a.c if a is Card else a.get_meta("c"))
		add_child(c)
		c.global_transform = a.global_transform * Transform3D(Basis().scaled(Vector3.ONE * (1.0 if a is Card else 0.5)), Vector3(0, 0, 0.02))
		var tw := create_tween()
		tw.tween_interval(i * 0.03)
		tw.tween_property(c, "global_position", Room.SLOT + Vector3(0, 0, 0.03) if copy else c.global_position + Vector3(0.9, 0.05, 0), 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(c, "scale", Vector3.ONE * 0.3, 0.32)
		tw.tween_callback(c.queue_free)


func sell_one(c: int) -> void:
	var v := game.sell_card(c)
	if not v: return
	sound.play("cash")
	_to_slot([room.album[c]])
	refresh()
	if game.s.inv[c] > 0: ui.show_panel("card", c)
	else: ui.close()


func swap(a: int) -> void:
	var z := game.swap(a)
	if z < 0: return
	sound.play("big")
	ui.close()
	refresh()
	_hop(room.album[z])
	party.win(2, room.album[z].global_position + Vector3(0.1, 0, 0), D.GC[D.gr(z)])
	ui.say("%s 2장을 %s 1장으로 바꿨어요" % [D.nm(a), D.nm(z)])
	check()


func pin(c: int, yes: bool) -> void:
	if not (game.pin(c) if yes else game.unpin(c)): return
	sound.play("latch" if yes else "paper")
	if grip == "metal" and game.has(D.LION): grip = ""
	refresh()
	ui.close()
	ui.say("%s: %s" % [D.nm(c), D.FX[D.FX_OF[c]]] if yes else "%s 뺐어요" % D.nm(c), 3.0)


func _hop(c: MeshInstance3D) -> void:
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector3.ONE * 1.5, 0.1)
	tw.tween_property(c, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var m: ShaderMaterial = c.material_override
	tw.parallel().tween_method(func(v): m.set_shader_parameter("flash", v), 1.0, 0.0, 0.5)


func play_hand(i: int) -> void:
	var h: Dictionary = D.HANDS[i]
	var pay := game.hand_pay(i)
	var c := game.hand(i)
	if c.is_empty():
		sound.play("no")
		ui.say("아직 카드가 모자라요. 필요한 카드: %s" % h.d)
		return
	_to_slot(c.map(func(x): return room.album[x]))
	var k := 4 if h.pay >= 8000 else 3 if h.pay >= 4000 else 2 if h.pay >= 700 else 1
	sound.play(["", "hit", "big", "big", "jack"][k])
	if k >= 3 and not party.soft: sound.play("fan%d" % k)
	party.win(k, room.posters[i].button.global_position + Vector3(0.12, 0, 0))
	flash = [0, 0, 0.1, 0.35, 0.7][k]
	shake = [0, 0, 0, 0.2, 0.45][k]
	ui.say("%s! 상금 %s" % [h.n, D.won(pay)], 3.0)
	refresh()
	var me := run
	await get_tree().create_timer(1.1).timeout # 돈이 쏟아지는 걸 보러 정면으로
	if me == run and mode == "" and view == -1 and ui.open == "": look_to(0)
	check()


func buy_tool(id: String) -> void:
	var t := D.tool(id)
	if game.s.tools.has(id): 
		ui.say("이미 샀어요. 내 테이블 위에 있어요")
		return
	if not game.buy_tool(id):
		sound.play("no")
		ui.say("%s까지 %s 모자라요" % [t.n, D.won(t.cost - game.s.m)])
		return
	sound.play("big")
	party.win(2, room.tool_slots[id].model.global_position)
	refresh()
	ui.say("%s 마련했어요! 테이블에서 집어 팩에 대 보세요" % (t.n + ("를" if t.n.ends_with("기") else "을")), 3.5)
	check()


func take_loan() -> void:
	if game.loan(): sound.play("cash")
	refresh()
	ui.close()


func repay() -> void:
	if not game.repay():
		sound.play("no")
		ui.say("%s 모자라요" % D.won(game.s.owe - game.s.m))
		return
	sound.play("big")
	ui.say("외상을 다 갚았어요")
	refresh()
	check()


## 끝났는지, 돈이 떨어졌는지 본다
func check() -> void:
	if mode != "" or busy or ui.open != "" or auto: return
	if game.finished(): finale()
	elif game.bankrupt(): ui.show_panel("over")
	elif game.broke(): ui.show_panel("loan")


func finale() -> void:
	mode = "scene"
	grip = ""
	game.s.won = true
	_store()
	ui.set_acts("", "", [])
	view = -1
	var me := run
	await get_tree().create_timer(0.9).timeout
	for i in D.N:
		if me != run: return
		_hop(room.album[i])
		if i % 5 == 0: sound.play("peg", 8.0, 0.8 + i * 0.008)
		await get_tree().create_timer(0.025).timeout
	if me != run: return
	sound.play("jack")
	sound.play("fan4")
	party.last = [0, -99.0]
	party.win(4, room.album[45].global_position + Vector3(0.35, 0, 0))
	flash = 0.9
	shake = 0.5
	await get_tree().create_timer(3.6).timeout
	if me != run: return
	mode = ""
	ui.show_panel("win")


# ── 마우스와 키보드 ──
func look_to(v: int) -> void:
	if mode != "": return
	view = clampi(v, -1, 1)
	if view != 0: grip = ""
	sound.play("click", -6.0)


func _ray(p: Vector2) -> Dictionary:
	var a := cam.project_ray_origin(p)
	var q := PhysicsRayQueryParameters3D.create(a, a + cam.project_ray_normal(p) * 8.0, 2)
	return get_world_3d().direct_space_state.intersect_ray(q)


func _pick() -> void:
	var hit := _ray(mouse) if mode == "" and ui.open == "" else {}
	var b: Node3D = hit.get("collider")
	var id: String = b.get_meta("id") if b else ""
	var n: Node3D = b.get_meta("pack") if id == "pack" else b
	if id == "tool" and not tools[b.get_meta("i")].visible: id = ""
	if not is_instance_valid(over): over = null
	if n != over:
		if over is Pack: over.setp("hot", 0.0)
		dwell = 0.0
		if n is Pack: n.setp("hot", 1.0)
	over = n
	over_id = id


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _press()
		else: _release()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		if grip != "": grip = ""
		elif mode == "look": put_down()
	elif e is InputEventMouseMotion and drag != "":
		match drag:
			"tear":
				_tear_to(_stage(mouse, NEAR).x / 0.86)
				sound.scratch(clampf(absf(e.relative.x) / 40.0, 0, 1))
			"card":
				var p := _stage(mouse, NEAR)
				fling = fling.lerp(Vector2(p.x, p.y) - pull - Vector2(cards[turn].position.x, cards[turn].position.y - 0.045), 0.5)
				_slide(Vector2(p.x, p.y) - pull)
			"spin": if held: held.spin = Vector2(clampf(held.spin.x + e.relative.x * 0.008, -3.3, 3.3), clampf(held.spin.y + e.relative.y * 0.006, -0.8, 0.8))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F11: full()
			KEY_ESCAPE:
				if ui.open != "":
					if ui.open not in ["intro", "loan", "over", "win"]: ui.close()
				elif grip != "": grip = ""
				elif mode == "look" or (mode == "reveal" and not busy and turn >= cards.size() - 1): put_down()
				elif mode == "": ui.show_panel("menu")
			KEY_LEFT, KEY_A: if ui.open == "": look_to(view - 1)
			KEY_RIGHT, KEY_D: if ui.open == "": look_to(view + 1)
			KEY_SPACE, KEY_ENTER: if ui.open == "": go_on()
			KEY_1, KEY_2, KEY_3, KEY_4: if testing: set_speed([1, 2, 4, 8][e.keycode - KEY_1])


## 스페이스: 지금 차례의 다음 일
func go_on() -> void:
	if busy: return
	if mode == "" and view == 0 and game.s.packs.size(): next_pack()
	elif mode == "look" and own: open_pack()
	elif mode == "look": _buy_held()
	elif mode == "reveal" and turn < cards.size() - 1: flip(Vector2(1, 0.25))
	elif mode == "reveal" and game.s.packs.size(): next_pack()
	elif mode == "reveal": put_down()


func _press() -> void:
	if ui.open != "" or busy: return
	if mode == "look":
		var q := (_stage(mouse, NEAR) - Vector3(0, 0.05, 0)) / 0.86
		if absf(q.x) > Pack.W * 0.9 or absf(q.y) > Pack.H * 0.75: 
			put_down()
			return
		if own and q.y > Pack.H * 0.2 and absf(held.spin.x) < 0.6:
			drag = "tear"
			if tear == 0.0: tear_dir = -1.0 if q.x > 0 else 1.0
			_tear_to(q.x)
		else: drag = "spin"
		return
	if mode == "reveal":
		if turn < cards.size() - 1 and not rush:
			drag = "card"
			fling = Vector2.ZERO
			var p := _stage(mouse, NEAR)
			pull = Vector2(p.x, p.y)
		return
	if mode != "": return
	_pick()
	match over_id:
		"pack":
			var n: Pack = over
			var mine: bool = n.p in game.s.packs
			if n.has_meta("bye"): return
			if grip == "stamp":
				if mine: _sell(n)
				else: ui.say("아직 내 팩이 아니에요")
			elif grip != "": _use(n, grip)
			else: pick_up(n)
		"tool":
			var id: String = over.get_meta("i")
			grip = "" if grip == id else id
			sound.play("click")
		"box": buy_box()
		"bus": ride_bus()
		"dups": sell_dups()
		"wait": ui.say("테이블에 자리가 나면 저절로 나와요")
		"slot": ui.say("도장을 들고 안 뜯은 팩을 누르거나, 겹친 카드 더미를 누르세요")
		"shop": buy_tool(over.get_meta("i"))
		"owe": repay()
		"hand": play_hand(over.get_meta("i"))
		"card":
			var c: int = over.get_meta("i")
			if game.s.inv[c]: ui.show_panel("card", c)
			else: ui.say("아직 없는 카드예요: %s" % D.nm(c) + ("  (꽂으면 %s)" % D.FX[D.FX_OF[c]] if D.FX_OF.has(c) else ""), 3.5)
		"pin":
			var i: int = over.get_meta("i")
			if i < game.s.pin.size(): ui.show_panel("card", game.s.pin[i])
			else: ui.say("효과가 적힌 카드를 카드첩에서 눌러 꽂으세요")
		_: grip = ""


func _release() -> void:
	if drag == "card" and mode == "reveal" and turn < cards.size():
		var c := cards[turn]
		if fling.length() > 0.012 and Vector2(c.position.x, c.position.y - 0.045).length() > 0.03 and fling.y > -0.01: flip(fling)
		else: # 덜 밀면 제자리로 돌아온다
			var tw := create_tween().set_parallel()
			tw.tween_property(c, "position", _deck_at(turn), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "rotation", Vector3.ZERO, 0.18)
	if drag != "": sound.scratch(0)
	drag = ""


func _tips() -> void:
	var t := ""
	if mode == "" and ui.open == "":
		if grip == "stamp": t = "팔기 도장: 팔 팩을 누르세요. 빈 곳을 누르면 내려놔요"
		elif grip == "scale": t = "저울에 올릴 팩을 누르세요. 빈 곳을 누르면 그만해요"
		elif grip != "": t = "%s: 팩 위를 훑어 보세요. 빈 곳을 누르면 내려놔요" % D.tool(grip).n
		else:
			match over_id:
				"pack": t = "눌러서 집어 보기"
				"tool":
					var id: String = over.get_meta("i")
					t = "팔기 도장: 안 뜯은 팩을 바로 팔아요" if id == "stamp" else "%s: %s" % [D.tool(id).n, D.tool(id).d]
				"box": t = "5장 팩 %d개. 초레어 4장, 대박 1장이 반드시 있어요" % D.BOX_N
				"bus": t = "새 팩들과 새 유행을 만나요. 올려 둔 배수는 1.0배로 돌아가요" if not game.has(D.KEEP) else "새 팩들과 새 유행을 만나요"
				"dups": if game.dup_n(): t = "겹친 카드 모두 팔기. 카드첩에는 한 장씩 남아요"
				"money": t = "내 돈 %s" % D.won(game.s.m)
				"shop": t = D.tool(over.get_meta("i")).d
				"hand":
					var h: Dictionary = D.HANDS[over.get_meta("i")]
					t = h.d
					if game.hand_take(over.get_meta("i")).size() and D.hand_cards(h, game.s.inv, true).is_empty(): t += ". 지금 내면 카드첩에 빈칸이 생겨요"
				"card":
					var c: int = over.get_meta("i")
					if game.s.inv[c]: t = "%s %d장, 한 장에 %s" % [D.nm(c), game.s.inv[c], D.won(game.val(c))]
					if D.FX_OF.has(c): t = (t if t else D.nm(c)) + "  ·  꽂으면 " + D.FX[D.FX_OF[c]]
				"pin":
					var i: int = over.get_meta("i")
					if i < game.s.pin.size(): t = D.FX[D.FX_OF[game.s.pin[i]]]
			if t == "" and view == 0 and not game.s.packs.is_empty(): t = "팩을 눌러 집거나 스페이스를 누르세요"
			elif t == "" and view == 0 and game.s.op == 0: t = "벽에 걸린 팩을 눌러 보세요"
		if t != hint:
			hint = t
			ui.note.text = t
			ui.note.visible = t != ""


func _hold_tool(dt: float) -> void:
	for id in tools:
		var n: Node3D = tools[id]
		var t := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-80 if id in ["loupe", "metal", "light"] else 14 if id == "scale" else 0)), REST[id])
		if id == "light": t.basis = Basis(Vector3.UP, 0.25) * t.basis
		var on: bool = id == grip and id != "scale"
		if on:
			var dir := cam.project_ray_normal(mouse)
			var at := cam.global_position + dir * 0.95
			var b := cam.global_basis
			match id:
				"loupe": t = Transform3D(b * Basis(Vector3.BACK, 0.45), at - (b * Basis(Vector3.BACK, 0.45)) * Vector3(0, 0.05, 0))
				"metal": t = Transform3D(b * Basis(Vector3.BACK, 0.5), at - (b * Basis(Vector3.BACK, 0.5)) * Vector3(0, 0.02, 0) + b * Vector3(0.07, -0.13, 0))
				"light":
					var aim := cam.global_position + dir * 2.0 - (at + b * Vector3(0.16, -0.14, 0.1))
					var y := aim.normalized()
					var x := y.cross(b.y).normalized()
					t = Transform3D(Basis(x, y, x.cross(y)), at + b * Vector3(0.16, -0.14, 0.1))
				"stamp": t = Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(62)), at + b * Vector3(0.0, -0.02, 0.0) + dir * (0.1 if drag == "" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0))
		n.global_transform = n.global_transform.interpolate_with(t, 1.0 - exp(-dt * (30.0 if on else 10.0)))
	var lens: MeshInstance3D = tools.loupe.get_node("Lens")
	lens.visible = grip == "loupe"
	if lens.visible:
		var size := get_viewport().get_visible_rect().size
		lens.material_override.set_shader_parameter("mid", cam.unproject_position(lens.global_position) / size)
	tools.light.get_node("Beam").visible = grip == "light"
	# 훑기만 해도 검사된다
	if grip in ["loupe", "metal", "light"] and over_id == "pack" and is_instance_valid(over):
		dwell += dt
		if dwell > 0.13: _use(over, grip)


func _process(dt: float) -> void:
	var goal_yaw := -90.0 * view
	yaw = lerpf(yaw, goal_yaw, 1.0 - exp(-dt * 8.0))
	var side := absf(yaw) / 90.0
	shake = maxf(0.0, shake - dt * 0.7)
	flash = maxf(0.0, flash - dt * 1.6)
	cam.fov = lens_fov + 4.5 * side
	cam.rotation = Vector3(deg_to_rad(lerpf(-15.5, -5.5, side)) + sin(Time.get_ticks_msec() * 0.05) * 0.006 * shake, deg_to_rad(yaw) + cos(Time.get_ticks_msec() * 0.043) * 0.006 * shake, 0)
	post.material.set_shader_parameter("flash", flash)
	var near := mode in ["look", "reveal"]
	cam.attributes.dof_blur_far_enabled = near and quality > 0
	front.light_energy = move_toward(front.light_energy, 1.0 if near else 0.0, dt * 4.0)
	room.dim = move_toward(room.dim, 0.72 if mode == "reveal" else 0.5 if near else (0.25 if party.lv == 4 else 0.0), dt * 1.8)
	_pick()
	if held: held.to = _hold_at()
	for id in packs: packs[id].go(dt)
	_hold_tool(dt)
	_tips()
	var still := absf(yaw - goal_yaw) < 0.3
	crisp.show_all(still and mode == "" and ui.open == "" and room.shut < 0.01 and party.lv < 3)
	crisp.hole = mouse if grip != "" and grip != "scale" else Vector2(-999, -999)
	crisp.hole_r = get_viewport().get_visible_rect().size.y * (0.1 if grip == "loupe" else 0.07)
	shown = lerpf(shown, game.s.m, 1.0 - exp(-dt * 7.0))
	if absf(shown - game.s.m) < 3: shown = game.s.m
	ui.cash.text = D.won(roundi(shown))
	if view == 0 and still and mode != "reveal": # 돈은 보고 있을 때 쏟아진다
		var d := money.sync(game.s.m)
		if d > 0: sound.play("pour%d" % (2 if d >= 8000 else 1 if d >= 1500 else 0), clampf(-5.0 + d / 2500.0, -5.0, 6.0))
		elif d < 0: sound.play("coin")
	save_t += dt
	if save_t > 3.0:
		save_t = 0.0
		_store()
	if auto: _auto(dt)


# ── 시험 모드의 손 대신 하기 ──
func _auto(dt: float) -> void:
	auto_t -= dt
	if auto_t > 0 or busy or ui.open != "": return
	auto_t = 0.35
	if mode != "":
		go_on()
		return
	if game.finished():
		auto = false
		finale()
		return
	var a := Bot.next(game)
	var need: int = {hand = -1, swap = -1, sell = -1, pin = -1, unpin = -1, tool = 1, repay = 1}.get(a[0], 0)
	if view != need:
		auto_t = 0.6
		look_to(need)
		return
	match a[0]:
		"stop":
			auto = false
			check()
		"loan": take_loan()
		"repay": repay()
		"swap": swap(a[1])
		"pin": pin(a[1], true)
		"unpin": pin(a[1], false)
		"hand": play_hand(a[1])
		"open":
			game.s.packs.erase(a[1]) # 고른 팩을 맨 앞으로
			game.s.packs.push_front(a[1])
			refresh()
			pick_up(packs[a[1].id])
		"tool": buy_tool(a[1])
		"use":
			if packs.has(a[1][0].id): _use(packs[a[1][0].id], a[1][1])
			else: game.use(a[1][0], a[1][1])
			auto_t = 0.12
		"buy": pick_up(packs[a[1].id])
		"box": buy_box()
		"dups": sell_dups()
		"sell": sell_one(a[1])
		"bus": ride_bus()
