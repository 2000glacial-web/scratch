extends SceneTree
## 한 장면에 드는 계산 시간을 잰다 (그래픽 카드 몫은 빼고): godot --headless --path ending-card -s res://tests/speed.gd
func _init() -> void: run.call_deferred()


func run() -> void:
	seed(4)
	var main: Node3D = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	for level in [0, 4]:
		main.restart()
		main.game.tools = level
		for i in 240: await process_frame
		for name in ["가만히", "헤집기", "도구 산 직후"]:
			if name == "도구 산 직후": main.room.burst = 600
			for i in 150:
				if name == "헤집기":
					var w := root.get_visible_rect().size
					main.mouse = Vector2(0.5 + 0.2 * sin(i * 0.15), 0.55) * w
					if i == 0: main._press()
					else: main._move()
				await process_frame
			if name == "헤집기": main._release()
			print("도구 %d개, %s: 팩 %d개, 처리 %.1fms, 물리 %.1fms (16.6ms 아래면 60프레임)" % [level, name, main.pile.bodies.size(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
	quit()
