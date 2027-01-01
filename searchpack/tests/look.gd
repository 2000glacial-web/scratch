extends SceneTree
## 정해 둔 장면을 찍는다: godot --path searchpack --fixed-fps 30 -s res://tests/look.gd -- <저장할 폴더> <장면...>
const D := preload("res://scripts/data.gd")
var main: Node3D
var out := ""


func _init() -> void: run.call_deferred()


func wait(n: int) -> void:
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - 4
		await process_frame
	RenderingServer.render_loop_enabled = true


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)


func rich(g := 2) -> void:
	var s: Dictionary = main.game.s
	s.m = 46350
	for t in D.TOOLS: s.tools[t.id] = true
	s.packs = D.mk_box(s.q)
	for i in 9: s.packs.append(D.mk_loose(i % 3, s.q))
	for i in 6: for id in ["loupe", "scale", "metal", "light"].slice(0, 1 + i % 4): s.packs[i].seen[id] = 1
	s.packs[3].mark = 1
	for i in 3: for id in ["loupe", "scale", "metal", "light"].slice(0, 2 + i): s.wall[i * 6].p.seen[id] = 1
	s.peek = 3
	for c in D.N: s.inv[c] = [randi_range(0, 4), randi_range(0, 2), randi_range(0, 1), randi_range(0, 1)][D.gr(c)]
	for c in [0, 60, 91, 110]:
		s.inv[c] = 1
		s.pin.append(c)
	s.hot = 3
	s.owe = 13000
	s.mult = [2.4, 1.4, 1.0]
	s.note = {"000": [22, 9], "001": [15, 2], "010": [18, 5], "011": [19, 6], "101": [4, 1]}
	s.packs.push_front(D.mk_pack(2 if g == 2 else 0, g, s.q))


func run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	out = a[0]
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	await wait(6)
	for w: String in a.slice(1):
		main.game.reset()
		main.game.s.intro = true
		main.ui.close()
		main.mouse = Vector2(-50, -50)
		if w not in ["start", "intro"]: rich(int(w[-1]) if w[-1].is_valid_int() else 2)
		main.begin()
		match w:
			"start": await wait(40)
			"intro":
				main.ui.show_panel("intro")
				await wait(20)
			"play": await wait(60)
			"left":
				main.view = -1
				await wait(50)
			"right":
				main.game.s.tools.erase("light")
				main.game.s.tools.erase("metal")
				main.begin()
				main.view = 1
				await wait(50)
			"lens", "torch", "metal":
				main.grip = {lens = "loupe", torch = "light", metal = "metal"}[w]
				main.mouse = main.cam.unproject_position(main._shelf_at(7).origin)
				await wait(30)
			"pick":
				main.pick_up(main.packs[main.game.s.packs[2].id])
				await wait(40)
			"tear":
				main.next_pack()
				await wait(30)
				main.tear_dir = 1.0
				main._tear_to(0.03)
				await wait(3)
			"fever":
				main.game.s.fever = [2, 0, 0]
				main.refresh()
				await wait(40)
			"cardwin":
				main.view = -1
				await wait(40)
				main.ui.show_panel("card", 110)
				await wait(10)
			"bus":
				main.ride_bus()
				await wait(13)
			"pour":
				await wait(40)
				main.game.s.m += 18000
				await wait(22)
			_: # drag2 끄는 중, best0~best2 가장 좋은 카드가 드러난 순간, end0~end2 다 넘긴 뒤
				main.next_pack()
				await wait(25)
				main.open_pack()
				await wait(36)
				var stop: int = 2 if w.begins_with("drag") else main.res.at if w.begins_with("best") else main.cards.size() - 1
				while main.turn < stop:
					if not main.busy: main.flip(Vector2(1, 0.3))
					await wait(2)
				if w.begins_with("drag"):
					await wait(8)
					main._slide(Vector2(0.085, 0.04) if w != "dragup" else Vector2(0.01, 0.12))
					await wait(4)
				else: await wait(30 if w.begins_with("best") else 50)
		await shot(w)
	quit()
