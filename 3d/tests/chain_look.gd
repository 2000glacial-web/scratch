extends SceneTree
## 시험 장면을 켜서 단추를 눌러 보고 화면을 찍는다


func _init() -> void:
	run.call_deferred()


func _wait(s: float) -> void:
	for i in int(s * 60):
		await process_frame


func _shot(n: String) -> void:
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
	var m: Node = load("res://chain.tscn").instantiate()
	root.add_child(m)
	m.game.cash = 1000
	await _wait(1.0)
	await _shot("c0")
	await _click(_find(m, "슬롯 돌리기"))
	assert(m.game.log.spins == 1)
	print("돌림 ", m.game.log.spins, " 돈 ", m.game.cash)
	await _wait(2.5)
	await _click(_find(m, "구슬 1개"))
	print("구슬 ", m.game.balls.size())
	await _click(_find(m, "구슬 10개"))
	print("구슬 ", m.game.balls.size())
	await _wait(1.8)
	await _shot("c1")
	await _wait(1.0)
	await _shot("c2")
	m.deck.token_won.emit(0.3)
	await _wait(1.3)
	await _shot("c3")
	await _wait(1.9)
	print("공짜 판 ", m.game.log.free)
	await _shot("c4")
	m.game.at = [0, 0, 0]
	await _click(_find(m, "체리도"))
	print("체리 ", m.game.cherry)
	await _click(_find(m, "4배속"))
	await _click(_find(m, "계속"))
	await _wait(10)
	print(m.game.log)
	await _shot("c5")
	quit()
