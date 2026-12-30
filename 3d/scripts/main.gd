extends Node3D
## 장면을 모으고 마우스 조작을 맡는다. 규칙은 game.gd, 숫자는 data.gd에 있다.

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Room := preload("res://scripts/room.gd")
const Machines := preload("res://scripts/machines.gd")
const Party := preload("res://scripts/party.gd")
const Ticket := preload("res://scripts/ticket.gd")
const Money := preload("res://scripts/money.gd")
const Helpers := preload("res://scripts/helpers.gd")
const UI := preload("res://scripts/ui.gd")
const Chart := preload("res://scripts/chart.gd")
const Sound := preload("res://scripts/sound.gd")
const Shop := preload("res://scripts/shop.gd")
const Tunnel := preload("res://scripts/tunnel.gd")
const Ending := preload("res://scripts/ending.gd")
const Deco := preload("res://scripts/deco.gd")
const SAVE := "user://save.dat"
const REST := Vector3(0.6, 0.762, 0.36) ## 긁는 동전이 쉬는 자리
const STACK := Vector3(0.7, 0.756, 0.03) ## 긁은 복권 더미
const QUEUE := Vector3(-0.44, 0.756, -0.3) ## 아직 안 긁은 복권
const CAM := Vector3(0, 1.86, 1.28)

var game := Game.new()
var room := Room.new()
var machines := Machines.new()
var party := Party.new() ## 당첨 효과
var ticket := Ticket.new()
var money := Money.new()
var helpers := Helpers.new()
var deco := Deco.new()
var shop := Shop.new()
var tunnel := Tunnel.new()
var ending := Ending.new()
var view := 0 ## 보는 쪽: -1 왼쪽 뽑기, 0 정면, 1 오른쪽 상점
var yaw := 0.0
var feeding := [] ## 판매기로 들어가는 복권들
var ui := UI.new()
var sound := Sound.new()
var cam := Camera3D.new()
var post := ColorRect.new()
var fx := {}
var quality := 1

var shown_cash := 0.0
var held := false ## 긁는 동전을 쥐고 있는지
var tool_ := Node3D.new()
var tool_was := Vector3.ZERO
var hand := Vector3.ZERO ## 마우스가 가리키는 테이블 위 점
var drag := {}
var last := Vector3.ZERO
var speed := 0.0
var card := Node3D.new()
var pack: Node3D
var drop_at := Vector3.ZERO ## 손에서 놓은 복권의 자리
var bundle := Node3D.new()
var stack_view: Array[Node3D] = []
var queue_view: Array[Node3D] = []
var over := "" ## 마우스 밑에 있는 것
var flash := 0.0
var shake := 0.0
var save_t := 0.0
var saving := true
var mouse := Vector2.ZERO
var hold_t := 0.0
var idle := 0.0 ## 마지막으로 손을 댄 뒤 지난 시간
var tipsy := 0.0 ## 소주를 겹쳐 마셨을 때 0~1
var sleepy := 0.0 ## 컵라면을 겹쳐 먹었을 때 0~1
var tool_w := 0.0
var low := 0.0 ## 땅굴을 볼 때 고개를 더 숙이는 각도
var me_t := 0.0 ## 카운터 너머의 나를 바라본 시간


func _ready() -> void:
	get_window().title = "복권방 탈출"
	get_window().min_size = Vector2i(960, 540)
	add_child(room)
	machines.game = game
	add_child(machines)
	party.main = self
	party.machines = machines
	party.room = room
	add_child(party)
	ticket.game = game
	ticket.position = Vector3(0, 0.7525, 0.17)
	add_child(ticket)
	add_child(money)
	helpers.game = game
	helpers.money = money
	var slot := machines.inlet.global_transform
	helpers.path[4] = slot.origin + slot.basis.z.normalized() * 0.1 - slot.basis.x.normalized() * 0.3
	add_child(helpers)
	deco.game = game
	add_child(deco)
	add_child(sound)
	shop.game = game
	add_child(shop)
	tunnel.game = game
	add_child(tunnel)
	ending.main = self
	add_child(ending)
	_props()
	cam.position = CAM
	cam.rotation_degrees.x = -22.0
	add_child(cam)
	cam.make_current()

	var c1 := CanvasLayer.new()
	c1.layer = 0
	add_child(c1)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/screen.gdshader")
	post.material = sm
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c1.add_child(post)
	var c2 := CanvasLayer.new()
	c2.layer = 1
	add_child(c2)
	ui.main = self
	ui.game = game
	c2.add_child(ui)

	game.sfx.connect(sound.play)
	game.said.connect(ui.say)
	game.popped.connect(_news)
	game.spilled.connect(func(m, v, big):
		var ratio: float = v / game.price()
		var from := machines.mouth(m)
		machines.show_win(m, v)
		money.spill(from[0], v, ratio, from[1])
		machines.hit(m, 2.0 if big else 1.0)
		sound.play("pour%d" % (2 if ratio >= 12 else 1 if ratio >= 3 else 0), clampf(-7.0 + 3.0 * log(1.0 + ratio), -6.0, 6.0))
		party.win(m, ratio / game.bonus(m)))
	game.boomed.connect(bump)
	game.ticket_changed.connect(func():
		ticket.refresh()
		_draw_cards())
	game.pile_changed.connect(_draw_cards)
	game.sold.connect(_feed_seller)
	game.item_ready.connect(func(): ui.show_panel("item"))
	game.shelf_changed.connect(deco.refresh)
	game.bought.connect(func(id): if id == "brush": _make_tool())
	game.bought.connect(shop.sold)
	game.escaped.connect(_win)
	game.bought.connect(func(id): if id in ["bread", "water"]: sound.play("cash"))
	deco.sfx.connect(sound.play)
	game.sfx.connect(func(k): if k == "knock": shop.knock_t = 0.0)
	game.visited.connect(func(): bump(0.0, 0.9))
	game.debt_paid.connect(func(_v): shop.sold("debt"))
	game.lost_game.connect(func(): ui.show_panel("lost"))
	game.fainted.connect(_faint)
	money.got.connect(func(v):
		game.collect(v)
		if randf() < 0.5: sound.play("clink"))
	money.clinked.connect(func(k): sound.play("clink"))
	for c in UI.CMD:
		set_fx(c[0], true)
	get_viewport().size_changed.connect(_fit)
	_fit()
	load_game()


func _props() -> void:
	# 주식 모니터: 테이블 뒤쪽 왼편에 작고 낮게
	var m := Node3D.new()
	m.position = Vector3(-0.77, 0.75, 0.04)
	m.rotation_degrees.y = 27
	add_child(m)
	var shell := K.tex("gray", 2.0, 0.1, 0.8, Color(1.1, 1.05, 0.9))
	K.box(m, Vector3(0.4, 0.27, 0.2), shell, Vector3(0, 0.155, -0.02), Vector3(-10, 0, 0))
	K.box(m, Vector3(0.24, 0.03, 0.2), shell, Vector3(0, 0.012, 0))
	var v := SubViewport.new()
	v.size = Vector2i(288, 180)
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var ch := Chart.new()
	ch.game = game
	ch.size = Vector2(288, 180)
	v.add_child(ch)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.1, 0.1, 0.1)
	sm.emission_enabled = true
	sm.emission_texture = v.get_texture()
	sm.emission_energy_multiplier = 1.15
	sm.roughness = 0.2
	K.plane(m, Vector2(0.34, 0.2125), sm, Vector3(0, 0.172, 0.084), Vector3(-10, 0, 0))
	K.spot(m, "stock", Vector3(0.42, 0.3, 0.24), Vector3(0, 0.15, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(0.35, 0.7, 1.0)
	l.light_energy = 0.25
	l.light_specular = 0.0
	l.omni_range = 0.5
	l.position = Vector3(0, 0.15, 0.2)
	m.add_child(l)

	add_child(tool_)
	tool_.position = REST
	_make_tool()
	K.spot(self, "tool", Vector3(0.2, 0.06, 0.2), REST)
	K.spot(self, "pile", Vector3(0.34, 0.06, 0.26), STACK + Vector3(0, 0.02, 0))
	for list in [[stack_view, STACK, 14], [queue_view, QUEUE, 9]]:
		for i in list[2]:
			var c := _card()
			c.position = list[1] + Vector3(sin(i * 7.0) * 0.008, i * 0.0035, cos(i * 5.0) * 0.008)
			c.rotation_degrees.y = sin(i * 3.7) * 7.0 + (-6 if list[0] == stack_view else 5)
			c.visible = false
			add_child(c)
			list[0].append(c)
	card = _card()
	pack = Node3D.new() # 고무줄로 묶은 복권 뭉치
	card.add_child(pack)
	K.box(pack, Vector3(0.318, 0.05, 0.198), K.flat(Color(0.8, 0.72, 0.58)), Vector3(0, -0.026, 0))
	K.box(pack, Vector3(0.022, 0.056, 0.206), K.flat(Color(0.85, 0.12, 0.1)), Vector3(-0.05, -0.024, 0))
	K.box(pack, Vector3(0.326, 0.056, 0.02), K.flat(Color(0.85, 0.12, 0.1)), Vector3(0, -0.024, 0.01))
	card.scale = Vector3.ONE * 1.25
	card.visible = false
	add_child(card)
	add_child(bundle)
	for i in 10:
		var q := MeshInstance3D.new()
		q.mesh = money.meshes[0] if not money.meshes.is_empty() else null
		q.position = Vector3(sin(i * 4.0) * 0.004, i * 0.014, cos(i * 3.0) * 0.004)
		bundle.add_child(q)
	bundle.visible = false


func _card() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	m.albedo_color = Color(0.5, 0.5, 0.5)
	K.plane(n, Vector2(0.32, 0.2), m, Vector3(0, 0.002, 0), Vector3(-90, 0, 0))
	K.box(n, Vector3(0.32, 0.003, 0.2), K.flat(Color(0.5, 0.47, 0.4)), Vector3.ZERO)
	return n


func _paint_card(n: Node3D, t: Dictionary) -> void:
	var m: StandardMaterial3D = n.get_child(0).material_override
	m.albedo_texture = load("res://art/ticket_%s.png" % t.k)


func _draw_cards() -> void:
	var s := game.s
	for i in stack_view.size():
		stack_view[i].visible = i < s.pile.size()
		if i < s.pile.size():
			_paint_card(stack_view[i], s.pile[s.pile.size() - 1 - i] if s.pile.size() > 14 else s.pile[i])
	for i in queue_view.size():
		queue_view[i].visible = i < s.q.size()
		if i < s.q.size():
			_paint_card(queue_view[i], s.q[s.q.size() - 1 - i])


## 긁개 모양: 동전에서 시작해 껌 떼는 스크래퍼로
func _make_tool() -> void:
	for c in tool_.get_children():
		c.queue_free()
	var lv: int = game.s.lv.brush
	var n := Node3D.new()
	tool_.add_child(n)
	if lv == 0:
		var r := 0.045
		K.cyl(n, r, 0.009, K.flat(Color(1.0, 0.7, 0.2), 0.8, 0.3), Vector3(0, r * 0.55, 0), Vector3(62, 0, 25), -1, 18)
		K.cyl(n, r * 0.72, 0.012, K.flat(Color(0.85, 0.5, 0.12), 0.8, 0.4), Vector3(0, r * 0.55, 0), Vector3(62, 0, 25), -1, 18)
	else: # 날 너비는 실제로 긁히는 너비와 같다
		Shop.scraper(n, D.BRUSH[lv] * 2.0 / Ticket.PX.x * Ticket.SIZE.x * (0.94 if lv == 1 else 0.86))
		n.rotation.x = -0.42


# ───────── 화면 맞추기 ─────────
## 어떤 모니터 비율에서도 검은 여백 없이 채운다. 좁은 화면에서는 시야를 넓혀 양옆 기계가 잘리지 않게 한다
func _fit() -> void:
	var v := get_viewport().get_visible_rect().size
	var real := Vector2(get_window().size)
	var a := v.x / v.y
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var base := deg_to_rad(65.0)
	cam.fov = 65.0 if a >= 1.7 else rad_to_deg(2.0 * atan(tan(base / 2.0) * 1.7 / a))
	var lines: float = [480.0, 720.0, 1080.0][quality]
	var on: bool = fx.get("G2", true)
	var k := clampf(lines / real.y, 0.25, 1.0) if on else (0.6 if quality == 0 else 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if on else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = k
	post.material.set_shader_parameter("grid", (real * k).round())


func set_quality(q: int) -> void:
	quality = q
	room.env.volumetric_fog_enabled = q > 0 and fx.get("L5", true)
	room.env.ssao_enabled = q > 0 and fx.get("G6", true)
	machines.pane.size = [Vector2i(300, 315), Vector2i(420, 440), Vector2i(620, 650)][q]
	_fit()


func set_fx(id: String, yes: bool) -> void:
	fx[id] = yes
	room.apply(id, yes)
	post.material.set_shader_parameter("dither", 1.0 if fx.get("G3", true) else 0.0)
	post.material.set_shader_parameter("tone", 1.0 if fx.get("L3", true) else 0.0)
	set_quality(quality)


func bump(f: float, k: float) -> void:
	if fx.get("G7", true):
		flash = maxf(flash, f)
		shake = maxf(shake, k)
		room.bump(maxf(k, f * 0.5))


func toggle_fullscreen() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


# ───────── 저장 ─────────
func store(last_one := false) -> void:
	if not saving:
		return
	var deck := machines.pusher.save_state(last_one)
	if not deck.is_empty():
		game.s.deck = deck
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_var({game = game.snapshot(), quality = quality, sound = sound.on, soft = party.soft})
	var ok := f.get_error() == OK
	f.close()
	if ok:
		DirAccess.rename_absolute(SAVE + ".tmp", SAVE)


func load_game() -> void:
	if saving and FileAccess.file_exists(SAVE):
		var f := FileAccess.open(SAVE, FileAccess.READ)
		var d: Variant = f.get_var() if f else null
		if f:
			f.close()
		if d is Dictionary and game.restore(d.get("game")):
			sound.on = d.get("sound", true)
			party.soft = d.get("soft", false) == true
			set_quality(clampi(int(d.get("quality", 1)), 0, 2))
		else: # 못 읽는 저장본은 지우지 않고 옆에 남겨 둔다
			DirAccess.copy_absolute(SAVE, SAVE + ".bad")
	_begin()
	if game.s.clock <= 0.0 and game.s.made == 0:
		ui.show_panel("intro")


## 새 게임이나 저장본에 맞춰 화면을 다시 맞춘다
func _begin() -> void:
	shown_cash = game.s.cash
	drag = {}
	held = false
	card.visible = false
	bundle.visible = false
	tool_.position = REST
	money.clear()
	machines.calm()
	party.calm()
	machines.pusher.reload()
	for f in feeding:
		f.n.queue_free()
	feeding = []
	view = 0
	yaw = 0.0
	if game.s.floor >= 1:
		money.spill(Vector3(0, 0.6, -2.0), game.s.floor, 12.0)
	_make_tool()
	ticket.refresh()
	_draw_cards()
	deco.refresh()
	room.door_leaf.rotation.y = 0.0
	ending.stop()
	idle = 0.0
	if game.s.won:
		_win()
	elif game.s.lost:
		ui.show_panel("lost")
	elif not game.s.item.is_empty():
		ui.show_panel("item")
	elif game.s.made == 0:
		ui.say("오른쪽 초록 기계에서 '행운' 단추를 눌러 복권을 사요", 14)


## 처음부터. keep이면 게임 오버 뒤라 장신구와 비상금이 남는다
func restart(keep := false) -> void:
	if keep:
		game.again()
	else:
		game.anew()
	_begin()
	store()
	ui.show_panel("intro")


func _faint(_why: String, lost: float) -> void:
	if not drag.is_empty():
		_release(Vector2(-9, -9))
	held = false
	if ui.open != "":
		ui.close()
	money.lose(lost)
	ui.fainted(_why, lost)


func quit() -> void:
	store(true)
	get_tree().quit()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and is_node_ready():
		if not drag.is_empty():
			_release(Vector2(-9, -9))
		store(what == NOTIFICATION_WM_CLOSE_REQUEST)


func _win() -> void:
	if ui.open != "":
		ui.close()
	drag = {}
	held = false
	view = 0
	ending.start(game.s.end if game.s.end != "" else "pay")


# ───────── 마우스 ─────────
func _ray(p: Vector2) -> Array:
	return [cam.project_ray_origin(p), cam.project_ray_normal(p)]


func pick(p: Vector2) -> String:
	var r := _ray(p)
	var q := PhysicsRayQueryParameters3D.create(r[0], r[0] + r[1] * 9.0, 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.collider.get_meta("id") if h else ""


## 마우스가 가리키는 높이 y의 평면 위 점
func on_plane(p: Vector2, y: float) -> Vector3:
	var r := _ray(p)
	var t: float = (y - r[0].y) / minf(-0.02, r[1].y)
	return r[0] + r[1] * clampf(t, 0.1, 8.0)


## 손에 든 것이 떠 있을 곳: 테이블 위에서 기계 앞까지 비스듬히 이어진 면
func carry(p: Vector2) -> Vector3:
	var r := _ray(p)
	var n := Vector3(0, 1, 0.16).normalized()
	var o := Vector3(0, 0.86, 0.2)
	var d: float = r[1].dot(n)
	var t: float = (o - r[0]).dot(n) / d if d < -0.05 else 3.7
	return r[0] + r[1] * clampf(t, 0.5, 3.7)


## 떠오르는 글씨 대신 그 기계의 화면에 보여 준다. 복권 상금은 복권에 적혀 있다
func _news(text: String, where: String, _good: bool) -> void:
	if where in D.PLAY:
		machines.hit(where)
		if not text.begins_with("+"):
			machines.show_board(where, text)
	elif where == "stock":
		Chart.note = text
		Chart.note_end = Time.get_ticks_msec() + 2600
	elif where == "ticket" and not text.begins_with("+"):
		ui.say(text)


## 고개 돌리기. 손에 든 것은 내려놓고 돌린다
func look(v: int) -> void:
	v = clampi(v, -1, 1)
	if v == view or game.s.won or game.dark > 0:
		return
	if not drag.is_empty():
		_release(Vector2(-9, -9))
	held = false
	view = v
	sound.play("paper")


func _input(e: InputEvent) -> void:
	idle = 0.0
	# 끄는 도중 창이 떠도 마우스를 놓으면 반드시 놓이게, 화면 글씨보다 먼저 받는다
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not drag.is_empty():
		mouse = e.position
		_release(e.position if ui.open == "" else Vector2(-9, -9))


func _unhandled_input(e: InputEvent) -> void:
	if game.dark > 0:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = e.position
		if e.pressed:
			_press(e.position)
	elif e is InputEventMouseMotion:
		mouse = e.position
		_move(e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			toggle_fullscreen()
		elif e.keycode in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
			if ui.open == "":
				look(view + (1 if e.keycode in [KEY_RIGHT, KEY_D] else -1))
		elif e.keycode in [KEY_1, KEY_2, KEY_3]:
			if ui.open == "":
				game.eat_bag(e.keycode - KEY_1)
		elif e.keycode == KEY_ESCAPE and not game.s.won and ui.open not in ["item", "lost"]:
			if ui.open == "":
				ui.show_panel("menu")
			else:
				ui.close()


func _press(p: Vector2) -> void:
	if game.s.won:
		ending.skip()
	if ui.open != "" or game.s.won:
		return
	if not drag.is_empty(): # 놓은 것을 놓친 경우 (창 밖에서 놓기 등)
		_release(Vector2(-9, -9))
	var id := pick(p)
	var at := on_plane(p, 0.755)
	last = at
	if held:
		if id == "ticket" and not game.s.cur.is_empty() and not game.ticket_done():
			drag = {k = "scratch"}
			_scratch(at, at)
			return
		held = false
		sound.play("coin")
		if id in ["table", "tool", "ticket", "pile", "", "floor"]:
			return
	match id:
		"tool":
			held = true
			sound.play("coin")
		"ticket":
			if game.ticket_done():
				drag = {k = "card", from = "cur", t = game.s.cur, start = p}
				_paint_card(card, game.s.cur)
			elif not game.s.cur.is_empty():
				ui.say("오른쪽 앞의 동전을 먼저 집어요")
		"pile":
			if not game.s.pile.is_empty():
				game.grab()
				drag = {k = "card", from = "pile", start = p}
				_paint_card(card, game.hand[-1])
				sound.play("paper")
		"buy_cash", "buy_stock", "buy_mach":
			game.buy(id.trim_prefix("buy_"))
		"seller":
			ui.say("긁은 복권을 끌어다 놓으면 팔려요")
		"stock":
			ui.show_panel("stock")
		"door":
			ui.show_panel("door" if game.free_now() else "debt")
		"tile":
			if game.s.tun.d >= D.DEPTH and game.s.tun.open and game.guest.is_empty():
				ui.show_panel("tunnel")
			elif not game.s.tun.open:
				var first: bool = not game.s.tun.seen
				if game.cover(false) and first:
					ui.say("타일 밑이 흙바닥이에요! 도구로 파면 나갈 수 있을지도 몰라요.\n빚쟁이가 오면 옆에 말아 둔 장판을 눌러 덮어요", 12)
			elif not game.guest.is_empty():
				game.cover(true)
			elif game.cant_dig() != "":
				ui.say(game.cant_dig())
				sound.play("no")
			else:
				drag = {k = "dig"}
		"mat":
			game.cover(true)
		"goblin":
			ui.show_panel("duel")
		"hole", "debt":
			ui.show_panel("debt")
		"press":
			insert("push")
		"heap":
			if game.s.cash >= game.price():
				drag = {k = "money"}
				hold_t = 0.5
				sound.play("coin")
			else:
				ui.say("넣을 돈이 모자라요")
		"floor":
			drag = {k = "sweep"}
			last = on_plane(p, 0.03)
		_:
			if id.begins_with("gacha"):
				game.draw_capsule(int(id.trim_prefix("gacha")))
			elif id.begins_with("deco"):
				var line := deco.poke(int(id.trim_prefix("deco")))
				if line != "":
					ui.say(line, 2.0)
			elif id == "slot" and game.spin.has("wait"):
				game.hold_pick(reel_under(p))
			elif id.begins_with("shop_"):
				_shop_buy(id.trim_prefix("shop_"))
			elif id in D.PLAY:
				ui.show_panel("machine", id)


## 마우스가 가리키는 슬롯의 릴 (0~2)
func reel_under(p: Vector2) -> int:
	var n: Node3D = machines.node.slot
	var r := _ray(p)
	var o: Vector3 = n.to_local(r[0])
	var d: Vector3 = n.global_basis.inverse() * r[1]
	var x: float = o.x + d.x * (0.23 - o.z) / d.z
	return clampi(int(roundf(x / Machines.REEL_W)) + 1, 0, 2)


func _shop_buy(id: String) -> void:
	if not game.guest.is_empty():
		ui.say(game.locked(id))
		return
	if id == "reel":
		ui.show_panel("reel")
		return
	if id == "mach":
		ui.show_panel("mups")
		return
	if id == "pawn":
		ui.show_panel("pawn")
		return
	if id in D.SHOP_FOOD:
		game.buy_food(id)
		return
	var u: Dictionary = D.UP.filter(func(q): return q.id == id)[0]
	if game.cost(u) < 0:
		ui.say("더 살 것이 없어요")
	else:
		game.upgrade(u)


func _move(p: Vector2) -> void:
	hand = on_plane(p, 0.76)
	if drag.is_empty():
		return
	if drag.k == "scratch":
		var at := on_plane(shaky(p), 0.755)
		_scratch(last, at)
		last = at


## 캔커피를 겹쳐 마시면 손이 떨려 엉뚱한 곳을 긁는다
func shaky(p: Vector2) -> Vector2:
	if game.fx("coffee") < 2:
		return p
	var k := get_viewport().get_visible_rect().size.y * 0.03
	return p + Vector2(sin(room.t * 47.0) + 0.6 * sin(room.t * 71.0), cos(room.t * 53.0) + 0.6 * sin(room.t * 83.0)) * k


func _release(p: Vector2) -> void:
	var d := drag
	drag = {}
	drop_at = card.position if card.visible else Vector3.ZERO
	card.visible = false
	bundle.visible = false
	money.broom.visible = false
	if d.is_empty():
		return
	var id := pick(p)
	if id == "press":
		id = "push"
	if d.k == "card":
		var sold: bool = id == "seller" or id.begins_with("buy_")
		if d.from == "cur":
			if sold:
				game.sell_current()
			else: # 더미로 끌거나 그냥 누르면 옆에 쌓는다
				game.stack_ticket()
		else:
			game.let_go(sold)
		_draw_cards()
	elif d.k == "money" and not d.has("fed") and id in D.PLAY:
		insert(id)


## 복권이 판매기 틈으로 한 장씩 빨려 들어가고, 이어서 돈이 쏟아진다
func _feed_seller(list: Array, v: float) -> void:
	var n := mini(list.size(), 8)
	var from := Transform3D(Basis(), STACK + Vector3(0, 0.05, 0))
	if helpers.rat.visible and game.rat.has("card") and not game.rat.card.is_empty():
		from.origin = helpers.path[4]
	elif drop_at != Vector3.ZERO:
		from = Transform3D(Basis(Vector3.RIGHT, 0.5), drop_at)
	drop_at = Vector3.ZERO
	for i in n:
		var c := _card()
		c.scale = Vector3.ONE * 1.25
		_paint_card(c, list[i])
		add_child(c)
		c.transform = from.scaled_local(Vector3.ONE * 1.25)
		feeding.append({n = c, t = -i * 0.13, from = from, v = v if i == n - 1 else -1.0})


func _step_feeding(dt: float) -> void:
	if feeding.is_empty():
		return
	var slot := machines.inlet.global_transform.orthonormalized()
	for i in range(feeding.size() - 1, -1, -1):
		var f: Dictionary = feeding[i]
		var old: float = f.t
		f.t += dt
		if f.t < 0:
			continue
		var out := slot.basis.z
		if f.t < 0.28: # 틈 앞으로 날아간다
			var u := ease(f.t / 0.28, -1.8)
			var q := Quaternion(f.from.basis).slerp(Quaternion(slot.basis), u)
			f.n.transform = Transform3D(Basis(q), f.from.origin.lerp(slot.origin + out * 0.15, u) + Vector3(0, sin(u * PI) * 0.12, 0)).scaled_local(Vector3.ONE * 1.25)
		else: # 안으로 들어간다
			if old < 0.28:
				sound.play("paper")
				machines.jolt = 0.6
			f.n.position = slot.origin + out * lerpf(0.15, -0.17, minf(1.0, (f.t - 0.28) / 0.3))
		if f.t >= 0.6:
			f.n.queue_free()
			feeding.remove_at(i)
			if f.v > 0:
				var c := machines.chute()
				money.burst(c[0], c[1], f.v)
				machines.jolt = 1.0
				sound.play("cash")
				machines.show_sold(D.won(f.v))
			elif f.v == 0:
				sound.play("blank")
				machines.show_sold("꽝")


## 손으로 기계에 판돈을 넣는다
func insert(m: String) -> void:
	if game.s.tag == m:
		ui.say("빨간 딱지가 붙어 있어요. 밀린 돈을 갚으면 떼 줘요")
	elif not game.feed(m):
		ui.say("꽉 찼어요. 잠깐 기다려요" if game.s.cash >= game.price() else "돈이 모자라요")
	elif m == "slot":
		machines.play_lever()


func _scratch(a: Vector3, b: Vector3) -> void:
	var gone := ticket.scratch(a, b, D.BRUSH[game.s.lv.brush] * game.reach())
	if gone:
		speed = minf(1.0, speed * 0.5 + a.distance_to(b) * 14.0)


func hint() -> String:
	if not drag.is_empty() and drag.k == "dig":
		return dig_note()
	if not drag.is_empty() or held or game.s.won:
		return ""
	match over:
		"tool": return "%s: 눌러서 쥐기" % D.BRUSH_NAME[game.s.lv.brush]
		"ticket": return "다 긁었어요. 끌어서 팔거나 눌러서 쌓기" if game.ticket_done() else ""
		"pile": return ("긁은 복권 %d장, 한 묶음으로 끌어서 팔기" if game.s.lv.band else "긁은 복권 %d장, 한 장씩 끌어서 팔기") % game.s.pile.size() if not game.s.pile.is_empty() else ""
		"press": return "동전 떨어뜨리기 (%s)" % D.won(game.price())
		"heap": return "내 돈 %s, 끌어서 기계에 넣기" % D.won(game.s.cash)
		"floor": return "누른 채 쓸어서 왼쪽 구석으로 모으기" if game.s.floor >= 1 else ""
		"door": return "탈출문: 눌러서 나가기" if game.free_now() else "탈출문: 남은 빚 %s" % D.won(game.debt_left())
		"tile":
			if not game.s.tun.seen: return "흔들리는 타일: 눌러서 들춰 보기"
			if not game.s.tun.open: return "장판: 눌러서 걷기"
			if not game.guest.is_empty(): return "눌러서 장판 덮기!"
			return "누르고 있으면 파요\n" + dig_note() if game.s.tun.d < D.DEPTH else "눌러서 도망가기"
		"goblin": return "도깨비: 눌러서 말 걸기"
		"mat": return "말아 둔 장판: 눌러서 덮기"
		"hole": return "빚 갚기" if not game.free_now() else ""
		"debt": return "빚 달력: 눌러서 장부 보기"
		"stock": return "주식: 눌러서 크게 보기"
		"buy_cash": return "행운 복권: 돈을 벌어요"
		"buy_stock": return "주식 복권: 주가를 올려요" if game.s.lv.kind > 1 else "주식 복권: 오른쪽 상점에서 들여와요"
		"buy_mach": return "기계 복권: 기계 상금을 키워요" if game.s.lv.kind > 0 else "기계 복권: 오른쪽 상점에서 들여와요"
	if over.begins_with("gacha"):
		var g := int(over.trim_prefix("gacha"))
		return "%s 뽑기: 한 번 %s\n%s" % [D.ROW_NAME[g / 3], D.won(game.gacha_cost(g)), "효과 있는 것이 나올 확률 %d%%" % int(D.CAP_FX[g % 3] * 100) if g < 6 else "좋은 것 %d%%, 희귀한 것 %d%%" % [int(D.CAP_RARE[g % 3][1] * 100), int(D.CAP_RARE[g % 3][2] * 100)]]
	if over.begins_with("deco") and int(over.trim_prefix("deco")) < game.s.deco.size():
		return D.DECO[game.s.deco[int(over.trim_prefix("deco"))].i].n
	if over.begins_with("shop_"):
		return shop.info(over.trim_prefix("shop_"))[3] if game.guest.is_empty() else game.locked("")
	if over == "slot" and game.spin.has("wait"):
		return "%d번 릴만 다시 돌리기" % (reel_under(mouse) + 1)
	if over in D.PLAY:
		return "%s: 눌러서 강화" % D.M[over].n if game.s.tag != over else "%s: 압류됐어요. 밀린 돈을 갚으면 풀려요" % D.M[over].n
	return ""


func dig_note() -> String:
	var u: Dictionary = game.s.tun
	var k := game.tool()
	return "땅굴 %d%%   %s\n흙 자루 %d%% 참" % [int(u.d / D.DEPTH * 100), "도구 없음" if k == "" else D.TOOL[k].n + ("" if D.TOOL[k].dur == 0 else " (남은 힘 %d)" % ceili(game.s.tools[k])), int((1.0 - u.room / D.SOIL_MAX) * 100)]


# ───────── 시간 흐름 ─────────
func _physics_process(dt: float) -> void:
	idle += dt
	if idle > 240.0 and ui.open == "" and not game.s.won and drag.is_empty(): # 자리를 비우면 쉬게 한다
		ui.show_panel("menu")
	if ui.open not in ["menu", "reset", "intro", "lost", "duel"]: # 메뉴를 보는 동안은 시간이 멈춘다
		game.step(dt)
	over = pick(mouse) if ui.open == "" else ""
	if over == "press" and not drag.is_empty():
		over = "push"
	if not drag.is_empty() and drag.k == "sweep":
		var at := on_plane(mouse, 0.03)
		at.z = clampf(at.z, -2.6, -1.32)
		at.x = clampf(at.x, -3.3, 3.3)
		var v := (at - last) / dt
		if v.length() > 5.0:
			v = v.normalized() * 5.0
		var steps := maxi(1, ceili(at.distance_to(last) / 0.2))
		for i in steps:
			money.sweep(last.lerp(at, float(i + 1) / steps), v)
		last = at
		money.broom.visible = true
		money.broom.position = at
		money.broom.rotation.z = lerpf(money.broom.rotation.z, clampf(-v.x * 0.12, -0.4, 0.4), 0.3)
	elif not drag.is_empty() and drag.k == "dig":
		if over == "tile" and game.dig(dt):
			tunnel.digging = 0.15
			speed = 0.35 + 0.3 * absf(sin(room.t * 6.0))
		elif game.cant_dig() != "":
			drag = {}
	elif not drag.is_empty() and drag.k == "money" and over in D.PLAY:
		hold_t -= dt # 기계 위에 대고 있으면 계속 넣는다
		if hold_t <= 0:
			hold_t = 0.45
			drag.fed = true
			if game.s.tag != over and game.has_room(over) and game.s.cash >= game.price():
				insert(over)
	if game.guest.get("mood", "") == "me" and view == 1 and yaw < -88.0:
		me_t += dt
		if me_t > 3.2:
			game.become()
	else:
		me_t = 0.0
	# 물리 돈이 사라졌는데 바닥 돈이 남았으면 (반올림 등) 그대로 준다
	if money.bodies.is_empty() and money.flying.is_empty() and game.s.floor > 0:
		game.collect(game.s.floor)
	save_t += dt
	if save_t > 5:
		save_t = 0.0
		store()


func _process(dt: float) -> void:
	var s := game.s
	var d: float = s.cash - shown_cash
	shown_cash = s.cash if absf(d) < 1 else shown_cash + d * minf(1.0, dt * 6)
	money.show_cash(shown_cash)
	room.set_goal(1.0 - game.debt_left() / D.GOAL, "열림" if game.free_now() else D.won(game.debt_left()))
	_step_feeding(dt)
	# 고개
	yaw = lerpf(yaw, view * -90.0, 1.0 - pow(0.0002, dt))
	if absf(yaw - view * -90.0) < 0.05:
		yaw = view * -90.0
	var side := absf(yaw) / 90.0
	tipsy = move_toward(tipsy, 1.0 if game.fx("soju") > 1 else 0.0, dt * 0.5)
	sleepy = move_toward(sleepy, 1.0 if game.fx("ramen") > 1 else 0.0, dt * 0.4)
	low = lerpf(low, 0.0 if view != -1 or not game.s.tun.found or game.s.won else 15.0 if game.s.tun.open or not game.s.tun.seen else 4.0, 1.0 - pow(0.02, dt))
	var tt := room.t
	cam.rotation_degrees = Vector3(lerpf(-22.0, -14.0, side) - low + tipsy * 1.1 * sin(tt * 0.9), yaw + tipsy * 1.6 * sin(tt * 0.7), tipsy * 2.6 * sin(tt * 1.2))
	post.material.set_shader_parameter("tipsy", tipsy)
	post.material.set_shader_parameter("tt", tt)
	post.material.set_shader_parameter("sleepy", sleepy * (0.55 + 0.45 * pow(maxf(0.0, sin(tt * 0.9)), 3.0)))
	post.material.set_shader_parameter("black", clampf(minf(game.dark * 1.5, (4.0 - game.dark) * 2.5), 0.0, 1.0) if game.dark > 0 else 0.0)
	if ending.how != "": # 결말에서는 장면이 눈을 움직인다
		ending.step(dt)
		post.material.set_shader_parameter("black", ending.black)
	shop.visible = yaw < -1.0 or ending.how in ["boss", "pay"]
	machines.seen = absf(yaw) < 60.0 or ending.how != ""
	machines.pusher.sound = sound.on
	machines.gacha_lamp.visible = yaw > 1.0
	speed *= pow(0.0005, dt)
	sound.scratch(speed)
	flash = maxf(0.0, flash - dt * 1.6)
	shake = maxf(0.0, shake - dt * 1.2)
	post.material.set_shader_parameter("flash", minf(flash, 1.0) * (0.6 + 0.4 * sin(room.t * 12.0)))
	cam.h_offset = randf_range(-1, 1) * shake * 0.02
	cam.v_offset = randf_range(-1, 1) * shake * 0.02
	# 손에 쥔 긁개
	var to := REST
	if held:
		to = on_plane(shaky(mouse), 0.76)
		to.x = clampf(to.x, -0.9, 0.9)
		to.z = clampf(to.z, -0.4, 0.52)
		if drag.is_empty():
			to.y += 0.045
	tool_.position = tool_.position.lerp(to, 1.0 - pow(0.002 if game.hungry() else 0.0000001, dt)) # 배고프면 손이 굼뜨다
	tool_w = lerpf(tool_w, game.reach(), 0.1)
	tool_.scale = Vector3(tool_w, 1, 1) if game.s.lv.brush else Vector3.ONE * lerpf(1.0, tool_w, 0.5)
	if game.s.lv.brush == 0:
		tool_.rotation = Vector3(0, 0, lerpf(tool_.rotation.z, -0.35 if held else 0.0, 0.2))
	else: # 스크래퍼는 미는 방향을 따라 날이 돈다
		var go := tool_.position - tool_was
		if held and not drag.is_empty() and Vector2(go.x, go.z).length() > 0.004:
			var a := atan2(-go.x, -go.z)
			if absf(angle_difference(tool_.rotation.y, a)) > PI / 2: # 되돌아올 때는 손목을 돌리지 않는다
				a += PI
			tool_.rotation.y = lerp_angle(tool_.rotation.y, a, 0.3)
		elif not held:
			tool_.rotation.y = lerp_angle(tool_.rotation.y, -0.5, 0.15)
		tool_.rotation.z = 0.0
	tool_was = tool_.position
	if not drag.is_empty():
		if drag.k == "card" and mouse.distance_to(drag.start) > 8:
			card.visible = true
			pack.visible = game.hand.size() > 1
			pack.scale.y = clampf(game.hand.size() / 12.0, 0.25, 1.6)
			card.position = carry(mouse) + Vector3(0, 0.05, 0)
			card.rotation_degrees.x = 28
		elif drag.k == "money":
			bundle.visible = true
			bundle.position = carry(mouse)
			var c := Money.split(game.price(), 10)
			var kind := 0
			for k in 7:
				if c[k]:
					kind = k
			for q in bundle.get_children():
				q.mesh = money.meshes[kind if kind == 0 or game.price() >= 100 else 0]
	var can := held or not drag.is_empty() or (over != "" and hint() != "") or over in D.PLAY
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if can else Input.CURSOR_ARROW)
