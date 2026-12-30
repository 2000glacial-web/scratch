extends SceneTree
## 사람 없이 규칙만 돌려서 확률과 걸리는 시간을 잰다. 손 빠르기는 scripts/tester.gd의 짐작값이다.
## godot --headless --path 3d -s res://tests/bot.gd -- odds
## godot --headless --path 3d -s res://tests/bot.gd -- time <판 수>

const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Tester := preload("res://scripts/tester.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "odds":
		odds()
	else:
		for how in ["mixed", "cash", "slot"]:
			times(how, int(a[1]))
	quit()


func odds() -> void:
	seed(1)
	var g := Game.new()
	for k in D.TICKET:
		var sum := 0.0
		var hit := {}
		var n := 200000
		for i in n:
			var v := 0.0
			for t in g._make_games(k, 10):
				if t.t == "won":
					v += t.v
			sum += v
			hit[v] = hit.get(v, 0) + 1
		var l := hit.keys()
		l.sort()
		print("%s: 평균 %.1f%%  " % [D.TICKET[k].n, sum / n * 10.0], "  ".join(l.map(func(v): return "%d원 %.2f%%" % [v, 100.0 * hit[v] / n])))
	var least := 1e9
	for i in 20000:
		var v := 0.0
		for t in g._make_games("cash", 10, D.FREE_LEAST):
			if t.t == "won": v += t.v
		least = minf(least, v)
	print("공짜 복권의 가장 작은 당첨: ", least)
	for boost in [0, 10]:
		var g2 := Game.new()
		g2.s.cash = 1e9
		g2.s.boost.slot = boost
		g2.s.n.slot = 10
		g2.s.first.slot = 14.0
		g2.set_bet(3)
		var got := [0.0]
		g2.spilled.connect(func(_m, v, _r): got[0] += v)
		var plays := 60000
		var fed := 0
		while fed < plays:
			if g2.has_room("slot") and g2.feed("slot"):
				fed += 1
			g2.step(0.25)
			g2.s.floor = 0.0
		for i in 60:
			g2.step(0.25)
		print("슬롯 (강화 %d번): 평균 %.1f%%" % [boost, got[0] / plays])


func one(how: String, r: int) -> Dictionary:
	seed(r)
	var g := Game.new()
	var b := Tester.new(g)
	b.into = "" if how == "cash" else "slot"
	b.keep = 10.0 if how == "slot" else 100.0
	b.tickets = how != "slot"
	var dt := 0.05
	while g.s.locks == 0 and g.s.t < 6 * 3600:
		if how == "mixed":
			b.kind = "slot" if g.s.boost.slot < D.BOOST_MAX and g.s.cash >= 60 else "cash"
		if how != "cash":
			g.s.bet = D.BET.find(g.bet_max())
		if g.s.lv.size and not g.s.big:
			g.s.big = true
		for id in [] if how == "slot" else ["brush", "size", "auto"]:
			var u: Dictionary = D.UP.filter(func(q): return q.id == id)[0]
			if g.cost(u) > 0:
				if g.s.cash >= g.cost(u) + 30:
					g.upgrade(u)
				break
		if g.lock_cost() > 0 and g.s.cash >= g.lock_cost():
			g.unlock()
		b.step(dt)
		g.step(dt)
	return {t = g.s.t / 60.0, free = g.s.free, sold = g.s.sold, plays = g.s.plays, done = g.s.locks}


func times(how: String, runs: int) -> void:
	var l := []
	var free := 0
	var sold := 0
	var plays := 0
	for r in runs:
		var o := one(how, r + 1)
		l.append(o.t if o.done else 999.0)
		free += o.free
		sold += o.sold
		plays += o.plays
	l.sort()
	print("%s: 자물쇠 1번까지 중간값 %.0f분 (10%% %.0f ~ 90%% %.0f, 가장 짧게 %.0f, 길게 %.0f)  복권 %d장, 슬롯 %d판, 공짜 복권 %.1f장" % [{mixed = "섞어서", cash = "행운 복권만", slot = "거의 슬롯만"}[how], l[runs / 2], l[int(runs * 0.1)], l[int(runs * 0.9)], l[0], l[-1], sold / runs, plays / runs, float(free) / runs])
