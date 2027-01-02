extends SceneTree
## 마우스와 자판으로 직접 해 보는 검사: godot --headless --fixed-fps 60 --path slot -s res://tests/hands.gd -- <odds|flow|ends|random>
const Game := preload("res://scripts/game.gd")
const Money := preload("res://scripts/money.gd")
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
		if not main.busy and main.money.total() != main.game.ground: broken += 1
		if main.game.purse < 0 or main.game.ground < 0: broken += 1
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
func key(k: int) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = p
		root.push_input(e, true)
func seen(p: Vector3) -> Vector2: return main.cam.unproject_position(p)
func stroke(a: Vector3, b: Vector3, n := 24) -> void:
	mouse(seen(a))
	await wait(2)
	mouse(seen(a), 1)
	for i in n:
		mouse(seen(a.lerp(b, (i + 1.0) / n)))
		await wait(1)
	await wait(4)
	mouse(seen(b), 0)
	await wait(1)
func settle() -> void:
	var n := 0
	while main.busy or main.money.busy():
		await wait(5)
		n += 5
		if n > 1500: ok(false, "한 판이 끝나지 않음"); return
## 원하는 결과가 나올 씨앗
func luck(f: Callable) -> void:
	for s in range(1, 3000000):
		seed(s)
		var at: Array[int] = [randi() % 24, randi() % 24, randi() % 24]
		if f.call(Game.judge(at)):
			seed(s)
			return
func sweep_all() -> int:
	var n := 0
	while main.game.ground > 0 and main.game.over == "" and n < 60:
		for x in [-1.4, -0.7, 0.0, 0.7, 1.4]:
			await stroke(Vector3(x, 0, -1.65), Vector3(x, 0, 0.85))
			n += 1
			if main.game.ground == 0: break
	return n
func fresh() -> void:
	main = load("res://main.tscn").instantiate()
	main.set_meta("test", true)
	root.add_child(main)
	await wait(5)
func run() -> void:
	var what: String = OS.get_cmdline_user_args()[0]
	if what == "odds":
		var e := 0.0
		var p := 0
		var h := 0
		for a in 24: for b in 24: for c in 24:
			var at: Array[int] = [a, b, c]
			var j := Game.judge(at)
			e += j.pay
			p += int(j.drain)
			h += int(j.pay > 0)
		var n := 13824.0
		ok(absf(p / n - 0.0527) < 0.0002, "청소기 셋 %.2f%%, 당첨 %.1f%%, 평균 %.3f배" % [p / n * 100, h / n * 100, e / n])
		print("실패 %d개" % bad)
		quit(bad)
		return
	OS.set_environment("x", "1")
	var file := ProjectSettings.globalize_path("user://save.json")
	DirAccess.remove_absolute(file)
	await fresh()
	var g: Game = main.game
	match what:
		"flow":
			luck(func(j): return j.pay == 5 and not j.drain)
			key(KEY_SPACE)
			await wait(3)
			ok(main.busy and g.purse == 9900 and main.ui.ground_now == 0, "스페이스로 돌리면 100원이 나가고, 결과는 미리 안 보임")
			key(KEY_SPACE)
			ok(g.spins == 1, "도는 동안 또 눌러도 한 판")
			await settle()
			ok(g.ground == 500 and g.purse == 9900, "당첨금 500원은 바닥에, 내 돈은 그대로")
			await wait(240)
			ok(g.ground == 500, "가만히 두면 저절로 들어오지 않음")
			luck(func(j): return j.pay == 15 and not j.drain)
			await click(main.ui.spin.get_global_rect().get_center())
			await settle()
			ok(g.ground == 500 + 15 * 100 * 2, "바닥 500원을 두고 돌리니 2배 (바닥 %d원)" % g.ground)
			ok(g.mult() == 5, "다음은 5배")
			var was := g.ground
			await stroke(Vector3(0, 0, -1.65), Vector3(0, 0, 0.85))
			ok(g.ground < was and g.purse > 9800, "한 번 쓸어 %d원 담음" % (was - g.ground))
			var k: int = await sweep_all()
			ok(g.ground == 0 and g.purse == 9800 + was, "%d번 더 쓸어 모두 담음, 합이 맞음" % k)
			main.set_bet(1000)
			luck(func(j): return j.pay == 15 and not j.drain)
			await click(seen(Vector3(1.38, 1.9, -1.75)))
			ok(g.spins == 3, "손잡이를 눌러도 돌아감")
			await settle()
			was = g.purse
			luck(func(j): return j.drain and j.pay == 0)
			key(KEY_SPACE)
			await wait(30)
			ok(not main.can_sweep(), "도는 동안에는 쓸 수 없음")
			await settle()
			ok(g.ground == 0 and g.purse == was - 1000 and main.money.bodies.is_empty() and g.lost == 15000, "청소기 셋: 바닥만 사라지고 담은 돈은 그대로")
			luck(func(j): return j.drain and j.pay > 0)
			key(KEY_SPACE)
			await settle()
			ok(g.ground > 0 and g.ground % 1000 == 0, "청소기와 당첨이 같이 나오면 빨아들인 뒤 쏟아짐 (%d원)" % g.ground)
			main.set_bet(5000)
			ok(g.bet == 5000, "거는 돈 바꾸기")
			main.save()
			var before := [g.purse, g.ground, g.bet, g.spins]
			main.queue_free()
			await process_frame
			await fresh()
			g = main.game
			ok([g.purse, g.ground, g.bet, g.spins] == before and main.money.total() == g.ground, "껐다 켜도 그대로 %s" % [before])
			# 가장 큰 당첨
			luck(func(j): return j.pay >= 300 and not j.drain)
			key(KEY_SPACE)
			await settle()
			ok(main.money.bodies.size() <= Money.MOST and g.ground >= 300 * 5000, "7 셋: %d원, 조각 %d개" % [g.ground, main.money.bodies.size()])
		"ends":
			g.purse = 250000
			g.ground = 60000
			main.money.lay(60000, 1000)
			var k: int = await sweep_all()
			await wait(200)
			ok(g.over == "win" and main.ui.open == "end" and g.record == g.spins, "300,000원을 담으면 끝 (%d번 쓸기)" % k)
			main.restart()
			ok(g.purse == 10000 and g.over == "" and main.ui.open == "", "새로 시작")
			g.purse = 100
			luck(func(j): return j.pay == 0 and not j.drain)
			key(KEY_SPACE)
			await settle()
			await wait(120)
			ok(g.over == "lose" and main.ui.open == "end", "걸 돈도 바닥 돈도 없으면 끝")
			main.restart()
			g.purse = 100
			luck(func(j): return j.pay == 1 and not j.drain)
			key(KEY_SPACE)
			await settle()
			await wait(120)
			ok(g.over == "" and not g.can_spin() and g.ground == 100, "바닥 돈이 있으면 끝나지 않고 쓸라고 알려 줌: " + main.ui.hint.text)
			main.set_bet(100)
			await sweep_all()
			ok(g.purse == 100 and g.can_spin(), "쓸어 담으면 다시 돌릴 수 있음")
			g.purse = 700
			g.bet = 500
			luck(func(j): return j.pay == 0 and not j.drain)
			key(KEY_SPACE)
			await settle()
			ok(g.bet == 100, "돈이 모자라면 걸 수 있는 돈으로 내려감")
		"random":
			seed(int(OS.get_cmdline_user_args()[1]))
			while g.spins < 60:
				if g.over:
					await wait(150)
					main.restart()
				if randf() < 0.12: main.set_bet(Game.BETS.pick_random())
				key(KEY_SPACE)
				if randf() < 0.3: await wait(randi() % 40)
				else: await settle()
				if randf() < 0.3 or (not g.can_spin() and g.over == ""):
					await settle()
					await stroke(Vector3(randf_range(-1.5, 1.5), 0, -1.6), Vector3(randf_range(-1.5, 1.5), 0, 0.85), 16)
				if randf() < 0.03: main.restart()
			await settle()
			ok(true, "아무렇게나 %d판, 내 돈 %d, 바닥 %d" % [g.spins, g.purse, g.ground])
	ok(broken == 0, "화면 조각의 합 = 바닥 돈, 모든 순간에 맞음 (어긋남 %d)" % broken)
	print("%s: 실패 %d개" % [what, bad])
	quit(bad)
