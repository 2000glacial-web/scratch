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
var food := "" ## FOOD=ramen|soju 를 주면 그 음식을 먹은 채로 잰다


func rtp(m: String, n: int, way: Variant = null) -> float:
	var g := Game.new()
	g.s.cash = 1e12
	g.s.paid = [1, 1, 1, 1, 1, 1]
	food = OS.get_environment("FOOD")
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
		g.s.full = 100.0
		if food != "": g.s.fx = {food: {t = 9.0, n = 1}}
		g.step(0.25)
	for i in 1000:
		g.step(1 / 60.0)
	return g.s.floor / (n * g.price())


func first10(m: String) -> float:
	var g := Game.new()
	g.s.cash = 1e9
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
	var draw_t := 300.0
	var curve := OS.get_environment("CURVE") != "" ## 빚 없이 얼마나 버는지만 본다
	var mark := 1500.0
	var strikes := 0
	var end := OS.get_environment("END") ## 노리는 결말: pay(기본), tunnel, boss
	var free_t := -1.0
	var tun_t := -1.0
	var dig_t := 0.0
	var digging := false
	var duels := 0
	var all_t := -1.0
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
		if curve and s.t >= mark:
			print("%d분 번 돈 %d, 가진 돈 %d, 판돈 단계 %d" % [int(mark / 60), int(g.wealth() + g.spent), int(g.wealth()), s.lv.tier])
			mark += 1500.0
			if mark > 15100.0:
				break
		if curve:
			s.clock = 10.0
		if s.lost:
			break
		if g.free_now() and free_t < 0:
			free_t = s.t
		if end == "bet" and g.goblin() and g.stake() >= D.BET_MIN:
			g.duel_start()
			while s.duel.me < 2 and s.duel.it < 2: g.duel_guess(randi() % 2 == 0)
			duels += 1
			g.duel_end()
			if s.won: break
		if g.free_now() and (end != "boss" and end != "bet" or s.t > 330 * 60):
			g.escape()
			break
		if g.guest.get("mood", "") == "me":
			g.become()
			break
		# 땅굴: 빚쟁이가 없을 때 흙 자루가 빌 때마다 판다
		if end == "tunnel" and s.tun.found:
			if tun_t < 0:
				tun_t = s.t
			if s.tun.d >= D.DEPTH and g.sneak():
				break
			if s.tun.open and not g.guest.is_empty():
				g.cover(true)
				busy = 3.0
				continue
			if s.tun.d < D.DEPTH and s.tun.room > 3.0 and g.tool() != "" and s.full > 35 and g.guest.is_empty():
				if not s.tun.open: g.cover(false)
				digging = true
			if digging:
				if s.full > 30 and g.dig(dt):
					dig_t += dt
					continue
				digging = false
				g.cover(true)
				busy = 3.0
				continue
		# 빚: 와 있으면 갚고, 넉넉하면 미리 갚는다
		var due := g.due_sum() - g.discount()
		if s.late > 0 and s.cash > s.late * 1.5:
			g.pay_late()
			busy = 3.0
			continue
		if not curve and g.can_pay() and s.cash >= due * (1.0 if s.paid.size() == D.DEBT.size() - 1 or g.guest.get("mood", "") == "wait" else 1.6):
			log_.append("%5.1f분 갚음 %d번째 %.0f (남은 돈 %.0f, %d일째)" % [s.t / 60.0, s.paid.size() + 1, due, s.cash - due, g.day()])
			g.pay_debt()
			busy = 6.0
			continue
		if g.guest.get("mood", "") == "wait" and s.cash < due and s.pot.mach + s.pot.stock > due * 0.1 and g.guest.t > 8:
			g.take_pot()
			busy = 2.0
			continue
		if g.guest.get("mood", "") == "wait" and g.guest.t < 5 and not s.delayed:
			log_.append("%5.1f분 하루 미룸 (모자람 %.0f)" % [s.t / 60.0, due - s.cash])
			g.beg()
		if s.strikes > strikes:
			strikes = s.strikes
			log_.append("%5.1f분 못 갚음 %d" % [s.t / 60.0, strikes])
		# 배
		if s.item.has("f"):
			if s.full < 75 and g.eaten() < 2: g.eat_item()
			elif not g.keep_food(): s.item = {}
			busy = 2.0
			continue
		if s.item.has("tool"):
			g.keep_tool()
			busy = 2.0
			continue
		if s.item.has("i"):
			if end == "bet":
				if s.deco.any(func(q): return q.i == s.item.i): g.sell_item()
				else: g.keep_item()
				if s.deco.size() == 8 and all_t < 0: all_t = s.t
			elif s.deco.size() < D.SHELF: g.keep_item()
			else: g.sell_item()
			busy = 2.0
			continue
		if s.full < 40 and g.eaten() < 2:
			if not s.bag.is_empty():
				g.eat_bag(0)
				busy = 1.5
				continue
			if g.guest.is_empty() and s.cash > g.price() * 4 and g.buy_food("bread"):
				busy = 4.0
				continue
		if s.t > draw_t and s.cash > g.price() * 40:
			draw_t = s.t + 240.0
			g.draw_capsule([7, 4, 7] [int(s.t / 240.0) % 3] if end == "tunnel" else [8, 4, 6][int(s.t / 240.0) % 3] if end == "bet" else [1, 4, 7][int(s.t / 240.0) % 3])
			busy = 5.0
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
			# 이대로면 모자라거나 갚을 날이 하루 안이면 강화를 멈추고 모은다
			var save: bool = not curve and (g.left() < D.DAY * 1.2 or s.paid.size() == D.DEBT.size() - 1 and g.in_danger() and g.left() < D.DAY * 2) and g.wealth() < g.due_sum() * 1.1
			if not save and g.guest.is_empty():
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
		if not only_ticket and not o.is_empty() and s.cash > keep and (s.lv.feed < 2 or s.pot.mach < g.price() * 4) and tick % 5 != 0:
			# 강화를 가장 많이 한 기계에 주로 넣고, 가끔 다른 기계도 해 본다
			var m: String = o.reduce(func(a, b): return b if s.mlv[b] > s.mlv[a] else a) if tick % 4 else o[(tick / 4) % o.size()]
			g.feed(m)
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
			busy = [1.4, 0.45, 0.25][s.lv.brush] / g.reach()
	print("결말 %s (다 갚음 %d분, 타일 %d분, 판 시간 %d분, 깊이 %d) 못갚음 %d 기절 %d %.0f분, 복권 %d장, 판수 %d, cash %.0f, tier %d" % ["없음" if g.s.end == "" else g.s.end, free_t / 60, tun_t / 60, dig_t / 60, g.s.tun.d, g.s.strikes, g.s.faints, g.s.t / 60.0, g.s.sold, g.s.plays, g.s.cash, g.s.lv.tier])
	if end == "bet":
		print("결말+ 장신구 다 모음 %d분, 내기 %d번" % [all_t / 60, duels])
	if OS.get_cmdline_user_args().size() > 3:
		print("\n".join(log_))
