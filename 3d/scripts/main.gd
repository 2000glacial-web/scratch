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
const Deco := preload("res://scripts/deco.gd")
const Pipes := preload("res://scripts/pipes.gd")
const Ending := preload("res://scripts/ending.gd")
const Crisp := preload("res://scripts/crisp.gd")
const Lost := preload("res://scripts/gameover.gd")
const Tester := preload("res://scripts/tester.gd")
const SAVE := "user://save2.dat" ## 빚이 있던 옛 규칙의 save.dat은 건드리지 않는다
const SPEEDS: Array[int] = [1, 2, 4, 8]
const REST := Vector3(0.6, 0.762, 0.36) ## 긁는 동전이 쉬는 자리
const STACK := Vector3(0.7, 0.756, 0.03) ## 긁은 복권 더미
const QUEUE := Vector3(-0.54, 0.756, 0.32) ## 아직 안 긁은 복권
const CAM := Vector3(0, 1.86, 1.28)

var game := Game.new()
var room := Room.new()
var machines := Machines.new()
var party := Party.new() ## 당첨 효과
var ticket := Ticket.new()
var money := Money.new()
var helpers := Helpers.new()
var pipes := Pipes.new()
var ending := Ending.new()
var lost := Lost.new() ## 게임 오버 장면
var swipe := true ## 긁개를 들고 휘두르기만 해도 긁힌다
var deco := Deco.new()
var shop := Shop.new()
var view := 0 ## 보는 쪽: -1 왼쪽 뽑기, 0 정면, 1 오른쪽 상점
var yaw := 0.0
var feeding := [] ## 판매기로 들어가는 복권들
var ui := UI.new()
var sound := Sound.new()
var cam := Camera3D.new()
var post := ColorRect.new()
var crisp := Crisp.new() ## 간판과 값표의 또렷한 글씨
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
var from_cur := false ## 테이블 위의 복권이 저절로 팔려 나감
var thud := 0.0
var thud_t := 0.0
var bundle := Node3D.new()
var stack_view: Array[Node3D] = []
var queue_view: Array[Node3D] = []
var bulk: MeshInstance3D ## 많이 사 둔 복권의 두께
var bulk_n: Label3D
var over := "" ## 마우스 밑에 있는 것
var flash := 0.0
var shake := 0.0
var save_t := 0.0
var saving := true
var mouse := Vector2.ZERO
var tester: Tester
var testing := false ## 시험 모드
var speed_k := 1 ## 시험 모드의 배속
var hands := false ## 시험 모드에서 손 대신 하기
var purse := false ## 돈더미에서 고른 돈을 손에 들고 있는지. 기계를 누를 때마다 같은 돈을 하나씩 넣는다
var purse_k := 0 ## 손에 든 돈의 모양
var amount := 2 ## 돈의 양 설정 (0 적게, 1 보통, 2 많이)
var gaze := 0.0 ## 자물쇠를 풀고 돈이 빨려 가는 것을 바라보는 남은 시간
var idle := 0.0 ## 마지막으로 손을 댄 뒤 지난 시간
var tipsy := 0.0 ## 소주를 겹쳐 마셨을 때 0~1
var sleepy := 0.0 ## 컵라면을 겹쳐 먹었을 때 0~1
var tool_w := 0.0
var won_told := 0
var piped := 0.0 ## 천장의 관을 보여 주는 정도
var lost_t := 0.0 ## 바닥 돈의 조각이 없는 채로 지난 시간
var regrab := false ## 복권을 팔고 나면 긁개를 다시 쥔다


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
	helpers.ticket = ticket
	var slot := machines.inlet.global_transform
	helpers.path[3] = slot.origin + slot.basis.z.normalized() * 0.08 - slot.basis.x.normalized() * 0.42 - slot.basis.y.normalized() * 0.07
	add_child(helpers)
	pipes.game = game
	pipes.machines = machines
	add_child(pipes)
	ending.main = self
	add_child(ending)
	lost.main = self
	add_child(lost)
	game.died.connect(func():
		ui.close()
		if not drag.is_empty():
			_release(Vector2(-9, -9))
		held = false
		purse = false
		store()
		lost.start())
	deco.game = game
	add_child(deco)
	add_child(sound)
	shop.game = game
	add_child(shop)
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
	crisp.cam = cam
	crisp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crisp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c1.add_child(crisp)
	for n in [shop, room, machines.node.seller]:
		crisp.watch(n)
	var c2 := CanvasLayer.new()
	c2.layer = 1
	add_child(c2)
	ui.main = self
	ui.game = game
	c2.add_child(ui)

	game.sfx.connect(sound.play)
	game.said.connect(ui.say)
	game.popped.connect(_news)
	game.spilled.connect(func(m, v, ratio):
		var from := machines.mouth(m)
		machines.show_win(m, v)
		money.spill(from[0], v, ratio, from[1])
		machines.hit(m, 2.0 if ratio >= 8 * game.bonus(m) else 1.0)
		sound.play("pour%d" % (2 if ratio >= 12 else 1 if ratio >= 3 else 0), clampf(-7.0 + 3.0 * log(1.0 + ratio), -6.0, 6.0))
		party.win(m, ratio / game.bonus(m))
		if ratio / game.bonus(m) >= 15.0: # 대박이면 언덕이 와르르 무너졌다가 다시 쌓인다
			money.heap.slide(clampf(ratio / game.bonus(m) / 60.0, 0.45, 1.0))
			sound.play("pour2", 2.0, 0.7))
	game.boomed.connect(bump)
	game.ticket_changed.connect(func():
		ticket.refresh()
		_draw_cards())
	game.pile_changed.connect(_draw_cards)
	game.game_opened.connect(func(i): # 처음 몇 번은 덜 긁고 파는 법을 알려 준다
		if held and won_told < 2 and i < 6 and game.s.cur.games[i].t == "won" and not game.ticket_done():
			won_told += 1
			ui.say("당첨이에요! 복권 윗부분을 끌면 지금 바로 팔 수 있어요", 4))
	game.scratcher = func(i): ticket.reveal(i)
	game.pulled.connect(machines.play_lever)
	game.piped.connect(pipes.go)
	game.broke.connect(func(): if ui.open == "" and not scene_on(): ui.show_panel("loan"))
	game.escaped.connect(_escaped)
	game.sold.connect(_feed_seller)
	game.cur_sold.connect(func(): from_cur = true)
	game.item_ready.connect(func(): ui.show_panel("item"))
	game.shelf_changed.connect(deco.refresh)
	game.bought.connect(func(id): if id == "brush": _make_tool())
	game.bought.connect(shop.sold)
	game.unlocked.connect(_unlocked)
	game.grown.connect(func(m):
		if m in D.PLAY:
			machines.hit(m, 1.0)
			machines.show_board(m, "상금 +%d%%" % (game.s.boost[m] * 10)))
	machines.jingle.connect(sound.play)
	tester = Tester.new(game)
	tester.open_one = ticket.reveal
	tester.sweep = money.sweep_all
	game.bought.connect(func(id): if id in ["bread", "water"]: sound.play("cash"))
	deco.sfx.connect(sound.play)
	game.fainted.connect(_faint)
	money.got.connect(func(v, k):
		game.collect(v, k if v == D.MONEY[k] else -1)
		thud += v
		if randf() < 0.5: sound.play("clink", money.heap.a * 5.0, lerpf(1.1, 0.6, money.heap.a)))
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
			c.rotation_degrees.y = sin(i * 3.7) * (7.0 if list[0] == stack_view else 3.0) + (-6 if list[0] == stack_view else 90)
			c.visible = false
			add_child(c)
			list[0].append(c)
	bulk = K.box(self, Vector3(0.2, 1.0, 0.32), K.flat(Color(0.62, 0.56, 0.46)), QUEUE)
	bulk_n = K.label(self, "", 0.05, Color(1.0, 0.9, 0.6), QUEUE, Vector3(-50, 0, 0))
	bulk_n.outline_size = 14
	bulk_n.no_depth_test = true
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
	for i in 1:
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
	# 많이 사도 두께는 조금만 늘리고, 장수는 글로 보여 준다
	var n: int = game.waiting()
	var thick := minf(0.07, maxf(0.0, (n - queue_view.size()) * 0.0008))
	bulk.visible = thick > 0
	bulk.scale.y = maxf(0.001, thick)
	bulk.position = QUEUE + Vector3(0, thick / 2.0, 0)
	bulk_n.text = D.comma(n) + "장" if n > 1 else ""
	bulk_n.position = QUEUE + Vector3(0, thick + 0.06, 0.0)
	for i in queue_view.size():
		queue_view[i].visible = i < n
	var b := 0 # 맨 위가 다음에 긁을 복권
	var left_: int = s.q[0].c if n else 0
	for i in range(mini(n, queue_view.size()) - 1, -1, -1):
		queue_view[i].position.y = QUEUE.y + thick + i * 0.0035
		_paint_card(queue_view[i], s.q[b])
		left_ -= 1
		if left_ == 0 and i > 0:
			b += 1
			left_ = s.q[b].c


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
	var wide := 65.0 + 4.5 * piped # 천장의 동전 관까지 보이게 조금 넓게 본다
	var base := deg_to_rad(wide)
	cam.fov = wide if a >= 1.7 else rad_to_deg(2.0 * atan(tan(base / 2.0) * 1.7 / a))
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


## 돈의 양: 낮은 사양에서는 바닥에 구르는 돈과 언덕 겉의 돈을 줄인다. 금액은 그대로다
func set_amount(q: int) -> void:
	amount = q
	money.most = [110, 180, 260][q]
	money.heap.set_amount([0.4, 0.7, 1.0][q])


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
	if not saving or testing: # 시험 모드는 하던 게임의 저장을 건드리지 않는다
		return
	if ending.on:
		return
	game.s.loose = money.save()
	var deck := machines.pusher.save_state(last_one)
	if not deck.is_empty():
		game.s.deck = deck
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_var({game = game.snapshot(), quality = quality, amount = amount, vol = sound.vol, swipe = swipe, soft = party.soft})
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
			var v: Variant = d.get("vol")
			for k in sound.vol:
				if v is Dictionary and v.get(k) is float:
					sound.vol[k] = clampf(v[k], 0.0, 1.0)
				elif d.get("sound") == false: # 0.10판에서 소리를 꺼 둔 경우
					sound.vol.all = 0.0
			swipe = d.get("swipe", true) == true
			party.soft = d.get("soft", false) == true
			set_amount(clampi(int(d.get("amount", 2)), 0, 2))
			set_quality(clampi(int(d.get("quality", 1)), 0, 2))
		else: # 못 읽는 저장본은 지우지 않고 옆에 남겨 둔다
			DirAccess.copy_absolute(SAVE, SAVE + ".bad")
	_begin()
	if game.s.dead: # 게임 오버 장면에서 껐다가 다시 켠 경우
		lost.start()
	elif game.s.made == 0:
		ui.show_panel("intro")


## 새 게임이나 저장본에 맞춰 화면을 다시 맞춘다
func _begin() -> void:
	shown_cash = game.s.cash
	game.even_heap()
	money.show_cash(game.s.heap, game.s.lv.sorter > 0, 0.0, true)
	money.heap.movers.clear()
	gaze = 0.0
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
	pipes.clear()
	lost_t = 0.0
	var laid := money.put(game.s.loose) if game.s.loose is Array else 0.0
	game.s.loose = []
	if laid > game.s.floor + 0.5: # 있던 자리와 합이 맞지 않으면 다시 쏟는다
		money.clear()
		laid = 0.0
	if game.s.floor - laid >= 1:
		money.spill(Vector3(0, 0.6, -2.3), game.s.floor - laid, 12.0)
	lost.stop()
	if ending.on:
		ending.stop()
	ui.visible = true
	_make_tool()
	ticket.refresh()
	_draw_cards()
	deco.refresh()
	room.set_locks(game.s.locks, true)
	machines.set_open(true)
	idle = 0.0
	if not game.s.item.is_empty():
		ui.show_panel("item")
	elif game.s.made == 0:
		ui.say("오른쪽 초록 기계에서 '일반' 단추를 눌러 복권을 사요", 14)


## 마지막 자물쇠를 풀었다: 엔딩
func _escaped() -> void:
	ui.close()
	store(true)
	set_speed(1)
	hands = false
	held = false
	if not drag.is_empty():
		_release(Vector2(-9, -9))
	view = 1
	yaw = -90.0
	money.heap.movers.clear()
	room.set_locks(D.LOCKS.size())
	ui.visible = true
	ui.toast_t = 0.0
	ending.start()


## 엔딩을 본 뒤에도 방에서 계속 놀 수 있다
func stay() -> void:
	ending.stop()
	ui.close()
	view = 0
	yaw = 0.0
	store()


func restart() -> void:
	game.reset()
	_begin()
	store()
	ui.show_panel("intro")


# ───────── 자물쇠와 시험 모드 ─────────
func _unlocked(i: int) -> void:
	ui.close()
	store()
	money.heap.river(0.3 + 0.7 * money.heap.a)
	sound.play("pour2", 3.0, 0.6)
	gaze = 4.6
	view = 0 # 쌓인 돈이 문으로 빨려 가는 것을 눈으로 따라간다
	await get_tree().create_timer(3.0).timeout
	if game.s.locks != i:
		return
	room.set_locks(i)
	sound.play("latch")
	bump(0.5, 0.2)
	ui.say("%d번 자물쇠가 풀렸어요! %s" % [i, ["왼쪽(←)으로 돌아보면 동전 밀기가 열려요", "이제 테이블 위 화면에서 주식을 사고팔 수 있어요", "왼쪽(←)으로 돌아보면 룰렛이 열려요", "왼쪽(←)으로 돌아보면 구슬 배수가 열려요", ""][i - 1]], 9)


## 시험 모드로 들어간다. 하던 게임을 저장해 두고, 지금 상태에서 시작한다
func test_start() -> void:
	if testing:
		return
	store(true)
	testing = true
	machines.set_open(true)


func test_end() -> void:
	if not testing:
		return
	set_speed(1)
	hands = false
	testing = false
	ui.close()
	game.reset()
	load_game()


## 배속. 물리 한 걸음의 길이는 그대로 두고 걸음 수만 늘려서, 동전 밀기도 1배속과 똑같이 움직인다
func set_speed(k: int) -> void:
	speed_k = k
	Engine.time_scale = k
	Engine.physics_ticks_per_second = 60 * k
	Engine.max_physics_steps_per_frame = 8 * k


## 정해 둔 곳으로 건너뛴다: 0 처음, 1~5 그 자물쇠를 풀기 직전, 6 엔딩 직전. 강화는 봇이 그때쯤 가지고 있던 만큼
func test_jump(k: int) -> void:
	if not testing:
		return
	game.reset()
	ui.toast_t = 0.0
	var s := game.s
	if k:
		var n := mini(k, 5) - 1 # 이미 푼 자물쇠 수
		var price: int = D.LOCKS[n]
		s.merge({made = 60 + n * 400, sold = 60 + n * 400, plays = 180 + n * 3500, t = [1200.0, 2400.0, 4200.0, 7300.0, 11600.0][n], cash = price * 1.02 if k == 6 else price * 0.97, locks = n}, true)
		s.lv.merge([
			{brush = 1, size = 1, rat = 1, band = 1, broom = 1},
			{brush = 2, size = 2, rat = 2, band = 1, broom = 1, crane = 1, sorter = 1, feed = 1, s_swap = 2, s_devil = 1, s_wild = 1, s_hold = 1, s_combo = 1},
			{brush = 2, size = 3, rat = 3, band = 1, broom = 1, crane = 2, sorter = 1, feed = 2, bot = 1, s_swap = 3, s_devil = 2, s_wild = 2, s_hold = 2, s_combo = 1},
			{brush = 2, size = 4, rat = 3, band = 1, broom = 1, scratch = 1, crane = 3, sorter = 1, feed = 3, bot = 1, s_swap = 4, s_devil = 3, s_wild = 3, s_hold = 3, s_combo = 2},
			{brush = 2, size = 4, rat = 3, band = 1, broom = 1, scratch = 3, crane = 3, sorter = 1, feed = 5, bot = 1, pins = 4, s_swap = 5, s_devil = 3, s_wild = 3, s_hold = 3, s_combo = 2}][n], true)
		s.sz = s.lv.size
		s.seen = game.top_kind()
		s.coin_v = float(game.price())
		for m in s.send:
			s.send[m] = s.seen
		for m in s.boost:
			if D.OPEN_AT[m] <= n:
				s.boost[m] = D.BOOST_MAX
				if s.n.has(m):
					s.n[m] = 180
					s.first[m] = D.FIRST_SUM
				s.share[m] = 15
	_begin()
	ui.close()


func _faint(_why: String, lost: float) -> void:
	if not drag.is_empty():
		_release(Vector2(-9, -9))
	held = false
	if ui.open != "":
		ui.close()
	money.lose(lost)
	ui.fainted(_why, lost)


## 엔딩이나 게임 오버 장면이 나오는 중인지
func scene_on() -> bool:
	return ending.on or lost.on


func quit() -> void:
	store(true)
	get_tree().quit()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and is_node_ready():
		if not drag.is_empty():
			_release(Vector2(-9, -9))
		store(what == NOTIFICATION_WM_CLOSE_REQUEST)


# ───────── 마우스 ─────────
func _ray(p: Vector2) -> Array:
	return [cam.project_ray_origin(p), cam.project_ray_normal(p)]


func pick(p: Vector2) -> String:
	var r := _ray(p)
	var q := PhysicsRayQueryParameters3D.create(r[0], r[0] + r[1] * 9.0, 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var id: String = h.collider.get_meta("id") if h else ""
	if view == 0 and id not in ["ticket", "table", "tool", "pile", "stock", "seller", "size", "press"] and not id.begins_with("buy_"): # 언덕이 앞을 가리면 언덕을 누른 것
		var t: float = money.heap.hit(r[0], r[1])
		if (t > 0 and (not h or r[0].distance_to(h.position) > t - 0.05)) or (id == "floor" and money.heap.kind_at(r[0], r[1]) >= 0):
			return "heap"
	return id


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
	var t: float = (o - r[0]).dot(n) / d if d < -0.05 else 4.2
	return r[0] + r[1] * clampf(t, 0.5, 4.2)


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
	v = clampi(v, -1 if D.EXTRA else 0, 1)
	if v == view or game.dark > 0 or gaze > 0:
		return
	if not drag.is_empty():
		_release(Vector2(-9, -9))
	held = false
	purse = false
	view = v
	sound.play("paper")


func _input(e: InputEvent) -> void:
	idle = 0.0
	if scene_on() and ui.open == "" and (e is InputEventMouseButton or e is InputEventKey) and e.pressed:
		if ending.on:
			ending.skip()
		else:
			lost.skip()
		get_viewport().set_input_as_handled()
		return
	# 끄는 도중 창이 떠도 마우스를 놓으면 반드시 놓이게, 화면 글씨보다 먼저 받는다
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not drag.is_empty():
		mouse = e.position
		_release(e.position if ui.open in ["", "machine"] else Vector2(-9, -9))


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
			if ui.open == "machine":
				ui.close()
			if ui.open == "":
				look(view + (1 if e.keycode in [KEY_RIGHT, KEY_D] else -1))
		elif testing and e.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
			set_speed(SPEEDS[e.keycode - KEY_1])
		elif D.EXTRA and e.keycode in [KEY_1, KEY_2, KEY_3]:
			if ui.open == "":
				game.eat_bag(e.keycode - KEY_1)
		elif e.keycode == KEY_ESCAPE and ui.open != "item":
			if ui.open == "":
				ui.show_panel("menu")
			else:
				ui.close()


func _press(p: Vector2) -> void:
	if purse and ui.open in ["", "machine"] and drag.is_empty():
		var at_ := pick(p)
		if at_ == "press":
			at_ = "push"
		if at_ in D.PLAY and not (at_ == "slot" and game.spin.has("wait")): # 누를 때마다 딱 한 판
			insert(at_, carry(p))
			_keep_purse()
			return
		if at_ == "heap": # 다시 끌거나, 그냥 눌러서 내려놓기
			var same := heap_kind(p)
			drag = {k = "money", again = same == purse_k}
			purse_k = same
			return
		if at_ != "slot":
			purse = false
			if at_ in ["table", "floor", ""] and ui.open == "":
				sound.play("coin")
				return
	if ui.open == "machine": # 기계 창은 옆에 떠 있고, 그대로 돈을 넣을 수 있다
		if pick(p) not in ["heap", "press", "floor", "slot"] + D.PLAY:
			ui.close()
			return
	elif ui.open != "":
		return
	if not drag.is_empty(): # 놓은 것을 놓친 경우 (창 밖에서 놓기 등)
		_release(Vector2(-9, -9))
	if gaze > 0:
		return
	var id := pick(p)
	var at := on_plane(p, 0.755)
	last = at
	if held:
		if id == "ticket" and not game.s.cur.is_empty() and not game.ticket_done() and (on_foil(at) or not game.sellable()):
			drag = {k = "scratch"}
			_scratch(at, at)
			return
		held = false
		regrab = id == "ticket" and game.sellable()
		sound.play("coin")
		if id in ["table", "tool", "pile", ""] or (id == "ticket" and not regrab):
			return
	match id:
		"tool":
			held = true
			purse = false
			sound.play("coin")
		"ticket":
			if game.sellable():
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
		"buy_cash", "buy_stock":
			game.buy(id.trim_prefix("buy_"))
		"seller":
			ui.show_panel("change")
		"stock":
			if game.opened("stock"):
				ui.show_panel("stock")
			else:
				ui.say(shut("stock"))
		"door":
			ui.show_panel("door")
		"size":
			ui.show_panel("tickets")
		"valve":
			ui.show_panel("ratio")
		"press":
			purse_k = 0
			if game.s.heap[0] == 0:
				game.make(0)
			insert("push")
		"heap":
			var k := heap_kind(p)
			if k < 0:
				ui.say("돈더미가 비었어요")
			elif not game.can_bet(k): # 초록 기계에 가져가 바꿀 수는 있다
				ui.say(too_big(k))
			if k >= 0:
				drag = {k = "money"}
				purse = true
				purse_k = k
				sound.play("coin")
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
				if money.near(on_plane(p, 0.03), 0.1): # 기계 앞에 떨어진 돈을 누른 것
					drag = {k = "sweep"}
					last = on_plane(p, 0.03)
				elif game.opened(id):
					ui.show_panel("machine", id)
				else:
					ui.say(shut(id))


## 아직 닫힌 기계에 적을 말
func shut(m: String) -> String:
	return "탈출문의 %d번 자물쇠를 풀면 열려요" % D.OPEN_AT[m]


## 마우스가 가리키는 슬롯의 릴 (0~2)
func reel_under(p: Vector2) -> int:
	var n: Node3D = machines.node.slot
	var r := _ray(p)
	var o: Vector3 = n.to_local(r[0])
	var d: Vector3 = n.global_basis.inverse() * r[1]
	var x: float = o.x + d.x * (0.23 - o.z) / d.z
	return clampi(int(roundf(x / Machines.REEL_W)) + 1, 0, 2)


func _shop_buy(id: String) -> void:
	if id == "reel":
		ui.show_panel("reel")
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
		if held and swipe and ui.open == "": # 누르지 않고 휘둘러 긁기
			var here := on_plane(shaky(p), 0.755)
			if pick(p) == "ticket" and not game.s.cur.is_empty() and not game.ticket_done():
				_scratch(last if last.distance_to(here) < 0.6 else here, here)
			last = here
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
	var from := carry(p)
	card.visible = false
	money.broom.visible = false
	if d.is_empty():
		return
	var id := pick(p)
	if id == "press":
		id = "push"
	if d.k == "card":
		var sold: bool = id in ["seller", "size"] or id.begins_with("buy_")
		if d.from == "cur":
			if sold:
				game.sell_current()
			else: # 더미로 끌거나 그냥 누르면 옆에 쌓는다
				game.stack_ticket()
		else:
			game.let_go(sold)
		_draw_cards()
		if regrab: # 긁개를 다시 쥔다
			held = p.x > 0
			last = on_plane(p, 0.755)
		regrab = false
	elif d.k == "money":
		if id in D.PLAY:
			insert(id, from)
		if id == "seller" or id == "size" or id.begins_with("buy_"):
			purse = false
			ui.show_panel("change")
			return
		purse = id in D.PLAY or (id == "heap" and not d.get("again", false)) # 돈더미를 그냥 눌렀으면 들고 있는다
		_keep_purse()


## 손에 든 것과 같은 돈이 돈더미에 남아 있어야 계속 들고 있는다
func _keep_purse() -> void:
	game.even_heap()
	purse = purse and game.s.heap[purse_k] > 0


## 마우스가 가리키는 돈의 모양. 큰 돈이 가까이 없으면 가장 가까운 것
func heap_kind(p: Vector2) -> int:
	var r := _ray(p)
	return money.heap.kind_at(r[0], r[1], 9.0)


func too_big(k: int) -> String:
	return "%s 하나는 %s이에요. 가진 돈이 %s은 되어야 걸 수 있어요\n작은 돈으로 바꾸려면 초록 기계에 놓아요" % [D.MONEY_NAME[k], D.won(D.MONEY[k]), D.won(D.MONEY[k] / D.BET_CAP)]


## 복권이 판매기 틈으로 한 장씩 빨려 들어가고, 이어서 돈이 쏟아진다
func _feed_seller(list: Array, v: float) -> void:
	var n := mini(list.size(), 8)
	var from := Transform3D(Basis(), STACK + Vector3(0, 0.05, 0))
	if not game.rat.is_empty() and game.rat.t >= 1.0: # 쥐가 물고 온 것
		from = Transform3D(Basis(Vector3.RIGHT, 0.5), helpers.card.global_position)
	elif from_cur:
		from = Transform3D(Basis(), ticket.position + Vector3(0, 0.03, 0))
	elif drop_at != Vector3.ZERO:
		from = Transform3D(Basis(Vector3.RIGHT, 0.5), drop_at)
	drop_at = Vector3.ZERO
	from_cur = false
	for i in n:
		var c := _card()
		c.scale = Vector3.ONE * 1.25
		_paint_card(c, list[i])
		add_child(c)
		c.transform = from.scaled_local(Vector3.ONE * 1.25)
		feeding.append({n = c, t = -i * 0.13, from = from, v = v if i == n - 1 else -1.0, x = v / list.reduce(func(a, q): return a + q.p, 0.0)})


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
				money.spill(c[0], f.v, f.x, c[1], 0.12)
				machines.jolt = 1.0
				sound.play("cash")
				machines.show_sold(D.won(f.v))
			elif f.v == 0:
				sound.play("blank")
				machines.show_sold("꽝")


## 손으로 기계에 판돈을 넣는다
func insert(m: String, from := Vector3.ZERO) -> void:
	if not game.opened(m):
		ui.say(shut(m))
	elif not game.can_bet(purse_k):
		ui.say(too_big(purse_k))
	elif not game.feed(m, purse_k):
		ui.say("꽉 찼어요. 잠깐 기다려요" if game.s.heap[purse_k] > 0 else "돈더미에 %s가 없어요" % D.MONEY_NAME[purse_k])
	else:
		if from != Vector3.ZERO:
			machines.coin_in(m, from)


## 복권의 은박 자리인지
func on_foil(at: Vector3) -> bool:
	var q := Vector2(at.x - ticket.position.x, at.z - ticket.position.z) / Ticket.SIZE + Vector2(0.5, 0.5)
	return Ticket.FOIL.has_point(q * Ticket.PX)


func _scratch(a: Vector3, b: Vector3) -> void:
	var gone := ticket.scratch(a, b, D.BRUSH[game.s.lv.brush] * game.reach())
	if gone:
		speed = minf(1.0, speed * 0.5 + a.distance_to(b) * 14.0)


func hint() -> String:
	if not drag.is_empty() or held:
		return ""
	if purse and (over in D.PLAY or over in ["press", "heap"]) and not (over == "slot" and game.spin.has("wait")):
		var m := "push" if over == "press" else over
		return ("돈 내려놓기" if heap_kind(mouse) == purse_k else "%s로 바꿔 들기" % D.MONEY_NAME[heap_kind(mouse)]) if m == "heap" else "누를 때마다 %s 하나, %s씩 걸기" % [D.MONEY_NAME[purse_k], D.won(D.MONEY[purse_k])] if game.opened(m) else shut(m)
	match over:
		"tool": return "%s: 눌러서 쥐기" % D.BRUSH_NAME[game.s.lv.brush]
		"ticket": return ("다 긁었어요. 끌어서 팔거나 눌러서 쌓기" if game.ticket_done() else "오른쪽 강화 칸도 긁어 보세요" if not game.s.cur.open.has(false) else "당첨! 더 긁지 않고 끌어서 팔아도 돼요") if game.sellable() else ""
		"pile": return ("긁은 복권 %d장, 한 묶음으로 끌어서 팔기" if game.s.lv.band else "긁은 복권 %d장, 한 장씩 끌어서 팔기") % game.s.pile.size() if not game.s.pile.is_empty() else ""
		"press": return "동전 떨어뜨리기 (%s)" % D.won(D.MONEY[0])
		"heap":
			var k := heap_kind(mouse)
			if k < 0:
				return ""
			return "%s (%s): 끌어다 기계에 넣기" % [D.MONEY_NAME[k], D.won(D.MONEY[k])] if game.can_bet(k) else "%s (%s): 가진 돈이 %s은 되어야 걸 수 있어요" % [D.MONEY_NAME[k], D.won(D.MONEY[k]), D.won(D.MONEY[k] / D.BET_CAP)]
		"seller": return "긁은 복권을 끌어다 놓으면 팔고, 돈을 놓으면 바꿔요"
		"floor": return "누른 채 쓸어서 왼쪽 구석으로 모으기" if game.s.floor >= 1 else ""
		"door":
			var c := game.lock_cost()
			return "탈출문: 열려 있어요" if c < 0 else "탈출문: 눌러서 %d번 자물쇠 풀기" % (game.s.locks + 1) if game.s.cash >= c else "탈출문: %d번 자물쇠까지 %s" % [game.s.locks + 1, D.won(c - game.s.cash)]
		"stock": return "눌러서 크게 보기" if game.opened("stock") else shut("stock")
		"size": return "눌러서 복권의 가격과 장수 고르기"
		"valve": return "밸브: 눌러서 돈을 보내는 비율 바꾸기"
		"buy_cash", "buy_stock": return ticket_note(over.trim_prefix("buy_"))
	if over.begins_with("gacha"):
		var g := int(over.trim_prefix("gacha"))
		return "%s 뽑기: 한 번 %s\n%s" % [D.ROW_NAME[g / 3], D.won(game.gacha_cost(g)), "효과 있는 것이 나올 확률 %d%%" % int(D.CAP_FX[g % 3] * 100) if g < 6 else "좋은 것 %d%%, 희귀한 것 %d%%" % [int(D.CAP_RARE[g % 3][1] * 100), int(D.CAP_RARE[g % 3][2] * 100)]]
	if over.begins_with("deco") and int(over.trim_prefix("deco")) < game.s.deco.size():
		return D.DECO[game.s.deco[int(over.trim_prefix("deco"))].i].n
	if over.begins_with("shop_"):
		return shop.info(over.trim_prefix("shop_"))[3]
	if over == "slot" and game.spin.has("wait"):
		return "%d번 릴만 다시 돌리기" % (reel_under(mouse) + 1)
	if over in D.PLAY:
		return "눌러서 자세히 보기" if game.opened(over) else shut(over)
	return ""


## 복권 단추에 적을 말
func ticket_note(k: String) -> String:
	if k == "stock" and not game.opened("stock"):
		return "%s: %d번 자물쇠를 풀면 나와요" % [D.TICKET[k].n, D.OPEN_AT.stock]
	var n: int = game.many()
	return "%s %s장 사기: %s\n%s" % [D.TICKET[k].n, D.comma(n), D.won(game.size() * n), "돈과 기계 강화를 따로 뽑아요" if k == "cash" else "돈과 주식 강화를 따로 뽑아요"]


# ───────── 시간 흐름 ─────────
func _physics_process(dt: float) -> void:
	idle += dt / speed_k
	if idle > 240.0 and ui.open == "" and not scene_on() and game.s.lv.feed == 0 and not testing and drag.is_empty(): # 자리를 비우면 쉬게 한다
		ui.show_panel("menu")
	if ui.open not in ["menu", "reset", "intro", "test", "sound", "win", "over"] and not scene_on(): # 메뉴를 보는 동안은 시간이 멈춘다
		game.grip = not drag.is_empty() and (drag.k == "scratch" or (drag.k == "card" and drag.from == "cur"))
		game.my_hand = held or game.grip
		game.step(dt)
		if testing and hands and drag.is_empty() and not held and not purse:
			tester.step(dt)
	over = pick(mouse) if ui.open in ["", "machine"] and not scene_on() else ""
	if over == "press" and not drag.is_empty():
		over = "push"
	if not drag.is_empty() and drag.k == "sweep":
		var at := on_plane(mouse, 0.03)
		at.x = clampf(at.x, -3.3, 2.6)
		at.z = clampf(at.z, -3.3, -0.4 if at.x > 1.55 else -1.2) # 테이블 옆으로는 판매기 앞까지 쓸 수 있다
		var v := (at - last) / dt
		if v.length() > 5.0:
			v = v.normalized() * 5.0
		var wide := 1.6 if game.s.lv.broom else 1.0 # 큰 빗자루
		var steps := maxi(1, ceili(at.distance_to(last) / 0.2))
		for i in steps:
			money.sweep(last.lerp(at, float(i + 1) / steps), v, wide)
		last = at
		money.broom.visible = true
		money.broom.scale = Vector3.ONE * wide
		money.broom.position = at
		money.broom.rotation.x = lerpf(money.broom.rotation.x, clampf(v.x * 0.1, -0.3, 0.3), 0.3)
	# 조각이 하나도 없는데 바닥 돈이 남았으면 다시 쏟는다.
	lost_t = lost_t + dt if money.bodies.is_empty() and money.flying.is_empty() and feeding.is_empty() and game.s.floor > 0 else 0.0
	if lost_t > 1.0:
		lost_t = 0.0
		money.spill(Vector3(0, 0.6, -2.3), game.s.floor, 6.0)
	save_t += dt / speed_k
	if save_t > 5:
		save_t = 0.0
		store()


## 엔딩을 보여 주는 동안의 화면
func _draw_end() -> void:
	flash = 0.0
	shake = 0.0
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	sound.scratch(0.0)
	shop.visible = true
	machines.pusher.vol = 0.0
	post.material.set_shader_parameter("flash", 0.0)
	post.material.set_shader_parameter("white", ending.white)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _process(dt: float) -> void:
	var s := game.s
	var d: float = s.cash - shown_cash
	shown_cash = s.cash if absf(d) < 1 else shown_cash + d * minf(1.0, dt * 6)
	if scene_on() and lost.on == false:
		money.heap.draw(s.heap, s.lv.sorter > 0, dt)
	else:
		var have: Array = s.heap
		if purse and have[purse_k] > 0: # 손에 든 하나는 통에서 뺀다
			have = have.duplicate()
			have[purse_k] -= 1
		money.show_cash(have, s.lv.sorter > 0, dt)
	thud_t -= dt
	if thud > 0 and thud_t <= 0: # 모은 돈이 언덕에 쏟아지는 소리. 언덕이 클수록 묵직하다
		if money.heap.a > 0.25:
			sound.play("pour0", lerpf(-12.0, -2.0, money.heap.a), lerpf(1.0, 0.55, money.heap.a))
		thud = 0.0
		thud_t = 0.9
	var c := game.lock_cost()
	room.set_goal(s.cash / c if c > 0 else 1.0, "열림" if c < 0 else D.won(c - s.cash) if s.cash < c else "풀 수 있어요")
	_step_feeding(dt)
	if scene_on():
		if lost.on:
			lost.step(dt)
			yaw = lerpf(yaw, 0.0, 1.0 - pow(0.0002, dt))
			cam.rotation_degrees = Vector3(-22.0 + 1.7 * piped, yaw, 0)
			shake = maxf(0.0, shake - dt * 1.2)
			var j := shake
			_draw_end()
			shake = j
			cam.h_offset = randf_range(-1, 1) * j * 0.02
			cam.v_offset = randf_range(-1, 1) * j * 0.02
			post.material.set_shader_parameter("white", 0.0)
			post.material.set_shader_parameter("black", lost.dark())
			return
		ending.step(dt)
		crisp.show_all(false)
		_draw_end()
		return
	# 고개
	yaw = lerpf(yaw, view * -90.0, 1.0 - pow(0.0002, dt))
	if gaze > 0:
		gaze -= dt
		view = 0 if gaze > 3.3 else 1
		if gaze <= 0:
			gaze = 0.0
	if absf(yaw - view * -90.0) < 0.05:
		yaw = view * -90.0
	crisp.show_all(absf(yaw - view * -90.0) < 0.5 and not card.visible and feeding.is_empty() and game.dark <= 0)
	var side := absf(yaw) / 90.0
	tipsy = move_toward(tipsy, 1.0 if game.fx("soju") > 1 else 0.0, dt * 0.5)
	sleepy = move_toward(sleepy, 1.0 if game.fx("ramen") > 1 else 0.0, dt * 0.4)
	var tt := room.t
	var pipe_to := 1.0 if game.s.lv.feed > 0 else 0.0
	if piped != pipe_to:
		piped = move_toward(piped, pipe_to, dt * 0.6)
		_fit()
	cam.rotation_degrees = Vector3(lerpf(-22.0 + 1.7 * piped, -14.0, side) + tipsy * 1.1 * sin(tt * 0.9), yaw + tipsy * 1.6 * sin(tt * 0.7), tipsy * 2.6 * sin(tt * 1.2))
	post.material.set_shader_parameter("white", 0.0)
	post.material.set_shader_parameter("tipsy", tipsy)
	post.material.set_shader_parameter("tt", tt)
	post.material.set_shader_parameter("sleepy", sleepy * (0.55 + 0.45 * pow(maxf(0.0, sin(tt * 0.9)), 3.0)))
	post.material.set_shader_parameter("black", clampf(minf(game.dark * 1.5, (4.0 - game.dark) * 2.5), 0.0, 1.0) if game.dark > 0 else 0.0)
	shop.visible = yaw < -1.0
	machines.seen = absf(yaw) < 60.0
	machines.pusher.vol = sound.gain("machine")
	machines.calling = purse
	machines.wait_ = gaze > 0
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
		to.z = clampf(to.z, -0.22, 0.52)
		if drag.is_empty() and not (swipe and pick(mouse) == "ticket"):
			to.y += 0.045
	tool_.position = tool_.position.lerp(to, 1.0 - pow(0.002 if game.hungry() else 0.0000001, dt)) # 배고프면 손이 굼뜨다
	tool_w = lerpf(tool_w, game.reach(), 0.1)
	tool_.scale = Vector3(tool_w, 1, 1) if game.s.lv.brush else Vector3.ONE * lerpf(1.0, tool_w, 0.5)
	if game.s.lv.brush == 0:
		tool_.rotation = Vector3(0, 0, lerpf(tool_.rotation.z, -0.35 if held else 0.0, 0.2))
	else: # 스크래퍼는 미는 방향을 따라 날이 돈다
		var go := tool_.position - tool_was
		if held and (swipe or not drag.is_empty()) and Vector2(go.x, go.z).length() > 0.004:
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
	bundle.visible = purse and ui.open in ["", "machine"]
	if bundle.visible:
		bundle.position = carry(mouse)
		bundle.rotation_degrees = Vector3(24, 20, 0)
		var one: MeshInstance3D = bundle.get_child(0)
		one.mesh = money.meshes[purse_k]
		one.scale = Vector3.ONE * [2.0, 1.4, 1.4, 1.4, 1.6][purse_k]
	var can := held or not drag.is_empty() or (over != "" and hint() != "") or over in D.PLAY
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if can else Input.CURSOR_ARROW)
