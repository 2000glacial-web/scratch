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
	s.packs = D.mk_box(s.q, 1)
	for i in 9: s.packs.append(D.mk_pack(0, 0, s.q))
	for i in 6: for id in ["loupe", "scale", "metal", "light"].slice(0, 1 + i % 4): s.packs[i].seen[id] = true
	for i in 4: for id in ["loupe", "scale", "metal", "light"].slice(0, 1 + i % 4): s.shelf[i].seen[id] = true
	for c in 16: s.inv[c] = [4, 2, 1, 0][c % 4]
	s.inv[3] = 1
	s.inv[11] = 1
	s.inv[14] = 0
	s.hot = 1
	s.owe = 13000
	s.note = {"000": [22, 9], "001": [15, 2], "010": [18, 5], "011": [19, 6], "101": [4, 1]}
	s.packs[0].cards[2] = randi_range(0, 3) * 4 + g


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
				main.mouse = main.cam.unproject_position(main._shelf_at(6).origin)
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
			"toys": # 대박 모형 네 개를 한 줄로
				for i in 4:
					var f: Node3D = main.Figure.new(i)
					main.cam.add_child(f)
					f.position = Vector3(-0.33 + (i % 2) * 0.66, 0.16 - (i / 2) * 0.33, -0.62)
					f.rotation.y = 0.35
					f.scale = Vector3.ONE * 0.95
				main.mode = "look"
				main.held = main.packs.values()[0]
				main.mode = "reveal"
				await wait(25)
				main.mode = ""
				main.held = null
			"bus":
				main.ride_bus()
				await wait(13)
			"pour":
				await wait(40)
				main.game.s.m += 18000
				await wait(22)
			_: # slide1, last0~last3
				main.next_pack()
				await wait(25)
				main.open_pack()
				await wait(45)
				if w.begins_with("slide"):
					main._slide(0.085)
					await wait(2)
				else:
					main.show_last(1.0)
					await wait(52)
		await shot(w)
	quit()
