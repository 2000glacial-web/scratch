extends SceneTree
## 구슬 배수와 코인푸셔 시험 장면을 켜서 단추를 눌러 보고 화면을 찍는다


func _init() -> void:
	run.call_deferred()


func _wait(s: float) -> void:
	var n := int(s * 60)
	for i in n: # 찍기 직전만 그린다. --fixed-fps 60 이 필요하다
		RenderingServer.render_loop_enabled = i >= n - 5
		await process_frame


func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], n])
	print("shot ", n)


func _click(b: Button) -> void:
	var at := root.get_screen_transform() * b.get_global_transform_with_canvas() * (b.size / 2)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await _wait(0.05)


func _find(n: Node, text: String) -> Button:
	if n is Button and n.text.begins_with(text):
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r:
			return r
	return null


func run() -> void:
	seed(5)
	var m: Node = load("res://marble.tscn").instantiate()
	root.add_child(m)
	await _wait(1.0)
	await _shot("m0")
	await _click(_find(m, "구슬 떨어"))
	print("구슬 ", m.game.balls.size(), " 돈 ", m.game.cash, " 떨어뜨림 ", m.game.log.drops)
	await _wait(1.4)
	await _shot("m1")
	var was: Array = m.game.order.duplicate()
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(0.1)
	print("떨어지는 중 스페이스: ", m.game.log.drops, " 순서 그대로 ", was == m.game.order)
	await _wait(3.5)
	print("다시 섞임 ", was != m.game.order, " 준비 ", m.game.ready_())
	Input.parse_input_event(e)
	await _wait(0.1)
	print("스페이스 ", m.game.log.drops)
	await _wait(4.5)
	await _click(_find(m, "구슬 10개"))
	await _wait(3.3)
	print("연속 구슬 ", m.game.balls.size(), " 돈 ", m.game.cash)
	await _shot("m2")
	await _wait(3.5)
	m.game.coins_fell(15)
	await _wait(0.35)
	await _shot("m3")
	await _click(_find(m, "4배속"))
	await _wait(3)
	print(m.game.log, m.speed)
	quit()
