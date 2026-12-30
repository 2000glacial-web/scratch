extends RefCounted
## 게임 규칙. 그림과 소리는 모르고, 일어난 일을 signal로 알려 준다.

const D := preload("res://scripts/data.gd")

signal sfx(name: String)
signal said(text: String, seconds: float)
signal popped(text: String, where: String, good: bool)
signal spilled(m: String, v: float, big: bool) ## 기계에서 돈이 바닥으로 쏟아짐
signal earned(where: String, v: float) ## 돈더미로 바로 들어온 돈
signal boomed(flash: float, shake: float)
signal ticket_changed ## 테이블 위 복권이 바뀜
signal pile_changed
signal sold(list: Array, v: float) ## 복권을 판매기에 넣음 (여러 장이면 묶음)
signal game_opened(i: int)
signal item_ready
signal shelf_changed
signal bought(id: String)
signal escaped

var s := {} ## 저장되는 상태

## 저장되지 않는 진행 중 상태
var hot := ""
var hot_t := 0.0
var next_hot := 90.0
var stock_t := 0.0
var feed_t := 0.0
var turn := 0
var reel: Array = [4, 0, 18] ## 릴마다 가운데 줄에 멈춘 칸
var won_lines: Array = [] ## 방금 맞은 줄 (D.LINES의 번호)
var spin := {}
var slot_q := []
var balls: Array[Dictionary] = []
var lit := {k = 0, t = 0.0}
var wheel := {}
var wheel_q := []
var wheel_a := 0.0 ## 룰렛 판의 각도
var ball_a := 0.0 ## 구슬의 각도
var last_num := -1
## 동전 밀기: 떨어뜨릴 동전, 내려올 보상, 도는 중인지, 꽉 찼는지, 방금 떨어진 동전 수. 물리는 pusher.gd가 맡는다
var pusher := {q = 0, prize = 0, live = false, full = false, won = 0, t = 0.0}
var push_wait := 0.0
var cap := {}
var hold_pile := false ## 더미의 복권을 손으로 끄는 동안 쥐를 멈춘다
var hand := [] ## 더미에서 집어 손에 들고 있는 복권
var rat := {} ## {t}
var crane := {x = 0.0, dir = 1.0} ## 복도 위 위치 0~1
var quick := false ## 시험용: 동전 밀기를 평균값으로 빠르게 계산
var quick_rtp := 1.0
var quiet := {} ## 자동으로 넣은 판은 소리를 줄인다


func _init() -> void:
	reset()


static func fresh() -> Dictionary:
	var px := []
	for i in 90:
		px.append(100.0)
	return {
		v = 1, cash = D.START, floor = 0.0, t = 0.0, on = {},
		lv = {brush = 0, tier = 0, band = 0, kind = 0, rat = 0, crane = 0, feed = 0, bot = 0, pins = 0, s_swap = 0, s_wild = 0, s_hold = 0, s_combo = 0, s_devil = 0},
		mlv = {push = 0, plinko = 0, wheel = 0, slot = 0},
		tier = 0, n = {push = 0, plinko = 0, wheel = 0, slot = 0}, first = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0},
		gauge = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0},
		ratio = {mach = 40, stock = 0}, pot = {mach = 0.0, stock = 0.0}, off = {},
		q = [], cur = {}, pile = [], made = 0, dry = 0, shard = 0, buff = {}, up = 0, up_t = 0.0, px = px, lp = 0.0, sh = 0.0, inv = 0.0,
		won = false, plays = 0, sold = 0, best = 0.0, broke = 0.0, deco = [], deck = {}, hold_n = 0, devil = 0, wager = Array(D.RED), risk = 1, item = {},
	}


func reset() -> void:
	s = fresh()
	hot = ""
	hot_t = 0.0
	next_hot = 90.0
	stock_t = 0.0
	feed_t = 0.0
	spin = {}
	slot_q = []
	wheel_q = []
	won_lines = []
	wheel = {}
	cap = {}
	rat = {}
	balls = []
	pusher = {q = 0, prize = 0, live = false, full = false, won = 0, t = 0.0}
	hold_pile = false
	hand = []
	push_wait = 0.0
	ticket_changed.emit()
	pile_changed.emit()
	shelf_changed.emit()


# ───────── 계산 ─────────
func price() -> int:
	return D.PRICE[s.tier]


func cost(u: Dictionary) -> int:
	return u.cost[s.lv[u.id]] if s.lv[u.id] < u.cost.size() else -1


## 아직 살 수 없는 까닭. 살 수 있으면 ""
func locked(id: String) -> String:
	if id == "bot" and not s.on.has("stock"):
		return "주식 모니터를 먼저 켜야 해요"
	if id == "kind":
		if s.lv.kind == 0 and open_machines().is_empty():
			return "기계를 하나 열면 살 수 있어요"
		if s.lv.kind == 1 and not s.on.has("stock"):
			return "주식 모니터를 먼저 켜야 해요"
	if id.begins_with("s_") and not s.on.has("slot"):
		return "슬롯머신을 먼저 열어야 해요"
	if id == "pins" and not s.on.has("plinko"):
		return "구슬 배수를 먼저 열어야 해요"
	return ""


## 구슬 판의 지금 배수
func way() -> Dictionary:
	return D.PIN[s.lv.pins] if s.lv.pins < 3 else D.RISK[s.risk if s.lv.pins > 3 else 1]


func strips() -> Array:
	return D.strips(s.lv.s_swap, s.lv.s_wild)


func up_cost(m: String) -> int:
	if s.mlv[m] >= D.MAX_LV:
		return -1
	var c: float = D.M[m].up * pow(D.LV_COST, s.mlv[m])
	var r := pow(10.0, maxf(0.0, floorf(log(c) / log(10.0)) - 1.0))
	return int(roundf(c / r) * r)


func stock() -> float:
	return 100.0 * exp(s.lp)


func bonus(m: String) -> float:
	var a := 1.0
	for d in s.deco:
		var k: Dictionary = D.DECO[d.i]
		if k.m == m or k.m == "all":
			a += k.b
	if s.mlv.has(m):
		a *= D.level_mult(s.mlv[m])
	return a


func buff(m: String) -> int:
	return s.buff[m].n if s.buff.has(m) else 0


## 기계 복권으로 얻은 강화: 상금이 단계마다 +30%
func _take_buff(m: String) -> float:
	if not s.buff.has(m):
		return 1.0
	var a: float = 1.0 + 0.3 * s.buff[m].n * (2.0 if hot == m else 1.0)
	s.buff[m].left -= 1
	if s.buff[m].left <= 0:
		s.buff.erase(m)
	return a


func open_machines() -> Array:
	return D.PLAY.filter(func(m): return s.on.has(m))


func ticket_done(t: Dictionary = s.cur) -> bool:
	return not t.is_empty() and not t.open.has(false)


func ticket_value(t: Dictionary) -> float:
	var a := 0.0
	for i in t.games.size():
		if t.open[i]:
			a += t.games[i].v
	return a * bonus("ticket")


func _say(text: String, seconds := 3.5) -> void:
	said.emit(text, seconds)


# ───────── 복권: 게임 6개, 그림 2개가 같으면 당첨 ─────────
func _prize(p: int, least := 0) -> float:
	while true:
		var r := randf()
		for z in D.PRIZE:
			r -= z[1]
			if r < 0:
				if z[0] >= least:
					return z[0] * p
				break
		if least == 0:
			return 0.0
	return 0.0


func _make_games(k: String, p: int, gold: bool) -> Array:
	var wins := []
	if k == "cash":
		var v := _prize(p, 2 if gold else 0)
		if s.made == 0:
			v = p * 2.0
		elif s.made == 2:
			v = p * 5.0
		if v == 0 and s.dry >= (1 if s.on.is_empty() else 3): # 꽝은 세 장까지만, 첫 기계를 열기 전에는 한 장까지만 이어진다
			v = p * 1.0 if randf() < 0.6 else p * 2.0
		s.dry = 0 if v > 0 else s.dry + 1
		if v > 0:
			wins.append({t = "won", v = v})
	elif k == "stock":
		var r := randf()
		if gold:
			wins = [{t = "up", v = 0.0}, {t = "up", v = 0.0}]
		elif r < 0.55:
			wins.append({t = "up", v = 0.0})
		elif r < 0.65:
			wins.append({t = "down", v = 0.0})
		if randf() < 0.45:
			wins.append({t = "won", v = p * 1.0})
	else:
		if gold or randf() < 0.6:
			wins.append({t = "buff", m = open_machines().pick_random(), v = 0.0})
		if gold:
			wins.append({t = "buff", m = open_machines().pick_random(), v = 0.0})
		if randf() < 0.45:
			wins.append({t = "won", v = p * 1.0})
	var pics: Array = D.PICS[k]
	var out := []
	for i in 6:
		var g: Dictionary
		if i < wins.size():
			g = wins[i]
			var pic: int = pics.pick_random()
			if g.t == "up":
				pic = pics[0]
			elif g.t == "down":
				pic = pics[1]
			g.a = pic
			g.b = pic
		else:
			g = {t = "x", v = 0.0, a = pics.pick_random(), b = 0}
			g.b = pics[(pics.find(g.a) + 1 + randi() % (pics.size() - 1)) % pics.size()]
			var show := randf()
			if k == "stock" and show < 0.6:
				g.look = "up"
			elif k == "mach" and show < 0.6:
				g.look = "buff"
				g.m = D.PLAY.pick_random()
			else:
				g.look = "won"
				g.lv = p * [1, 2, 5, 20, 100, 1000].pick_random()
		out.append(g)
	out.shuffle()
	return out


func buy(k: String) -> bool:
	if s.won:
		return false
	var p := price()
	if k == "stock" and s.lv.kind < 2:
		_say("주식 복권은 오른쪽 상점에서 들여와요")
		sfx.emit("no")
		return false
	if k == "mach" and s.lv.kind < 1:
		_say("기계 복권은 오른쪽 상점에서 들여와요")
		sfx.emit("no")
		return false
	if s.q.size() + (0 if s.cur.is_empty() else 1) >= 10:
		_say("복권이 너무 많아요. 먼저 긁어요")
		return false
	if s.cash < p:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	s.cash -= p
	var gold: bool = s.shard >= 10
	if gold:
		s.shard -= 10
	s.q.append({k = k, p = p, gold = gold, open = [false, false, false, false, false, false], games = _make_games(k, p, gold)})
	s.made += 1
	sfx.emit("buy")
	next_ticket()
	return true


## 다 긁은 복권은 옆에 쌓고 다음 복권을 놓는다
func next_ticket() -> void:
	if ticket_done() and not s.q.is_empty():
		stack_ticket()
		return
	if s.cur.is_empty() and not s.q.is_empty():
		s.cur = s.q.pop_front()
	ticket_changed.emit()


func stack_ticket() -> void:
	if not ticket_done():
		return
	s.pile.append(s.cur)
	s.cur = {}
	sfx.emit("paper")
	pile_changed.emit()
	next_ticket()


func open_game(i: int) -> void:
	var t: Dictionary = s.cur
	if t.is_empty() or t.open[i]:
		return
	t.open[i] = true
	var g: Dictionary = t.games[i]
	game_opened.emit(i)
	match g.t:
		"x":
			sfx.emit("blank")
		"won":
			var m: float = g.v / t.p
			sfx.emit("jack" if m >= 100 else "big" if m >= 5 else "hit")
			popped.emit("+" + D.won(g.v * bonus("ticket")), "ticket", true)
			if m >= 20:
				boomed.emit(1.0, 0.5)
		"up":
			s.up = mini(5, s.up + (2 if hot == "stock" else 1))
			s.up_t = 25.0
			sfx.emit("up")
			popped.emit("주가 상승!", "ticket", true)
		"down":
			s.up = maxi(0, s.up - 1)
			s.lp -= 0.14
			sfx.emit("down")
			popped.emit("폭락!", "ticket", false)
		"buff":
			s.buff[g.m] = {n = mini(5, buff(g.m) + 1), left = 15}
			sfx.emit("up")
			popped.emit("%s 상금 +30%%" % D.M[g.m].n, "ticket", true)
	if ticket_done() and not t.games.any(func(q): return q.t != "x"):
		s.shard = mini(20, s.shard + 1)
		if s.shard == 10:
			_say("꽝 복권 10장! 다음 복권은 황금 복권이에요", 5)


## 긁은 복권을 판매기에 넣는다. 여러 장이면 한 묶음으로 판다
func sell(list: Array) -> void:
	if list.is_empty():
		return
	var v := 0.0
	for t in list:
		v += ticket_value(t)
	s.sold += list.size()
	s.cash += v
	sold.emit(list, v)
	pile_changed.emit()


## 더미에서 복권을 집는다. 고무줄이 있으면 더미를 통째로 집는다
func grab() -> void:
	if not hand.is_empty() or s.pile.is_empty():
		return
	if s.lv.band:
		hand = s.pile
		s.pile = []
	else:
		hand = [s.pile.pop_back()]
	hold_pile = true
	pile_changed.emit()


## 손에 든 복권을 판매기에 넣거나(sell_it) 더미에 되돌린다
func let_go(sell_it: bool) -> void:
	var list := hand
	hand = []
	hold_pile = false
	if sell_it:
		sell(list)
	else:
		s.pile.append_array(list)
		pile_changed.emit()


func sell_current() -> void:
	if not ticket_done():
		return
	var t: Dictionary = s.cur
	s.cur = {}
	sell([t])
	next_ticket()


func sell_top() -> void:
	grab()
	let_go(true)


# ───────── 돈 ─────────
## 바닥에서 구석으로 모은 돈을 받는다. 투입기가 있으면 비율대로 나눈다
func collect(v: float) -> void:
	v = minf(v, s.floor)
	if v <= 0:
		return
	s.floor -= v
	var w := v
	if s.lv.feed:
		var a: float = v * s.ratio.mach / 100.0
		s.pot.mach += a
		w -= a
	if s.lv.bot:
		var a: float = v * s.ratio.stock / 100.0
		s.pot.stock += a
		w -= a
	s.cash += w


func ratio_rest() -> int:
	return 100 - s.ratio.mach - (s.ratio.stock if s.lv.bot else 0)


func change_ratio(k: String, d: int) -> void:
	if d > 0 and ratio_rest() < d:
		return
	s.ratio[k] = clampi(s.ratio[k] + d, 0, 100)
	sfx.emit("buy")


func take_pot() -> void:
	s.cash += s.pot.mach + s.pot.stock
	s.pot = {mach = 0.0, stock = 0.0}
	sfx.emit("cash")


func upgrade(u: Dictionary) -> bool:
	var c := cost(u)
	if c < 0:
		return false
	if locked(u.id) != "":
		_say(locked(u.id))
		sfx.emit("no")
		return false
	if s.cash < c:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	s.cash -= c
	s.lv[u.id] += 1
	if u.id == "tier":
		s.tier = s.lv.tier
	sfx.emit("big")
	_say("새 복권이 들어왔어요! 판매기에서 살 수 있어요" if u.id == "kind" else u.n + "! 이제 판돈이 %s이에요" % D.won(price()) if u.id == "tier" else (D.BRUSH_NAME[s.lv.brush] + "(으)로 바꿨어요" if u.id == "brush" else u.n + " 설치!"))
	bought.emit(u.id)
	return true


func set_tier(d: int) -> void:
	s.tier = clampi(s.tier + d, 0, s.lv.tier)
	sfx.emit("buy")


func upgrade_machine(m: String) -> bool:
	var c := up_cost(m)
	if c < 0 or not s.on.has(m):
		return false
	if s.cash < c:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	s.cash -= c
	s.mlv[m] += 1
	var big: bool = s.mlv[m] % 5 == 0
	sfx.emit("jack" if big else "big")
	boomed.emit(0.8 if big else 0.2, 0.0)
	_say("%s 상금이 %s배로 커졌어요!" % [D.M[m].n, "1.25" if big else "1.1"])
	bought.emit(m)
	return true


func unlock(m: String) -> bool:
	if s.on.has(m):
		return false
	var c: int = D.M[m].c
	if s.cash < c:
		_say("%s: %s 모으면 열려요" % [D.M[m].n, D.won(c)])
		sfx.emit("no")
		return false
	s.cash -= c
	s.on[m] = true
	sfx.emit("jack")
	boomed.emit(0.8, 0.0)
	_say("손잡이를 눌러 뽑아요" if m == "gacha" else "모니터를 누르면 크게 보여요" if m == "stock" else "돈더미에서 돈을 집어 %s에 넣어 봐요!" % D.M[m].n, 6)
	bought.emit(m)
	return true


## 탈출문을 연다
func escape() -> bool:
	if s.won:
		return false
	if s.cash < D.GOAL:
		_say("탈출하려면 %s이 필요해요" % D.won(D.GOAL), 5)
		sfx.emit("no")
		return false
	s.cash -= D.GOAL
	s.won = true
	sfx.emit("jack")
	boomed.emit(2.0, 0.0)
	escaped.emit()
	return true


# ───────── 기계 공통 ─────────
func has_room(m: String) -> bool:
	match m:
		"push": return pusher.q < 5 and not pusher.full
		"plinko": return balls.size() < 6
		"wheel": return wheel_q.size() < 4
	return slot_q.size() < 6


## 판돈 한 번 넣기. auto는 투입기가 넣을 때
## at은 동전 밀기에서 동전을 넣은 가로 자리(0~160). 안 주면 아무 데나 떨어진다
func feed(m: String, auto := false, at := -1.0) -> bool:
	var p := price()
	if not s.on.has(m) or not has_room(m):
		return false
	if auto:
		if s.pot.mach < p:
			return false
		s.pot.mach -= p
	else:
		if s.cash < p:
			return false
		s.cash -= p
	s.plays += 1
	s.n[m] += 1
	if not auto or randf() < 0.3:
		sfx.emit("coin")
	var b := {p = p, b = _take_buff(m)}
	match m:
		"push":
			pusher.q += 1
			s.gauge.push += 1.0
			if s.gauge.push >= D.GAUGE.push:
				s.gauge.push = 0.0
				if not quick:
					pusher.prize += 1
					popped.emit("보상!", "push", true)
			if s.n.push == D.FIRST:
				push_wait = 7.0
		"plinko":
			var k := 0
			var path := []
			var w := way()
			var rows: int = w.b.size() - 1
			for i in rows:
				path.append(randi() % 2)
				k += path[i]
			var m_: float = w.b[k]
			if _full("plinko"):
				path.fill(randi() % 2) # 양 끝 칸으로
				k = path[0] * rows
				m_ = w.b[k]
			elif m_ < 1.0:
				s.gauge.plinko += w.g
			_note("plinko", m_)
			b.merge({path = path, t = 0.0, row = 0, k = k, m = m_, lack = maxf(0.0, D.FIRST_SUM - s.first.plinko) if s.n.plinko == D.FIRST else 0.0})
			balls.append(b)
		"wheel":
			b.bet = s.wager.duplicate()
			wheel_q.append(b)
		"slot":
			b.auto = auto
			b.no = s.n.slot
			slot_q.append(b)
	return true


## 게이지가 가득 찼으면 비우고 큰 당첨을 준다
func _full(m: String) -> bool:
	if s.gauge[m] < D.GAUGE[m]:
		return false
	s.gauge[m] = 0.0
	_big(m)
	return true


func _big(m: String) -> void:
	boomed.emit(0.5, 0.2)
	sfx.emit("up")
	popped.emit("게이지 폭발!", m, true)


## 새 기계의 첫 10번이 합쳐서 이득이 되도록, 모자라면 이번 판을 당첨으로 바꾼다
func _owed(m: String, mult: float, n: int = s.n[m]) -> bool:
	if n > D.FIRST or mult >= 3.0:
		return false
	var sum: float = s.first[m] + mult
	return (n == 3 and sum < 4.0) or (n == D.FIRST and sum < D.FIRST_SUM)


func _note(m: String, mult: float, n: int = s.n[m]) -> void:
	if n <= D.FIRST:
		s.first[m] += mult


## 기계가 돈을 바닥에 쏟는다
func pay(m: String, v: float) -> void:
	v = roundf(v * bonus(m))
	if v <= 0:
		return
	s.floor += v
	s.best = maxf(s.best, v)
	popped.emit("+" + D.won(v), m, true)
	spilled.emit(m, v, v >= price() * 8 * bonus(m))


# ───────── 동전 밀기 ─────────
## 앞으로 떨어진 동전 n개. 값은 떨어질 때의 판돈으로 계산한다
func coins_fell(n: int) -> void:
	pusher.won += n


func _step_push(dt: float) -> void:
	if not s.on.has("push"):
		return
	if push_wait > 0 and pusher.q == 0:
		push_wait -= dt
		if push_wait <= 0 and s.first.push < D.FIRST_SUM: # 첫 10번 보장
			var lack: float = D.FIRST_SUM - s.first.push
			s.first.push = D.FIRST_SUM
			sfx.emit("big")
			popped.emit("첫 손님 보너스!", "push", true)
			pay("push", lack * price())
	if quick:
		if pusher.q > 0:
			s.floor += price() * quick_rtp * bonus("push") * pusher.q
			_note("push", quick_rtp * pusher.q)
			pusher.q = 0
		return
	pusher.t -= dt
	if pusher.won > 0 and pusher.t <= 0: # 잇달아 떨어진 동전은 모아서 쏟는다
		pusher.t = 0.25
		var v := float(pusher.won)
		pusher.won = 0
		_note("push", v)
		sfx.emit("big" if v >= 5 else "clink")
		pay("push", v * price())


# ───────── 구슬 배수 ─────────
func _step_balls(dt: float) -> void:
	lit.t -= dt
	for i in range(balls.size() - 1, -1, -1):
		var b := balls[i]
		b.t += dt
		var rows: int = b.path.size()
		var hop: float = D.HOP[rows]
		var r := int(b.t / hop)
		if r > b.row and r <= rows:
			b.row = r
			sfx.emit("peg")
		if b.t < hop * (rows + 1):
			continue
		balls.remove_at(i)
		var m: float = b.m
		lit = {k = b.k, t = 0.6}
		if m >= 5:
			boomed.emit(0.6, 0.2)
		sfx.emit("jack" if m >= 5 else "hit" if m >= 1.3 else "blank")
		pay("plinko", b.p * m * b.b)
		if b.lack > 0:
			sfx.emit("big")
			popped.emit("첫 손님 보너스!", "plinko", true)
			pay("plinko", b.p * b.lack)


# ───────── 룰렛 ─────────
func _step_wheel(dt: float) -> void:
	if wheel.is_empty():
		wheel_a = fmod(wheel_a + dt * 0.5, TAU)
		if wheel_q.is_empty():
			if last_num >= 0:
				ball_a += dt * 0.5
			return
		var b: Dictionary = wheel_q.pop_front()
		var num := randi() % 37
		var bm := D.bet_mult(b.bet)
		var hit: bool = num in b.bet
		var m := bm if hit else 0.5 if num == 0 and b.bet.size() == 18 else 0.0 # 0이 나오면 1대 1 내기는 절반을 돌려준다
		b.big = _full("wheel")
		if b.big or _owed("wheel", m):
			num = b.bet.pick_random()
			m = maxf(bm, 10.0) if b.big else maxf(bm, D.FIRST_SUM - s.first.wheel if s.n.wheel == D.FIRST else 5.0)
		elif m < 1.0: # 어디에 걸어도 게이지의 값어치가 비슷하게
			s.gauge.wheel += 4.6 / (maxf(bm, 10.0) * (1.0 - b.bet.size() / 37.0))
		_note("wheel", m)
		b.merge({num = num, m = m, t = 0.0, from = ball_a})
		wheel = b
		return
	wheel.t += dt
	wheel_a = fmod(wheel_a + dt * 1.2, TAU)
	var u := minf(1.0, wheel.t / D.WHEEL_T)
	var goal: float = wheel_a + D.RING.find(wheel.num) * TAU / 37.0
	var back := pow(1.0 - u, 2.2) * TAU * 5.0
	var old := ball_a
	ball_a = goal + back # 공은 판과 반대로 돈다
	if u > 0.55 and floori(old * 3) != floori(ball_a * 3):
		sfx.emit("peg")
	if wheel.t >= D.WHEEL_T + 0.4:
		var w := wheel
		wheel = {}
		last_num = w.num
		if w.m > 0:
			if w.m >= 10:
				boomed.emit(0.8, 0.3)
			sfx.emit("jack" if w.m >= 10 else "hit")
			pay("wheel", w.p * w.m * w.b)
		else:
			sfx.emit("blank")


# ───────── 슬롯머신 ─────────
## 멈춘 자리에서 맞은 줄과 배수. 만능 그림은 어떤 그림과도 맞는다
static func slot_eval(st: Array, at: Array) -> Dictionary:
	var m := 0.0
	var hit := []
	var near := false
	for i in D.LINES.size():
		var q := D.WILD
		var odd := 0 # 첫 그림과 다른 그림의 수
		var c := []
		for r in 3:
			c.append(st[r][posmod(at[r] + D.LINES[i][r] - 1, D.REEL_LEN)])
			if c[r] != D.WILD:
				if q == D.WILD:
					q = c[r]
				elif c[r] != q:
					odd += 1
		if odd == 0:
			hit.append(i)
			m += D.SLOT_PAY[q]
		elif c[0] == c[1] or c[1] == c[2] or c[0] == c[2] or D.WILD in c:
			near = true
	return {m = m, hit = hit, near = near}


## 고른 그림이 한 줄에 셋 나오는 자리
static func slot_line(st: Array, q: int) -> Array:
	var ln: Array = D.LINES.pick_random()
	return range(3).map(func(r):
		var on := range(D.REEL_LEN).filter(func(i): return st[r][i] == q)
		return posmod(on.pick_random() - ln[r] + 1, D.REEL_LEN))


## 릴 하나만 다시 돌릴 때 평균이 가장 좋은 릴
static func best_reel(st: Array, at: Array) -> int:
	var best := 0
	var top := -1.0
	for r in 3:
		var sum := 0.0
		var a := at.duplicate()
		for i in D.REEL_LEN:
			a[r] = i
			sum += slot_eval(st, a).m
		if sum > top:
			top = sum
			best = r
	return best


## 붙잡기: i번 릴만 다시 돌린다
func hold_pick(i: int) -> void:
	if spin.is_empty() or not spin.has("wait"):
		return
	spin.erase("wait")
	spin.at[i] = randi() % D.REEL_LEN
	spin.ends[i] = spin.t + 1.1
	spin.end = spin.t + 1.3
	spin.stop = 2
	spin.held = i
	s.hold_n = D.HOLD[s.lv.s_hold]
	sfx.emit("spin")


func _step_slot(dt: float) -> void:
	if not spin.is_empty():
		spin.t += dt
		if spin.has("wait"): # 붙잡을지 기다린다. 자동이거나 오래 두면 알아서 고른다
			spin.wait -= dt
			if spin.wait <= 0:
				hold_pick(best_reel(spin.st, spin.at))
			return
		var stop: int = spin.ends.filter(func(e): return spin.t >= e).size()
		if stop > spin.stop:
			spin.stop = stop
			sfx.emit("stop")
		if spin.t < spin.end:
			return
		var w := spin
		var r := slot_eval(w.st, w.at)
		if r.m == 0 and r.near and not w.has("held") and s.lv.s_hold and s.hold_n <= 0:
			w.wait = 0.6 if w.auto else 6.0
			sfx.emit("up")
			return
		spin = {}
		reel = w.at
		won_lines = r.hit
		var m: float = r.m * clampi(r.hit.size(), 1, D.COMBO[s.lv.s_combo])
		_note("slot", m, w.no)
		if w.no == D.FIRST and s.first.slot < D.FIRST_SUM:
			sfx.emit("big")
			popped.emit("첫 손님 보너스!", "slot", true)
			pay("slot", w.p * (D.FIRST_SUM - s.first.slot))
		if m == 0:
			s.gauge.slot += 1.0
			return
		if r.hit.size() > 1 and s.lv.s_combo:
			popped.emit("%d줄! %d배" % [r.hit.size(), mini(r.hit.size(), D.COMBO[s.lv.s_combo])], "slot", true)
		if w.twice:
			m *= 2.0
		if m >= 50:
			boomed.emit(1.5, 0.6)
			_say("대박! %s배 당첨!" % D.comma(int(m)), 6)
		sfx.emit("jack" if m >= 10 else "hit" if m > 1 else "clink")
		pay("slot", w.p * m * w.b)
	elif not slot_q.is_empty():
		var b: Dictionary = slot_q.pop_front()
		var st := strips()
		var at := [randi() % D.REEL_LEN, randi() % D.REEL_LEN, randi() % D.REEL_LEN]
		var m: float = slot_eval(st, at).m
		b.twice = s.devil > 0
		if s.devil > 0:
			s.devil -= 1
		s.hold_n = maxi(0, s.hold_n - 1)
		if _full("slot"):
			at = slot_line(st, D.PIG)
			s.devil = D.DEVIL[s.lv.s_devil]
		elif _owed("slot", m, b.no):
			at = slot_line(st, D.PIG if b.no >= D.FIRST else D.CLOVER)
		won_lines = []
		b.merge({st = st, at = at, t = 0.0, stop = 0, ends = [1.0, 1.5, 2.1], end = 2.3})
		spin = b
		sfx.emit("spin")


# ───────── 뽑기와 장신구 ─────────
func gacha_cost() -> int:
	return price() * 3


func draw_capsule(at := 0) -> void:
	if not s.on.has("gacha") or not cap.is_empty() or not s.item.is_empty():
		return
	var c := gacha_cost()
	if s.cash < c:
		_say("뽑기는 한 번에 %s이에요" % D.won(c))
		sfx.emit("no")
		return
	s.cash -= c
	var r := randf()
	var g := 0 if r < 0.6 else 1 if r < 0.92 else 2
	var pool := range(D.DECO.size()).filter(func(i): return D.DECO[i].g == g)
	cap = {t = 0.0, at = at, it = {i = pool.pick_random(), v = price() * D.DECO_VALUE[g]}}
	sfx.emit("coin")
	sfx.emit("stop")


func keep_item() -> bool:
	if s.item.is_empty():
		return true
	if s.deco.size() >= D.SHELF:
		_say("선반이 가득 찼어요. 하나 팔고 놓아요")
		return false
	s.deco.append(s.item)
	s.item = {}
	sfx.emit("up")
	shelf_changed.emit()
	return true


func _sell_deco(it: Dictionary) -> void:
	popped.emit("+" + D.won(it.v), "gacha", true)
	sfx.emit("cash")
	s.cash += it.v
	earned.emit("gacha", it.v)


func sell_item() -> void:
	if not s.item.is_empty():
		_sell_deco(s.item)
		s.item = {}


func sell_shelf(i: int) -> void:
	if i < s.deco.size():
		_sell_deco(s.deco.pop_at(i))
		shelf_changed.emit()


# ───────── 주식 ─────────
func buy_stock(part := 1.0, auto := false) -> void:
	if not s.on.has("stock"):
		return
	var p := price()
	var room: float = p * 40.0 - s.inv
	var a := minf(room, s.pot.stock if auto else floorf(s.cash * part))
	if a < p * 0.5:
		if not auto:
			_say("이 판돈에서는 더 살 수 없어요" if room < p else "돈이 모자라요")
			sfx.emit("no")
		return
	if auto:
		s.pot.stock -= a
	else:
		s.cash -= a
		sfx.emit("coin")
	s.sh += a / stock()
	s.inv += a


func sell_stock(auto := false) -> void:
	if s.sh <= 0:
		return
	var w: float = s.sh * stock() - s.inv
	if w > 0:
		w *= bonus("stock")
	var v: float = s.inv + w
	popped.emit(("+" if w >= 0 else "-") + D.won(absf(w)), "stock", w >= 0)
	s.sh = 0.0
	s.inv = 0.0
	sfx.emit("cash" if w >= 0 else "down")
	if auto: # 자동 매매는 본전을 다시 굴리고, 번 돈만 돈더미로 보낸다
		s.pot.stock += minf(v, p_stock())
		v = maxf(0.0, v - p_stock())
	s.cash += v
	if v > 0:
		earned.emit("stock", v)


func p_stock() -> float:
	return price() * 40.0


func _step_stock(dt: float) -> void:
	if s.up_t > 0:
		s.up_t -= dt
		if s.up_t <= 0:
			s.up = 0
	if not s.on.has("stock"):
		return
	stock_t += dt
	if stock_t <= 0.5:
		return
	stock_t -= 0.5
	s.lp += -0.012 * s.lp - 0.0004 + 0.0075 * s.up + (randf() + randf() + randf() - 1.5) * 0.036
	s.lp = clampf(s.lp, -1.4, 1.8)
	s.px.append(stock())
	if s.px.size() > 90:
		s.px.pop_front()
	if s.lv.bot:
		if s.sh > 0:
			var r: float = s.sh * stock() / s.inv
			if (r > 1.18 and s.up == 0) or r > 1.6 or r < 0.75:
				sell_stock(true)
		if s.pot.stock >= price() and (s.up > 0 or s.lp < -0.06):
			buy_stock(1.0, true)


# ───────── 시간 흐름 ─────────
func step(dt: float) -> void:
	if s.won:
		return
	s.t += dt
	_step_hot(dt)
	_step_stock(dt)
	if s.lv.feed:
		feed_t -= dt
		if feed_t <= 0:
			feed_t = D.FEED_TIME[s.lv.feed]
			var o := open_machines().filter(func(m): return not s.off.has(m))
			for i in o.size():
				turn += 1
				if feed(o[turn % o.size()], true):
					break
	_step_push(dt)
	_step_balls(dt)
	_step_wheel(dt)
	_step_slot(dt)
	_step_rat(dt)
	if s.lv.crane:
		crane.x += (1.0 if crane.dir > 0 else -2.2) * dt / D.CRANE_TIME[s.lv.crane] # 돌아올 때는 빠르게
		if crane.x > 1.0 or crane.x < 0.0:
			crane.x = clampf(crane.x, 0.0, 1.0)
			crane.dir = -crane.dir
	if not cap.is_empty():
		cap.t += dt
		if cap.t > 1.3:
			s.item = cap.it
			cap = {}
			sfx.emit("jack" if D.DECO[s.item.i].g == 2 else "big")
			item_ready.emit()
	_step_broke(dt)


## 쥐: 더미에서 한 장 물고 판매기로 간다. 절반 지점에서 물고, 끝에서 판다
func _step_rat(dt: float) -> void:
	if not s.lv.rat:
		return
	if rat.is_empty():
		if s.pile.is_empty() or hold_pile:
			return
		rat = {t = 0.0, card = {}}
	rat.t += dt / D.RAT_TIME[s.lv.rat]
	if rat.t >= 0.45 and rat.card.is_empty():
		if s.pile.is_empty() or hold_pile:
			rat.t = 0.44
			if s.pile.is_empty():
				rat = {}
			return
		rat.card = s.pile.pop_back()
		pile_changed.emit()
	if rat.t >= 1.0:
		sell([rat.card])
		rat = {}


## 가끔 한 기계의 복권 강화 효과가 2배가 된다
func _step_hot(dt: float) -> void:
	if hot != "":
		hot_t -= dt
		if hot_t <= 0:
			hot = ""
			next_hot = 60.0 + randf() * 60.0
		return
	next_hot -= dt
	if next_hot <= 0:
		var o: Array = s.buff.keys()
		if s.on.has("stock"):
			o.append("stock")
		if o.is_empty():
			next_hot = 15.0
			return
		hot = o.pick_random()
		hot_t = 20.0
		sfx.emit("up")
		_say("지금 %s 강화 효과 2배!" % D.M[hot].n, 5)


## 빈털터리가 되면 가장 싼 복권 한 장 값을 줍는다
func _step_broke(dt: float) -> void:
	var busy: bool = not s.cur.is_empty() or not s.q.is_empty() or not s.pile.is_empty() or not hand.is_empty() or not rat.is_empty() or s.sh > 0 \
		or not spin.is_empty() or not slot_q.is_empty() or not wheel.is_empty() or not wheel_q.is_empty() or not balls.is_empty() \
		or pusher.live or pusher.q > 0 or pusher.won > 0 or s.floor >= 1 or push_wait > 0
	if s.cash >= price() or busy or s.pot.mach >= price() or s.pot.stock >= price():
		s.broke = 0.0
		return
	s.broke += dt
	if s.broke > 3:
		s.broke = 0.0
		if s.cash >= D.PRICE[0]: # 판돈이 모자라면 살 수 있는 판돈으로 내린다
			while s.cash < price():
				s.tier -= 1
			_say("돈이 모자라서 판돈을 %s으로 내렸어요" % D.won(price()), 5)
			return
		s.tier = 0
		s.cash += D.PRICE[0]
		_say("주머니에서 %d원을 찾았어요!" % D.PRICE[0])
		sfx.emit("coin")
		earned.emit("me", D.PRICE[0])


# ───────── 저장 ─────────
## 저장할 내용. 돌아가던 기계에 든 돈은 지갑으로, 나오던 캡슐과 쥐가 문 복권은 돌려준다
func snapshot() -> Dictionary:
	var c := s.duplicate(true)
	var back := 0.0
	for b in balls + slot_q + wheel_q:
		back += b.p
	if not spin.is_empty():
		back += spin.p
	if not wheel.is_empty():
		back += wheel.p
	c.cash += back + pusher.q * price()
	c.floor += roundf(pusher.won * price() * bonus("push"))
	if not cap.is_empty():
		c.item = cap.it
	c.pile.append_array(hand.duplicate(true))
	if not rat.is_empty() and not rat.card.is_empty():
		c.pile.append(rat.card)
	return c


## 저장본을 불러온다. 모양이 다르면 false를 돌려주고 새 게임을 유지한다
func restore(d: Variant) -> bool:
	if not d is Dictionary or not d.get("lv") is Dictionary:
		return false
	var f := fresh()
	for k in f:
		if d.has(k):
			if typeof(d[k]) != typeof(f[k]):
				return false
			f[k] = d[k]
	var before_pins: bool = not d.lv.has("pins")
	var before_shop: bool = not d.lv.has("kind") # 아래에서 빈 칸을 채우면 d.lv도 함께 바뀌므로 먼저 본다
	for k in ["lv", "mlv", "n", "first", "gauge", "ratio", "pot"]:
		f[k].merge(fresh()[k])
	if before_pins and f.on.has("plinko"): # 칸을 늘리기 전 저장본: 쓰던 9칸과 위험도를 그대로 쓴다
		f.lv.pins = 4
	if before_shop: # 상점이 생기기 전 저장본: 쓰던 복권은 그대로 쓴다
		f.lv.kind = 2 if f.on.has("stock") else 1 if D.PLAY.any(func(m): return f.on.has(m)) else 0
	for u in D.UP: # 예전 저장본의 긁개 단계는 지금 있는 단계까지만
		f.lv[u.id] = clampi(int(f.lv[u.id]), 0, u.cost.size())
	reset()
	s = f
	ticket_changed.emit()
	pile_changed.emit()
	shelf_changed.emit()
	next_ticket()
	return true
