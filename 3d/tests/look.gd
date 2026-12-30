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


func wait(n: int) -> void:
	# 찍지 않을 프레임은 그리지 않아서 빠르다. --fixed-fps 60 이 필요하고, GPU 입자를 쓰게 되면 빼야 한다
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - 5
		await process_frame
	RenderingServer.render_loop_enabled = true


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)


func rich() -> void:
	var s: Dictionary = main.game.s
	s.cash = 23457.0
	s.tier = 3
	s.lv.tier = 3
	s.lv.kind = 2
	s.lv.merge({pins = 4, s_swap = 2, s_wild = 2, s_hold = 1, s_combo = 1, s_devil = 1}, true)
	s.gauge = {push = 9.0, plinko = 40.0, wheel = 12.0, slot = 33.0}
	s.bag = ["ramen", "coffee"]
	s.fx = {coffee = {t = 84.0, n = 1}}
	s.full = 62.0
	s.clock = 1530.0 if s.clock < 1530.0 else s.clock
	s.mlv = {push = 4, plinko = 3, wheel = 2, slot = 5}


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
				main.game.buy("cash")
				await wait(20)
			"play":
				rich()
				main.game.buy("cash")
				main.game.buy("cash")
				main.game.buy("cash")
				main.held = true
				main.mouse = main.cam.unproject_position(Vector3(-0.05, 0.76, 0.27))
				await wait(12)
				for i in 5:
					main._scratch(Vector3(-0.38, 0.755, 0.2 + i * 0.03), Vector3(-0.1, 0.755, 0.19 + i * 0.03))
				for t in 4:
					main.game.s.pile.append(main.game.s.q[0].duplicate(true))
				main._draw_cards()
				for m in D.PLAY:
					main.game.feed(m)
				main.game.pay("slot", 1537)
				main.game.pay("push", 63)
				await wait(30)
			"auto":
				rich()
				var s: Dictionary = main.game.s
				s.lv.rat = 2
				s.lv.crane = 1
				s.lv.feed = 2
				s.lv.brush = 1
				main._make_tool()
				s.pot.mach = 9999.0
				s.deco = range(8).map(func(i): return {i = i, v = 9.0})
				main.deco.refresh()
				main.game.buy("stock")
				main.game.buy("mach")
				for t in 6:
					s.pile.append(s.q[0].duplicate(true))
				main._draw_cards()
				main.game.pay("wheel", 2300)
				main.game.pay("plinko", 340)
				main.game.crane.x = 0.25
				await wait(40)
			"big": # 슬롯이 크게 터진 순간
				rich()
				main.game.buy("cash")
				main.game.s.lv.pins = 0
				main.game.feed("plinko")
				var st: Array = main.game.strips()
				main.game.reel = main.Game.slot_line(st, D.SEVEN)
				main.game.won_lines = main.Game.slot_eval(st, main.game.reel).hit
				main.game.pay("slot", 15000)
				await wait(45)
			"idle", "idle1", "idle2":
				rich()
				main.game.s.lv.pins = int("0" + w.trim_prefix("idle")) if w != "idle" else 0
				main.game.buy("cash")
				await wait(20)
			"goblin", "duel", "duel2":
				rich()
				main.game.s.deco = range(8).map(func(i): return {i = i, v = 9.0})
				main.deco.refresh()
				main.game.s.cash = 2.6e6 if w != "duel" else 5e4
				await wait(60)
				if w == "duel2":
					main.game.duel_start()
					main.game.s.duel.merge({me = 1, it = 1, n = 7, hit = true}, true)
				if w != "goblin": main.ui.show_panel("duel")
				await wait(20)
			"tile", "mat", "hole0", "hole", "holedone", "me", "end_pay", "end_tunnel", "end_boss", "end_bet", "item_spoon", "item_hoe", "item_pick", "ledger":
				rich()
				var g: RefCounted = main.game
				g.s.tun = {found = true, seen = w != "tile", open = w.begins_with("hole"), d = {hole0 = 4.0, hole = 45.0, holedone = 100.0}.get(w, 0.0), room = 5.0, full = false}
				g.s.tools = {spoon = 1.0, hoe = 0.0, pick = 9.0 if w == "hole" else 0.0}
				if w == "me":
					g.s.paid = [1, 1, 1, 1, 1, 1]
					g.guest = {mood = "me", t = 1.0}
				main.view = 1 if w == "me" else -1
				main.yaw = main.view * -90.0
				if w == "hole": main.tunnel.digging = 9.0
				await wait(150 if w != "me" else 100)
				if w.begins_with("end_"):
					g.s.end = w.trim_prefix("end_")
					g.s.ends = [g.s.end]
					g.s.won = true
					main._win()
					await wait(OS.get_environment("AT").to_int() if OS.get_environment("AT") else 600)
				elif w.begins_with("item_"):
					g.s.item = {tool = w.trim_prefix("item_"), v = 120.0}
					main.ui.show_panel("item")
				elif w == "ledger":
					g.s.paid = [1, 0, 1]
					g.s.round = 3
					g.s.clock = D.DAY * 13.4
					g.s.due = D.DAY * 16
					main.ui.show_panel("debt")
				await wait(20)
			"left", "right", "right0", "sell", "shopbuy":
				if w != "right0": rich()
				if w == "left":
					main.game.s.deco = range(8).map(func(i): return {i = i, v = 9.0})
					main.deco.refresh()
				main.game.s.on.erase("x")
				if w == "sell":
					main.game.s.lv.band = 1
					main.game.s.lv.kind = 2
					for i in 6:
						main.game.s.pile.append({k = "cash", p = 150, gold = false, open = [true, true, true, true, true, true], games = main.game._make_games("cash", 150, true)})
					main.game.buy("cash")
					main._draw_cards()
					main.game.sell_top()
					for k in 5:
						await wait([14, 24, 40, 25, 45][k])
						await shot("sell_%d" % k)
				else:
					main.view = -1 if w == "left" else 1
					main.yaw = main.view * -90.0
					await wait(20)
				if w == "shopbuy": # 돈이 들어가고 물건이 나오는 움직임
					main._shop_buy("rat")
					for k in 3:
						await wait([16, 26, 24][k])
						await shot("shopbuy_%d" % k)
			_:
				rich()
				if w.begins_with("fx"): # 명령어를 끈 모습. 예: fx-L5, fx-all
					main.game.buy("cash")
					for i in 4:
						main.game.open_game(i)
					for c in main.UI.CMD:
						if c[2] and (w == "fx-all" or w == "fx-" + c[0]):
							main.set_fx(c[0], false)
					await wait(8)
				elif w.begins_with("win"): # 당첨 효과. 예: win-slot-4
					var m: String = w.get_slice("-", 1)
					var k := int(w.get_slice("-", 2))
					main.game.buy("cash")
					main.game.lit = {k = [4, 2, 1, 1, 0][k], t = 0.6}
					if m == "slot":
						main.game.reel = main.Game.slot_line(main.game.strips(), D.SEVEN)
						main.game.won_lines = main.Game.slot_eval(main.game.strips(), main.game.reel).hit
					await wait(10)
					main.game.pay(m, main.game.price() * main.Party.STEP[m][k - 1])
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
				elif w.begins_with("mood"):
					main.view = 1
					main.yaw = 90.0
					main.game.guest = {mood = w.substr(4), t = 99.0}
					await wait(45)
				elif w in ["guest", "guest0", "debt1"]:
					main.game.s.clock = 3000.0
					main.game.s.cash = 5000.0
					if w != "guest0":
						main.look(1)
					await wait(75 if w != "guest" else 50)
					if w == "debt1":
						main.ui.show_panel("debt")
				elif w == "drunk":
					main.game.s.fx = {soju = {t = 90.0, n = 2}}
					main.tipsy = 1.0
					await wait(10)
				elif w == "sleepy":
					main.game.s.fx = {ramen = {t = 90.0, n = 2}}
					main.sleepy = 1.0
					await wait(10)
				elif w == "tag":
					main.game.s.strikes = 1
					main.game.s.paid = [0]
					main.game.s.late = 4000.0
					main.game.s.round = 1
					main.game.s.due = 0.0
					main.game.guest = {mood = "wait", t = 0.05}
					await wait(20)
				elif w == "faint":
					main.game.faint("너무 많이 먹어서")
					await wait(60)
				elif w == "rat":
					main.game.s.deco = range(8).map(func(i): return {i = i, v = 9.0})
					main.game.s.lv.rat = 1
					main.game.s.lv.crane = 1
					main.deco.refresh()
					main.game.s.pile = [{k = "cash", p = 10, open = [], games = []}, {k = "cash", p = 10, open = [], games = []}]
					await wait(160)
				elif ":" in w:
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
