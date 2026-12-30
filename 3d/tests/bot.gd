extends SceneTree
## 화면 없이 봇이 게임을 해 보고 기계마다 평균 회수율과 클리어 시간을 잰다.
## godot --headless --path 3d -s res://tests/bot.gd -- <rtp|play|ticket> <횟수>

const Game := preload("res://scripts/game.gd")
const D := preload("res://scripts/data.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var what: String = a[0] if a.size() else "play"
	var n := int(a[1]) if a.size() > 1 else 3
	if a.size() > 2 and a[2].is_valid_int():
		seed(int(a[2]))
	var only: Array = [a[2]] if a.size() > 2 and a[2] in D.PLAY else D.PLAY
	match what:
		"rtp":
			var v := 0.0
			for z in D.PRIZE:
				v += z[0] * z[1]
			print("ticket %.3f  hit %.3f" % [v, D.PRIZE.reduce(func(q, z): return q + z[1], 0.0)])
			for m in only:
				match m:
					"push":
						print("push: tests/push.gd로 잰다")
					"plinko":
						for k in 6:
							print("plinko %s %.3f" % [["3칸", "5칸", "7칸", "9칸 낮음", "9칸 보통", "9칸 높음"][k], rtp(m, n * [1, 1, 1, 1, 1, 3][k], k)])
					"slot":
						for u in [{}, {s_swap = 5}, {s_wild = 3}, {s_hold = 1}, {s_hold = 3}, {s_combo = 2}, {s_devil = 3}, {s_swap = 2, s_wild = 1, s_devil = 1}, {s_swap = 5, s_wild = 3, s_hold = 3, s_combo = 2, s_devil = 3}]:
							print("slot %s %.3f" % [u, rtp(m, n, u)])
					"wheel":
						for w in [Array(D.RED), range(1, 13), range(1, 7), [1, 2, 4, 5], [1, 2, 3], [7, 10], [7]]:
							print("wheel %s %.3f" % [D.bet_name(w), rtp(m, n * 18 / w.size(), w)])
					_:
						print(m, " %.3f" % rtp(m, n))
		"first":
			for m in only:
				var low := 999.0
				for i in n:
					low = minf(low, first10(m))
				print("first10 ", m, " worst net payout /10: %.2f" % low)
		_:
			for i in n:
				play(what == "ticket")
	quit()


## way: 구슬은 위험도, 룰렛은 건 숫자, 동전 밀기는 넣는 자리
func rtp(m: String, n: int, way: Variant = null) -> float:
	var g := Game.new()
	g.s.cash = 1e12
	g.unlock(m)
	g.s.n[m] = 100
	if m == "plinko":
		g.s.lv.pins = mini(way, 4) if way < 3 else 4
		g.s.risk = maxi(0, way - 3)
	if m == "slot": g.s.lv.merge(way, true)
	if m == "wheel": g.s.wager = way
	var fed := 0
	while fed < n:
		if g.feed(m, true):
			g.s.cash += g.price()
			fed += 1
		g.s.pot.mach = 1e12
		g.step(0.25)
	for i in 1000:
		g.step(1 / 60.0)
	return g.s.floor / (n * g.price())


func first10(m: String) -> float:
	var g := Game.new()
	g.s.cash = 1e9
	g.unlock(m)
	var fed := 0
	for i in 6000:
		if fed < 10 and i % 40 == 0 and g.feed(m):
			fed += 1
		g.step(1 / 60.0)
	return g.s.floor / (10.0 * g.price())


## 보통 사람 흉내: 행동마다 시간이 걸리고, 살 수 있는 것 가운데 본전을 빨리 뽑는 것부터 산다
func play(only_ticket := false) -> void:
	var g := Game.new()
	g.quick = true
	g.quick_rtp = 1.1
	var busy := 0.0
	var log_ := []
	var last := 0.0
	var tick := 0
	var sweep := 0.0
	var dt := 0.1
	var limit := 3600.0 * (40 if only_ticket else 9)
	while not g.s.won and g.s.t < limit:
		g.step(dt)
		var s := g.s
		if s.lv.crane:
			sweep += dt
			if sweep > D.CRANE_TIME[s.lv.crane] * 1.46:
				sweep = 0.0
				g.collect(s.floor)
		busy -= dt
		if busy > 0:
			continue
		tick += 1
		if s.cash >= D.GOAL:
			g.escape()
			break
		if not s.item.is_empty():
			if s.deco.size() < D.SHELF: g.keep_item()
			else: g.sell_item()
			busy = 2.0
			continue
		if not s.lv.crane and s.floor > (g.price() * 6 if s.cash > g.price() * 2 else 0):
			g.collect(s.floor)
			busy = 3.0
			continue
		if not s.lv.rat and (s.pile.size() >= 3 or (s.cash < g.price() and s.cur.is_empty() and not s.pile.is_empty())):
			while not s.pile.is_empty():
				g.sell_top()
				busy += 1.6
			continue
		if s.tier > 0 and s.cash < g.price() * 4:
			g.set_tier(-1)
		elif s.tier < s.lv.tier and s.cash > D.PRICE[s.tier + 1] * 12:
			g.set_tier(1)
		var keep: float = g.price() * 5
		var did := ""
		if not only_ticket:
			for m in ["push", "slot", "gacha", "plinko", "stock", "wheel"]:
				if not s.on.has(m):
					if s.cash >= D.M[m].c + keep and g.unlock(m):
						did = m
					break
			if did == "":
				var best := ""
				var bc := 1e18
				for m in g.open_machines():
					var c := g.up_cost(m)
					if c > 0 and c < bc:
						bc = c
						best = m
				for u in D.UP:
					var c := g.cost(u)
					if g.locked(u.id) != "": continue
					if u.id == "feed" and g.open_machines().size() < 2: continue
					# 판돈과 투입기는 모든 기계의 벌이를 키우므로 비싸도 먼저 산다
					if c > 0 and c < bc * (2.5 if u.id in ["brush", "tier", "feed"] else 0.8 if u.id == "kind" else 1.6 if not u.id.begins_with("s_") and u.id != "pins" else 1.0):
						bc = c
						best = u.id
				# 목표가 가까우면 모은다
				if best != "" and s.cash >= bc + keep and bc < D.GOAL * 0.35:
					if s.mlv.has(best):
						g.upgrade_machine(best)
					else:
						g.upgrade(D.UP.filter(func(q): return q.id == best)[0])
					did = best + str(s.mlv.get(best, s.lv.get(best, 0)))
		if did != "":
			log_.append("%5.1f분 %s" % [s.t / 60.0, did])
			busy = 4.0
			continue
		# 기계에 손으로 넣기와 복권 긁기를 번갈아 한다
		var o := g.open_machines()
		if not only_ticket and not o.is_empty() and s.cash > keep and (s.lv.feed < 2) and tick % 5 != 0:
			g.feed(o[tick % o.size()])
			busy = 1.4
			continue
		if g.ticket_done():
			g.stack_ticket()
			busy = 0.7
		elif s.cur.is_empty():
			if s.lv.tier >= 5 and s.lv.feed >= 3 and not only_ticket:
				busy = 5.0 # 후반에는 구경하는 시간이 많다
			else:
				g.buy("cash" if tick % 7 or s.lv.kind == 0 else "mach")
				busy = 1.0
		else:
			g.open_game(s.cur.open.find(false))
			busy = [1.4, 0.45, 0.25][s.lv.brush]
	print("escape=%s %.0f분, 복권 %d장, 판수 %d, cash %.0f, tier %d" % [g.s.won, g.s.t / 60.0, g.s.sold, g.s.plays, g.s.cash, g.s.lv.tier])
	if OS.get_cmdline_user_args().size() > 3:
		print("\n".join(log_))
