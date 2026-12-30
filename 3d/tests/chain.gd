extends SceneTree
## 기계 쌓기 시험판의 평균을 진짜 물리로 잰다 (화면 없이)
## balls는 쉬지 않고, slow는 실제로 계속 돌릴 때의 빠르기(평균 5.5초에 하나)로 구슬을 떨어뜨린다
## godot --headless --fixed-fps 60 --path 3d -s res://tests/chain.gd -- <play|balls|slow> <판 수나 구슬 수> <씨앗> <체리 0|1>


func _init() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[2]))
	var g = load("res://chain/rules.gd").new()
	var p = load("res://chain/deck.gd").new()
	p.game = g
	p.sound = false
	p.coin_won.connect(g.coins_fell)
	p.coin_lost.connect(func(n): g.log.lost += n)
	p.token_won.connect(g.token_won)
	p.token_lost.connect(func(): g.log.lost_token += 1)
	g.pour.connect(p.pour)
	root.add_child(p)
	g.cherry = a[3] == "1"
	g.cash = 1 << 40
	var n := int(a[1])
	var warm := n / 10
	var hits := {}
	g.landed.connect(func(k, _c): hits[k] = hits.get(k, 0) + 1)
	var done := false
	var warmed := false
	var t := 0.0
	var top := 0
	while not done:
		await physics_frame
		t += 1 / 60.0
		if a[0] == "play":
			g.auto = true
			if g.log.spins >= n:
				done = true
			if not warmed and g.log.spins >= warm:
				warmed = true
				g.clear_log()
		else:
			if g.balls.size() < 5 if a[0] == "balls" else randf() < 1.0 / 330.0:
				g.test_balls(1)
			if g.log.balls >= n:
				done = true
			if not warmed and g.log.balls >= warm:
				warmed = true
				g.clear_log()
		g.step(1 / 60.0)
		if int(t * 60) % 18000 == 0:
			print("%.0f분 판 위 %d, 탑 %d " % [t / 60.0, p._discs.size(), p._towers.size()], g.log)
		top = maxi(top, p._discs.size())
	var l: Dictionary = g.log
	print("%s 체리%s 씨앗%s 시간 %.0f분 물체 최대 %d 칸 %s" % [a[0], a[3], a[2], t / 60.0, top, hits])
	print(l)
	print("동전 회수 %.3f, 구슬 하나 값어치 %.3f" % [l.push / 10.0 / l.coins, l.push / 10.0 / l.balls])
	if l.paid:
		print("평균 %.1f%% (슬롯 %.1f%%, 동전 밀기 %.1f%%) 토큰 한 번에 %.0f판" % [100.0 * (l.slot + l.push) / l.paid, 100.0 * l.slot / l.paid, 100.0 * l.push / l.paid, l.spins / maxf(1, l.free)])
	quit()
