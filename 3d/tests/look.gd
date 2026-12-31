extends SceneTree
## 정해 둔 장면을 찍는다: godot --path 3d -s res://tests/look.gd -- <저장할 폴더> <장면...>

const D := preload("res://scripts/data.gd")
var out := ""
var want: Array = []
var main: Node3D


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	want = Array(a).slice(1)
	run.call_deferred()


## 기다리는 동안은 그리지 않고, 사진 찍기 직전 몇 프레임만 그린다 (--fixed-fps가 있어야 한다)
func wait(n: int) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - 6
		await process_frame
	RenderingServer.render_loop_enabled = true


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)


func _put(m: String) -> void:
	main.game.make(0)
	main.game.feed(m, 0)


func rich(locks := 1) -> void:
	var s: Dictionary = main.game.s
	s.cash = 1840.0 if locks == 0 else 2350.0
	s.locks = locks
	s.made = 60
	s.lv.merge({brush = 1, size = 1, rat = 1}, true)
	s.sz = 1
	s.boost.slot = 9
	s.gauge = {push = 9.0, plinko = 40.0, wheel = 12.0, slot = 33.0}
	main.room.set_locks(locks, true)
	main.machines.set_open(true)
	main._make_tool()


func run() -> void:
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	await wait(12)
	if "models" in want: # 장신구와 쥐를 한 줄로 크게
		want.erase("models")
		await models()
	for w in want:
		main.game.reset()
		main._begin()
		main.ui.close()
		match w:
			"start":
				main.game.buy()
				await wait(20)
			"play", "play0": # 0은 자물쇠를 풀기 전
				rich(1 if w == "play" else 0)
				main.game.buy(3)
				main.held = true
				main.mouse = main.cam.unproject_position(Vector3(-0.05, 0.76, 0.27))
				await wait(12)
				for i in 2:
					main._scratch(Vector3(-0.38, 0.755, 0.2 + i * 0.06), Vector3(-0.1, 0.755, 0.19 + i * 0.06))
				_put("slot")
				if w == "play": _put("push")
				main.game.pay("slot", 5370, 100)
				await wait(40)
			"unlock": # 자물쇠를 풀고 셔터가 올라가는 차례
				rich(0)
				main.game.s.cash = 3100.0
				main.view = 1
				main.yaw = -90.0
				await wait(20)
				await shot("unlock_0")
				main.game.unlock()
				await wait(24)
				await shot("unlock_1")
				main.look(0)
				for k in 3:
					await wait([45, 30, 60][k])
					await shot("unlock_%d" % (k + 2))
			"river": # 쌓인 돈이 문으로 빨려 들어가는 차례
				rich(2)
				main.game.s.cash = 10100000.0
				main.game.even_heap()
				main.money.show_cash(main.game.s.heap, false, 0.0, true)
				await wait(20)
				main.game.unlock()
				for k in 6:
					await wait([40, 40, 50, 50, 40, 90][k])
					await shot("river_%d" % k)
			"broom": # 바닥을 쓰는 모습: 작은 빗자루 오른쪽과 왼쪽, 큰 빗자루
				rich(1)
				main.game.pay("slot", 600, 100)
				await wait(200)
				for k in 3:
					main.game.s.lv.broom = 1 if k == 2 else 0
					var x: float = [1.5, -1.0, 0.6][k]
					main.drag = {k = "sweep"}
					main.last = Vector3(x + 0.6, 0.03, -2.0)
					for i in 30:
						main.mouse = main.cam.unproject_position(Vector3(x + 0.6 - i * 0.02, 0.03, -2.0))
						await wait(1)
					await shot("broom_%d" % k)
					main.drag = {}
					main.money.broom.visible = false
			"carry": # 지폐를 들고 기계로 가져가는 모습
				rich(1)
				main.game.s.cash = 60000.0
				main.game.s.heap = [90, 121, 27, 2, 0]
				main.game.s.cash = float(main.game.total(main.game.s.heap))
				main.money.show_cash(main.game.s.heap, false, 0.0, true)
				main.purse = true
				main.purse_k = 2
				main.mouse = main.cam.unproject_position(Vector3(1.2, 1.2, -2.6))
				await wait(20)
			"sell": # 저절로 팔리는 차례
				rich()
				main.game.buy()
				await wait(10)
				for i in 6: main.ticket.reveal(i)
				for k in 4:
					await wait([20, 34, 24, 40][k])
					await shot("sell_%d" % k)
			"right", "shopbuy":
				if w == "shopbuy":
					main.game.s.cash = 5000.0
				else:
					rich(0)
					main.game.s.lv.rat = 0
				main.view = 1
				main.yaw = -90.0
				await wait(20)
				if w == "shopbuy": # 돈이 들어가고 물건이 나오는 움직임
					main._shop_buy("size")
					for k in 3:
						await wait([16, 26, 24][k])
						await shot("shopbuy_%d" % k)
			"mech": # 긁는 기계와 쥐, 관
				rich()
				main.game.s.locks = 3
				main.machines.set_open(true)
				main.game.s.lv.merge({scratch = 2, rat = 2, feed = 2, crane = 3}, true)
				main.game.s.share.slot = 25
				main.game.s.pot.slot = 5000.0
				main.game.buy(6)
				await wait(200)
				await shot("mech_0")
				await wait(150)
				await shot("mech_1")
			"over":
				rich(0)
				main.game.s.cash = 0.0
				main.game.s.debt = 390
				main.game.s.loan_n = 3
				main.game.lack = 2.0
				main.ui.show_panel("loan")
				await wait(5)
				await shot("spill_0")
				main.game.borrow()
				await wait(130)
				await shot("spill_1")
				await wait(260)
			"gauge": # 꽝 게이지: 보통, 거의 다 참, 터짐
				rich(3)
				main.game.s.gauge.slot = 23.0
				await wait(40)
				await shot("gauge_0")
				main.game.s.gauge.slot = 54.0
				main.game.s.gauge.wheel = 38.0
				await wait(30)
				await shot("gauge_1")
				main.game.s.gauge.slot = 60.0
				await wait(3)
				main.game._play("slot", 100, false)
				await wait(35)
				await shot("gauge_2")
			"link0": # 동전 밀기가 열리기 전: 길이 끊겨 있다
				await wait(60)
				await shot("link0")
			"link": # 슬롯 당첨이 동전 밀기로 이어지는 길
				rich()
				main.game.s.lv.feed = 2
				await wait(5)
				await shot("link_idle")
				for q in [3, 0]:
					main.game.rig = q
					main.game.slot_rest = 0.0
					main.game._play("slot", 100, false)
					while main.game.link.is_empty(): await wait(1)
					await wait(75)
					await shot("link_%d_a" % q)
					await wait(60)
					await shot("link_%d_b" % q)
					await wait(90)
					await shot("link_%d_c" % q)
				await wait(60)
				await shot("link_board")
				main.testing = true
				main.ui.show_panel("test")
				await wait(5)
				await shot("link_test")
				main.testing = false
				main.ui.show_panel("machine", "slot")
				await wait(5)
				await shot("link_pay")
			"tickets": # 복권 세 종류
				rich()
				main.game.s.locks = 3
				main.game.s.cash = 1e9
				main.game.s.lv.size = 4
				seed(5)
				for i in 5:
					main.game.s.cur = {}
					main.game.s.q = []
					main.game.buy([1, 5, 30, 500, 1][i], i)
					main.game.s.cur.merge({up = ["", "slot", "push", "wheel", "plinko"][i], upo = false}, true)
					main.ticket.refresh()
					await wait(20)
					await shot("ticket_%d_a" % i)
					for q in main.game.s.cur.open.size():
						if q % 5 < 3 and not (i == 3 and main.game.s.cur.games[q].bad): main.ticket.reveal(q)
					if i > 0: main.ticket.reveal(12)
					await wait(20)
					await shot("ticket_%d_b" % i)
				main.game.s.sz = 3
				main.game.s.many = 7
				main.ui.show_panel("tickets")
				await wait(6)
				await shot("pick")
				main.ui.close()
				await wait(1)
			"testing":
				rich(0)
				main.testing = true
				main.set_speed(4)
				main.game.buy()
				await wait(20)
				await shot("testing_a")
				main.ui.show_panel("test")
				await wait(8)
				await shot("testing_b")
				main.testing = false
				main.set_speed(1)
			"full": # 모두 자동으로 돌아가는 후반
				main.testing = true
				main.test_jump(5)
				main.machines.set_open(true)
				for m in main.game.s.share: main.game.s.pot[m] = 100000.0
				await wait(560)
				await shot("full_a")
				main.ui.show_panel("ratio")
				await wait(6)
				await shot("full_ratio")
				main.ui.close()
				await wait(200)
				main.testing = false
			"loan":
				main.game.s.cash = 0.0
				main.game.s.made = 3
				await wait(100)
			"ending":
				rich(4)
				main.game.s.cash = 1.2e9
				main.view = 1
				main.yaw = -90.0
				await wait(10)
				main.game.unlock()
				for k in 9:
					await wait([20, 120, 90, 60, 50, 60, 100, 130, 150][k])
					await shot("ending_%d" % k)
			"box": # 돈통: 적을 때, 섞인 때, 가득 찼을 때, 막 넘쳤을 때, 분류한 때
				rich(1)
				await wait(200)
				main.money.clear()
				main.look(0)
				var n_ := 0
				for q in [[12, 0, 0, 0, 0], [60, 25, 6, 0, 0], [318, 0, 0, 0, 0], [345, 0, 0, 0, 0], [80, 60, 14, 7, 4], [35, 32, 28, 22, 9]]:
					main.game.s.heap = q
					main.game.s.lv.sorter = 1 if n_ == 5 else 0
					main.game.s.cash = float(main.game.total(q))
					main.money.show_cash(q, n_ == 5, 0.0, true)
					await wait(20)
					await shot("box_%d" % n_)
					n_ += 1
			"heap": # 돈더미가 자라는 모습
				rich(4)
				main.game.s.lv.merge({feed = 4, crane = 3, rat = 0}, true)
				for q in [["0", 100.0], ["1", 2900.0], ["2", 95000.0], ["3", 9000000.0], ["4", 190000000.0], ["5", 390000000.0], ["6", 390000000.0]]:
					main.game.s.heap = [0, 0, 0, 0, 0]
					var part_ := [0.02, 0.06, 0.2, 0.4, 1.0]
					for k in 5:
						main.game.s.cash = snappedf(q[1] * part_[k], 10.0)
						if k < 4 and q[1] * part_[k] / D.MONEY[k] > 1: # 섞인 더미처럼 작은 돈도 남긴다
							main.game.s.heap[k] += int((main.game.s.cash - main.game.total(main.game.s.heap)) / D.MONEY[k])
					main.game.s.cash = q[1]
					main.game.s.lv.sorter = 1 if q[0] == "6" else 0
					main.game.even_heap()
					main.money.show_cash(main.game.s.heap, q[0] == "6", 0.0, true)
					await wait(30)
					await shot("heap_" + q[0])
					main.look(-1)
					await wait(170)
					await shot("vault_" + q[0])
					print("shot 삼각형 ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " 그리기 ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
					if q[0] == "4":
						main.money.heap.slide(1.0)
						await wait(40)
						await shot("vault_slide")
					main.look(0)
					await wait(120)
			"hole": # 돈통이 넘쳐 창고로 흘러가는 모습과 고개를 돌리는 중간
				rich(1)
				main.money.clear()
				main.game.s.heap = [2000, 0, 0, 0, 0]
				main.game.s.cash = 20000.0
				main.game.even_heap()
				main.money.show_cash(main.game.s.heap, false, 0.0, true)
				await wait(60)
				main.game.s.heap[0] += 60
				main.game.s.cash += 600
				await wait(30)
				await shot("hole_0")
				main.look(-1)
				await wait(8)
				await shot("hole_1")
				await wait(8)
				await shot("hole_2")
			"chute": # 판매기 앞으로 돈이 나오는 모습
				rich(1)
				main.game.s.lv.merge({crane = 1, rat = 1}, true)
				main.game.cranes[0].x = 0.5
				for k in 3:
					main.game.s.floor += 1500
					var c: Array = main.machines.chute()
					main.money.spill(c[0], 1500, 6.0, c[1], 0.12)
					await wait([14, 60, 150][k])
					await shot("chute_%d" % k)
			"floor0": # 손으로 줍기
				rich(1)
				main.game.pay("slot", 230, 50)
				main.game.pay("push", 60, 50)
				await wait(100)
				await shot("floor_a")
				await wait(12)
			_:
				rich(3 if ":" in w else 1)
				if w.begins_with("fx"): # 명령어를 끈 모습. 예: fx-L5, fx-all
					main.game.buy()
					for i in 4:
						main.game.open_game(i)
					for c in main.UI.CMD:
						if c[2] and (w == "fx-all" or w == "fx-" + c[0]):
							main.set_fx(c[0], false)
					await wait(8)
				elif w.begins_with("win"): # 당첨 효과. 예: win-slot-4
					var m: String = w.get_slice("-", 1)
					var k := int(w.get_slice("-", 2))
					main.game.buy()
					main.game.lit = {k = [4, 2, 1, 1, 0][k], t = 0.6}
					if m == "slot":
						main.game.reel = main.Game.slot_line(main.game.strips(), D.SEVEN)
						main.game.won_lines = main.Game.slot_eval(main.game.strips(), main.game.reel).hit
					await wait(10)
					main.game.pay(m, main.game.price() * main.Party.STEP[m][k - 1], main.game.price())
					await wait(20)
					await shot(w + "a")
					await wait(45)
				elif w.begins_with("item"): # 뽑은 장신구 창. 예: item4
					main.game.s.item = {i = int(w.substr(4)), v = 1200.0}
					main.ui.show_panel("item")
					await wait(20)
				elif w.begins_with("food"):
					main.game.s.item = {f = w.substr(4)}
					main.ui.show_panel("item")
					await wait(20)
				elif w == "drunk":
					main.game.s.fx = {soju = {t = 90.0, n = 2}}
					main.tipsy = 1.0
					await wait(10)
				elif w == "sleepy":
					main.game.s.fx = {ramen = {t = 90.0, n = 2}}
					main.sleepy = 1.0
					await wait(10)
				elif w == "faint":
					main.game.faint("너무 많이 먹어서")
					await wait(60)
				elif w == "rat":
					main.game.s.deco = range(8).map(func(i): return {i = i, v = 9.0})
					main.game.s.lv.rat = 1
					main.game.buy()
					main.game.s.lv.crane = 1
					main.deco.refresh()
					main.game.s.pile = [{k = "cash", p = 10, open = [], games = []}, {k = "cash", p = 10, open = [], games = []}]
					await wait(160)
				elif ":" in w:
					main.game.s.lv.merge({feed = 3}, true)
					main.game.s.cash = 5e6
					main.game.s.send.merge({slot = 3, push = 2, wheel = 1}, true)
					main.ui.show_panel(w.get_slice(":", 0), w.get_slice(":", 1))
				await wait(12)
		main.ui.toast_t = 0.0
		await wait(2)
		await shot(w.replace(":", "_"))
	quit()


func models() -> void:
	main.visible = false
	main.ui.visible = false
	var n := Node3D.new()
	root.add_child(n)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-40, -35, 0)
	l.light_energy = 1.3
	n.add_child(l)
	var c := Camera3D.new()
	c.fov = 30
	c.position = Vector3(0, 50.36, 1.5)
	c.rotation_degrees.x = -10
	n.add_child(c)
	c.current = true
	for i in 10:
		var m := Node3D.new()
		m.position = Vector3((i % 5 - 2) * 0.24, 50.16 if i < 5 else 49.94, 0)
		n.add_child(m)
		if i < 8:
			main.Deco.make(m, i)
			m.rotation_degrees.y = -15
		else:
			m.add_child(main.Deco.dress(load("res://art/models/rat.glb").instantiate()))
			m.rotation_degrees.y = 130 if i == 8 else 215
	main.set_fx("G2", false)
	await wait(6)
	await shot("models")
	n.queue_free()
	main.visible = true
	main.ui.visible = true
	main.cam.current = true
	main.set_fx("G2", true)
