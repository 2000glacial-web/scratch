extends SceneTree
## 장면 사진: godot --path slot --fixed-fps 30 -s res://tests/look.gd -- <폴더> <장면...>
var main: Node3D
var out := ""
func _init() -> void: run.call_deferred()
func wait(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n: await process_frame
func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n, " 조각 ", main.money.bodies.size())
## 원하는 결과가 나오는 자리를 찾는다
func find(f: Callable) -> Array[int]:
	for i in 300000:
		var s: Array[int] = [randi() % 24, randi() % 24, randi() % 24]
		if f.call(main.Game.judge(s), s): return s
	return [0, 0, 0]
func force(f: Callable) -> void:
	var at := find(f)
	# 난수를 거꾸로 맞추는 대신 씨앗을 찾는다
	for s in 2000000:
		seed(s)
		if randi() % 24 == at[0] and randi() % 24 == at[1] and randi() % 24 == at[2]:
			seed(s)
			return
func run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	out = a[0]
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	main.set_meta("test", true)
	for w: String in a.slice(1):
		main.restart()
		main.ui.shown = 0
		await wait(30)
		var g = main.game
		var put := func(v: int, b: int):
			g.ground = v
			g.bet = b
			g.purse = 24000
			main.money.lay(v, b)
			main.idle_board()
			main.ui.shown = v
		match w:
			"start": pass
			"win":
				put.call(1400, 100)
				await wait(60)
				force(func(j, _s): return j.pay == 15 and not j.drain)
				main.spin()
				await wait(95)
			"jack":
				put.call(40000, 1000)
				await wait(60)
				force(func(j, _s): return j.pay >= 300 and not j.drain)
				main.spin()
				await wait(165)
			"wait", "suck", "gone":
				put.call(42000, 1000)
				await wait(60)
				force(func(j, _s): return j.drain and j.pay == 0)
				main.spin()
				await wait({wait = 66, suck = 165, gone = 232}[w])
			"sweep":
				put.call(9000, 500)
				await wait(60)
				main.mouse = main.cam.unproject_position(Vector3(-0.5, 0, -1.4))
				await wait(3)
				main.held = true
				for i in 22:
					main.mouse = main.cam.unproject_position(Vector3(-0.5, 0, -1.4 + i * 0.09))
					await wait(1)
			"menu": main.ui.show_menu(); await wait(3)
			"end": g.over = "win"; g.spins = 312; g.record = 312; g.best = 84000; g.lost = 51200; main.ui.show_end(g); await wait(3)
		await shot(w)
	quit()
