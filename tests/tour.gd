extends SceneTree
## 실제 화면에서 마우스로 눌러 보며 동작을 확인하고 사진을 남긴다.
## 실행: godot --path . -s res://tests/tour.gd -- <사진 폴더>  (저장 파일은 건드리지 않는다)

var main: Node2D
var dir := "/tmp"
var fails := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		dir = a[0]
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	_run()


func check(what: String, ok: bool) -> void:
	print("ok   " if ok else "FAIL ", what)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func seconds(t: float) -> void:
	await create_timer(t).timeout


func mouse(p: Vector2, down: Variant = null) -> void:
	var k := root.get_final_transform()
	var e: InputEventMouse
	if down == null:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
	e.position = k * p
	e.global_position = e.position
	Input.parse_input_event(e)
	await frames(2)


func click(x: float, y: float) -> void:
	await mouse(Vector2(x, y), true)
	await mouse(Vector2(x, y), false)


func drag(a: Vector2, b: Vector2) -> void:
	await mouse(a, true)
	for i in 6:
		await mouse(a.lerp(b, (i + 1) / 6.0))
	await mouse(b, false)


func scratch_all() -> void:
	for x in main.CELL_X:
		await mouse(Vector2(x + 2, 264), true)
		for y in range(264, 332, 10):
			await mouse(Vector2(x + 64, y))
			await mouse(Vector2(x + 2, y + 5))
		await mouse(Vector2(x + 2, 330), false)


func shot(n: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(n + ".png"))


func _run() -> void:
	await seconds(0.5)
	var g = main.game
	await click(186, 250)
	check("현금 복권을 산다", g.s.cash == 0 and not g.s.cur.is_empty())
	await mouse(Vector2(250, 270), true)
	await mouse(Vector2(290, 300))
	await shot("1_scratch")
	await mouse(Vector2(290, 300), false)
	await scratch_all()
	check("세 칸을 긁어서 연다", g.ticket_done())
	await shot("2_start")
	await drag(Vector2(300, 240), Vector2(556, 190))
	check("교환기로 끌어 450원을 받는다", g.s.sold == 1 and is_equal_approx(g.s.cash, 450))
	g.s.cash = 1000.0
	await click(80, 70)
	check("동전 밀기를 연다", g.s.on.has("push") and g.s.cash == 400)
	await seconds(0.6)
	await drag(Vector2(556, 340), Vector2(80, 70))
	check("동전을 끌어 넣는다", g.s.plays == 1)
	g.s.cash = 5e6
	for p in [[221, 70], [344, 70], [520, 70], [69, 220], [304, 180]]:
		await click(p[0], p[1])
	check("나머지 기계를 모두 연다", g.s.on.size() == 6)
	await click(344, 60)
	check("룰렛 색을 바꾼다", g.s.bet == 1)
	await click(620, 40)
	check("슬롯 손잡이를 당긴다", g.s.plays == 2)
	await drag(Vector2(556, 340), Vector2(221, 70))
	await drag(Vector2(556, 340), Vector2(344, 70))
	check("구슬과 룰렛에 넣는다", g.s.plays == 4)
	await click(385, 163)
	check("주식을 산다", g.s.sh > 0)
	await click(385, 201)
	check("주식을 판다", g.s.sh == 0)
	await click(69, 260)
	await seconds(0.7)
	await shot("3_machines")
	await seconds(0.8)
	check("뽑기 결과 창이 뜬다", main.modal == "item")
	await shot("4_item")
	await click(264, 309)
	check("장신구를 방에 둔다", g.s.deco.size() == 1 and main.modal == "")
	await click(161, 180)
	await shot("5_shelf")
	await click(180, 246)
	check("선반에서 판다", g.s.deco.is_empty())
	await click(25, 334)
	check("강화 창이 열린다", main.modal == "up")
	for x in [177, 320, 463]:
		await click(x, 220)
		await click(x, 300)
	check("장비 여섯 개를 산다", g.s.lv.values().all(func(v): return v == 1))
	await shot("6_upgrades")
	await click(509, 167)
	await click(69, 334)
	await click(498, 211)
	check("분배를 30%로 올린다", g.s.ratio.mach == 30)
	await shot("7_ratio")
	await click(20, 20)
	check("바깥을 누르면 닫힌다", main.modal == "")
	await click(113, 334)
	await shot("8_menu")
	await click(230, 275)
	check("소리를 끈다", not main.sound.on)
	await click(230, 323)
	await shot("9_reset")
	await click(259, 293)
	check("다시 하기를 취소한다", main.modal == "" and g.s.sold == 1)

	# 웹 시험판 사진과 같은 장면
	g.s.cash = 842000.0
	g.s.saved = 3400000.0
	g.s.deco = [{i = 4, v = 1.0}, {i = 1, v = 1.0}, {i = 7, v = 1.0}, {i = 2, v = 1.0}, {i = 6, v = 1.0}]
	g.s.buff = {slot = {n = 3, left = 6}}
	await click(186, 334)
	check("기계 복권을 산다", g.s.cur.k == "mach")
	await click(385, 163)
	for m in ["push", "plinko", "wheel", "slot"]:
		g.feed(m)
	await seconds(0.9)
	await shot("10_play")

	# 저장하고 되살리기
	var before: Dictionary = g.snapshot()
	main.saving = true
	main.SAVE_PATH = "user://tour.dat"
	main.store()
	g.reset()
	main.load_game()
	check("저장한 뒤 그대로 이어진다", var_to_str(g.s) == var_to_str(before))
	var f := FileAccess.open("user://tour.dat", FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	g.reset()
	main.load_game()
	check("망가진 저장본이어도 새 게임으로 켜진다", g.s.cash == 100 and FileAccess.file_exists("user://tour.dat.bad"))
	main.saving = false
	for q in ["user://tour.dat", "user://tour.dat.bad"]:
		DirAccess.remove_absolute(q)

	g.s.cash = 5e6
	await click(447, 180)
	await seconds(0.3)
	check("저금해서 탈출한다", g.s.won)
	await shot("11_escape")
	await click(320, 266)
	check("다시 하기로 새 게임", not g.s.won and g.s.cash == 100)
	print("frame ms ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000)
	print("RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails)
	quit(fails)
