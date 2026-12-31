extends SceneTree
## 바닥의 돈이 기계, 판매기, 벽 속이나 뒤로 넘어가지 않는지: 쏟고, 빗자루로 기계 쪽으로 세게 밀고, 크레인을 돌리고, 배속으로도 해 본다
## godot --headless --fixed-fps 60 --path 3d -s res://tests/floor.gd

const D := preload("res://scripts/data.gd")
var main: Node3D
var worst := {}
var bad := {}
var way := ""
var least := 0.0
var most := 0


func _init() -> void:
	run.call_deferred()


## 보이는 앞면보다 얼마나 들어갔는지 (양수면 뚫음)
func depth(p: Vector3) -> Array:
	var out := ["", 0.0]
	for m in D.PLAY + ["seller"]:
		var l: Vector3 = main.machines.node[m].to_local(p)
		var half := 0.8 if m != "seller" else 0.3
		var front := 0.34 if m != "seller" else 0.24
		var back := -9.0 if m != "seller" else -0.24
		if absf(l.x) < half and l.z < front and l.z > back and front - l.z > out[1]:
			out = [m, front - l.z]
	if absf(p.x) > 3.7 and out[1] == 0.0:
		out = ["벽", absf(p.x) - 3.7]
	if p.z < -3.3 and out[1] == 0.0: # 기계 사이 틈이나 옆 구석
		out = ["틈", -3.3 - p.z]
	return out


func look() -> void:
	var seen := {}
	for b in main.money.bodies:
		if b.visible:
			var q := depth(b.position)
			least = minf(least, b.position.z)
			most = maxi(most, main.money.bodies.size())
			if q[1] > 0.0:
				worst[way] = maxf(worst.get(way, 0.0), q[1])
				seen[q[0]] = seen.get(q[0], 0) + 1
	for k in seen:
		var id: String = way + " / " + k
		bad[id] = maxi(bad.get(id, 0), seen[k])


func wait(n: int) -> void:
	for i in n:
		await physics_frame
		look()


## 진짜 마우스처럼 a에서 b로 쓴다
func stroke(a: Vector3, b: Vector3, n: int) -> void:
	main.drag = {k = "sweep"}
	main.last = a
	for i in n + 1:
		main.mouse = main.cam.unproject_position(a.lerp(b, float(i) / n))
		await process_frame
		look()
		var br: Node3D = main.money.broom
		for s in [-1, 1]:
			var end: Vector3 = br.to_global(Vector3(s * 0.23, 0.06, 0))
			var q := depth(end)
			if br.visible and q[1] > 0.03:
				bad["빗자루가 들어감 / " + q[0]] = maxf(bad.get("빗자루가 들어감 / " + q[0], 0.0), snappedf(q[1], 0.01))
	main.drag = {}


func run() -> void:
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.saving = false
	root.add_child(main)
	await wait(12)
	main.game.reset()
	main._begin()
	main.ui.close()
	var s: Dictionary = main.game.s
	s.locks = 3
	main.machines.set_open(true)
	for speed in [1, 4]:
		main.game.s.lv.crane = 0
		main.set_speed(speed)
		for big in [0, 1]:
			s.lv.broom = big
			for m in ["slot", "wheel", "plinko", "push"]:
				way = "쏟아짐 x%d" % speed
				main.game.pay(m, 100000.0, 1000.0)
				main.game.pay(m, 30000.0, 100.0)
				await wait(110)
				way = "빗자루 x%d" % speed
				var x: float = main.machines.SEAT[m].x
				for k in 3:
					for dx in [-0.6, -0.2, 0.2, 0.6]:
						await stroke(Vector3(x + dx, 0, -1.6), Vector3(x + dx * 1.3, 0, -3.3), 5)
					await stroke(Vector3(x - 0.7, 0, -2.0), Vector3(x - 0.5, 0, -3.3), 40) # 천천히 밀어붙이고 문지른다
					await stroke(Vector3(x - 0.5, 0, -3.3), Vector3(x + 0.7, 0, -3.3), 50)
					await stroke(Vector3(2.4, 0, -3.1), Vector3(x - 0.8, 0, -3.3), 14)
				await wait(20)
			way = "판매기 x%d" % speed
			main.money.spill(main.machines.chute()[0], 40000.0, 30.0, main.machines.chute()[1])
			await wait(80)
			for k in 4:
				await stroke(Vector3(1.6, 0, -0.6 - k * 0.3), Vector3(2.6, 0, -1.4), 5)
				await stroke(Vector3(1.6, 0, -2.2), Vector3(2.6, 0, -1.4), 5)
			await wait(30)
			main.money.sweep_all()
			await wait(60)
		s.lv.crane = 3
		way = "크레인 x%d" % speed
		for m in ["slot", "wheel", "plinko", "push", "slot"]:
			main.game.pay(m, 100000.0, 1000.0)
			await wait(150)
	print("뚫은 것(한꺼번에 가장 많을 때의 개수): ", bad)
	print("가장 뒤 z %.2f, 돈 조각 최대 %d" % [least, most])
	print("가장 깊이: ", worst)
	print("실패" if bad else "통과")
	quit()
