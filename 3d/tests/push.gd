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
	p.sound = false
	p.coin_won.connect(g.coins_fell)
	g.s.cash = 1e12
	g.unlock("push")
	root.add_child(p)
	var n := int(a[0])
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
		if t >= gap and g.feed("push"):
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
	print("틱 %.2fms  물체 %d~%d" % [(Time.get_ticks_msec() - t0) / float(ticks), low, high])
	quit()
