extends SceneTree
## 마우스와 키보드로 실제로 해 보는 점검: godot --headless --path searchpack --fixed-fps 60 -s res://tests/hands.gd -- <part>
const D := preload("res://scripts/data.gd")
var main: Node3D
var bad := 0


func _init() -> void: run.call_deferred()


func wait(n: int) -> void: for i in n: await process_frame


func ok(yes: bool, what: String) -> void:
	print("  ", "좋음 " if yes else "실패 ", what)
	if not yes: bad += 1


func ev(p: Vector2, press := 0, rel := Vector2.ZERO) -> void:
	var e: InputEventMouse
	if press == 0:
		e = InputEventMouseMotion.new()
		e.relative = rel
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = press == 1
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func click(at: Variant) -> void:
	var p: Vector2 = at if at is Vector2 else main.cam.unproject_position(at)
	ev(p)
	await wait(2)
	ev(p, 1)
	await wait(1)
	ev(p, -1)
	await wait(2)


func drag(a: Vector2, b: Vector2, n := 12) -> void:
	ev(a)
	ev(a, 1)
	for i in n:
		ev(a.lerp(b, (i + 1.0) / n), 0, (b - a) / n)
		await process_frame
	ev(b, -1)
	await wait(2)


func press(text: String) -> bool:
	await wait(3)
	for b in main.ui.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(text):
			await click(b.get_global_rect().get_center())
			return true
	ok(false, "단추 없음: " + text)
	return false


func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e, true)


func at(z: Vector3) -> Vector2: return main.cam.unproject_position(main.cam.global_transform * z)
func sums() -> bool: return main.money.total() == main.game.s.m


## 꽂는 카드 16장의 효과
func fx() -> void:
	var G: GDScript = load("res://scripts/game.gd")
	var mk := func(c: int) -> RefCounted:
		var g: RefCounted = G.new()
		if c >= 0:
			g.s.inv[c] = 1
			g.s.pin = [c]
		for t in D.TOOLS: g.s.tools[t.id] = true
		g.s.m = 100000
		return g
	var tear := func(g: RefCounted, kind: int, line := 0) -> int:
		var p := D.mk_pack(line, kind, g.s.q)
		g.s.packs.append(p)
		var m: int = g.s.m
		g.open(p)
		return g.s.m - m
	var g: RefCounted = mk.call(-1)
	for i in 5: tear.call(g, 0)
	var a: int = tear.call(g, 1)
	var b: int = tear.call(g, 2)
	ok(a == 1200 and b == 6000 and g.s.fever[0] == 2 and g.s.mult[1] == 1.0, "꽝 5번, 초레어 1,200원, 대박 6,000원")
	for i in 2: tear.call(g, 0)
	ok(g.s.mult[0] == 1.0 and g.s.fever[0] == 0, "피버가 끝나면 1.0배")
	for i in 16: tear.call(g, 0)
	ok(g.s.mult[0] == 4.0, "4.0배에서 멈춤")
	g = mk.call(0); tear.call(g, 0); ok(g.s.mult[0] == 1.23, "1번")
	g = mk.call(1); g.bus(); ok(g.s.m == 100000, "2번")
	g = mk.call(2); a = 0
	for i in 6: a += tear.call(g, 0, 1)
	ok(a == 1800, "3번")
	g = mk.call(3); ok(tear.call(g, 0, 2) == 250, "4번")
	g = mk.call(60); g.s.mult = [2.0, 3.0, 1.0]; g.s.fever = [0, 2, 0]; g.bus(); ok(g.s.mult == [2.0, 1.0, 1.0] and g.s.fever == [0, 0, 0], "61번")
	g = mk.call(61); var p := D.mk_pack(0, 0, g.s.q); p.w = 16.7; g.s.packs = [p]; g.use(p, "scale"); ok(absf(D.weight(p) - 16.6) < 0.001, "62번")
	g = mk.call(62); g.buy_box(); ok(g.s.m == 81500, "63번")
	p = D.mk_pack(0, 0, g.s.q); ok(mk.call(-1).sealed(p) < mk.call(63).sealed(p), "64번")
	g = mk.call(90); tear.call(g, 1); ok(g.s.fever[0] == 4, "91번")
	g = mk.call(91); p = D.mk_pack(0, 0, g.s.q); p.b = true; g.s.packs = [p]; g.use(p, "metal"); ok(not D.beeps(p), "92번")
	g = mk.call(92); g.buy_box(); ok(g.s.packs.filter(func(x): return x.mark == 2 and x.kind == 0).size() == 5, "93번")
	ok(mk.call(93).hand_pay(6) == 8800, "94번")
	g = mk.call(110); g.s.mult[0] = 3.0; g.s.fever[0] = 1; tear.call(g, 0); ok(g.s.mult[0] == 1.5, "111번")
	g = mk.call(111); g.buy_box(); ok(g.s.packs.filter(func(x): return x.mark == 1 and x.kind > 0).size() == 2, "112번")
	a = 0
	for i in 300:
		g = mk.call(112); g.buy_box()
		a += g.s.packs.filter(func(x): return x.kind == 2).size() - 1
	ok(a > 110 and a < 190 and not g.use(g.s.packs[0], "metal"), "113번 (%d / 300)" % a)
	g = mk.call(113); g.s.mult[0] = 2.0; ok(tear.call(g, 2) == 7800, "114번")
	var good := true # 좋은 카드는 맨 뒤나 그 앞
	for i in 3000:
		p = D.mk_loose(i % 3, [[0, 0], [0, 1], [1, 0]])
		if D.best_at(p) < p.cards.size() - 2 or p.cards.size() != [5, 7, 10][i % 3]: good = false
		for c in p.cards.slice(0, -2): if D.gr(c) > 1: good = false
	ok(good, "3,000팩 모두 좋은 카드는 맨 뒤나 그 앞")


func run() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	seed(11)
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	await wait(10)
	var s: Dictionary = main.game.s
	match part:
		"flow":
			ok(main.ui.open == "intro", "처음 안내")
			await press("시작하기")
			ok(main.ui.open == "", "안내 닫힘")
			for i in 15:
				await click(main._shelf_at(i).origin)
				if main.mode != "look" or main.held.p != s.wall[i].p: ok(false, "벽의 %d번째 팩 집기" % i)
				await press("내려놓기")
			ok(main.mode == "", "열다섯 팩 모두 집었다 내려놓기")
			s.wall[2].p = D.mk_pack(0, 2, s.q)
			main.refresh()
			await wait(4)
			var left: int = s.wall[2].left
			await click(main._shelf_at(2).origin)
			await wait(20)
			await press("1,000원에 사기")
			ok(s.m == 19000 and s.packs.size() == 1 and main.own and s.wall[2].left == left - 1, "팩 사기, 고리에서 하나 줄어듦")
			await wait(40)
			ok(sums(), "돈통의 합 = 내 돈")
			ok(main.packs[s.wall[2].p.id].global_position.distance_to(main._shelf_at(2).origin) < 0.02, "뒤의 팩이 앞으로 나옴")
			await drag(at(Vector3(0.0, -0.05, -0.62)), at(Vector3(0.1, -0.05, -0.62)))
			ok(main.mode == "look" and absf(main.held.spin.x) > 0.1, "몸통을 끌면 돌아간다")
			main.held.spin = Vector2.ZERO
			await wait(10)
			await drag(at(Vector3(-0.1, 0.19, -0.62)), at(Vector3(0.0, 0.19, -0.62)))
			ok(main.mode == "look" and main.tear > 0.3 and main.tear < 0.9, "반만 뜯으면 멈춰 있다")
			await drag(at(Vector3(0.0, 0.19, -0.62)), at(Vector3(0.13, 0.19, -0.62)))
			ok(main.mode == "reveal" and s.op == 1 and s.packs.is_empty(), "끝까지 그으면 뜯어진다")
			await wait(60)
			ok(main.cards.size() == 5 and main.turn == 0 and not main.busy, "카드 5장 뭉치")
			await drag(at(Vector3(0, 0, -0.62)), at(Vector3(0.025, 0, -0.62)), 20)
			await wait(20)
			ok(main.turn == 0 and absf(main.cards[0].position.x) < 0.005, "조금만 밀면 제자리로")
			await drag(at(Vector3(0, 0, -0.62)), at(Vector3(0.18, 0, -0.62)))
			ok(main.turn == 1, "오른쪽으로 밀면 한 장 넘어감")
			await wait(20)
			await drag(at(Vector3(0, 0, -0.62)), at(Vector3(-0.18, 0, -0.62)))
			ok(main.turn == 2, "왼쪽으로 밀기")
			await wait(20)
			await drag(at(Vector3(0, -0.05, -0.62)), at(Vector3(0, 0.12, -0.62)))
			ok(main.turn == 3, "위로 밀기")
			await wait(120)
			await drag(at(Vector3(0, 0, -0.62)), at(Vector3(0.09, 0.02, -0.62)), 3)
			ok(main.turn == 4, "휙 던지기")
			await wait(130)
			ok(main.ui.title.text.begins_with("대박") and s.fever[0] == 3 and s.mult[0] == 1.0, "대박이면 피버 시작")
			await press("카드 챙기기")
			ok(main.mode == "" and s.inv.reduce(func(a, b): return a + b) == 5, "카드 5장 들어옴")
			s.fever[0] = 0
			s.mult[0] = 2.0
			s.packs = [D.mk_pack(0, 1, s.q)]
			s.packs[0].cards[3] = 5
			s.packs[0].cards[4] = 95
			main.refresh()
			var was: int = s.m
			main.next_pack()
			await wait(5)
			key(KEY_SPACE)
			await wait(60)
			ok(s.m == was + 1200, "2.0배에서 초레어면 상금 1,200원")
			await press("한 번에 넘기기")
			await wait(200)
			ok(main.turn == 4 and main.ui.title.text == "1,200원 × 2.0배", "한 번에 넘기기와 상금 셈")
			await press("카드 챙기기")
			s.m += 30000
			main.refresh()
			await wait(30)
			await click(main.room.BOX_AT + Vector3(0, 0.03, 0.14))
			ok(s.packs.size() == 20, "새 상자 사기")
			await wait(90)
			ok(main.packs[s.packs[19].id].global_position.distance_to(main._table_at(19).origin) < 0.02, "팩 20개가 테이블에 놓임")
			await click(main.tools.stamp.global_position + Vector3(0, 0.05, 0))
			ok(main.grip == "stamp", "도장 쥐기")
			was = s.m
			var p: Dictionary = s.packs[14]
			await click(main._table_at(14).origin)
			ok(s.packs.size() == 19 and not p in s.packs and s.m > was, "도장으로 팩 팔기")
			await wait(40)
			await click(main.cam.unproject_position(Vector3(1.1, 0.76, 0.35)))
			ok(main.grip == "", "빈 곳을 누르면 내려놓기")
			for i in 1200:
				if s.packs.is_empty() and main.turn == 4 and not main.busy: break
				key(KEY_SPACE)
				await wait(6)
			ok(s.packs.is_empty() and s.op == 21, "스페이스만으로 19팩 뜯기 (%d)" % s.op)
			key(KEY_SPACE)
			await wait(60)
			ok(main.mode == "", "다 뜯으면 평소로")
			was = s.m
			await click(main.room.DUPS + Vector3(0, 0.03, 0))
			ok(s.m > was and main.game.dup_n() == 0, "겹친 카드 팔기")
			await wait(150)
			ok(sums(), "돈통의 합 = 내 돈 (%d)" % s.m)
			var line: Array = s.wall.map(func(x): return x.p.id)
			s.mult = [3.0, 2.0, 1.0]
			await click(main.cam.unproject_position(Vector3(-2.04, 1.3 + main.room.DROP, main.room.FRONT - 0.23)))
			await wait(100)
			ok(s.wall.size() == 15 and s.wall[0].p.id not in line and s.mult == [1.0, 1.0, 1.0], "다른 가게 가기, 배수는 1.0배로")
		"walls":
			await press("시작하기")
			s.m = 100000
			for c in D.N: s.inv[c] = 2
			s.inv[6] = 3
			s.inv[7] = 0
			s.owe = 13000
			main.refresh()
			await press("도구 가게")
			await wait(90)
			for t in D.TOOLS:
				await click(main.room.tool_slots[t.id].model.global_position)
				ok(s.tools.has(t.id), t.n + " 사기")
			await click(main.room.owe_note.global_position)
			ok(s.owe == 0 and s.m == 100000 - 61000 - 13000, "외상 갚기")
			await press("◀ 가게")
			await wait(90)
			for id in ["loupe", "metal", "light"]:
				await click(main.REST[id])
				ok(main.grip == id, "쥐기 " + id)
				for i in 15:
					ev(main.cam.unproject_position(main._shelf_at(i).origin))
					await wait(14)
				ok(s.wall.filter(func(h): return h.p.seen.has(id)).size() == 3 and s.peek == 3, "진열대는 세 팩까지만 검사")
				key(KEY_ESCAPE)
				await wait(20)
			await click(main.REST.scale + Vector3(0, 0.04, 0))
			ok(main.grip == "scale", "저울")
			for i in 15:
				await click(main._shelf_at(i).origin)
				await wait(4)
			await wait(60)
			ok(s.wall.filter(func(h): return h.p.seen.has("scale")).size() == 3, "저울도 세 팩까지")
			ok(main.packs[s.wall[2].p.id].global_position.distance_to(main._shelf_at(2).origin) < 0.02, "저울에서 제자리로")
			key(KEY_ESCAPE)
			await press("◀ 카드첩")
			await wait(90)
			for c in [0, 62, 110]:
				await click(main.room.album[c].global_position)
				ok(main.ui.open == "card", "카드 누르기")
				await press("주머니에 꽂기")
			ok(s.pin == [0, 62, 110], "세 장 꽂기")
			await click(main.room.pockets[1][0].global_position)
			await press("주머니에서 빼기")
			ok(s.pin == [0, 110], "주머니에서 빼기")
			s.inv[110] = 1
			ok(main.game.sell_card(110) == 0 and s.inv[110] == 1, "꽂은 마지막 한 장은 못 팖")
			main.game.sell_dups()
			ok(s.inv[0] == 1 and s.pin.size() == 2, "겹친 카드를 팔아도 꽂은 카드는 남음")
			s.packs = [D.mk_pack(0, 0, s.q)]
			ok(not main.game.pin(1) and not main.game.unpin(0), "안 뜯은 팩이 있으면 못 바꿈")
			s.packs = []
			s.inv[6] = 3
			main.refresh()
			await click(main.room.album[6].global_position)
			await press("2장을")
			ok(s.inv[6] == 1 and s.inv[7] == 1, "2장을 없는 카드로 바꾸기")
			await wait(30)
			if main.mode == "scene": s.won = true
			ok(main.mode == "scene", "120종이면 완성 장면")
			await wait(600)
			ok(main.ui.open == "win", "완성 창")
			await press("계속하기")
			ok(main.ui.open == "" and main.mode == "", "계속하기")
			for c in D.N: s.inv[c] = 2
			var was: int = s.m
			for i in [3, 4, 6]:
				main.view = -1
				await wait(90)
				await click(main.room.posters[i].button.global_position)
				await wait(150)
			ok(s.m == was + 250 + 900 + 8000, "족보 세 번 (%d)" % (s.m - was))
			await wait(200)
			ok(main.view == 0 and sums(), "정면으로 돌아와 돈이 쏟아짐")
			fx()
		"money":
			await press("시작하기")
			var r := RandomNumberGenerator.new()
			r.seed = 3
			var fine := true
			for i in 160:
				s.m = maxi(0, s.m + r.randi_range(-3000, 3400) * (5 if r.randf() < 0.9 else 50) )
				s.m -= s.m % 5
				await wait(9)
				if not sums(): fine = false
			ok(fine, "160번 늘고 줄어도 돈통의 합이 맞다, 조각 %d개" % main.money.bits.size())
			ok(main.money.bits.size() <= 330, "조각 수 한도")
			s.m = 50
			s.packs = []
			main.refresh()
			main.check()
			ok(main.ui.open == "loan", "빈털터리면 외상")
			await press("외상으로")
			ok(s.m == 10050 and s.owe == 13000, "외상 빌리기")
			s.m = 0
			main.refresh()
			main.check()
			ok(main.ui.open == "over", "또 떨어지면 파산")
			await press("처음부터")
			ok(main.game.s.m == 20000 and main.game.s.owe == 0, "새 게임")
			await press("시험 모드")
			await press("시험 모드 켜기")
			await press("시험 모드")
			await press("도구 모두")
			main.set_speed(8)
			main.auto_on(true)
			await wait(1500)
			ok(main.game.s.op > 5, "손 대신 하기로 %d팩 뜯음" % main.game.s.op)
			main.end_test()
			ok(main.game.s.m == 20000 and main.game.s.op == 0 and main.speed == 1, "하던 게임으로 돌아옴")
			main.saving = true
			main.game.s.m = 7777000
			main.game.s.packs = D.mk_box(main.game.s.q)
			main._store()
			main.game.reset()
			main._load()
			ok(main.game.s.m == 7777000 and main.game.s.packs.size() == 20, "저장하고 불러오기")
			DirAccess.remove_absolute(main.SAVE)
			main.saving = false
		"monkey": # 아무 데나 누르고 끌어도 멈추거나 셈이 틀리지 않는지
			await press("시작하기")
			main.cheat("money")
			main.cheat("box")
			main.cheat("tools")
			var fine := true
			for i in 700:
				var a := Vector2(randf() * 1280, 70 + randf() * 640)
				if main.ui.open != "": a = main.ui.panel.get_global_rect().get_center() + Vector2(randf_range(-300, 300), randf_range(-200, 300))
				if randf() < 0.3: await drag(a, a + Vector2(randf_range(-400, 400), randf_range(-60, 60)), 4)
				else: await click(a)
				if randf() < 0.25: key([KEY_SPACE, KEY_ESCAPE, KEY_LEFT, KEY_RIGHT].pick_random())
				await wait(randi_range(0, 9))
				if main.game.s.m < 0 or main.game.s.inv.min() < 0: fine = false
			ok(fine, "음수가 나오지 않음")
			await wait(150)
			ok(not main.busy, "멈춰 있지 않음 (뜯은 팩 %d)" % main.game.s.op)
	print("%s: 실패 %d" % [part, bad])
	quit(bad)
