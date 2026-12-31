extends SceneTree
## 구슬 배수 -> 코인푸셔의 평균을 진짜 물리로 잰다 (화면 없이)
## godot --headless --fixed-fps 60 --path 3d -s res://tests/marble.gd -- <any|aim|human> <구슬 수> <씨앗>
##   any: 아무 때나, aim: 매번 가장 좋은 자리에서 정확히, human: 같은 자리를 노리지만 누르는 때가 0.15초쯤 흔들림

const R := preload("res://marble/rules.gd")


func _init() -> void:
	run.call_deferred()


## 관이 c번 칸 위일 때 칸마다 들어갈 확률
func _dist(c: int) -> Array:
	var p := []
	p.resize(13)
	p.fill(0.0)
	p[c * 2] = 1.0
	for r in R.ROWS:
		var n := []
		n.resize(13)
		n.fill(0.0)
		for x in 13:
			if x == 0:
				n[1] += p[x]
			elif x == 12:
				n[11] += p[x]
			else:
				n[x - 1] += p[x] / 2
				n[x + 1] += p[x] / 2
		p = n
	return range(7).map(func(k): return p[k * 2])


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[2]))
	var g = R.new()
	var p = load("res://chain/deck.gd").new()
	p.game = g
	p.sound = false
	p.rng_token = 0.0
	p.coin_won.connect(g.coins_fell)
	p.coin_lost.connect(func(n): g.log.lost += n)
	g.pour.connect(p.pour)
	var tiers := [0, 0, 0, 0]
	g.won.connect(func(k): tiers[k] += 1)
	root.add_child(p)
	g.cash = 1 << 40
	var ds := range(7).map(_dist)
	var warm := 170
	var warmed := false
	var wait := -1.0
	var goal := -1
	var t := 0.0
	var first := 0.0
	while true:
		await physics_frame
		t += 1 / 60.0
		if g.ready_():
			if wait < 0.0 and goal < 0:
				if a[0] == "any":
					wait = randf() * 1.5
				else:
					var best := -1.0
					for c in 7:
						var e := 0.0
						for k in 7:
							e += ds[c][k] * g.order[k]
						if e > best:
							best = e
							goal = c
			if goal >= 0 and wait < 0.0 and absf(g.tube_x() - (goal - 3) * R.CELL_W) < 0.03:
				wait = 0.0 if a[0] == "aim" else maxf(0.0, randfn(0.0, 0.15))
				goal = -1
			if wait >= 0.0:
				wait -= 1 / 60.0
				if wait < 0.0:
					g.drop()
					if g.log.drops == 30 and not warmed:
						first = 100.0 * g.log.push / g.log.paid
		if not warmed and g.log.drops >= warm:
			warmed = true
			g.clear_log()
			tiers.fill(0)
		if warmed and g.log.drops >= int(a[1]):
			break
		g.step(1 / 60.0)
	var l: Dictionary = g.log
	print("%s 씨앗%s: 평균 %.1f%%, 구슬마다 동전 %.3f개, 회수 %.3f, 구슬 하나 %.1f초, 효과 %s, 처음 30개 %.0f%%, 판 위 %d" % [a[0], a[2], 100.0 * l.push / l.paid, l.coins / float(l.drops), l.push / 10.0 / l.coins, t / (l.drops + warm), tiers, first, p._discs.size()])
	quit()
