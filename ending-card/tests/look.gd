extends SceneTree
## 정해 둔 장면을 찍는다: godot --path ending-card --fixed-fps 30 -s res://tests/look.gd -- <저장할 폴더> <장면...>
const Game := preload("res://scripts/game.gd")
var main: Node3D
var out := ""


func _init() -> void: run.call_deferred()


## 기다리는 동안은 그리지 않아 빠르다 (--fixed-fps 와 같이 쓴다)
func wait(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n: await process_frame


func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("shot ", n)


func at(x: float, y: float) -> Vector2: return Vector2(x, y) * root.get_visible_rect().size


func ev(kind: String, p: Vector2) -> void:
	main.mouse = p
	match kind:
		"down": main._press()
		"up": main._release()
		"move": main._move()


func fake(look: int, last: int, end := false) -> Dictionary:
	var c: Array[int] = [0, 14, 7, 3, last]
	return {look = look, cards = c, beep = true, end = end, lit = false}


func run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	out = a[0]
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	for w: String in a.slice(1):
		main.restart()
		main.room.burst = 0
		await wait(150)
		match w:
			"small": # 더미 위의 팩을 다섯 가지 겉모습으로 바꿔 작은 크기에서 구별되는지 본다
				var b: Array = main.pile.bodies.duplicate()
				b.sort_custom(func(x, y): return x.global_position.y > y.global_position.y)
				for i in 15: b[i].get_meta("p").look = i % 5
			"flat": # 겉모습 다섯 가지를 더미 크기로 나란히
				main.pile.clear()
				main.game.hidden = 0
				main.game.out.clear()
				for i in 10:
					var b: RigidBody3D = main.pile.drop(fake(i % 5, 13), Vector3(-0.9 + (i % 5) * 0.44, 0.02, -0.35 + i / 5 * 0.6), Vector3.ZERO)
					b.freeze = true
					b.basis = main.Pile.lying(0.0 if i < 5 else 0.3, true)
				await wait(3)
			"rake0": pass
			"rake":
				for s in 4:
					ev("down", at(0.3, 0.4 + s * 0.07))
					for i in 24:
						ev("move", at(0.3 + i * 0.016, 0.4 + s * 0.07))
						await wait(1)
					ev("up", main.mouse)
			"hold", "hold5", "back":
				if w == "hold5": main.game.tools = 1
				ev("down", at(0.5, 0.5))
				ev("up", at(0.5, 0.5))
				await wait(20)
				if w == "back":
					ev("down", at(0.5, 0.45))
					ev("up", at(0.5, 0.45))
					await wait(20)
			"looks": # 겉모습 다섯 가지를 나란히
				main.stage.hold(range(5).map(func(i): return {p = fake(i, 13), x = Transform3D(), fold = i * 0.17}))
				await wait(25)
			"card", "curl", "shiny", "jack", "fifth":
				var p := fake(3, {shiny = 22, jack = 26, fifth = 13}.get(w, 21))
				main.game.out.append(p)
				main.stage.hold([{p = p, x = Transform3D(Basis(), Vector3(0, 0, -1)), fold = 0.3}])
				main.throw("open")
				await wait({card = 62, curl = 130, fifth = 158}.get(w, 168))
			"tools", "auto":
				main.game.tools = 3 if w == "tools" else 4
				main.game.money = 123456
				await wait(60)
				
				if w == "auto": main.room.burst = 500
				for i in 40:
					main.mouse = at(0.35 + i * 0.006, 0.52)
					await wait(1)
			"win":
				var p := fake(0, 30, true)
				main.game.out.append(p)
				main.stage.hold([{p = p, x = Transform3D(Basis(), Vector3(0, 0, -1)), fold = 0.3}])
				main.throw("open")
				await wait(340)
			"lost", "news":
				var p := fake(0, 30, true)
				main.game.out.append(p)
				main.stage.hold([{p = p, x = Transform3D(Basis(), Vector3(0, 0, -1)), fold = 0.3}])
				main.throw("sell")
				await wait(75 if w == "news" else 160)
			"menu": main.ui.show_menu(); await wait(4)
			"low":
				main.game.hidden = 90000
				main.game.sold = main.game.total - main.game.hidden - main.game.out.size()
				await wait(5)
		await shot(w)
	quit()
