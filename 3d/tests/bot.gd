extends SceneTree
## 사람 없이 규칙만 돌려서 확률과 걸리는 시간을 잰다. 손 빠르기는 scripts/tester.gd의 짐작값이다.
## godot --headless --path 3d -s res://tests/bot.gd -- odds
## godot --headless --path 3d -s res://tests/bot.gd -- time <판 수> [mixed|cash|slot|lazy] [첫 씨앗]

const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Cards := preload("res://scripts/cards.gd")
const Tester := preload("res://scripts/tester.gd")


const LANE: Array[float] = [0.4, 0.3, 0.2, 0.1] ## 크레인의 줄마다 떨어지는 돈의 몫 (짐작)


func _one(g: RefCounted) -> bool:
	g.make(3)
	return g.feed("slot", 3)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "odds":
		odds()
	else:
		times(a[2] if a.size() > 2 else "mixed", int(a[1]), int(a[3]) if a.size() > 3 else 0)
	quit()


func odds() -> void:
	seed(1)
	var g := Game.new()
	for k in D.KINDS:
		for stop in (range(1, 8) if k == "dodge" else [99]): # 꽝 피하기는 몇 칸에서 멈추는지에 따라 다르다
			var sum := 0.0
			var hit := {}
			var n := 100000
			for i in n:
				var t := {k = k, p = 100, open = [], games = Cards.make(k, 100)}
				t.open.resize(Cards.cells(k))
				t.open.fill(false)
				for q in t.open.size():
					if k == "dodge":
						if Cards.safe(t) < 0 or Cards.safe(t) >= stop:
							break
						if t.games[q].bad: t.bust = true
						else: t.safe = t.get("safe", 0) + 1
					t.open[q] = true
				var v: float = Cards.value(t)
				sum += v
				hit[v / 100] = hit.get(v / 100, 0) + 1
			var l := hit.keys()
			l.sort()
			print("%s%s: 평균 %.1f%%  " % [D.TICKET[k].n, " %d칸에서 멈춤" % stop if k == "dodge" else "", sum / n], "  ".join(l.map(func(v): return "%s배 %.2f%%" % [v, 100.0 * hit[v] / n])))
	for boost in [0, 50]:
		var g2 := Game.new()
		g2.s.cash = 1e9
		g2.s.boost.slot = boost
		g2.s.n.slot = 10
		g2.s.first.slot = 14.0
		var got := [0.0]
		g2.spilled.connect(func(_m, v, _r): got[0] += v)
		var plays := 60000
		var fed := 0
		while fed < plays:
			if g2.has_room("slot") and _one(g2):
				fed += 1
			g2.step(0.25)
			g2.s.floor = 0.0
		for i in 60:
			g2.step(0.25)
		print("슬롯 (강화 +%d%%): 평균 %.1f%%" % [boost, got[0] / plays / 100.0])


## how: mixed 이것저것 섞어서, lazy 자동화에 맡기고 가끔만 손대기, cash 행운 복권만, slot 거의 슬롯만
func one(how: String, r: int) -> Dictionary:
	seed(r)
	var g := Game.new()
	g.quick = true
	var b := Tester.new(g)
	b.into = "" if how == "cash" else "slot" if how == "slot" else "all"
	b.keep = 10.0 if how == "slot" else 100.0
	b.tickets = how != "slot"
	var dt := 0.05
	var dir := [1.0, 1.0, 1.0]
	var lane := [0.0, 0.0, 0.0, 0.0] # 크레인 세 대가 맡는 줄과 그 밖의 바닥에 떨어진 돈
	var was := 0.0
	var log_ := []
	var inc := [{}] # 자물쇠 단계마다 어디서 얼마 벌었는지 (건 돈은 빼지 않음)
	g.spilled.connect(func(m, v, _r): inc[-1][m] = inc[-1].get(m, 0.0) + v)
	g.sold.connect(func(_l, v): inc[-1].ticket = inc[-1].get("ticket", 0.0) + v)
	g.earned.connect(func(m, v): inc[-1][m] = inc[-1].get(m, 0.0) + v)
	var kind_t := 0.0
	var spent := 0.0
	var rate := [] # 5분마다 분당 번 돈 (산 것과 자물쇠 값은 빼지 않음)
	var rate_t := 0.0
	var rich := 0.0
	var ups := [] # 자물쇠를 풀 때마다 기계 강화 횟수의 합
	while g.s.locks < D.LOCKS.size() and g.s.t < 10 * 3600 and not g.s.dead:
		var s := g.s
		kind_t -= dt
		if s.t >= rate_t + 300:
			rate_t += 300
			var now: float = s.cash + s.floor + g.pots() + spent - s.borrowed
			rate.append(int((now - rich) / 5.0))
			rich = now
		if kind_t <= 0:
			kind_t = 5.0
			if s.lv.feed:
				for m in g.open_machines():
					s.send[m] = 4
					s.share[m] = {1: 25, 2: 20}.get(int(s.lv.feed), 15)
		var c := g.lock_cost()
		if s.cash >= c and s.debt > 0:
			g.repay_now()
		if s.cash >= c and g.unlock():
			spent += c
			inc.append({})
			ups.append(g.s.boost.values().reduce(func(x, y): return x + y))
			continue
		for u in D.UP: # 살 만한 것부터: 가진 돈의 절반을 넘지 않고, 자물쇠 값의 40%보다 싼 것
			var q := g.cost(u)
			if q > 0 and useful(g, u) and (s.cash >= q * 2.0 or (s.locks == 0 and s.cash >= q + 30)) and q < c * 0.4 and (how != "slot" or u.id != "brush") and not (how == "cash" and u.id.begins_with("s_")) and not (u.id == "band" and s.lv.rat) and not (u.id == "pins" and s.locks < 3):
				g.upgrade(u)
				spent += q
				log_.append("%s%d@%d" % [u.id, s.lv[u.id], s.t / 60])
				break
		if how != "lazy" or s.lv.feed == 0 or fmod(s.t, 180.0) < 45.0:
			b.step(dt)
		g.step(dt)
		if s.floor < was: # 쓸었거나 크레인이 가져갔다
			lane = [0.0, 0.0, 0.0, 0.0]
			was = 0.0
		for i in 4:
			lane[i] += (s.floor - was) * LANE[i]
		for i in s.lv.crane:
			if g.cranes[i].dir < 0 and dir[i] > 0:
				g.collect(snappedf(lane[i] + (lane[3] if i == 2 else 0.0), 10.0))
				lane[i] = 0.0
			dir[i] = g.cranes[i].dir
		was = s.floor
	return {dead = g.s.dead, t = g.s.lock_t.map(func(x): return x / 60.0), loans = g.s.loans, sold = g.s.sold, plays = g.s.plays, inc = inc, log = log_, rate = rate, ups = ups}


func times(how: String, runs: int, first := 0) -> void:
	for r in runs:
		var o := one(how, first + r + 1)
		print("RUN %s %s 대출 %d 복권 %d 판 %d 자물쇠마다 강화 %s" % [how, ("게임오버 " if o.dead else "") + " ".join(o.t.map(func(x): return "%.0f" % x)), o.loans, o.sold, o.plays, o.ups])
		if r == 0 and first == 0:
			print("LOG ", " ".join(o.log))
			print("LOG 5분마다 분당 ", o.rate)
			for q in o.inc:
				print("LOG 번 돈 ", q)


## 아직 안 열린 기계의 물건은 살 수는 있어도 사지 않는다
func useful(g, u: Dictionary) -> bool:
	match u.id:
		"feed": return g.opened(D.FEED_ORDER[mini(g.s.lv.feed, D.FEED_ORDER.size() - 1)])
		"pins": return g.opened("plinko")
	return true
