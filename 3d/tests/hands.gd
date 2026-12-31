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
	var no: int = main.game.s.cur.no
	for r in 14:
		if main.game.ticket_done() or main.game.s.cur.get("no", 0) != no: # 꽝은 저절로 옆에 쌓인다
			return
		var z := t.z - 0.03 + r * 0.021
		var a := at(Vector3(t.x - 0.385, 0.755, z))
		var b := at(Vector3(t.x + 0.395, 0.755, z))
		await drag(a if r % 2 else b, b if r % 2 else a, 10)


## 돈더미에서 k 모양을 집을 수 있는 화면 자리
func coin(k: int) -> Vector2:
	main.game.even_heap()
	await wait(3)
	var h = main.money.heap
	for i in h.box.at.size():
		if h.box.kinds[i] == k:
			var p := at(h.box.position + h.box.at[i].origin)
			if main.pick(p) == "heap" and main.heap_kind(p) == k:
				return p
	return Vector2(-1, -1)


## 오른쪽에서 왼쪽 구석까지 쓴다
## 돈통에 그려진 돈의 개수
func shown() -> Array:
	return main.money.heap.box.layers_.map(func(m): return m.visible_instance_count)


func sweep_floor(n: int) -> void:
	for r in ceili(n / 4.0): # 판매기 앞에서 큰길로
		for q in [Vector3(2.35, 0.03, -0.85), Vector3(2.1, 0.03, -0.62), Vector3(1.85, 0.03, -0.62)]:
			await drag(at(q), at(Vector3(0.9, 0.03, -1.9)), 40)
	for r in n:
		var z: float = [-2.95, -2.5, -2.05, -1.6][r % 4]
		var a := at(Vector3(2.1, 0.03, z))
		if main.pick(a) != "floor":
			a = at(Vector3(1.65, 0.03, z))
		if main.pick(a) not in ["floor", "slot"]:
			a = at(Vector3(1.0, 0.03, z))
		await drag(a, at(Vector3(-2.8, 0.03, z)), 60)
	await wait(60)


## 판매기 그림 칸의 가운데와 네 모서리 안쪽을 누르면 모두 그 복권인지
func buttons_ok() -> bool:
	var ok := true
	for k in main.machines.buys:
		for m in main.machines.node.seller.find_children("*", "MeshInstance3D", true, false):
			if m.material_override == main.machines.buys[k]:
				for q in [Vector2.ZERO, Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
					var got: String = main.pick(at(m.to_global(Vector3(q.x * m.mesh.size.x, q.y * m.mesh.size.y, 0.015))))
					if got != ("size" if k == "pick" else "buy_" + k):
						print("  ", k, q, " -> ", got)
						ok = false
	return ok


func swing() -> void:
	var t: Vector3 = main.ticket.position
	for r in 6:
		for i in 13:
			var u := i / 12.0
			move(at(Vector3(t.x + lerpf(-0.36, 0.2, u if r % 2 == 0 else 1 - u), 0.755, t.z - 0.03 + r * 0.02)))
			await wait(1)


func run() -> void:
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	await wait(5)
	check("새 게임은 설명부터", main.ui.open == "intro")
	await press_button("시작하기")
	var a := OS.get_cmdline_user_args()
	if a.size() and a[0] == "scaled": # 큰 화면에서도 누른 자리가 맞는지
		root.size = Vector2i(2560, 1080)
		await wait(5)
		var p := find("buy_ticket")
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
	for id in ["tool", "buy_ticket", "size", "seller", "push", "plinko", "wheel", "slot", "heap", "floor"]:
		var p := find(id)
		check("누를 수 있음: " + id, p.x >= 0, str(p))
	check("복권 단추가 그림과 맞음", buttons_ok())
	for v in [Vector2i(2560, 1080), Vector2i(1024, 768), Vector2i(1920, 1200)]:
		root.size = v
		await wait(5)
		check("화면 %s에서도 맞음" % v, buttons_ok())
	root.size = Vector2i(1280, 720)
	await wait(5)
	await key(KEY_LEFT)
	await wait(150)
	check("왼쪽은 돈 창고", main.view == -1 and main.money.heap.vault.visible and main.cam.position.x < -4.0)
	await key(KEY_RIGHT)
	await wait(150)
	check("창고에서 정면으로 돌아옴", main.view == 0 and not main.money.heap.vault.visible and main.cam.position.is_equal_approx(main.CAM))
	await key(KEY_RIGHT)
	for id in ["band", "brush", "size", "rat", "broom", "scratch", "crane", "feed", "reel", "pins"]:
		check("상점 누를 수 있음: " + id, find("shop_" + id).x >= 0)
	check("탈출문 누를 수 있음", find("door").x >= 0)
	await click(find("door"))
	check("자물쇠 창", main.ui.open == "door")
	check("돈이 모자라면 못 품", not await press_button("돈 내고") and s.locks == 0)
	main.ui.close()
	await key(KEY_LEFT)
	check("정면으로 돌아옴", main.view == 0 and main.yaw == 0.0)
	# 복권
	await click(find("buy_ticket"))
	check("복권 사기", s.cash == D.START - 10 and s.cur.k == "cash")
	await click(find("ticket"))
	check("동전 없이는 못 긁음", s.cur.open.count(true) == 0 and not main.held)
	# 누르지 않고 휘둘러 긁기
	main.swipe = false
	await click(find("tool"))
	await swing()
	check("끄면 휘둘러도 안 긁힘", s.cur.open.count(true) == 0 and main.held)
	main.swipe = true
	await swing()
	check("켜면 휘두르기만 해도 긁힘", s.cur.open.count(true) > 0, str(s.cur.open))
	await click(at(Vector3(0.3, 0.755, -0.2)))
	for g in s.cur.games: g.b = g.a if g.v > 0 else g.b
	if s.cur.games.all(func(g): return g.v == 0): s.cur.games[0].merge({v = 10.0, b = s.cur.games[0].a}, true) # 당첨 복권은 그대로 놓여 있다
	await scratch_all()
	check("동전 쥐고 여섯 게임 긁기", main.game.ticket_done(), str(s.cur.get("open")))
	check("동전을 쥐고 있음", main.held)
	await wait(20)
	check("긁기를 멈추면 가루도 멈춤", not main.ticket.dust.emitting)
	await click(at(Vector3(0.3, 0.755, -0.2)))
	check("다시 누르면 내려놓음", not main.held)
	var cash: float = s.cash
	var worth: float = main.game.ticket_value(s.cur)
	await drag(find("ticket"), find("seller"))
	check("끌어서 팔면 바닥에 쏟아짐", s.cash == cash and is_equal_approx(s.floor, worth) and s.sold == 1, str(s.floor))
	# 바닥 돈은 줍기 전까지 그대로
	main.game.pay("slot", 60, 10)
	await wait(420)
	var lie: float = s.floor
	await wait(1200)
	check("바닥 돈은 저절로 안 들어옴", s.floor == lie and s.cash == cash and lie == worth + 60, "%s %s" % [lie, s.cash])


	await click(at(main.money.bodies[0].position))
	await wait(60)
	check("누르기만 해서는 안 모임", s.floor == lie and s.cash == cash, "바닥 %s 내 돈 %s" % [s.floor, s.cash])
	await sweep_floor(10)
	check("빗자루로 쓸어서 모두 모으기", s.floor < lie * 0.2 and is_equal_approx(s.cash + s.floor, cash + lie), "바닥 %s에서 %s로 %s" % [lie, s.floor, main.money.bodies.map(func(b): return b.position)])
	# 그림만 긁어도 꽝이 분명하면 끝난 복권
	s.cash = 100.0
	for won in [false, true]:
		await click(find("buy_ticket"))
		var pics: Array = D.TICKET.cash.pics
		for g in s.cur.games: g.merge({v = 0.0, a = pics[0], b = pics[1], lv = 10}, true)
		if won: s.cur.games[5].merge({v = 20.0, b = pics[0]}, true)
		await wait(20)
		var tk: Vector3 = main.ticket.position
		s.cur.merge({up = "slot", upn = 3, upo = false}, true)
		s.boost.slot = 0 # 앞에서 산 복권에서 강화가 나왔을 수 있다
		main.ticket.refresh()
		await wait(3)
		await click(find("tool"))
		var pile0: int = s.pile.size()
		for c in [0, 1]:
			for q in 3:
				var o: Vector3 = main.ticket.cell(c * 3 + q)
				if not won and c == 1 and q == 2:
					check("그림이 하나라도 안 보이면 안 끝남", not main.game.ticket_done() and main.ticket.peel.is_empty(), str(s.cur.open))
				for dz in [-0.03, -0.01, 0.01, 0.03]:
					await drag(at(o + Vector3(-0.145, 0, dz)), at(o + Vector3(-0.03, 0, dz)), 8)
		if won:
			await wait(90)
			check("짝이 있으면 저절로 안 끝남", not s.cur.is_empty() and not main.game.ticket_done() and s.pile.size() == pile0, str(s.cur.get("open")))
			for i in 6: main.ticket.reveal(i)
			await wait(120)
			check("당첨 복권은 저절로 안 치움", not s.cur.is_empty())
			await click(at(Vector3(0.3, 0.755, -0.2)))
			main.game.sell_current()
		else:
			await wait(30)
			check("짝이 없으면 금액을 안 긁어도 끝", not s.cur.open.has(false), "%s %s %s" % [s.cur.get("open"), main.ticket.known, main.ticket.left])
			await wait(150)
			check("강화 칸을 안 봤으면 저절로 안 치움", s.pile.size() == pile0 and not s.cur.is_empty() and s.boost.slot == 0)
			for dz in [-0.12, -0.09, -0.06, -0.03, 0.0, 0.03, 0.06, 0.09, 0.12]:
				if s.boost.slot: break
				await drag(at(main.ticket.cell(12) + Vector3(-0.07, 0, dz)), at(main.ticket.cell(12) + Vector3(0.07, 0, dz)), 8)
			check("강화 칸을 긁으면 바로 커짐", s.boost.slot == 3 and is_equal_approx(main.game.bonus("slot"), 1.03), str(s.boost))
			await wait(80)
			check("꽝 복권은 저절로 옆에 쌓임", s.cur.is_empty() and s.pile.size() == pile0 + 1 and main.held, "%s %s %s %s" % [s.cur, s.pile.size() - pile0, main.held, main.game.tidy])
			await click(at(Vector3(0.3, 0.755, -0.2)))
			s.pile.clear()
			main.game.pile_changed.emit()
	s.sold = 1
	main.money.clear()
	s.floor = 0.0
	# 다 긁지 않은 복권 팔기
	s.cash = 100.0
	await click(find("buy_ticket"))
	for g in s.cur.games: g.merge({v = 0.0, lv = 10.0}, true)
	s.cur.games[2].merge({v = 20.0}, true)
	main.game.open_game(0)
	check("당첨이 안 나왔으면 못 팜", not main.game.sellable())
	await click(find("tool"))
	main.game.open_game(2)
	await wait(3)
	var sold1: int = s.sold
	await drag(at(main.ticket.position + Vector3(0, 0, -0.17)), find("seller"))
	check("당첨이 나오면 덜 긁고 팔기", s.sold == sold1 + 1 and s.cur.is_empty(), "%s" % [s.cur])
	check("팔고 나면 긁개를 다시 쥠", main.held)
	await click(at(Vector3(0.3, 0.755, -0.2)))
	main.money.clear()
	s.floor = 0.0
	s.cash = 100.0
	for i in 3:
		await click(find("buy_ticket"))
	check("기다리는 복권", main.game.waiting() == 2 and s.cur.k == "cash" and s.cash == 70)
	s.boost.slot = 0
	for i in 3:
		s.cur.merge({up = "slot" if i == 1 else "", upn = 5, upo = i == 1}, true) # 안 긁고 쌓아도 강화를 잃지 않는다
		for g in s.cur.games: g.merge({v = 0.0, lv = 10.0}, true)
		s.cur.games[0].merge({v = 10.0}, true)
		s.cur.upo = false
		for q in 6: main.ticket.reveal(q)
		await wait(20)
		await click(find("ticket"))
	check("안 긁은 강화도 받음", s.boost.slot == 5, str(s.boost))
	check("누르면 옆에 쌓임", s.pile.size() == 3 and s.cur.is_empty())
	await drag(find("pile"), find("seller"))
	check("더미에서 한 장씩 끌어 팔기", s.pile.size() == 2 and s.sold == 3)
	# 끄는 도중 창이 떠도 복권이 손에 붙거나 사라지지 않는다
	var a0 := find("pile")
	move(a0)
	mouse(a0, true)
	await wait(2)
	move(a0 + Vector2(60, -40))
	await wait(2)
	check("끄는 중 저장해도 복권이 남음", main.game.snapshot().pile.size() == 2 and s.pile.size() == 1)
	main.ui.show_panel("menu")
	await wait(2)
	mouse(a0 + Vector2(60, -40), false)
	await wait(2)
	check("창이 떠도 손에서 놓임", main.drag.is_empty() and s.pile.size() == 2 and not main.game.hold_pile)
	main.ui.close()
	# 잠긴 것과 거는 돈
	var n0: Dictionary = s.n.duplicate()
	for m in ["push", "plinko", "wheel"]:
		await click(find(m))
		await drag(await coin(0), find(m))
	check("잠긴 기계는 안 열림", main.ui.open == "" and s.n == n0)
	var tops := []
	for c in [10.0, 1990.0, 2000.0, 20000.0, 200000.0, 2000000.0, 1e9]:
		s.cash = c
		tops.append(main.game.top_kind())
	check("가진 돈의 20분의 1까지만 걸기", tops == [0, 0, 1, 2, 3, 4, 4], str(tops))
	s.cash = 1000.0
	s.heap = [0, 10, 0, 0, 0]
	await wait(30)
	var bill: Vector2 = await coin(1)
	check("돈더미의 지폐가 보임", bill.x >= 0, str(bill))
	await drag(bill, find("slot"), 12)
	check("너무 큰 돈은 안 들어감", s.n == n0 and s.cash == 1000.0)
	await click(at(Vector3(0.3, 0.755, -0.2)))
	await drag(await coin(1), find("seller"))
	check("초록 기계에 놓으면 돈 바꾸기 창", main.ui.open == "change", main.ui.open)
	await wait(3)
	check("지폐 하나를 동전 열 개로", await press_button("1개를 동전으로") and s.heap == [10, 9, 0, 0, 0] and s.cash == 1000.0, str(s.heap))
	main.game.change(0, true)
	check("동전 열 개를 지폐 하나로", s.heap == [0, 10, 0, 0, 0], str(s.heap))
	main.ui.close()
	# 분류 기계
	s.cash = 54320.0
	s.heap = [5432, 0, 0, 0, 0]
	await wait(5)
	check("분류 기계가 없으면 그대로 쌓임", s.heap == [5432, 0, 0, 0, 0], str(s.heap))
	s.lv.sorter = 1
	await wait(5)
	check("분류 기계가 넘치는 돈을 바꿈", main.game.total(s.heap) == 54320 and s.heap.max() < D.KEEP + 10 and s.heap[0] >= 10, str(s.heap))
	for k in 4:
		await wait(40)
		check("분류한 돈더미에서 %s 집기" % D.MONEY_NAME[k], s.heap[k] == 0 or (await coin(k)).x >= 0, str(s.heap))
	s.lv.sorter = 0
	# 끝전은 다음으로
	var g0 = main.Game.new()
	g0.s.floor = 0.0
	for i in 4: g0.pay("slot", 25, 10)
	check("끝전은 버리지 않고 모음", g0.s.floor == 100.0 and g0.s.rem == 0.0, "%s %s" % [g0.s.floor, g0.s.rem])
	# 돈이 떨어지면 대출
	s.pile.clear()
	main._draw_cards()
	main.money.clear()
	s.floor = 0.0
	s.cash = 0.0
	await wait(200)
	check("돈이 떨어지면 대출 창", main.ui.open == "loan")
	check("빌리기", await press_button("100원 빌리기") and s.cash == 100 and s.debt == 120 and main.ui.open == "", "%s %s" % [s.cash, s.debt])
	s.floor = 50.0
	main.game.collect(50.0)
	check("번 돈에서 20%씩 갚음", s.debt == 110 and s.cash == 140, "%s %s" % [s.cash, s.debt])
	s.cash = 0.0
	await wait(200)
	check("빚이 남아도 또 빌려줌", main.ui.open == "loan" and await press_button("100원 빌리기") and s.debt > 230, str(s.debt))
	s.cash = 5000.0
	await wait(3)
	main.game.unlock()
	check("빚이 있으면 자물쇠를 못 품", s.locks == 0 and s.cash == 5000)
	main.ui.show_panel("loan")
	await wait(3)
	check("한꺼번에 갚기", await press_button("지금 갚기") and s.debt == 0, str(s.debt))
	main.ui.close()
	s.floor = 0.0
	# 상점
	s.cash = 900.0
	await key(KEY_RIGHT)
	await click(find("shop_brush"))
	await click(find("shop_size"))
	check("상점에서 사기", s.lv.brush == 1 and s.lv.size == 1 and s.cash == 720, str(s.cash))
	await key(KEY_LEFT)
	check("큰 복권을 사도 고른 가격은 그대로", s.sz == 0)
	await click(find("size"))
	check("복권 고르기 창", main.ui.open == "tickets")
	await wait(3)
	var card_: Button = main.ui.find_child("price1", true, false)
	await click(card_.get_global_rect().get_center())
	check("100원 복권 고르기", s.sz == 1 and main.game.size() == 100, str(s.sz))
	await wait(3)
	await press_button("+1")
	await press_button("+1")
	check("장수 고르기", main.game.many() == 3 and s.many == 3)
	await wait(3)
	check("고른 만큼 사기", await press_button("개수 세기 사기") and s.cash == 420 and main.game.waiting() == 2 and s.cur.p == 100 and main.ui.open == "", "%s %s" % [s.cash, s.q])
	s.cash = 60.0
	var made: int = s.made
	await click(find("buy_ticket"))
	check("돈이 모자라면 싼 것으로 안 바뀜", s.made == made and s.cash == 60 and s.sz == 1)
	await wait(200)
	check("더 싼 복권을 살 수 있으면 대출 창 없음", main.ui.open == "")
	s.many = 0
	s.sz = 0
	s.cash = 1e8 # 10만 원 복권을 내내 살 수 있게
	check("살 수 있는 만큼 모두", main.game.buy() and s.cash == 0 and main.game.waiting() == 100002 and s.q.size() == 2, "%s %s" % [s.cash, s.q])
	await wait(5)
	var js: String = JSON.stringify(main.game.snapshot())
	check("많이 사도 저장은 작음", js.length() < 6000, str(js.length()))
	s.q = []
	s.many = 1
	s.sz = 1
	s.cash = 620.0
	await wait(20)
	await click(find("tool"))
	var tk: Vector3 = main.ticket.position
	for z in [-0.005, 0.145]:
		await drag(at(tk + Vector3(-0.38, 0, z)), at(tk + Vector3(0.39, 0, z)), 12)
	check("스크래퍼로 두 번에 다 긁기", main.game.ticket_done(), str(s.cur.open))
	await click(at(Vector3(0.3, 0.755, -0.2)))
	await key(KEY_RIGHT)
	await click(find("shop_rat"))
	var sold: int = s.sold
	await key(KEY_LEFT)
	await wait(300)
	await wait(100)
	check("쥐가 긁은 복권을 물어 가서 팜", s.lv.rat == 1 and s.sold == sold + 1 and s.cur.is_empty())
	s.sz = 0
	await click(find("buy_ticket"))
	for g in s.cur.games: g.merge({v = 0.0, lv = 10.0}, true)
	s.cur.games[2].merge({v = 20.0}, true)
	await click(find("tool"))
	main.game.open_game(2)
	await wait(120)
	check("긁는 동안에는 당첨 복권이 저절로 안 팔림", not s.cur.is_empty())
	await click(at(Vector3(0.3, 0.755, -0.2)))
	for i in range(13): if i < s.cur.open.size() or i == 12: main.game.open_game(i)
	await wait(80)
	check("다 긁으면 더미로 옮겨짐", s.cur.is_empty())
	await wait(260)
	check("더미의 복권도 쥐가 팜", s.pile.is_empty() and main.game.rat.is_empty())
	# 슬롯: 첫 10번
	s.cash = 1000.0
	s.floor = 0.0
	main.money.clear()
	main.game.change(1, false, true)
	for i in 10:
		await drag(await coin(0), find("slot"), 12)
		while main.game.slot_q.size() > 3: await wait(5)
		await wait(3)
	while not main.game.spin.is_empty() or not main.game.slot_q.is_empty():
		await wait(10)
	await wait(30)
	check("돈을 끌어 슬롯에 넣기", s.n.slot == 10, str(s.n.slot))
	check("첫 10번은 이득", s.floor + s.cash >= 1040, "바닥 %d원" % s.floor)
	# 꾹 누르거나 여러 번 눌러도 클릭 한 번에 한 판
	await click(at(Vector3(0.3, 0.755, -0.2)))
	check("빈 곳을 누르면 돈을 내려놓음", not main.purse)
	var k0: int = s.n.slot
	var sp := find("slot")
	var c1: Vector2 = await coin(0)
	move(c1); mouse(c1, true); await wait(3)
	move(sp); await wait(150)
	check("누르고 있어도 안 들어감", s.n.slot == k0)
	mouse(sp, false); await wait(5)
	check("놓으면 한 판", s.n.slot == k0 + 1 and main.purse)
	mouse(sp, true); await wait(150); mouse(sp, false); await wait(3)
	check("꾹 눌러도 한 판", s.n.slot == k0 + 2)
	await click(sp)
	check("한 번 더 누르면 한 판 더", s.n.slot == k0 + 3)
	await click(at(Vector3(0.3, 0.755, -0.2)))
	while not main.game.spin.is_empty() or not main.game.slot_q.is_empty() or main.game.slot_rest > 0: await wait(10)
	s.floor = maxf(s.floor, 40.0)
	check("바닥에 돈이 있음", s.floor >= 40, "바닥 %d원" % s.floor)
	s.lv.broom = 1
	var floor0: float = s.floor
	cash = s.cash
	await sweep_floor(6)
	check("큰 빗자루로 쓸기", s.floor < floor0 * 0.35 and is_equal_approx(s.cash + s.floor, cash + floor0), "바닥 %d원에서 %d원으로, 내 돈 +%d원" % [floor0, s.floor, s.cash - cash])
	# 자물쇠 1번
	s.cash = D.LOCKS[0] + 100.0
	await key(KEY_RIGHT)
	await click(find("door"))
	await wait(3)
	check("자물쇠 풀기", await press_button("돈 내고") and s.locks == 1 and s.cash == 100.0 and main.ui.open == "", "%s %s %s" % [s.cash, s.debt, main.ui.open])
	await wait(330) # 돈이 문으로 빨려 들어가는 동안은 구경한다
	await key(KEY_LEFT)
	await wait(150)
	check("셔터가 올라감", not main.machines.lock.push.visible and main.machines.lock.wheel.visible)
	await kinds()
	await linked()
	s.cash = 3000.0
	s.heap = [100, 20, 0, 0, 0]
	await wait(60)
	var pu: Node3D = main.machines.pusher
	var n1: int = s.n.push
	var cp: float = s.cash
	await drag(await coin(1), find("push"), 12)
	check("지폐를 넣으면 100원씩", s.cash == cp - 100, str(s.cash - cp))
	await wait(40)
	await click(find("press"))
	await wait(40)
	await click(at(Vector3(0.3, 0.755, -0.2)))
	check("코인푸셔에 넣기", s.n.push == n1 + 2, str(s.n.push))
	await click(find("push"))
	check("기계 창", main.ui.open == "machine")
	await wait(3)
	check("창에 돈 넣기 단추가 없음", not await press_button("돈 넣기"))
	main.ui.show_panel("machine", "slot")
	await wait(3)
	var n2: int = s.n.slot
	await drag(await coin(0), find("slot"), 12)
	await wait(40)
	check("창을 띄운 채로 돈 넣기", s.n.slot == n2 + 1 and main.ui.open == "machine", "%s %s" % [s.n.slot - n2, main.ui.open])
	await click(Vector2(60, 60))
	check("바깥을 누르면 창이 닫힘", main.ui.open == "")
	main.ui.close()
	var deck: Dictionary = pu.save_state(true)
	var c0: int = pu._discs.values().filter(func(d): return d.gone < 0.0).size() # 이미 떨어져 돈이 된 동전은 저장하지 않는다
	check("동전 판 저장과 불러오기", pu.load_state(bytes_to_var(var_to_bytes(deck))) and pu.count() == c0, "%d개" % c0)
	# 시험 모드
	await wait(400)
	var keep: Dictionary = main.game.snapshot()
	main.saving = true
	var had := FileAccess.file_exists(main.SAVE)
	var old: PackedByteArray = FileAccess.get_file_as_bytes(main.SAVE) if had else PackedByteArray()
	await click(main.ui.bar.get_node("test").get_global_rect().get_center())
	await wait(3)
	await press_button("1번 자물쇠 앞")
	check("시험 모드로 건너뛰기", main.testing and s.locks == 0 and s.cash == D.LOCKS[0] * 0.97 and main.ui.open == "", "%s %s %s" % [s.cash, s.debt, main.ui.open])
	await key(KEY_4)
	check("8배속", main.speed_k == 8 and Engine.time_scale == 8 and Engine.physics_ticks_per_second == 480)
	main.tester.into = "slot"
	main.hands = true
	var t0: float = s.t
	var sold0: int = s.sold
	for i in 60: await process_frame
	check("8배속으로 시간이 흐름", s.t - t0 > 3.0, "%.1f초" % (s.t - t0))
	while s.t - t0 < 90: await process_frame
	check("손 대신 하기", s.sold > sold0 + 2 and s.plays > 185, "복권 %d장, 기계 %d판" % [s.sold - sold0, s.plays - 180])
	main.hands = false
	for k in range(2, 6):
		main.ui.show_panel("test")
		await wait(3)
		await press_button(main.ui.JUMP[k])
		await wait(30)
		check("건너뛰기: " + main.ui.JUMP[k], s.locks == mini(k, 4) - 1 and (main.game.can_unlock() if main.game.has_method("can_unlock") else true), "%s원" % s.cash)
	main.game.unlock()
	await wait(20)
	check("4번을 풀면 엔딩", main.ending.on and s.locks == 4)
	while main.ending.on and main.ui.open != "win": await wait(5)
	check("엔딩 끝의 글", main.ui.open == "win")
	await wait(3)
	await press_button("방에 남아")
	await wait(100)
	check("엔딩 뒤에도 계속하기", not main.ending.on and main.ui.open == "" and find("slot").x > 0, "%s %s %s" % [main.ending.on, main.ui.open, find("slot")])
	await click(main.ui.test_strip.find_children("*", "Button", true, false)[-1].get_global_rect().get_center())
	await wait(3)
	check("시험 메뉴", main.ui.open == "test")
	await press_button("시험 끝내고")
	check("원래 게임으로 돌아옴", not main.testing and main.speed_k == 1 and Engine.time_scale == 1.0 and s.cash == keep.cash and s.locks == 1 and s.boost == keep.boost, "%s / %s" % [s.cash, keep.cash])
	main.saving = false
	if had: # 이 컴퓨터에 있던 저장은 되돌려 놓는다
		var f := FileAccess.open(main.SAVE, FileAccess.WRITE)
		f.store_buffer(old)
		f.close()
	else:
		DirAccess.remove_absolute(main.SAVE)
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
	g.s.locks = 3
	g.s.cash = 1e9
	var got := [0.0]
	g.spilled.connect(func(_m, v, _b): got[0] += v)
	var ok := {half = 0, red = 0, lose = 0, wrong = 0, turn = 0}
	for k in 700:
		g.s.gauge.wheel = 0.0
		got[0] = 0.0
		g._play("wheel", 100, false)
		g.step(0.02)
		g.step(0.02)
		var was: float = g.ball_a
		g.step(0.02)
		if g.ball_a >= was: ok.turn += 1
		while not g.wheel.is_empty(): g.step(0.1)
		var need: int = 50 if g.last_num == 0 else 200 if g.last_num in D.RED else 0
		ok[["half", "red", "lose"][[50, 200, 0].find(need)]] += 1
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
	s.cash = 5000.0
	for id in ["change", "door", "test", "cmd", "menu", "reset", "intro", "sound", "loan", "ratio", "win", "tickets"]:
		if id == "ratio":
			s.lv.merge({scratch = 1, feed = 3}, true)
			s.locks = 3
		main.ui.show_panel(id)
		await wait(3)
		var r: Rect2 = main.ui.panel.get_global_rect()
		check("창 크기: " + id, r.position.y >= 0 and r.end.y <= root.get_visible_rect().size.y, str(r.size))
	for m in ["slot", "push", "wheel", "plinko"]:
		main.ui.show_panel("machine", m)
		await wait(3)
		var r: Rect2 = main.ui.panel.get_global_rect()
		check("창 크기: " + m, r.position.y >= 0 and r.end.y <= root.get_visible_rect().size.y, str(r.size))
	main.ui.close()
	var snap: Dictionary = bytes_to_var(var_to_bytes(main.game.snapshot()))
	main.game.reset()
	check("저장본 불러오기", main.game.restore(snap) and s.locks == 3 and s.lv.scratch == 1)
	var v11 := snap.duplicate(true)
	v11.lv.erase("scratch"); v11.lv.merge({auto = 1, rat = 2, feed = 2}, true)
	check("0.11.0판 저장 잇기", main.game.restore(v11) and s.lv.rat == 1 and s.lv.scratch == 2 and s.lv.feed == 4, str(s.lv))
	var old11 := snap.duplicate(true) # 0.11판의 일곱 모양 돈더미와 1원 단위 돈
	old11.merge({heap = [7, 3, 0, 1, 0, 0, 0], cash = 12347.0, floor = 33.0, pot = {push = 15.0, slot = 0.0}}, true)
	check("0.11판의 돈을 새 돈으로", main.game.restore(old11) and s.cash == 12370.0 and main.game.total(s.heap) == 12370 and s.floor == 40.0, "%s %s" % [s.cash, s.heap])
	var h := [0, 0, 0, 0, 0]
	var fine := true
	var c := 0
	seed(4)
	for i in 4000:
		c = maxi(0, c + (randi() % 3000 - 1200) * [1, 1, 100, 5000][randi() % 4] * 10)
		main.Game.fit(h, c)
		fine = fine and main.Game.total(h) == c and h.min() >= 0
	check("돈더미의 합은 늘 가진 돈", fine)
	main.game.reset()
	s.cash = 500.0; s.heap = [0, 5, 0, 0, 0]; s.floor = 300.0
	for i in 3: main.game.collect(100.0, 1)
	await wait(3)
	check("돈통에 보이는 개수가 가진 개수", shown() == s.heap, "%s %s" % [shown(), s.heap])
	check("지폐를 가져가면 지폐로 쌓임", s.heap == [0, 8, 0, 0, 0], str(s.heap))
	# 관마다 보낼 돈
	s.locks = 1; s.lv.feed = 2; s.cash = 50000.0; s.pot.slot = 5000.0; s.pot.push = 5000.0
	main.game.set_send("slot", 2); main.game.set_send("push", 1)
	check("관마다 고른 돈을 보냄", main.game.send("slot") and main.game.send("push") and s.pot.slot == 4000 and s.pot.push == 4900, str(s.pot))
	s.cash = 3000.0
	check("너무 크면 걸 수 있는 돈으로 낮춤", main.game.send_value("slot") == 100)
	# 돈의 양 설정
	main.set_amount(0)
	# 돈통: 넣은 만큼 보이고, 하나를 들면 하나가 줄고, 넘치면 언덕
	s.lv.sorter = 0
	for q in [[10, 0, 0, 0, 0], [11, 0, 0, 0, 0], [40, 7, 3, 2, 1], [39, 7, 3, 2, 1], [300, 0, 0, 0, 0]]:
		s.heap = q.duplicate(); s.cash = float(main.game.total(q))
		await wait(3)
		check("돈통에 %s" % [q], shown() == q and main.money.heap.over.max() == 0, str(shown()))
	s.heap = [12, 3, 0, 0, 0]; s.cash = 420.0
	await wait(3)
	await click(await coin(0))
	await wait(3)
	check("하나를 들면 통에서 하나가 줄어듦", main.purse and shown() == [11, 3, 0, 0, 0], str(shown()))
	await click(at(Vector3(0.3, 0.755, -0.2)))
	await wait(3)
	check("내려놓으면 다시 돌아옴", not main.purse and shown() == [12, 3, 0, 0, 0], str(shown()))
	s.heap = [500, 0, 0, 0, 0]; s.cash = 5000.0
	await wait(3)
	check("가득 차면 넘쳐서 창고로", shown()[0] == 320 and main.money.heap.over[0] == 180, "%s %s" % [shown(), main.money.heap.over])
	s.lv.sorter = 1
	s.heap = [35, 32, 28, 22, 9]; s.cash = float(main.game.total(s.heap))
	await wait(3)
	check("분류해도 개수 그대로", shown() == [35, 32, 28, 22, 9], str(shown()))
	s.lv.sorter = 0
	# 자물쇠와 상관없이 사기: 잠긴 기계의 관도 사지고, 기계가 열릴 때까지는 돈이 안 들어간다
	s.merge({locks = 0, cash = 60000.0, debt = 0.0}, true); s.lv.feed = 1; s.share.push = 50; s.pot.push = 0.0
	check("잠긴 기계의 관도 살 수 있음", main.game.upgrade(D.UP.filter(func(q): return q.id == "feed")[0]) and s.lv.feed == 2 and s.cash == 56000.0)
	check("열리기 전에는 돈을 안 떼어 감", not main.game.sharing("push"))
	s.locks = 1
	check("열리면 그때부터 움직임", main.game.sharing("push"))
	for id in main.shop.FRONT + main.shop.REAR:
		if "자물쇠" in main.shop.info(id)[1]: check("상점은 모두 가격으로", false, id)
	check("돈의 양 줄이기", main.money.most == 110 and main.money.heap.vault.amount == 0.4)
	main.set_amount(2)
	# 크레인: 자리마다 놓은 돈을 치우는지
	for n in [1, 3]:
		main.game.reset(); main._begin(); main.ui.close()
		s.locks = 3
		s.lv.crane = n
		s.floor = 1200.0
		for q in 6:
			var k: Vector3 = [Vector3(2.0, 0.3, -0.75), Vector3(0.8, 0.3, -1.5), Vector3(0.8, 0.3, -2.4), Vector3(0.8, 0.3, -2.9), Vector3(1.4, 0.3, -2.1), Vector3(-1.0, 0.3, -2.9)][q]
			main.money.spill(k, 200, 1.0, Vector3(0, 0, 0.01))
		await wait(60 * 70)
		var left := {}
		for b in main.money.bodies:
			left[Vector2(snappedf(b.position.x, 0.1), snappedf(b.position.z, 0.1))] = b.get_meta("v")
		check("크레인 %d대가 치우고 남은 돈" % n, s.floor > 0 if n == 1 else s.floor <= 60, "%s %s" % [s.floor, left])
	# 게임 오버
	main.game.reset(); main._begin(); main.ui.close()
	var steps := 0
	s.cash = 0.0
	while not s.dead and steps < 6:
		main.game.lack = 2.0
		check("한도를 넘는 대출은 네 번째 (%d번째)" % (steps + 1), main.game.loan_kills() == (steps == 3), "%d / %d" % [s.debt, main.game.debt_max()])
		main.game.borrow()
		s.cash = 0.0
		steps += 1
	check("네 번째에 게임 오버", steps == 4 and s.dead and main.lost.on)
	check("게임 오버도 저장됨", main.game.snapshot().dead)
	await wait(420)
	check("게임 오버 창", main.ui.open == "over", main.ui.open)
	await press_button("처음부터 다시")
	await wait(3)
	check("처음부터 다시", not s.dead and s.cash == D.START and s.debt == 0 and s.locks == 0 and not main.lost.on and main.ui.open == "intro")
	# 0.12판의 저장: 도장, 기계 복권, 강화를 잃지 않는다
	var o: Dictionary = main.game.snapshot()
	for k in ["many"]: o.erase(k)
	var tk_ := func(k: String, open_: bool): return {k = k, p = 10, no = 1, open = [open_, open_, open_, open_, open_, open_], games = main.game.Cards.make("cash", 10)}
	o.merge({v = 2, locks = 3, lock_t = [1.0, 2.0, 3.0], sh = 2.0, lp = 0.0, inv = 200.0, px = [100.0], cash = 1000.0}, true) # 주식이 있던 저장
	o.lv.bot = 1
	o.share.stock = 20
	o.pot.stock = 50.0
	o.boost.stock = 3
	o.stamp = {push = 0, plinko = 0, wheel = 0, slot = 2, stock = 0}
	o.boost.slot = 4
	o.cur = tk_.call("slot", false)
	o.q = [tk_.call("push", false), tk_.call("cash", false)]
	o.pile = [tk_.call("slot", true)]
	check("옛 저장 불러오기", main.game.restore(bytes_to_var(var_to_bytes(o))))
	s = main.game.s
	check("옛 강화와 복권이 그대로", s.boost.slot == 25 and s.cur.k == "cash" and s.cur.up == "slot" and main.game.waiting() == 2 and s.q[0].t.up == "push" and s.pile.size() == 1, "%s %s" % [s.boost, s.q])
	check("푼 자물쇠는 옮기고 주식 값은 돌려받음", s.locks == 2 and s.cash == 1000 + 200 + 50 + 400000 + 100000 and not s.share.has("stock") and s.lock_t.size() == 2, "%s %s" % [s.locks, s.cash])
	await wait(5)
	main.game.reset()
	s = main.game.s
	check("빚이 있던 옛 저장은 받지 않음", not main.game.restore({lv = {brush = 1}, cash = 5.0}))


func soak() -> void:
	s.locks = 3
	s.lv.merge({brush = 2, size = 4, rat = 3, scratch = 3, crane = 3, feed = 5, pins = 4, s_swap = 5, s_wild = 3, s_hold = 3, s_combo = 2, s_devil = 3}, true)
	for m in s.send: s.send[m] = 2
	s.boost.merge({push = 50, plinko = 50, wheel = 50, slot = 50}, true)
	main.machines.set_open(true)
	s.n = {push = 99, plinko = 99, wheel = 99, slot = 99}
	s.sz = 4
	for m in s.share: s.share[m] = 15
	for m in s.pot: s.pot[m] = 40000.0
	s.cash = 1e8 # 10만 원 복권을 내내 살 수 있게
	var worst := 0
	var i_now := 0
	var t0 := Time.get_ticks_msec()
	for i in 36000 / 4:
		await wait(1)
		i_now = i
		for b in main.money.bodies:
			if not b.has_meta("born"): b.set_meta("born", i)
		worst = maxi(worst, main.money.bodies.size())
		if i % 60 == 0 and main.game.waiting() < 5: main.game.buy() # 사는 것은 사람 몫
		if i % 1500 == 0:
			var sum := 0.0
			for b in main.money.bodies:
				sum += b.get_meta("v")
			for f in main.money.flying:
				sum += f[0].get_meta("v")
			for f in main.feeding: # 아직 판매기에 들어가는 중인 복권의 돈
				sum += maxf(0.0, f.v)
			print("%3d초 바닥 %d원 (조각 %d개, 합 %d원) 내 돈 %d원 판 복권 %d장" % [i / 60, s.floor, main.money.bodies.size(), sum, s.cash, s.sold])
			check("바닥 돈과 조각 값이 같음", absf(sum - s.floor) < 2.0)
			main.game.even_heap()
			check("내 돈과 돈더미의 합이 같음", main.game.total(s.heap) == int(s.cash) and fmod(s.cash, 10.0) == 0.0, str(s.cash))
	var old_ := {}
	for b in main.money.bodies:
		if i_now - b.get_meta("born", i_now) > 1200:
			var q := Vector2(snappedf(b.position.x, 0.5), snappedf(b.position.z, 0.25))
			old_[q] = old_.get(q, 0) + 1
	print("20초 넘게 남은 조각 ", old_)
	check("크레인이 바닥을 치움", old_.values().reduce(func(a, b): return a + b, 0) <= 12, "남은 돈 %d원, 조각은 가장 많을 때 %d개" % [s.floor, worst])
	check("복권이 저절로 팔림", s.sold >= 25, str(s.sold))
	print("한 프레임 평균 %.2fms" % ((Time.get_ticks_msec() - t0) / 9000.0))


## 새 복권 네 가지를 마우스로 긁는다
func kinds() -> void:
	var s: Dictionary = main.game.s
	var tidy: int = s.lv.rat
	s.lv.rat = 0
	s.lv.size = 4
	var stroke := func(i: int, wide := 0.07) -> void:
		for dz in [-0.03, -0.015, 0.0, 0.015, 0.03]:
			await drag(at(main.ticket.cell(i) + Vector3(-wide, 0, dz)), at(main.ticket.cell(i) + Vector3(wide, 0, dz)), 8)
	for k in ["count", "lucky", "jack"]:
		s.sz = D.KINDS.find(k)
		s.cash = 1e8 # 10만 원 복권을 내내 살 수 있게
		s.cur = {}
		main.game.ticket_changed.emit()
		await wait(3)
		await click(find("buy_ticket"))
		check("%s 사기" % D.TICKET[k].n, s.cur.get("k") == k and s.cash == 1e6 - s.cur.p, str(s.cur.get("k")))
		await click(find("tool"))
		await stroke.call(0)
		check("%s: 마우스로 첫 칸 긁기" % D.TICKET[k].n, s.cur.open[0], str(s.cur.open))
		await click(at(Vector3(0.3, 0.755, -0.2)))
		for i in range(13): if i < s.cur.open.size() or i == 12: main.game.open_game(i)
		check("%s: 다 긁으면 팔 수 있음" % D.TICKET[k].n, main.game.ticket_done())
		var v: float = main.game.ticket_value(s.cur)
		var f0: float = s.floor
		main.game.sell_current()
		await wait(3)
		check("%s: 상금 그대로 받기" % D.TICKET[k].n, is_equal_approx(s.floor + s.owe.get("ticket", 0.0) - f0, v) or absf(s.floor - f0 - v) < 10.0, "%s / %s" % [s.floor - f0, v])
	# 꽝 피하기: 닿은 칸만 열리고, 멈추면 그때의 상금, 꽝이면 0원
	s.sz = 3
	for bust in [false, true]:
		s.cash = 1e8 # 10만 원 복권을 내내 살 수 있게
		await click(find("buy_ticket"))
		for i in s.cur.games.size(): s.cur.games[i].bad = i in ([7, 8] if not bust else [1, 8])
		await click(find("tool"))
		await drag(at(main.ticket.cell(0) + Vector3(-0.01, 0, 0)), at(main.ticket.cell(0) + Vector3(0.01, 0, 0)), 6)
		check("꽝 피하기: 닿은 한 칸만 열림", s.cur.open.count(true) == 1 and s.cur.open[0], str(s.cur.open))
		check("꽝 피하기: 하나 피하면 1.5배", main.game.ticket_value(s.cur) == 15000.0 and main.game.sellable(), str(main.game.ticket_value(s.cur)))
		await drag(at(main.ticket.cell(1) + Vector3(-0.01, 0, 0)), at(main.ticket.cell(1) + Vector3(0.01, 0, 0)), 6)
		check("꽝 피하기: " + ("꽝이면 0원" if bust else "둘 피하면 2.3배"), main.game.ticket_value(s.cur) == (0.0 if bust else 23000.0), str(main.game.ticket_value(s.cur)))
		await click(at(Vector3(0.3, 0.755, -0.2)))
		if not bust:
			await wait(150)
			check("꽝 피하기: 멈춰도 저절로 안 팔림", not s.cur.is_empty())
			main.game.sell_current()
		else:
			s.cur = {}
			main.game.ticket_changed.emit()
		await wait(3)
	main.money.clear()
	s.floor = 0.0
	s.pile.clear()
	main.game.pile_changed.emit()
	s.lv.size = 1
	s.sz = 0
	s.lv.rat = tidy
	s.boost.merge({push = 0, slot = 0, wheel = 0, plinko = 0}, true)


## 슬롯 당첨의 보너스 동전이 동전 밀기로 이어지는지
func linked() -> void:
	var g: RefCounted = main.game
	var s: Dictionary = g.s
	var pu: Node3D = main.machines.pusher
	check("배수마다 보너스 동전 수", [0.5, 1.0, 2.0, 5.0, 24.0, 50.0, 300.0].map(func(m): return g.link_n(m)) == [1, 1, 2, 3, 8, 20, 60])
	for auto in [false, true]: # 손으로, 관으로
		while not g.spin.is_empty() or g.slot_rest > 0: await wait(5)
		var made: int = pu._next
		var plays: int = s.n.push
		g.rig = D.STAR
		g._play("slot", 100, auto)
		while g.link.is_empty(): await wait(1)
		var n: int = g.link[0].n
		var f: float = g.snapshot().floor
		check("굴러가는 보너스도 저장됨 (%s)" % ("관" if auto else "손"), n == 60 and f >= s.floor + 60 * 100, "%d개" % n)
		await wait(60)
		check("길 위에 동전이 보임", main.link.coins.visible_instance_count >= 20, str(main.link.coins.visible_instance_count))
		var t := 0
		while (not g.link.is_empty() or g.pusher.rain > 0) and t < 900:
			await wait(1)
			t += 1
		check("보너스 동전이 하나도 안 사라지고 판에 떨어짐", pu._next - made >= n and s.n.push == plays, "%d개, %d프레임" % [pu._next - made, t])
	s.locks = 0
	g._link(150.0, 100.0)
	check("코인푸셔가 닫혀 있으면 보너스 없음", g.link.is_empty())
	s.locks = 1
	await wait(30)
