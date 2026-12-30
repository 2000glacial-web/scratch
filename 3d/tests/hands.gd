extends SceneTree
## 진짜 마우스 입력을 흉내 내어 조작을 처음부터 해 본다 (화면 없이도 된다)
## godot --headless --fixed-fps 60 --path 3d -s res://tests/hands.gd -- <basic|soak>

const D := preload("res://scripts/data.gd")
var main: Node3D
var s: Dictionary:
	get: return main.game.s
var bad := 0


func _init() -> void:
	run.call_deferred()


func wait(n: int) -> void:
	for i in n:
		await physics_frame


func check(name_: String, ok: bool, more := "") -> void:
	print(("통과  " if ok else "실패  ") + name_ + ("  " + more if more else ""))
	if not ok:
		bad += 1


func at(p: Vector3) -> Vector2:
	return main.cam.unproject_position(p)


func mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func click(p: Vector2) -> void:
	move(p)
	await wait(2)
	mouse(p, true)
	await wait(2)
	mouse(p, false)
	await wait(2)


func drag(a: Vector2, b: Vector2, n := 20) -> void:
	move(a)
	await wait(2)
	mouse(a, true)
	for i in n:
		move(a.lerp(b, (i + 1.0) / n))
		await wait(1)
	await wait(2)
	mouse(b, false)
	await wait(2)


## id가 붙은 곳을 화면에서 찾는다
func find(id: String) -> Vector2:
	var v := root.get_visible_rect().size
	var sum := Vector2.ZERO
	var n := 0
	for y in range(8, int(v.y), 12):
		for x in range(8, int(v.x), 12):
			if main.pick(Vector2(x, y)) == id:
				sum += Vector2(x, y)
				n += 1
	if n == 0:
		return Vector2(-1, -1)
	var c := sum / n
	if main.pick(c) == id:
		return c
	for r in range(0, 200, 6):
		for a in 12:
			var q := c + Vector2.from_angle(a * TAU / 12) * r
			if main.pick(q) == id:
				return q
	return Vector2(-1, -1)


func press_button(text: String) -> bool:
	for b in main.ui.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(text):
			await click(b.get_global_rect().get_center())
			return true
	return false


func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e, true)
	await wait(70)


func scratch_all() -> void:
	await click(find("tool"))
	var t: Vector3 = main.ticket.position
	for r in 14:
		if main.game.ticket_done():
			return
		var z := t.z - 0.03 + r * 0.021
		var a := at(Vector3(t.x - 0.385, 0.755, z))
		var b := at(Vector3(t.x + 0.21, 0.755, z))
		await drag(a if r % 2 else b, b if r % 2 else a, 10)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	await wait(5)
	check("새 게임은 차용증부터", main.ui.open == "intro" and s.clock < 0.01)
	await press_button("시작하기")
	var a := OS.get_cmdline_user_args()
	if a.size() and a[0] == "scaled": # 큰 화면에서도 누른 자리가 맞는지
		root.size = Vector2i(2560, 1080)
		await wait(5)
		var p := find("buy_cash")
		var w: Vector2 = root.get_screen_transform() * p
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = w
			root.push_input(e, false)
			await wait(2)
		check("큰 화면에서 누르기", s.made == 1, "%s -> %s" % [p, w])
	elif a.size() and a[0] == "soak":
		await soak()
	else:
		await basic()
	print("실패 %d개" % bad)
	quit(bad)


func basic() -> void:
	for id in ["tool", "buy_cash", "buy_stock", "buy_mach", "seller", "stock", "push", "plinko", "wheel", "slot", "heap", "floor"]:
		var p := find(id)
		check("누를 수 있음: " + id, p.x >= 0, str(p))
	await key(KEY_RIGHT)
	for id in main.Shop.FRONT + main.Shop.REAR:
		check("상점 누를 수 있음: " + id, find("shop_" + id).x >= 0)
	check("탈출문 누를 수 있음", find("door").x >= 0)
	await key(KEY_LEFT)
	await key(KEY_LEFT)
	for i in D.GACHAS:
		check("뽑기 누를 수 있음: %d" % i, find("gacha%d" % i).x >= 0)
	await key(KEY_RIGHT)
	check("정면으로 돌아옴", main.view == 0 and main.yaw == 0.0)
	await click(find("buy_cash"))
	check("복권 사기", s.cash == D.START - 10 and not s.cur.is_empty())
	await click(find("ticket"))
	check("동전 없이는 못 긁음", s.cur.open.count(true) == 0 and not main.held)
	await scratch_all()
	check("동전 쥐고 여섯 게임 긁기", main.game.ticket_done(), str(s.cur.get("open")))
	check("동전을 쥐고 있음", main.held)
	await wait(20)
	check("긁기를 멈추면 가루도 멈춤", not main.ticket.dust.emitting)
	await click(at(Vector3(0.2, 0.755, -0.36)))
	check("다시 누르면 내려놓음", not main.held)
	var cash: float = s.cash
	await drag(find("ticket"), find("seller"))
	check("끌어서 팔기 (첫 장은 당첨)", s.cash == cash + 20 and s.sold == 1, str(s.cash))
	await click(find("buy_cash"))
	await click(find("buy_cash"))
	check("기다리는 복권", s.q.size() == 1)
	await scratch_all()
	await click(at(Vector3(0.2, 0.755, -0.36)))
	await click(find("ticket"))
	check("누르면 옆에 쌓임", s.pile.size() == 1 and not s.cur.is_empty(), "%d" % s.pile.size())
	await drag(find("pile"), find("seller"))
	check("더미에서 끌어 팔기", s.pile.is_empty() and s.sold == 2)
	# 끄는 도중 창이 떠도 복권이 손에 붙거나 사라지지 않는다
	main.game._make_games("cash", 10, false)
	for i in 3:
		s.pile.append({k = "cash", p = 10, gold = false, open = [true, true, true, true, true, true], games = main.game._make_games("cash", 10, false)})
	main._draw_cards()
	var a0 := find("pile")
	move(a0)
	mouse(a0, true)
	await wait(2)
	move(a0 + Vector2(60, -40))
	await wait(2)
	check("끄는 중 저장해도 복권이 남음", main.game.snapshot().pile.size() == 3 and s.pile.size() == 2)
	main.ui.show_panel("menu")
	await wait(2)
	mouse(a0 + Vector2(60, -40), false)
	await wait(2)
	check("창이 떠도 손에서 놓임", main.drag.is_empty() and s.pile.size() == 3 and not main.game.hold_pile)
	main.ui.close()
	# 상점에서 고무줄과 스크래퍼
	s.cash = 600.0
	await key(KEY_RIGHT)
	await click(find("shop_band"))
	await click(find("shop_brush"))
	check("상점에서 사기", s.lv.band == 1 and s.lv.brush == 1, str(s.lv))
	await key(KEY_LEFT)
	var before: int = s.sold
	await drag(find("pile"), find("seller"))
	check("묶음 팔기", s.sold == before + 3 and s.pile.is_empty())
	await wait(90)
	check("복권이 다 들어감", main.feeding.is_empty())
	await click(find("buy_cash"))
	await wait(20)
	await click(find("tool"))
	var tk: Vector3 = main.ticket.position
	for z in [-0.005, 0.145]:
		await drag(at(tk + Vector3(-0.38, 0, z)), at(tk + Vector3(0.2, 0, z)), 12)
	check("스크래퍼로 두 번에 다 긁기", main.game.ticket_done(), str(s.cur.open))
	await click(at(Vector3(0.2, 0.755, -0.36)))
	await click(find("ticket"))
	s.pile.clear()
	s.cash = 500.0
	await wait(5)
	for i in 12: # 게이지가 차서 저절로 큰 당첨이 나오는 길도 밟아 본다
		var g = main.Game.new()
		g.s.n.plinko = 99
		g.s.cash = 1e6
		g.s.gauge.plinko = 60.0
		var won := [0.0]
		g.spilled.connect(func(_m, v, _b): won[0] = v)
		g.feed("plinko")
		for k in 200: g.step(0.02)
		if won[0] != g.price() * g.way().b[0]:
			check("구슬 게이지가 차면 끝 칸", false, str(won[0]))
	await click(find("push"))
	check("머신은 처음부터 열려 있음", main.ui.open == "machine" and D.M.keys().all(func(m): return s.on.has(m)), main.ui.open)
	main.ui.close()
	for i in 10:
		await drag(find("heap"), find("push"), 12)
		await wait(35)
	check("돈을 끌어 기계에 넣기", s.n.push == 10, str(s.n.push))
	var pu: Node3D = main.machines.pusher
	var many: int = pu.count()
	await click(find("press"))
	await wait(40)
	check("빨간 단추로 동전 넣기", s.n.push == 11 and pu.count() >= many - 6, "%d번, 동전 %d개" % [s.n.push, pu.count()])
	while main.game.push_wait > 0:
		await wait(10)
	await wait(260)
	check("첫 10번은 이득", s.floor + s.cash - cash >= 100, "바닥 %d원, 조각 %d개" % [s.floor, main.money.bodies.size()])
	var floor0: float = s.floor
	cash = s.cash
	var lost: Array = main.money.bodies.filter(func(b): return main.pick(at(b.position)) in ["stock", "seller", "table"])
	check("모니터와 판매기 뒤에 돈이 거의 안 남음", lost.size() <= main.money.bodies.size() * 0.12, "%d개 %s" % [lost.size(), lost.map(func(b): return [main.pick(at(b.position)), b.position.snappedf(0.1)])])
	for r in 14:
		var z: float = [-2.45, -2.15, -1.8, -1.5, -2.35][r % 5]
		await drag(at(Vector3(1.55, 0.03, z)), at(Vector3(-2.8, 0.03, z)), 70)
	await wait(60)
	check("쓸어서 구석에 모으기", s.floor < floor0 * 0.35 and s.cash > cash, "바닥 %d원에서 %d원으로, 내 돈 +%d원" % [floor0, s.floor, s.cash - cash])
	s.cash = 200000.0
	await click(find("slot"))
	await wait(3)
	var lv: int = s.mlv.slot
	await press_button(D.won(main.game.up_cost("slot")))
	check("기계 강화", s.mlv.slot == lv + 1)
	main.ui.close()
	# 룰렛 베팅판: 숫자, 선, 네 칸이 만나는 곳, 바깥 칸
	await click(find("wheel"))
	await wait(3)
	var tb: Control = main.ui.body.get_children().filter(func(c): return c.has_method("bet_at"))[0]
	for q in [[tb.num_rect(17).get_center(), [17]], [tb.num_rect(8).position + Vector2(0, 23), [5, 8]], [tb.num_rect(8).position, [5, 6, 8, 9]],
			[tb.num_rect(4).position + Vector2(25, 44), [4, 5, 6]], [tb.num_rect(4).position + Vector2(1, 44), [1, 2, 3, 4, 5, 6]], [tb.num_rect(1).position + Vector2(1, 44), [0, 1, 2, 3]],
			[tb.num_rect(0).get_center(), [0]], [tb.spots[0][0].get_center(), range(3, 37, 3)], [tb.spots[4][0].get_center(), range(13, 25)], [tb.spots[8][0].get_center(), Array(D.RED)]]:
		await click(tb.get_global_rect().position + q[0])
		check("룰렛에 걸기: " + D.bet_name(q[1]), s.wager == q[1], str(s.wager))
	main.ui.close()
	# 구슬 위험도
	s.lv.pins = 4
	await click(find("plinko"))
	await press_button("높음")
	check("구슬 위험도 바꾸기", s.risk == 2)
	s.lv.pins = 0
	main.ui.close()
	# 당첨 효과: 배수가 클수록 단계가 오르고, 곧바로 또 터지면 낮춰 보여 주고, 차분하게면 1단계까지만
	var pt = main.party
	pt.calm()
	check("당첨 효과 단계", D.PLAY.all(func(m): return range(4).all(func(k): return pt.tier(m, pt.STEP[m][k]) == k + 1 and pt.tier(m, pt.STEP[m][k] * 0.95) == k)))
	check("가장 큰 당첨은 방 전체", pt.win("slot", 150.0) == 4 and pt.show_k == 4 and pt.show_t == 0.0)
	pt.age.slot = 99.0
	check("잇달아 터지면 한 단계 낮게", pt.win("slot", 150.0) == 3)
	pt.calm()
	pt.soft = true
	check("차분하게는 1단계까지", pt.win("slot", 150.0) == 1 and pt.show_t > 9.0)
	pt.soft = false
	pt.calm()
	# 규칙이 기준표와 맞는지
	var g = main.Game.new()
	g.s.n.wheel = 99
	g.s.cash = 1e9
	var got := [0.0]
	g.spilled.connect(func(_m, v, _b): got[0] += v)
	var ok := {half = 0, red = 0, lose = 0, wrong = 0, turn = 0}
	for k in 700:
		g.s.gauge.wheel = 0.0
		got[0] = 0.0
		g.feed("wheel")
		g.step(0.02)
		g.step(0.02)
		var was: float = g.ball_a
		g.step(0.02)
		if g.ball_a >= was: ok.turn += 1
		while not g.wheel.is_empty(): g.step(0.1)
		var need: int = 5 if g.last_num == 0 else 20 if g.last_num in D.RED else 0
		ok[["half", "red", "lose"][[5, 20, 0].find(need)]] += 1
		if got[0] != need: ok.wrong += 1
	check("빨강은 두 배, 0은 절반, 공은 반대로", ok.wrong == 0 and ok.turn == 0 and ok.half > 0, str(ok))
	# 슬롯: 가로 3줄과 대각선 2줄
	var st := [[0, 1, 2], [0, 1, 2], [0, 1, 2]]
	for r in 3:
		while st[r].size() < D.REEL_LEN: st[r].append([D.CHERRY, D.BELL, D.CLOVER][r])
	check("가로 3줄이 함께 당첨", main.Game.slot_eval(st, [1, 1, 1]).hit.size() == 3, str(main.Game.slot_eval(st, [1, 1, 1])))
	st[0][0] = D.SEVEN; st[2][0] = D.CHERRY; st[2][2] = D.SEVEN; st[1][1] = D.SEVEN; st[1][0] = D.BELL; st[0][1] = D.CLOVER; st[2][1] = D.PIG
	var e: Dictionary = main.Game.slot_eval(st, [1, 1, 1])
	check("대각선 당첨", D.SLOT_PAY[D.SEVEN] <= e.m and e.hit.any(func(i): return D.LINES[i][0] != D.LINES[i][1]), str(e))
	st[1][1] = D.WILD
	check("만능 그림도 맞음", main.Game.slot_eval(st, [1, 1, 1]).m >= D.SLOT_PAY[D.SEVEN])
	# 구슬 판 키우기와 옛 저장본
	g = main.Game.new()
	check("구슬 판은 3칸으로 시작", g.way().b.size() == 3)
	g.s.cash = 1e6
	for k in [5, 7, 9]:
		g.upgrade(D.UP.filter(func(u): return u.id == "pins")[0])
		check("구슬 판 %d칸" % k, g.way().b.size() == k)
	var old: Dictionary = g.snapshot()
	for k in ["pins", "s_swap", "s_wild", "s_hold", "s_combo", "s_devil"]: old.lv.erase(k)
	for k in ["deck", "hold_n", "devil"]: old.erase(k)
	old.risk = 2
	check("옛 저장본은 9칸과 위험도 그대로", g.restore(old) and g.s.lv.pins == 4 and g.s.risk == 2 and g.way().b.size() == 9)
	# 릴 붙잡기와 도깨비 게이지
	g = main.Game.new()
	g.s.n.slot = 99
	g.s.cash = 1e6
	g.s.lv.s_hold = 1
	g.s.lv.s_devil = 1
	g.s.gauge.slot = 1e3
	g.feed("slot")
	while not (g.spin.is_empty() and g.slot_q.is_empty()): g.step(0.05)
	check("도깨비 게이지가 차면 큰 당첨과 2배 판", g.s.devil == D.DEVIL[1] and g.won_lines.size() > 0)
	var held := false
	for k in 60:
		g.s.gauge.slot = 0.0
		if g.s.cash < g.price(): g.s.cash = 1e6
		g.feed("slot")
		g.step(0.05)
		while not g.spin.is_empty():
			if g.spin.has("wait") and not held:
				var a: Array = g.spin.at.duplicate()
				g.hold_pick(1)
				held = g.spin.at[0] == a[0] and g.spin.at[2] == a[2] and g.s.hold_n == D.HOLD[1]
			g.step(0.05)
	check("릴 붙잡기", held)
	# 동전 밀기 판을 저장하고 불러오기
	var deck: Dictionary = pu.save_state(true)
	var c0: int = pu.count()
	check("동전 판 저장과 불러오기", pu.load_state(bytes_to_var(var_to_bytes(deck))) and absi(pu.count() - c0) <= 2, "%d개" % c0)
	await click(find("slot"))
	await wait(3)
	await press_button("돈 넣기")
	check("창에서 돈 넣기", s.n.slot == 1)
	main.ui.close()
	await key(KEY_LEFT)
	await food_and_deco()
	await key(KEY_RIGHT)
	await click(find("stock"))
	await press_button("절반")
	check("주식 사기", s.sh > 0)
	await press_button("모두 팔기")
	check("주식 팔기", s.sh == 0)
	main.ui.close()
	await key(KEY_RIGHT)
	await click(find("shop_reel"))
	check("상점의 슬롯 부품 창", main.ui.open == "reel")
	await wait(3)
	s.cash = 5000.0
	await press_button(D.won(400))
	check("슬롯 부품 사기", s.lv.s_swap == 1)
	main.ui.close()
	await click(find("shop_pins"))
	check("상점에서 구슬 판 사기", s.lv.pins == 1, str(s.lv.pins))
	await click(find("shop_mach"))
	check("상점의 기계 강화 창", main.ui.open == "mups")
	main.ui.close()
	await key(KEY_LEFT)
	s.cash = 1e9
	for u in D.UP:
		while main.game.upgrade(u): pass
	check("모두 사기", D.UP.all(func(u): return main.game.cost(u) < 0))
	main.ui.close()
	for id in ["tier", "mups", "reel", "ratio", "shelf", "cmd", "menu", "reset", "door", "win", "debt", "intro", "lost", "pawn", "tunnel", "duel"]:
		main.ui.show_panel(id)
		await wait(3)
		var r: Rect2 = main.ui.panel.get_global_rect()
		check("창 크기: " + id, r.position.y >= 0 and r.end.y <= root.get_visible_rect().size.y, str(r.size))
	main.ui.close()
	# 저장하고 다시 불러오기
	var snap: Dictionary = bytes_to_var(var_to_bytes(main.game.snapshot()))
	main.game.reset()
	check("저장본 불러오기", main.game.restore(snap) and s.on.size() == 6 and s.deco.size() == main.deco.items.get_child_count() and s.deco.size() > 0)
	main._begin()
	await debt()
	await wait(200)
	check("탈출 화면", main.ui.open == "win")
	await ends()


func food_and_deco() -> void:
	s.cash = 1e5
	s.full = 50.0
	for q in [["gacha0", "food"], ["gacha4", "drink"]]:
		await click(find(q[0]))
		await wait(120)
		check("뽑기: " + q[1], s.item.has("f") and D.food(s.item.f).k == q[1] and main.ui.open == "item", str(s.item))
		await press_button("챙기기")
	check("음식 칸에 챙기기", s.bag.size() == 2 and main.ui.open == "", str(s.bag))
	s.bag = ["rice", "coffee"]
	await key(KEY_1)
	check("숫자 키로 먹기", s.bag == ["coffee"] and s.full > 60 and s.fx.is_empty(), str(s.full))
	await wait(5)
	await click(main.ui.slots[0].get_global_rect().get_center())
	check("칸을 눌러 먹기", s.bag.is_empty() and main.game.fx("coffee") == 1 and main.game.reach() == 1.5)
	main.game.eat("milk")
	check("셋을 한꺼번에 먹으면 기절", s.faints == 1 and main.game.dark > 0 and s.fx.is_empty())
	await wait(260)
	check("기절에서 깨어남", main.game.dark <= 0)
	s.floor = 0.0
	main.money.clear()
	s.full = 0.05
	var c0: float = s.clock
	await wait(70)
	check("굶으면 기절하고 시간이 지남", s.faints == 2 and s.clock - c0 >= D.FAINT_SKIP and s.full > 40)
	await wait(260)
	s.full = 20.0
	check("배고프면 손이 느려짐", main.game.reach() < 1.0)
	main.game.eat("energy")
	check("에너지 음료: 빨라짐", main.game.pace() > 1.0)
	s.fx.energy.t = 0.01
	await wait(5)
	check("약발이 떨어지면 느려짐", main.game.pace() < 1.0)
	s.fx.clear()
	s.ate.clear()
	# 장신구
	await click(find("gacha7"))
	await wait(120)
	check("장신구 뽑기", s.item.has("i") and main.ui.open == "item")
	await press_button("선반에 놓기")
	check("선반에 진열", s.deco.size() == 1 and main.deco.items.get_child_count() == 1)
	for i in [2, 4, 7]:
		s.item = {i = i, v = 30.0}
		main.game.keep_item()
	await wait(5)
	check("동물 세트", main.game.has_set("animal"))
	var hit := 0
	for i in 4:
		var p := find("deco%d" % i)
		if p.x >= 0:
			await click(p)
			hit += 1
	check("장신구를 누르면 반응", hit == 4, str(hit))
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	for id in ["bread", "water"]:
		var c: float = s.cash
		await click(find("shop_" + id))
		check("상점에서 사기: " + id, s.bag.has(id) and s.cash == c - main.game.food_price(id))
	await click(find("shop_pawn"))
	await wait(3)
	var c1: float = s.cash
	var v: float = s.deco[1].v
	var n: int = s.deco.size()
	check("장신구 매입 창", main.ui.open == "pawn")
	main.game.sell_shelf(1)
	check("장신구 팔기", s.deco.size() == n - 1 and s.cash == c1 + v)
	main.ui.close()
	await key(KEY_LEFT)
	await key(KEY_LEFT)


func debt() -> void:
	var g = main.game
	s.clock = 60.0
	s.due = D.TERM * D.DAY
	s.cash = 1e5
	await wait(5)
	await key(KEY_RIGHT)
	await click(find("door"))
	check("빚이 있으면 문이 안 열림", main.ui.open == "debt" and not s.won)
	main.ui.close()
	await click(find("hole"))
	await wait(3)
	var off: float = g.discount()
	await press_button("돈 구멍에 넣고 갚기")
	check("미리 갚고 깎아 받기", s.paid == [1] and off > 0 and s.cash == 1e5 - D.DEBT[0] + off, "%d원 할인" % off)
	check("다음 몫은 아직 못 갚음", not g.can_pay() and not g.pay_debt())
	main.ui.close()
	s.clock = s.due - 0.02
	await wait(10)
	check("빚쟁이가 옴", g.guest.get("mood") == "wait")
	var lv: int = s.lv.rat
	var c: float = s.cash
	await click(find("shop_bread"))
	check("빚쟁이가 있으면 못 삼", s.cash == c and s.lv.rat == lv)
	await click(find("hole"))
	await wait(3)
	await press_button("하루만 봐주세요")
	check("하루 미루기", s.delayed and s.due > s.clock + D.DAY * 0.9 and g.due_sum() > D.DEBT[1])
	await wait(260)
	check("빚쟁이가 돌아감", g.guest.is_empty())
	s.clock = s.due - 0.02
	await wait(10)
	check("두 번은 못 미룸", not g.beg())
	var n: int = s.deco.size()
	g.guest.t = 0.01
	await wait(5)
	check("첫 번째 못 갚음: 장신구 하나", s.strikes == 1 and s.deco.size() == n - 1 and s.late > 0 and s.tag == "")
	await wait(340)
	s.clock = s.due - 0.02
	await wait(10)
	g.guest.t = 0.01
	await wait(5)
	var tag: String = s.tag
	check("두 번째 못 갚음: 빨간 딱지", s.strikes == 2 and tag != "" and not g.feed(tag), tag)
	await wait(340)
	s.cash = s.late + 7
	await click(find("hole"))
	await wait(3)
	await press_button("밀린 돈 갚기")
	check("밀린 돈을 갚으면 딱지를 뗌", s.tag == "" and s.late == 0 and s.cash == 7, str(s.cash))
	main.ui.close()
	var snap: Dictionary = bytes_to_var(var_to_bytes(g.snapshot()))
	# 세 번째: 게임 오버
	s.clock = s.due - 0.02
	await wait(10)
	g.guest.t = 0.01
	await wait(340)
	check("세 번째 못 갚음: 게임 오버", s.lost and main.ui.open == "lost", main.ui.open)
	n = s.deco.size()
	var nest: float = D.NEST * (g.day() - 1)
	await press_button("처음부터 다시 하기")
	check("새 판에는 장신구와 비상금만 남음", s.deco.size() == n and s.cash == D.START + nest and s.strikes == 0 and s.lv.tier == 0 and s.clock < 1 and main.ui.open == "intro", "%d원" % s.cash)
	await press_button("시작하기")
	check("새 판 시작", main.ui.open == "")
	# 마지막 몫을 갚고 나가기
	g.restore(snap)
	main._begin()
	main.ui.close()
	while s.paid.size() < D.DEBT.size() - 1:
		s.paid.append(1)
	s.round = s.paid.size()
	s.clock = D.TERM * D.DAY * s.round - 5
	s.due = D.TERM * D.DAY * (s.round + 1)
	s.clock = g.opens() + 5
	s.cash = 1e7
	await key(KEY_RIGHT)
	await click(find("hole"))
	await wait(3)
	await press_button("돈 구멍에 넣고 갚기")
	check("빚을 다 갚음", g.free_now() and g.debt_left() == 0)
	main.ui.close()
	await wait(260)
	await click(find("door"))
	await press_button("문을 열고 나가기")
	check("탈출", s.won and s.end == "pay" and s.ends == ["pay"])


## 땅굴, 빚쟁이 되기, 도깨비 내기
func ends() -> void:
	var g = main.game
	main.restart()
	main.ui.close()
	check("새 판에도 본 결말은 남음", s.ends == ["pay"] and not s.won and s.deco.is_empty())
	# 쥐가 타일을 찾는다
	s.t = D.SNIFF_T
	s.rats = D.SNIFF - 1
	s.cash = 1e5
	s.lv.rat = 1
	s.pile.append({k = "cash", p = 10, gold = false, open = [true, true, true, true, true, true], games = g._make_games("cash", 10, true)})
	for i in 40:
		await wait(30)
		if s.tun.found: break
	check("쥐가 흔들리는 타일을 찾음", s.tun.found)
	s.lv.rat = 0
	await key(KEY_LEFT)
	await wait(60)
	s.item = {tool = "pick", v = 9.0}
	main.ui.show_panel("item")
	await wait(3)
	await press_button("챙기기")
	check("도구 챙기기", s.tools.pick == D.TOOL.pick.dur and s.item.is_empty())
	await click(find("tile"))
	await wait(90)
	check("타일을 들추면 구멍", s.tun.open and s.tun.seen)
	var p: Vector2 = find("tile")
	await mouse(p, true)
	await wait(120)
	await mouse(p, false)
	check("누르고 있으면 파임", s.tun.d > 1.0 and s.tun.d < 2.0 and s.tools.pick < D.TOOL.pick.dur, "%.2f" % s.tun.d)
	var d0: float = s.tun.d
	await wait(30)
	check("떼면 멈춤", s.tun.d == d0)
	s.tun.d = 50.0
	s.clock = s.due - 0.02
	await wait(10)
	check("빚쟁이가 있으면 못 팜", not g.guest.is_empty() and not g.dig(0.1))
	await click(find("mat"))
	check("장판으로 덮기", not s.tun.open)
	g.guest.peek = 0.01
	await wait(5)
	check("덮으면 안 들킴", s.fine == 0.0 and s.tun.d == 50.0)
	s.tun.open = true
	await wait(5)
	check("열려 있으면 들킴", s.tun.d == 50.0 - D.CAUGHT_FILL and s.fine == floorf(D.DEBT[0] * D.CAUGHT_FINE) and not s.tun.open and s.strikes == 0)
	check("벌금이 갚을 돈에 붙음", g.due_sum() == D.DEBT[0] * (1 + D.CAUGHT_FINE))
	g.pay_debt()
	check("갚으면 벌금이 사라짐", s.paid == [1] and s.fine == 0.0)
	await wait(260)
	s.tun.d = D.DEPTH
	s.tun.open = true
	await wait(60)
	var snap: Dictionary = bytes_to_var(var_to_bytes(g.snapshot()))
	await click(find("tile"))
	check("땅굴 창", main.ui.open == "tunnel", main.ui.open)
	await press_button("도망가기")
	await wait(90)
	check("땅굴 결말", s.won and s.end == "tunnel" and main.ui.open == "win" and s.ends == ["pay", "tunnel"])
	# 빚쟁이 되기
	main.ui.close()
	g.restore(snap)
	main._begin()
	check("땅굴도 저장됨", s.tun.d == D.DEPTH and s.tools.pick > 0)
	s.paid = [1, 1, 1, 1, 1, 1]
	s.greed = D.GREED - 0.1
	await wait(30)
	check("도박을 안 하면 그대로", g.guest.is_empty() or s.greed >= D.GREED)
	s.plays += 1
	await wait(30)
	check("카운터에 내가 나타남", g.guest.get("mood", "") == "me")
	await key(KEY_RIGHT)
	await wait(420)
	check("빚쟁이 결말", s.won and s.end == "boss" and main.ui.open == "win", main.ui.open)
	# 도깨비 내기
	main.ui.close()
	g.restore(snap)
	main._begin()
	s.deco = range(7).map(func(i): return {i = i, v = 1.0})
	check("일곱 개로는 안 깨어남", not g.goblin())
	s.deco.append({i = 7, v = 1.0})
	await wait(5)
	s.cash = 100.0
	check("돈이 모자라면 못 검", g.goblin() and not g.duel_start())
	s.cash = 3e6
	await wait(30)
	await click(find("goblin"))
	check("도깨비 창", main.ui.open == "duel", main.ui.open)
	await press_button("300만")
	check("돈을 모두 검", s.cash < 1 and s.duel.v >= 3e6)
	var mid: Dictionary = bytes_to_var(var_to_bytes(g.snapshot()))
	s.duel.it = 2
	g.duel_end()
	check("지면 돈만 잃음", s.cash < 1 and s.duel.is_empty() and s.deco.size() == 8 and not s.won and not g.goblin())
	g.restore(mid)
	check("내기 중에 꺼도 이어짐", s.duel.v >= 3e6 and g.goblin())
	s.duel.me = 2
	main.ui.show_panel("duel")
	await wait(3)
	await press_button("도깨비가 껄껄")
	await wait(90)
	check("도깨비 결말", s.won and s.end == "bet" and main.ui.open == "win", main.ui.open)
	# 네 번에 갚던 저장본
	var old: Dictionary = g.fresh()
	for k in ["split", "ends", "end", "fine", "greed", "tun", "tools", "duel", "duel_t", "rats", "dry_tool"]:
		old.erase(k)
	old.paid = [1, 0]
	old.clock = D.DAY * 11.0
	old.due = D.DAY * 15.0
	check("예전 저장본 옮기기", g.restore(old) and s.paid == [1, 0] and s.due - s.clock == D.TERM * D.DAY and s.split == 6 and not s.tun.found, str(s.paid))


## 자동화를 켜 두고 10분: 돈이 새지 않고 바닥이 막히지 않는지
func soak() -> void:
	s.paid = [1, 1, 1, 1]
	s.lv.merge({brush = 2, tier = 5, band = 1, kind = 2, rat = 3, crane = 2, feed = 4, bot = 1, pins = 4, s_swap = 5, s_wild = 3, s_hold = 3, s_combo = 2, s_devil = 3}, true)
	s.tier = 5
	s.mlv = {push = 8, plinko = 8, wheel = 8, slot = 8}
	s.n = {push = 99, plinko = 99, wheel = 99, slot = 99}
	s.pot.mach = 1e6
	s.cash = 1e5
	var worst := 0
	var t0 := Time.get_ticks_msec()
	for i in 36000 / 4:
		await wait(1)
		if i % 300 == 0:
			main.game.buy("cash")
			while not s.cur.is_empty() and s.cur.open.has(false):
				main.game.open_game(s.cur.open.find(false))
			main.game.stack_ticket()
		worst = maxi(worst, main.money.bodies.size())
		if i % 1500 == 0:
			var sum := 0.0
			for b in main.money.bodies:
				sum += b.get_meta("v")
			for f in main.money.flying:
				sum += f[0].get_meta("v")
			print("%3d초 바닥 %d원 (조각 %d개, 합 %d원) 내 돈 %d원 판 복권 %d장" % [i / 60, s.floor, main.money.bodies.size(), sum, s.cash, s.sold])
			check("바닥 돈과 조각 값이 같음", absf(sum - s.floor) < 2.0)
	check("크레인이 바닥을 치움", s.floor < 60000, "남은 돈 %d원, 조각은 가장 많을 때 %d개" % [s.floor, worst])
	check("쥐가 복권을 팖", s.sold >= 25, str(s.sold))
	print("한 프레임 평균 %.2fms" % ((Time.get_ticks_msec() - t0) / 9000.0))
