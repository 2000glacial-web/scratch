extends SceneTree
## 동전 밀기의 진짜 물리로 평균 회수율을 잰다 (화면 없이)
## godot --headless --fixed-fps 60 --path 3d -s res://tests/push.gd -- <넣을 동전> <씨앗> <넣는 간격(초)>

const D := preload("res://scripts/data.gd")


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[1]))
	var g = load("res://scripts/game.gd").new()
	var p = load("res://scripts/pusher.gd").new()
	p.game = g
	p.vol = 0.0
	p.steady = a.size() > 3 and a[3] == "old"
	var aim: String = a[4] if a.size() > 4 else "" # mid: 가운데에서만, front/back: 가운데이면서 밀판이 앞/뒤일 때만, edge: 양 끝에서만
	var hist := [0, 0, 0, 0, 0, 0, 0]
	p.coin_won.connect(g.coins_fell)
	g.s.cash = 1e6
	g.s.heap = [100000, 0, 0, 0, 0]
	g.s.locks = 1
	root.add_child(p)
	var n := int(a[0])
	if a.size() > 4 and a[3] == "rain":
		await rain(g, p, n, float(a[2]), int(a[4]))
		return
	var fed := 0
	var t := 0.0
	var gap := float(a[2])
	var t0 := Time.get_ticks_msec()
	var ticks := 0
	var low := 9999
	var high := 0
	while fed < n:
		await physics_frame
		ticks += 1
		g.step(1 / 60.0)
		t += 1 / 60.0
		var mid: bool = absf(p.drop_x()) < 0.45
		var out: float = (p._face() - p.PF0) / p.STROKE
		var ok: bool = {"": true, "mid": mid, "front": mid and out > 0.8, "back": mid and out < 0.2, "edge": absf(p.drop_x()) > 0.85}[aim]
		if (ok or t > 7.0) and t >= gap * (randf_range(0.7, 1.3) if aim == "" else 1.0) and g.feed("push", 0):
			hist[clampi(int((p.drop_x() / p.SWING + 1.0) * 3.5), 0, 6)] += 1
			t = 0.0
			fed += 1
			if fed == 10:
				print("첫 10번 직후 바닥 ", g.s.floor / g.price())
			if fed == 60:
				p.stat = {won = 0, lost = 0}
			if fed % 100 == 0:
				low = mini(low, p._discs.size())
				high = maxi(high, p._discs.size())
				print("%d개: 회수 %.3f  잃음 %.3f  판 위 %d  탑 %d" % [fed, p.stat.won / float(maxi(1, fed - 60)), p.stat.lost / float(maxi(1, fed - 60)), p._discs.size(), p._towers.size()])
	print("떨어진 자리(왼쪽부터) ", hist)
	print("틱 %.2fms  물체 %d~%d" % [(Time.get_ticks_msec() - t0) / float(ticks), low, high])
	quit()


## 보너스 동전이 한꺼번에 쏟아질 때의 회수율: -- <동전> <씨앗> <묶음 사이 초> rain <한 묶음의 동전>
func rain(g: RefCounted, p: Node3D, n: int, gap: float, k: int) -> void:
	var fed := 0
	var t := gap
	var high := 0
	var slow := 0.0
	while fed < n or g.pusher.rain > 0 or t < 6.0:
		await physics_frame
		g.step(1 / 60.0)
		t += 1 / 60.0
		if fed < n and t >= gap:
			t = 0.0
			fed += k
			g.pusher.rain += k
		if fed <= 100 and g.pusher.rain == 0:
			p.stat = {won = 0, lost = 0}
		high = maxi(high, p._discs.size())
		slow = maxf(slow, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	print("묶음 %d개: 회수 %.3f 잃음 %.3f  판 위 최대 %d, 끝 %d  가장 느린 틱 %.1fms" % [k, p.stat.won / float(fed - 100), p.stat.lost / float(fed - 100), high, p._discs.size(), slow * 1000])
	quit()
