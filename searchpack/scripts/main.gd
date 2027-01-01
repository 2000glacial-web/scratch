extends Node3D
## 장면을 모으고 마우스 조작을 맡는다. 규칙은 game.gd, 숫자는 data.gd에 있다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Room := preload("res://scripts/room.gd")
const Pack := preload("res://scripts/pack.gd")
const Card := preload("res://scripts/card.gd")
const Figure := preload("res://scripts/figure.gd")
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
var slot_of := {} ## 진열대의 몇 번째 자리인지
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
var cover: Card
var cover_base := 0.0
var cover_was := 0.0
var fresh := []
var toy: Figure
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
	slot_of.clear()
	held = null
	mode = ""
	grip = ""
	view = 0
	party.calm()
	for i in game.s.shelf.size(): slot_of[game.s.shelf[i].id] = i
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
		"box": s.packs.append_array(D.mk_box(s.q, s.bl))
		"g1", "g2", "g3":
			var g := int(k[1])
			var p := D.mk_pack(s.bl, maxi(0, g - 1), s.q)
			p.cards[2] = randi_range(0, 3) * 4 + g
			s.packs.push_front(p)
		"cards":
			for c in 15: s.inv[c] = maxi(1, s.inv[c])
			s.inv[15] = 0
		"poor":
			s.m = 0
			s.packs = []
			s.inv = s.inv.map(func(_x): return 0)
	refresh()
	ui.close()


# ── 팩의 자리 ──
func _shelf_at(i: int) -> Transform3D:
	var top := i < 5
	var x := -1.24 + i * 0.41 if top else -1.035 + (i - 5) * 0.41
	var b := Basis(Vector3.RIGHT, deg_to_rad(-5)).scaled(Vector3.ONE * 1.25)
	return Transform3D(b, Vector3(x, (1.72 if top else 1.15) + Room.DROP, Room.FRONT - (0.27 if top else 0.24)))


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
		for c in 16: for i in maxi(0, game.s.inv[c] - 1): list.append(c)
		list.sort_custom(func(a, b): return D.gr(a) < D.gr(b))
		room.set_dups(list, game.dup_v())
	var keep := {}
	for p in game.s.shelf:
		var t := _shelf_at(slot_of.get(p.id, 0))
		var n := _node(p, t)
		n.to = t
		n.refresh(false, n == held)
		_tag(n, false)
		keep[p.id] = true
	var fresh_n := 0
	for i in mini(TABLE_N, game.s.packs.size()):
		var p: Dictionary = game.s.packs[i]
		if not packs.has(p.id): fresh_n += 1
		var far: bool = not packs.has(p.id)
		var n := _node(p, Transform3D(Basis().scaled(Vector3.ONE * 0.3), Room.BOX_AT if game.s.packs.size() < TABLE_N + 1 or i < 1 else Room.WAIT), fresh_n * 0.05 if far else 0.0)
		n.to = _table_at(i)
		n.refresh(true, n == held)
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
		l.position = Vector3(0, -Pack.H / 2 + [0.0, 0.056, 0.1][i], 0.035) if mine else Vector3(0, -Pack.H / 2 + 0.085 - i * 0.05, 0.035)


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
			for t in D.TOOLS:
				if game.s.tools.has(t.id) and not p.seen.has(t.id): list.append([t.n, _use.bind(held, t.id), "white"])
			if own:
				list.append(["안 뜯고 팔기 %s" % D.won(D.sealed(p)), _sell_held, "yellow"])
			else:
				list.append(["%s에 사기" % D.won(D.PACK), _buy_held, "red", game.s.m >= D.PACK])
			list.append(["내려놓기", put_down, ""])
			var t := "%s라인 카드팩" % D.LN[p.line]
			if p.seen.has("loupe"): t += "  ·  띠 %s, 별 %s" % ["아래" if p.f[0] else "위", "오른쪽" if p.f[1] else "왼쪽"]
			if p.seen.has("scale"): t += "  ·  %.2fg" % p.w
			if p.seen.has("metal"): t += "  ·  %s" % ("삑!" if p.b else "조용")
			if p.seen.has("light"): t += "  ·  마지막 카드는 %s" % D.SU[D.suit(p.cards[2])]
			ui.set_acts("", t + ("\n윗부분을 누른 채 옆으로 그으면 뜯어져요" if own else ""), list)
		"":
			ui.set_acts("", "", [])
			hint = "?"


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
	if not is_instance_valid(n) or not game.use(n.p, id): return
	match id:
		"loupe": sound.play("lens")
		"scale":
			sound.play("weigh")
			_weigh(n)
		"metal":
			sound.play("beep" if n.p.b else "none")
			if n.p.b: n.jig = 0.7
			var led: StandardMaterial3D = tools.metal.get_node("Led").material_override
			led.emission_energy_multiplier = 7.0 if n.p.b else 0.3
			get_tree().create_timer(0.35).timeout.connect(func(): led.emission_energy_multiplier = 0.15)
		"light": sound.play("click")
	n.refresh(own or n.p in game.s.packs, n == held)
	if mode == "look": _acts()
	elif n.p in game.s.packs: room.refresh(game)


func _weigh(n: Pack) -> void:
	var l: Label3D = tools.scale.get_node("Read")
	l.text = "%.2f" % n.p.w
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
	fresh = game.open(p)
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
	for i in 3:
		var c := Card.new(p.cards[i])
		cam.add_child(c)
		c.position = Vector3(0, 0.04, -NEAR - 0.001 + (i - 1) * 0.004)
		c.scale = Vector3.ONE * 0.72
		cards.append(c)
	cover = Card.new()
	cam.add_child(cover)
	cover.scale = Vector3.ONE * 0.86
	cover.visible = false
	cards[2].visible = false # 마지막 카드는 아직 안 보여 준다
	var up := create_tween()
	up.tween_interval(0.12)
	up.tween_property(cards[0], "position:y", 0.27, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	up.parallel().tween_property(cards[1], "position:y", 0.25, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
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
	for i in 2:
		out.tween_property(cards[i], "position", Vector3(-0.3 if i == 0 else 0.3, 0.06, -NEAR - 0.02), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		out.tween_property(cards[i], "rotation:z", 0.07 if i == 0 else -0.07, 0.3)
	cards[2].position = Vector3(0, 0.05, -NEAR - 0.004)
	cards[2].scale = Vector3.ONE * 0.86
	cover.position = Vector3(0, -0.5, -NEAR + 0.004)
	cover.visible = true
	out.tween_property(cover, "position:y", 0.05, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await out.finished
	if me != run: return
	cards[2].visible = true
	cover_base = 0.0
	cover_was = 0.0
	busy = false
	for i in 2: if D.gr(p.cards[i]) == 1: sound.play("hit", -6.0)
	ui.set_acts("마지막 한 장", "덮개를 누른 채 옆으로 밀어 보세요", [["한 번에 보기", func(): show_last(1.0), "yellow"]])


func _slide(x: float) -> void:
	var v := absf(x - cover_was)
	sound.scratch(clampf(v * 25.0, 0.0, 0.7))
	cover_was = x
	cover.position.x = x
	cover.position.y = 0.05 + absf(x) * 0.03
	cover.rotation.z = -x * 0.55
	if absf(x) > Card.W * 0.86 * 0.62: show_last(signf(x))


func show_last(side: float) -> void:
	if busy or mode != "reveal" or not cover: return
	busy = true
	drag = ""
	sound.scratch(0)
	var me := run
	var c := cover
	cover = null
	var tw := create_tween()
	tw.tween_property(c, "position", Vector3(side * 0.9, 0.12, -NEAR + 0.05), 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(c, "rotation:z", -side * 0.7, 0.28)
	tw.tween_callback(c.queue_free)
	var k: int = cards[2].c
	var g := D.gr(k)
	var at := cards[2].global_position
	if g >= 2: await get_tree().create_timer(0.16).timeout
	if me != run: return
	sound.play(["blank", "hit", "big", "jack"][g])
	if g >= 2 and not party.soft: sound.play("fan%d" % (g + 1))
	party.win([0, 2 if fresh[2] else 1, 3, 4][g], at)
	flash = [0.0, 0.0, 0.35, 0.8][g]
	shake = [0.0, 0.0, 0.2, 0.5][g]
	var pop := create_tween()
	pop.tween_property(cards[2], "scale", Vector3.ONE * (0.86 * [1.0, 1.06, 1.12, 1.16][g]), 0.12).set_ease(Tween.EASE_OUT)
	pop.tween_property(cards[2], "scale", Vector3.ONE * 0.86, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if g == 3: # 카드에서 모형이 튀어나온다
		toy = Figure.new(D.suit(k))
		cam.add_child(toy)
		toy.position = Vector3(0, 0.085, -NEAR + 0.01)
		toy.scale = Vector3.ONE * 0.05
		var tt := create_tween()
		tt.tween_property(toy, "scale", Vector3.ONE * 0.62, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tt.parallel().tween_property(toy, "position", Vector3(0, 0.1, -NEAR + 0.13), 0.7).set_ease(Tween.EASE_OUT)
		tt.parallel().tween_property(toy, "rotation:y", TAU + 0.35, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await get_tree().create_timer([0.15, 0.25, 0.7, 1.5][g]).timeout
	if me != run: return
	busy = false
	var list := []
	if game.s.packs.size(): list.append(["다음 팩 집기 (스페이스)", next_pack, "red"])
	list.append(["카드 챙기기", put_down, "" if list.size() else "red"])
	ui.set_acts(["꽝이네요", "고급 카드", "반짝이 떴다!", "대박!"][g], "%s%s  ·  지금 팔면 %s" % ["카드첩에 없던 카드예요! " if fresh[2] else "", D.nm(k), D.won(game.val(k))], list)


## 다 본 카드는 새 카드면 왼쪽 카드첩으로, 겹친 카드면 테이블 더미로 간다
func _dismiss() -> void:
	party.stop()
	if cover:
		cover.queue_free()
		cover = null
	var list := cards.duplicate()
	if toy: list.append(toy)
	for i in list.size():
		var c: Node3D = list[i]
		if not is_instance_valid(c): continue
		c.reparent(self)
		var left: bool = i < 3 and fresh.size() == 3 and not fresh[i]
		var to: Vector3 = Room.DUPS + Vector3(0, 0.1, 0) if left else cam.global_transform * Vector3(-1.3, 0.15, -1.1)
		var tw := create_tween()
		tw.tween_property(c, "global_position", to, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if left: tw.parallel().tween_property(c, "rotation", Vector3(-PI / 2, 0, 0), 0.34)
		tw.tween_callback(c.queue_free)
	cards.clear()
	toy = null
	sound.play("paper")


func _clear_cards() -> void:
	for c in cards: if is_instance_valid(c): c.queue_free()
	cards.clear()
	if cover: cover.queue_free()
	cover = null
	if toy: toy.queue_free()
	toy = null


# ── 가게에서 하는 일 ──
func buy_box() -> void:
	if game.s.packs.size() > D.MAX_PACKS: 
		ui.say("팩이 너무 많아요. 먼저 뜯거나 파세요")
		return
	if not game.buy_box():
		sound.play("no")
		ui.say("새 상자는 %s이에요. %s 모자라요" % [D.won(D.BOX), D.won(D.BOX - game.s.m)])
		return
	sound.play("pop")
	sound.play("cash")
	party.win(1, Room.BOX_AT)
	refresh()


func ride_bus() -> void:
	if busy: return
	if game.s.m < D.BUS:
		sound.play("no")
		ui.say("%s이 있어야 가요" % D.won(D.BUS))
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
	slot_of.clear()
	for i in game.s.shelf.size(): slot_of[game.s.shelf[i].id] = i
	refresh()
	await get_tree().create_timer(0.25).timeout
	if me != run: return
	tw = create_tween()
	tw.tween_property(room, "shut", 0.0, 0.5).set_ease(Tween.EASE_OUT)
	busy = false
	ui.say("다른 가게에 왔어요. 오늘은 %s 카드가 유행이에요" % D.SU[game.s.hot])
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
		var c := Card.new(a.c)
		add_child(c)
		c.global_transform = a.global_transform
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


func swap(a: int, z: int) -> void:
	if not game.swap(a, z): return
	sound.play("big")
	ui.close()
	refresh()
	_hop(room.album[z])
	party.win(2, room.album[z].global_position + Vector3(0.1, 0, 0))
	ui.say("%s 2장을 %s 1장으로 바꿨어요" % [D.nm(a), D.nm(z)])
	check()


func _hop(c: Node3D) -> void:
	var y := c.scale
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector3.ONE * 1.5, 0.12)
	tw.tween_property(c, "scale", Vector3.ONE * 1.22, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.mat.set_shader_parameter("flash", 1.0)
	tw.parallel().tween_method(func(v): c.mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.5)


func play_hand(i: int) -> void:
	var h: Dictionary = D.HANDS[i]
	var c := game.hand(i)
	if c.is_empty():
		sound.play("no")
		ui.say("아직 카드가 모자라요. %s이 있어야 해요" % h.d)
		return
	_to_slot(c.map(func(x): return room.album[x]))
	var k := 4 if h.pay >= 18000 else 3 if h.pay >= 8000 else 2 if h.pay >= 1200 else 1
	sound.play(["", "hit", "big", "big", "jack"][k])
	if k >= 3 and not party.soft: sound.play("fan%d" % k)
	party.win(k, room.posters[i].button.global_position + Vector3(0.12, 0, 0))
	flash = [0, 0, 0.1, 0.35, 0.7][k]
	shake = [0, 0, 0, 0.2, 0.45][k]
	ui.say("%s! 상금 %s" % [h.n, D.won(h.pay)], 3.0)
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
	for i in 16:
		if me != run: return
		_hop(room.album[D.suit(i) * 4 + D.gr(i)])
		sound.play("peg", 8.0, 0.8 + i * 0.07)
		await get_tree().create_timer(0.12).timeout
	if me != run: return
	sound.play("jack")
	sound.play("fan4")
	party.last = [0, -99.0]
	party.win(4, room.album[6].global_position + Vector3(0.35, 0, 0))
	flash = 0.9
	shake = 0.5
	for f in room.figures:
		var y: float = f.position.y
		var tw := create_tween().set_loops(5)
		tw.tween_property(f, "position:y", y + 0.09, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(f, "position:y", y, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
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
			"cover": if cover: _slide(cover_base + _stage(mouse, NEAR).x - drag_x)
			"spin": if held: held.spin = Vector2(clampf(held.spin.x + e.relative.x * 0.008, -3.3, 3.3), clampf(held.spin.y + e.relative.y * 0.006, -0.8, 0.8))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F11: full()
			KEY_ESCAPE:
				if ui.open != "":
					if ui.open not in ["intro", "loan", "over", "win"]: ui.close()
				elif grip != "": grip = ""
				elif mode == "look" or (mode == "reveal" and not busy and not cover): put_down()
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
	elif mode == "reveal" and cover: show_last(1.0)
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
		if cover:
			drag = "cover"
			drag_x = _stage(mouse, NEAR).x
			cover_base = cover.position.x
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
			else: ui.say("아직 없는 %s %s 카드예요" % [D.SU[D.suit(c)], D.GR[D.gr(c)]])
		_: grip = ""


func _release() -> void:
	if drag == "cover" and cover: cover_base = cover.position.x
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
				"box": t = "%s라인 %d팩. 반짝 4장, 대박 1장이 반드시 있어요" % [D.LN[game.s.bl], D.BOX_N]
				"bus": t = "새 낱팩 9개와 새 유행을 만나요"
				"dups": if game.dup_n(): t = "겹친 카드 모두 팔기. 카드첩에는 한 장씩 남아요"
				"money": t = "내 돈 %s" % D.won(game.s.m)
				"shop": t = D.tool(over.get_meta("i")).d
				"hand":
					var h: Dictionary = D.HANDS[over.get_meta("i")]
					t = h.d
					if D.hand_cards(h, game.s.inv).size() and D.hand_cards(h, game.s.inv, true).is_empty(): t += ". 지금 내면 카드첩에 빈칸이 생겨요"
				"card":
					var c: int = over.get_meta("i")
					if game.s.inv[c]: t = "%s %d장, 한 장에 %s" % [D.nm(c), game.s.inv[c], D.won(game.val(c))]
			if t == "" and view == 0 and not game.s.packs.is_empty(): t = "팩을 눌러 집거나 스페이스를 누르세요"
			elif t == "" and view == 0 and game.s.op == 0: t = "진열대에서 마음에 드는 팩을 눌러 보세요"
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
	var need: int = {hand = -1, swap = -1, sell = -1, tool = 1, repay = 1}.get(a[0], 0)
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
		"swap": swap(a[1][0], a[1][1])
		"hand": play_hand(a[1])
		"open": pick_up(packs[a[1].id])
		"tool": buy_tool(a[1])
		"use":
			_use(packs[a[1][0].id], a[1][1])
			auto_t = 0.12
		"buy": pick_up(packs[a[1].id])
		"box": buy_box()
		"dups": sell_dups()
		"sell": sell_one(a[1])
		"bus": ride_bus()
