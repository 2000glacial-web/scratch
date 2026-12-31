extends SceneTree
## 화면을 켜고 마우스로 눌러 보며 사진을 찍는다. tests/look.gd -- <폴더> <장면>
const L := preload("res://tests/layouts.gd")
var m: Node


func _init() -> void:
	run.call_deferred()


func _wait(s: float) -> void:
	var n := maxi(2, int(s * 20))
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - (1 if s > 0.2 else 0)
		await process_frame


func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], n])
	print("shot ", n, " 돈 ", m.rig.money, " 동전 ", m.rig.coins.size(), " 통 ", m.rig.bin.size())


func _mouse(at: Vector2, down: int, b := MOUSE_BUTTON_LEFT) -> void:
	at = root.get_screen_transform() * at
	var e: InputEventMouse
	if down < 0:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = b
		e.pressed = down == 1
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await _wait(0.06)


func _at(x: float, y: float) -> Vector2:
	return m.cam.unproject_position(Vector3(x, y, 0))


func _drag(a: Vector2, b: Vector2) -> void:
	await _mouse(a, -1)
	await _mouse(a, 1)
	await _mouse((a + b) / 2, -1)
	await _mouse(b, -1)
	await _mouse(b, 0)


func _card(k: String) -> Vector2:
	return m.panel.cards[k].b.get_global_rect().get_center()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[2]) if a.size() > 2 else 3)
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await _wait(0.5)
	call("_" + a[1])


func _start() -> void:
	seed(3)
	m.rig.queue = 4
	await _wait(1.0)
	await _shot("start")
	quit()


func _hands() -> void:
	var r: Node = m.rig
	r.money = 5000
	await _drag(_card("fork"), _at(0, 4.6))
	print("갈림길 붙이기 ", r.parts.size() == 1, " 돈 ", r.money)
	await _drag(_card("slot"), _at(0, 4.6))
	print("겹치면 안 붙고 돈도 그대로 ", r.parts.size() == 1, " ", r.money)
	await _drag(_at(0, 4.6), _at(-1, 3.0))
	print("옮기기 ", r.parts[0].position)
	var d: int = r.parts[0].dir
	await _mouse(_at(-1, 3.0), 1, MOUSE_BUTTON_RIGHT)
	await _mouse(_at(-1, 3.0), 0, MOUSE_BUTTON_RIGHT)
	print("뒤집기 ", r.parts[0].dir == -d)
	await _drag(_at(-1, 3.0), _card("wheel"))
	print("떼기 ", r.parts.size() == 0, " 보관 ", r.stored.fork)
	var was: int = r.money
	await _drag(_card("fork"), _at(0, 4.6))
	print("보관한 것 다시 붙이기 공짜 ", r.parts.size() == 1 and r.money == was)
	await _drag(_card("peg"), _at(0.8, 3.2))
	print("못 ", r.parts.size() == 2)
	var c: Vector2 = m.panel.in_b.get_global_rect().get_center()
	await _mouse(c, 1)
	await _wait(1.5)
	print("누르고 있으면 넣기 ", r.inserted)
	await _mouse(c, 0)
	var k: int = r.inserted
	await _wait(1.0)
	print("떼면 멈춤 ", r.inserted == k)
	await _mouse(_card("pusher"), -1)
	await _mouse(_card("pusher"), 1)
	await _mouse(_at(0.1, 2.4), -1)
	await _shot("drag")
	await _mouse(_at(0.1, 2.4), 0)
	print("코인푸셔 ", r.parts.size() == 3)
	m.rig.money = 5
	m.rig.queue = 0
	await _wait(25)
	print("빈손이면 줍기 ", r.money)
	quit()


func _wall(id: String, sec: float, bet: int) -> void:
	L.build(m.rig, id)
	m._frame()
	m.view_h = m._want()
	m.rig.hole = bet
	m.rig.bet = bet
	m.rig.money = m.rig.D.VALUE[bet] * 180 + 2340
	m.rig.queue = 100000
	await _wait(sec)


func _mid() -> void:
	await _wall("five", 24, 1)
	await _shot("mid")
	quit()


func _big() -> void:
	await _wall("ten", 38, 3)
	for p in m.rig.parts:
		if p.kind == "wheel":
			m.rig.boost(p)
	await _wait(0.8)
	await _shot("big1")
	await _wait(2.4)
	await _shot("big2")
	quit()
