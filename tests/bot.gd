extends SceneTree
## 화면 없이 봇이 게임을 끝까지 해 보고, 기계마다 평균 회수율을 잰다.
## 실행: godot --headless --path . -s res://tests/bot.gd -- <판 수> <회수율 시험 횟수>

const Game := preload("res://scripts/game.gd")
const D := preload("res://scripts/data.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var runs := int(a[0]) if a.size() > 0 else 5
	var feeds := int(a[1]) if a.size() > 1 else 4000
	for m in D.PLAY:
		if feeds:
			print("rtp ", m, " %.3f" % rtp(m, feeds))
	for i in runs:
		var g := play()
		print("escape %.1f min, tickets %d, plays %d" % [g.s.t / 60.0, g.s.sold, g.s.plays])
	quit()


func rtp(m: String, n: int) -> float:
	var g := Game.new()
	g.s.cash = 1e12
	g.unlock(m)
	for i in 6000: # 동전 밀기 판이 자리 잡을 때까지
		if m == "push" and i % 20 == 0:
			g.feed(m)
		g.step(1 / 60.0)
	var start: float = g.s.cash
	var fed := 0
	while fed < n:
		if g.s.t > 0 and g.feed(m):
			fed += 1
		for i in 12 if m == "push" else 1:
			g.step(1 / 60.0)
		g.next_hot = 99.0
	for i in 2000:
		g.step(1 / 60.0)
	return 1.0 + (g.s.cash - start) / (n * g.price())


## 2.5초에 칸 셋을 긁고, 살 수 있는 것부터 사는 평범한 사람
func play() -> Game:
	var g := Game.new()
	var act := 0.0
	var tick := 0
	while not g.s.won and g.s.t < 7200:
		g.step(1 / 30.0)
		act -= 1 / 30.0
		if act > 0:
			continue
		act = 0.8
		tick += 1
		var s := g.s
		if not s.item.is_empty():
			if s.deco.size() < D.SHELF:
				g.keep_item()
			else:
				g.sell_item()
		for m in ["push", "slot", "plinko", "stock", "wheel"]:
			if not s.on.has(m):
				if s.cash >= D.M[m].c * 1.2:
					g.unlock(m)
				break
		for id in ["brush", "sell", "tier", "coin", "fast", "bot"]:
			var u: Dictionary = D.UP.filter(func(q): return q.id == id)[0]
			var c := g.cost(u)
			if c > 0 and s.cash >= c * 1.3:
				g.upgrade(u)
				if id == "coin":
					s.ratio.mach = 30
				break
		if s.lv.tier >= 4 and s.cash > g.price() * 20:
			g.save_money()
			s.cash += g.price() * 5
			s.saved -= g.price() * 5
		if s.cur.is_empty():
			var o := g.open_machines()
			g.buy("mach" if tick % 3 == 0 and not o.is_empty() and s.cash > g.price() * 8 else "cash")
		elif g.ticket_done():
			if not s.lv.sell:
				g.sell()
		else:
			g.open_cell(s.cur.open.find(false))
		if not s.lv.coin and s.cash > g.price() * 6:
			for m in g.open_machines():
				g.feed(m)
	return g
