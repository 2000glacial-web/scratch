extends SceneTree
## 마우스로 직접 해 보는 검사: godot --headless --fixed-fps 60 --path ending-card -s res://tests/hands.gd -- <flow|end|lose>
const S := preload("res://scripts/settings.gd")
const Game := preload("res://scripts/game.gd")
var main: Node3D
var bad := 0
var broken := 0


func _init() -> void: run.call_deferred()


func ok(yes: bool, what: String) -> void:
	if not yes: bad += 1
	print("통과 " if yes else "실패 ", what)


func wait(n: int) -> void:
	for i in n:
		await process_frame
		var g: Game = main.game
		if g.opened + g.sold + g.left() != g.total: broken += 1


func mouse(at: Vector2, press := -1) -> void:
	var e: InputEventMouse = InputEventMouseMotion.new() if press < 0 else InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	if press >= 0:
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = press == 1
	root.push_input(e, true)


func click(at: Vector2) -> void:
	mouse(at)
	mouse(at, 1)
	await wait(2)
	mouse(at, 0)
	await wait(2)


func drag(a: Vector2, b: Vector2, n := 10) -> void:
	mouse(a)
	mouse(a, 1)
	for i in n:
		mouse(a.lerp(b, (i + 1.0) / n))
		await wait(1)
	mouse(b, 0)
	await wait(2)


func seen(b: RigidBody3D) -> Vector2: return main.cam.unproject_position(b.global_position)


## 맨 위에 드러나 있어 누를 수 있는 팩
func free_pack() -> RigidBody3D:
	for b in main.pile.bodies:
		main.mouse = seen(b)
		if main.pack_at() == b: return b
	return null


func settle() -> void:
	var n := 0
	while main.stage.busy() or main.stage.flying:
		await wait(5)
		n += 1
		if n > 900: ok(false, "무대가 끝나지 않음"); return


func run() -> void:
	var what: String = OS.get_cmdline_user_args()[0]
	for f in ["save_main.json", "save_test.json", "options.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait(200)
	var g: Game = main.game
	var w := root.get_visible_rect().size
	match what:
		"flow":
			ok(g.total == 1000000 and main.pile.bodies.size() == 80, "공짜 100만 팩, 화면에는 %d개" % main.pile.bodies.size())
			# 헤집기
			var was := {}
			for b in main.pile.bodies: was[b] = b.global_position
			await drag(w * Vector2(0.38, 0.55), w * Vector2(0.62, 0.55), 30)
			await wait(60)
			var moved := 0
			for b in was: if b.global_position.distance_to(was[b]) > 0.08: moved += 1
			ok(moved >= 8 and moved < 60 and main.stage.held.is_empty(), "끌면 팩 %d개가 밀려나고 집히지는 않음" % moved)
			# 집기, 뒤집기, 팔기, 까기
			await click(seen(free_pack()))
			ok(main.stage.held.size() == 1, "한 번 누르면 집음")
			await wait(30)
			await click(w * Vector2(0.5, 0.45))
			await wait(40)
			ok(absf(main.stage.flip - PI) < 0.05, "눌러서 뒤집음")
			await drag(w * Vector2(0.5, 0.45), w * Vector2(0.15, 0.5))
			await settle()
			ok(g.sold == 1 and main.cash() == 280 and g.left() == 999999, "왼쪽으로 던지면 280원에 팔림")
			await click(seen(free_pack()))
			await wait(30)
			await drag(w * Vector2(0.5, 0.45), w * Vector2(0.72, 0.43), 4)
			ok(g.opened == 1 and main.stage.unseen() > 0, "오른쪽으로 휙 던지면 깜")
			await wait(60)
			ok(main.cash() >= 280 and main.cash() < g.money, "카드를 넘길 때마다 돈이 들어옴")
			var n := 0
			while main.stage.busy():
				await wait(1)
				n += 1
			ok(main.cash() == g.money, "다 넘기면 카드 5장 값이 모두 돈이 됨 (%d원)" % (g.money - 280))
			await click(seen(free_pack()))
			await wait(20)
			await click(main.cam.unproject_position(main.Room.OPEN))
			mouse(w / 2, 1)
			var fast := 0
			var last := 0
			while main.stage.busy() or main.stage.flying:
				await wait(1)
				fast += 1
				if main.stage.now: last = Game.grade(main.stage.now.p.cards[4])
			mouse(w / 2, 0)
			ok(g.opened == 2 and fast < n, "누르고 있으면 빨라짐 (%.1f초 -> %.1f초, 마지막 등급 %d)" % [n / 60.0 + 1.0, fast / 60.0, last])
			await click(seen(free_pack()))
			await wait(20)
			await drag(w * Vector2(0.5, 0.45), w * Vector2(0.5, 0.8))
			ok(main.stage.held.is_empty() and g.left() == 999997, "아래로 놓으면 더미로 돌아감")
			# 도구
			for i in 4:
				g.money = S.price(i)
				main.press_tool(i)
				await wait(120)
				ok(g.tools == i + 1 and main.room._fall.size() > 0, "%s 구입: 화면의 팩 %d개, 흘러내리는 팩 %d개" % [S.TOOLS[i], main.pile.bodies.size(), main.room._fall.size()])
				if i == 0:
					await click(seen(free_pack()))
					ok(main.stage.held.size() == 5, "한 번에 5팩 집기")
					await wait(30)
					await drag(w * Vector2(0.5, 0.45), w * Vector2(0.9, 0.45))
					ok(g.opened == 7, "5팩 모두 까기 자리로")
					await settle()
					ok(main.cash() == g.money, "5팩의 카드가 모두 돈이 됨")
				if i == 1:
					var odd := 0
					for b in main.pile.bodies:
						mouse(seen(b))
						await wait(1)
						for r in main.pile.ring: odd += int(r.get_meta("p").look == 0)
					ok(odd == 0, "돋보기는 겉모습이 다른 팩만 표시")
				if i == 2:
					for r in 2: for y in 12: for x in 24:
						mouse(w * Vector2(0.27 + x * 0.02, 0.4 + y * 0.035))
						await wait(1)
					var lit: int = main.pile.bodies.filter(func(b): return b.get_meta("lit")).size()
					var all: int = main.pile.bodies.filter(func(b): return b.get_meta("p").beep).size()
					var wrong: int = main.pile.bodies.filter(func(b): return b.get_meta("lit") and not b.get_meta("p").beep).size()
					ok(lit >= all - 2 and wrong == 0, "훑으면 울림 (%d개 중 %d개 찾음)" % [all, lit])
				if i == 3:
					var o := g.opened
					await wait(600)
					ok(absi(g.opened - o - 100) <= 3, "10초에 %d팩을 깜" % (g.opened - o))
					main.press_tool(3)
					await wait(120)
					o = g.opened
					await wait(60)
					ok(g.opened == o, "끄면 멈춤")
			g.money = 99999999
			main.press_tool(4)
			ok(g.tools == 4 and g.money == 99999999, "컨베이어는 잠겨서 안 사짐")
			# 저장
			main.set_mute(true)
			var before := [g.left(), g.opened, g.sold, g.money, g.tools]
			main.queue_free()
			await process_frame
			main = load("res://main.tscn").instantiate()
			root.add_child(main)
			g = main.game
			ok([g.left(), g.opened, g.sold, g.money, g.tools] == before and main.sound.mute, "껐다 켜도 이어짐 %s" % [before])
			await wait(200)
			ok(main.pile.bodies.size() == g.out.size(), "화면의 팩과 저장의 팩이 같음 (%d)" % g.out.size())
			main.switch_mode()
			ok(g.total == 1000 and g.left() == 1000, "시험용 1,000개로 바꾸기")
			main.switch_mode()
			ok([g.left(), g.opened, g.sold, g.money, g.tools] == before, "본 게임으로 돌아오면 그대로")
		"end": # 시험용 1,000개를 자동 개봉기로 끝까지
			main.switch_mode()
			g.tools = 4
			g.until_end = g.hidden # 가장 나중에 나오는 경우
			var n := 0
			while g.over == "" and n < 8000:
				await wait(10)
				n += 10
			ok(g.over == "found" and main.ui.open == "", "1,000개를 까서 엔딩 카드를 찾음 (깐 %d, 남은 %d, %.0f초)" % [g.opened, g.left(), g.time])
			var o := g.opened
			await wait(360)
			ok(main.ui.open == "end" and g.opened == o and not main.room.auto_on and main.pile.floating, "기계가 멈추고 엔딩 기록이 나옴")
			main.restart()
			await wait(120)
			ok(g.left() == 1000 and g.opened == 0 and g.tools == 0 and g.over == "" and main.ui.open == "", "처음부터 다시 하기")
			# 화면에 나온 엔딩 팩을 손으로 까기
			main.pile.clear()
			g.start(3)
			g.until_end = 1
			await wait(120)
			var b: RigidBody3D = main.pile.bodies.filter(func(x): return x.get_meta("p").end)[0]
			main.pick(b)
			await wait(20)
			main.throw("open")
			await wait(60 * 12)
			ok(g.over == "found" and main.ui.open == "end" and main.stage.final != null, "손으로 까도 카드 5장을 넘긴 뒤 엔딩")
		"lose":
			main.switch_mode()
			main.pile.clear()
			g.start(5)
			g.until_end = 2
			await wait(150)
			var b: RigidBody3D = main.pile.bodies.filter(func(x): return x.get_meta("p").end)[0]
			main.pick(b)
			await wait(20)
			main.throw("sell")
			await wait(120)
			ok(main.ui.news.visible and main.ui.open == "", "뉴스가 먼저 뜨고")
			await wait(200)
			ok(main.ui.open == "end" and g.over == "lost", "게임 오버")
			main.restart()
			# 아무렇게나 2분: 늘 합이 맞는지
			seed(9)
			g.start(1000)
			g.tools = 3
			main.pile.clear()
			for i in 700:
				var a := w * Vector2(randf_range(0.02, 0.98), randf_range(0.3, 0.85))
				match randi() % 5:
					0: await drag(a, w * Vector2(randf(), randf()), randi_range(2, 8))
					1, 2, 3: await click(a)
					4:
						mouse(a, 1)
						await wait(20)
						mouse(a, 0)
				if g.over: main.restart(); g.tools = 3
			ok(g.opened + g.sold > 20, "아무렇게나 눌러도 멈추지 않음 (깐 %d, 판 %d)" % [g.opened, g.sold])
	ok(broken == 0, "깐 팩 + 판 팩 + 남은 팩 = 전체, 모든 순간에 맞음")
	print("%s: 실패 %d개" % [what, bad])
	quit(bad)
