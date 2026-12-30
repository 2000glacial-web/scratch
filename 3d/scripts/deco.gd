extends Node3D
## 왼쪽 벽 선반과 장신구 8가지

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
var game: RefCounted
var items := Node3D.new()


func _ready() -> void:
	position = Vector3(-1.86, 0.5, -0.75)
	scale = Vector3.ONE * 0.54
	rotation_degrees.y = 35
	for y in [1.32, 1.72]:
		K.box(self, Vector3(0.86, 0.03, 0.2), K.tex("wood", 1.4), Vector3(0, y, 0))
		for x in [-0.4, 0.4]:
			K.box(self, Vector3(0.025, 0.1, 0.16), K.tex("rust", 2.0, 0.5), Vector3(x, y - 0.06, 0))
	for x in [-0.42, 0.42]:
		K.box(self, Vector3(0.03, 1.4, 0.03), K.tex("rust", 2.0, 0.5), Vector3(x, 2.05, -0.1))
	add_child(items)


func refresh() -> void:
	for c in items.get_children():
		c.queue_free()
	for i in game.s.deco.size():
		var n := Node3D.new()
		n.position = Vector3((i % 3 - 1) * 0.28, 1.735 if i < 3 else 1.335, 0.02)
		n.scale = Vector3.ONE * 1.25
		n.rotation_degrees.y = -20
		items.add_child(n)
		make(n, game.s.deco[i].i)


func make(n: Node3D, i: int) -> void:
	var red := K.flat(Color(0.8, 0.16, 0.13))
	var white := K.flat(Color(0.93, 0.9, 0.82))
	var black := K.flat(Color(0.03, 0.03, 0.03), 0, 0.2)
	var green := K.flat(Color(0.22, 0.55, 0.25))
	var pot := K.flat(Color(0.65, 0.32, 0.18))
	var gold := K.flat(Color(1.0, 0.72, 0.2), 0.8, 0.25)
	match i:
		0:
			K.ball(n, 0.06, K.tex("gray", 5.0), Vector3(0, 0.04, 0), Vector3(1.2, 0.75, 0.9), 6)
		1:
			K.cyl(n, 0.035, 0.05, pot, Vector3(0, 0.025, 0), Vector3.ZERO, 0.045, 8)
			K.cyl(n, 0.026, 0.12, green, Vector3(0, 0.11, 0), Vector3.ZERO, 0.02, 7)
			K.box(n, Vector3(0.05, 0.016, 0.016), green, Vector3(0.035, 0.1, 0))
			K.box(n, Vector3(0.016, 0.045, 0.016), green, Vector3(0.055, 0.12, 0))
			K.ball(n, 0.012, red, Vector3(0, 0.175, 0))
		2:
			var y := K.flat(Color(1.0, 0.8, 0.15))
			K.ball(n, 0.05, y, Vector3(0, 0.045, 0), Vector3(1.25, 0.85, 1), 8)
			K.ball(n, 0.034, y, Vector3(0.035, 0.105, 0), Vector3.ONE, 8)
			K.box(n, Vector3(0.03, 0.01, 0.026), K.flat(Color(1, 0.45, 0.1)), Vector3(0.075, 0.1, 0))
			K.ball(n, 0.006, black, Vector3(0.055, 0.115, 0.022))
		3:
			K.cyl(n, 0.022, 0.08, white, Vector3(0, 0.04, 0), Vector3.ZERO, 0.018, 8)
			K.ball(n, 0.06, K.glow(Color(1.0, 0.3, 0.18), 1.4), Vector3(0, 0.085, 0), Vector3(1, 0.65, 1), 8)
		4:
			K.ball(n, 0.05, white, Vector3(0, 0.05, 0), Vector3(1, 1.1, 0.9), 8)
			K.ball(n, 0.042, white, Vector3(0, 0.125, 0), Vector3.ONE, 8)
			for x in [-0.025, 0.025]:
				K.cyl(n, 0.014, 0.025, red, Vector3(x, 0.165, 0), Vector3.ZERO, 0.0, 4)
				K.ball(n, 0.005, black, Vector3(x * 0.6, 0.13, 0.04))
			K.cyl(n, 0.014, 0.05, white, Vector3(0.05, 0.13, 0.01))
			K.cyl(n, 0.018, 0.008, gold, Vector3(0, 0.07, 0.05), Vector3(90, 0, 0))
		5:
			K.cyl(n, 0.035, 0.05, pot, Vector3(0, 0.025, 0), Vector3.ZERO, 0.045, 8)
			K.cyl(n, 0.005, 0.08, green, Vector3(0, 0.09, 0))
			for a in 4:
				K.ball(n, 0.024, green, Vector3(cos(a * PI / 2) * 0.024, 0.14, sin(a * PI / 2) * 0.024), Vector3(1, 0.4, 1), 6)
		6:
			K.cyl(n, 0.04, 0.012, gold, Vector3(0, 0.006, 0))
			K.cyl(n, 0.006, 0.05, gold, Vector3(0, 0.03, 0))
			K.ball(n, 0.055, K.flat(Color(0.2, 0.5, 0.8), 0, 0.3), Vector3(0, 0.105, 0), Vector3.ONE, 10)
			K.ball(n, 0.03, green, Vector3(0.022, 0.118, 0.034), Vector3(1, 0.8, 0.5), 6)
		7:
			K.ball(n, 0.055, gold, Vector3(0, 0.065, 0), Vector3(1.25, 0.95, 1), 8)
			K.cyl(n, 0.018, 0.02, gold, Vector3(0.07, 0.065, 0), Vector3(0, 0, 90))
			for x in [-0.035, 0.035]:
				for z in [-0.025, 0.025]:
					K.cyl(n, 0.01, 0.03, gold, Vector3(x, 0.015, z))
			for z in [-0.025, 0.025]:
				K.cyl(n, 0.012, 0.025, gold, Vector3(0.045, 0.118, z), Vector3.ZERO, 0.0, 4)
