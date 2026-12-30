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
signal visited ## 빚쟁이가 옴
signal debt_paid(v: float)
signal lost_game
signal ate(id: String)
signal found_tile ## 쥐가 땅굴 자리를 찾음
signal dug_through ## 땅굴이 밖까지 뚫림
signal goblin_came ## 장신구를 다 모아서 도깨비가 깨어남
signal caught ## 땅굴을 들킴
signal fainted(why: String, lost: float)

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
var guest := {} ## 카운터 너머의 빚쟁이: mood(wait 기다림, happy 받음, grumpy 봐줌, angry 못 받음), t 남은 시간
var spent := 0.0 ## 강화, 뽑기, 음식, 빚에 쓴 돈 (버는 빠르기를 잴 때 더한다)
var last_wealth := -1.0
var rate := 0.0 ## 1초에 버는 돈
var pulse := 0.0
var dark := 0.0 ## 기절해 있는 남은 시간. 그동안 게임이 멈춘다
var was_hungry := false
var goblin_was := false
var bet_n := -1 ## 빚을 다 갚은 뒤 도박을 계속하는지 볼 때 쓴다
var bet_t := 0.0
var quiet := {} ## 자동으로 넣은 판은 소리를 줄인다


func _init() -> void:
	reset()


static func fresh() -> Dictionary:
	var px := []
	for i in 90:
		px.append(100.0)
	return {
		v = 1, cash = D.START, floor = 0.0, t = 0.0, on = {push = true, plinko = true, wheel = true, slot = true, gacha = true, stock = true},
		lv = {brush = 0, tier = 0, band = 0, kind = 0, rat = 0, crane = 0, feed = 0, bot = 0, pins = 0, s_swap = 0, s_wild = 0, s_hold = 0, s_combo = 0, s_devil = 0},
		mlv = {push = 0, plinko = 0, wheel = 0, slot = 0},
		tier = 0, n = {push = 0, plinko = 0, wheel = 0, slot = 0}, first = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0},
		gauge = {push = 0.0, plinko = 0.0, wheel = 0.0, slot = 0.0},
		ratio = {mach = 40, stock = 0}, pot = {mach = 0.0, stock = 0.0}, off = {},
		q = [], cur = {}, pile = [], made = 0, dry = 0, shard = 0, buff = {}, up = 0, up_t = 0.0, px = px, lp = 0.0, sh = 0.0, inv = 0.0,
		won = false, plays = 0, sold = 0, best = 0.0, broke = 0.0, deco = [], deck = {}, hold_n = 0, devil = 0, wager = Array(D.RED), risk = 1, item = {},
		full = 80.0, bag = [], fx = {}, ate = [], meals = 0, faints = 0,
		clock = 0.0, due = D.DAY * D.TERM, round = 0, paid = [], late = 0.0, delayed = false, strikes = 0, tag = "", lost = false, runs = 0,
		split = 6, ends = [], end = "", fine = 0.0, greed = 0.0, rats = 0,
		tun = {found = false, seen = false, open = false, d = 0.0, room = D.SOIL_MAX, full = false}, tools = {spoon = 0.0, hoe = 0.0, pick = 0.0}, dry_tool = 0,
		duel = {}, duel_t = 0.0,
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
	dark = 0.0
	guest = {}
	spent = 0.0
	last_wealth = -1.0
	rate = 0.0
	pulse = 0.0
	was_hungry = false
	goblin_was = false
	bet_n = -1
	bet_t = 0.0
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
	if not guest.is_empty():
		return "빚쟁이가 있는 동안은 살 수 없어요"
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
	return D.PLAY.filter(func(m): return s.tag != m)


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
			r -= z[1] * (2.0 if z[0] >= 5 and fx("soju") else 1.0) # 소주: 큰 상금이 두 배로 자주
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
		if v == 0 and s.dry >= (1 if s.made < 15 else 3): # 꽝은 세 장까지만, 처음 15장은 한 장까지만 이어진다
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
	spent += c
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
	if c < 0:
		return false
	if s.cash < c:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	s.cash -= c
	spent += c
	s.mlv[m] += 1
	var big: bool = s.mlv[m] % 5 == 0
	sfx.emit("jack" if big else "big")
	boomed.emit(0.8 if big else 0.2, 0.0)
	_say("%s 상금이 %s배로 커졌어요!" % [D.M[m].n, "1.25" if big else "1.1"])
	bought.emit(m)
	return true


# ───────── 빚 ─────────
## 지금이 며칠째인지 (1부터)
func day() -> int:
	return int(s.clock / D.DAY) + 1


## 다음에 갚을 날까지 남은 시간(초). 다 갚았거나 와 있으면 0
func left() -> float:
	return maxf(0.0, s.due - s.clock) if guest.is_empty() else 0.0


## 이번에 갚을 돈. 여섯 번이 다 지났으면 밀린 돈만 남는다
func due_sum() -> float:
	return (D.DEBT[s.paid.size()] * (1.0 + (D.LATE if s.delayed else 0.0)) + s.fine) if s.paid.size() < D.DEBT.size() else 0.0


## 일찍 갚으면 깎아 주는 돈
func discount() -> float:
	if not can_pay() or s.paid.size() >= D.DEBT.size() or not guest.is_empty() or s.delayed:
		return 0.0
	return floorf(due_sum() * D.EARLY * int(left() / D.DAY))


func debt_left() -> float:
	var v: float = s.late + s.fine
	for i in range(s.paid.size(), D.DEBT.size()):
		v += D.DEBT[i]
	return v


func free_now() -> bool:
	return s.paid.size() >= D.DEBT.size() and s.late <= 0


## 다음 몫은 앞의 갚는 날이 지나야 미리 갚을 수 있다
func can_pay() -> bool:
	return s.paid.size() < D.DEBT.size() and s.clock >= opens()


func opens() -> float:
	return s.round * D.TERM * D.DAY


## 이번 몫 갚기
func pay_debt() -> bool:
	if not can_pay():
		return false
	var v := due_sum() - discount()
	if s.cash < v:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	s.cash -= v
	s.paid.append(1)
	_next_due()
	_paid(v)
	return true


## 밀린 돈 갚기: 빨간 딱지를 떼 준다
func pay_late() -> bool:
	if s.late <= 0 or s.cash < s.late:
		_say("돈이 모자라요")
		sfx.emit("no")
		return false
	var v: float = s.late
	s.cash -= v
	s.late = 0.0
	if s.tag != "":
		_say("%s의 빨간 딱지를 뗐어요. 다시 쓸 수 있어요" % D.M[s.tag].n, 6)
		s.tag = ""
	if s.paid.size() >= D.DEBT.size():
		s.due = 0.0
	_paid(v)
	return true


func _paid(v: float) -> void:
	spent += v
	sfx.emit("cash")
	debt_paid.emit(v)
	if free_now():
		sfx.emit("jack")
		boomed.emit(1.0, 0.0)
		_say("빚을 모두 갚았어요! 오른쪽 탈출문으로 당당히 나가요.\n...정말 여기서 그만할 수 있다면요", 14)
	if not guest.is_empty() and guest.mood == "wait" and not (s.paid.size() >= D.DEBT.size() and s.late > 0):
		guest = {mood = "happy", t = 3.5}


## 다음 갚을 날. 하루 미뤘어도 그다음 날짜는 그대로다
func _next_due() -> void:
	s.fine = 0.0
	s.delayed = false
	s.round += 1
	s.due = D.DAY * D.TERM * (s.round + 1)


## 하루만 봐주세요: 한 번 갚을 때마다 한 번, 이자가 붙는다
func beg() -> bool:
	if s.delayed or s.paid.size() >= D.DEBT.size() or guest.get("mood", "") != "wait":
		return false
	s.delayed = true
	s.due += D.DAY
	guest = {mood = "grumpy", t = 3.5}
	_say("내일 다시 온대요. 이자가 붙어서 %s이에요" % D.won(due_sum()), 6)
	sfx.emit("down")
	return true


## 시간 안에 못 갚았다: 장신구 → 빨간 딱지 → 게임 오버
func _miss() -> void:
	if s.paid.size() < D.DEBT.size():
		s.late += due_sum()
		s.paid.append(0)
	_next_due()
	s.strikes += 1
	guest = {mood = "angry", t = 5.0}
	sfx.emit("down")
	boomed.emit(0.0, 0.6)
	if s.strikes >= D.STRIKES:
		guest.over = true
		_say("빚쟁이가 더는 못 기다린대요...", 6)
		return
	if s.strikes == 1:
		if s.deco.is_empty():
			_say("첫 번째 경고예요. 빈손으로 돌아갔지만 다음에는 기계에 딱지를 붙인대요", 8)
		else:
			var k := 0
			for i in s.deco.size():
				if s.deco[i].v > s.deco[k].v:
					k = i
			var d: Dictionary = s.deco.pop_at(k)
			shelf_changed.emit()
			_say("첫 번째 경고예요. 빚쟁이가 %s을(를) 가져갔어요" % D.DECO[d.i].n, 8)
	else:
		var m := "push"
		for q in D.PLAY:
			if s.mlv[q] > s.mlv[m]:
				m = q
		s.tag = m
		_say("두 번째 경고예요. %s에 빨간 딱지가 붙었어요. 밀린 돈을 갚으면 떼 줘요" % D.M[m].n, 9)


func _step_debt(dt: float) -> void:
	if free_now():
		if not guest.is_empty() and guest.mood != "me":
			guest.t -= dt
			if guest.t <= 0:
				guest = {}
		_step_greed(dt)
		return
	s.clock += dt
	if guest.is_empty():
		if s.clock >= s.due:
			guest = {mood = "wait", t = D.VISIT}
			sfx.emit("knock")
			guest.peek = D.PEEK
			_say("쾅쾅쾅! 빚쟁이가 왔어요. 오른쪽을 봐요" if not s.tun.open else "쾅쾅쾅! 빚쟁이가 왔어요. 땅굴이 열려 있어요!\n왼쪽을 보고 얼른 장판을 덮어요", 8)
			visited.emit()
	else:
		var old: float = guest.t
		guest.t -= dt
		if guest.mood == "wait" and int(old / 20.0) != int(guest.t / 20.0) and guest.t > 1:
			sfx.emit("knock")
		if s.tun.open and guest.has("peek"):
			guest.peek -= dt
			if guest.peek <= 0:
				_caught()
		if guest.t <= 0:
			if guest.mood == "wait":
				_miss()
			elif guest.has("over"):
				s.lost = true
				lost_game.emit()
			else:
				guest = {}
	# 버는 빠르기: 1분마다 재서 이대로면 갚을 수 있는지 어림한다
	pulse -= dt
	if pulse <= 0:
		pulse = 60.0
		var w := wealth() + spent
		if last_wealth >= 0:
			rate = lerpf(rate, (w - last_wealth) / 60.0, 0.3 if rate > 0 else 1.0)
		last_wealth = w


## 땅굴을 들켰다: 조금 메워지고 벌금이 붙는다. 경고 횟수는 늘지 않는다
func _caught() -> void:
	guest.erase("peek")
	s.tun.open = false
	s.tun.d = maxf(0.0, s.tun.d - D.CAUGHT_FILL)
	var v: float
	if s.paid.size() < D.DEBT.size():
		v = floorf(D.DEBT[s.paid.size()] * D.CAUGHT_FINE)
		s.fine += v
	else:
		v = floorf(s.late * D.CAUGHT_FINE)
		s.late += v
	boomed.emit(0.0, 0.8)
	sfx.emit("down")
	_say("땅굴을 들켰어요! 구멍이 조금 메워지고, 벌금 %s이 붙었어요" % D.won(v), 9)
	caught.emit()


## 다 갚고도 나가지 않고 도박을 계속하면, 어느 날 카운터 너머에 내가 서 있다
func _step_greed(dt: float) -> void:
	if not guest.is_empty():
		return
	if bet_n != s.plays + s.made:
		bet_n = s.plays + s.made
		bet_t = 60.0
	bet_t -= dt
	if bet_t <= 0:
		return
	var was: float = s.greed
	s.greed += dt
	for q in [[0.25, "문은 열려 있는데, 손이 멈추지 않아요"], [0.55, "형광등이 깜빡여요. 유리에 비친 내 모습이 낯설어요"], [0.85, "머리에 모자를 쓴 것 같은 기분이 들어요. 지금이라면 아직 나갈 수 있어요"]]:
		if was < D.GREED * q[0] and s.greed >= D.GREED * q[0]:
			sfx.emit("growl")
			_say(q[1], 9)
	if s.greed >= D.GREED:
		guest = {mood = "me", t = 1.0}
		sfx.emit("knock")
		_say("쾅쾅쾅! 빚은 다 갚았는데... 카운터에 누가 있어요. 오른쪽을 봐요", 12)
		visited.emit()


func wealth() -> float:
	var v: float = s.cash + s.floor + s.pot.mach + s.pot.stock + (s.sh * stock() if s.sh > 0 else 0.0)
	return v


## 이대로면 못 갚는지. 갚을 날이 이틀 안으로 다가오면 달력에 빨갛게 보여 준다
func in_danger() -> bool:
	if free_now():
		return false
	if not guest.is_empty():
		return guest.mood != "happy" and s.cash < (due_sum() if due_sum() > 0 else s.late)
	return left() < D.DAY * 2 and wealth() + maxf(0.0, rate) * left() < due_sum() + (s.late if s.paid.size() >= D.DEBT.size() else 0.0)


## 게임 오버 뒤 새 판: 장신구와 비상금만 남는다
func again() -> void:
	var keep: Array = s.deco
	var nest: float = D.NEST * (day() - 1)
	var runs: int = s.runs + 1
	var ends: Array = s.ends
	for d in keep: # 값은 첫 판돈 기준으로 되돌린다. 비싼 장신구를 팔아 새 판을 건너뛰지 않게
		d.v = minf(d.v, roundf(D.PRICE[0] * D.DECO_VALUE[D.DECO[d.i].g]))
	reset()
	s.deco = keep
	s.cash += nest
	s.runs = runs
	s.ends = ends
	shelf_changed.emit()


## 결말을 본 뒤 새 판: 본 결말만 기억한다
func anew() -> void:
	var ends: Array = s.ends
	reset()
	s.ends = ends


func _finish(how: String) -> void:
	s.won = true
	s.end = how
	if how not in s.ends:
		s.ends.append(how)
	sfx.emit("jack" if how != "boss" else "down")
	boomed.emit(2.0 if how == "pay" else 0.0, 0.0)
	escaped.emit()


# ───────── 땅굴 ─────────
## 지금 쓸 도구. 없으면 ""
func tool() -> String:
	for k in D.TOOL:
		if s.tools[k] > 0:
			return k
	return ""


## 땅을 못 파는 까닭. 팔 수 있으면 ""
func cant_dig() -> String:
	if not s.tun.found or not s.tun.open:
		return "닫혀 있어요"
	if not guest.is_empty():
		return "빚쟁이가 보고 있어요! 장판을 덮어요"
	if s.tun.d >= D.DEPTH:
		return "다 팠어요"
	if tool() == "":
		return "팔 도구가 없어요. 아랫줄 장신구 뽑기에서 나와요"
	if s.tun.full:
		return "흙 자루가 가득 찼어요. 조금씩 몰래 버리고 있으니 나중에 다시 파요"
	return ""


func dig(dt: float) -> bool:
	if cant_dig() != "":
		return false
	var k := tool()
	var a: float = minf(minf(D.TOOL[k].rate * dt * (0.6 if hungry() else 1.0), s.tun.room), D.DEPTH - s.tun.d)
	s.tun.d += a
	s.tun.room = maxf(0.0, s.tun.room - a)
	if s.tun.room <= 0.0:
		s.tun.full = true
		_say("흙 자루가 가득 찼어요. 몰래 버릴 때까지 기다려요", 5)
	if D.TOOL[k].dur > 0:
		s.tools[k] = maxf(0.0, s.tools[k] - a)
		if s.tools[k] <= 0:
			sfx.emit("down")
			_say("%s가 망가졌어요" % D.TOOL[k].n if k == "hoe" else "곡괭이가 부러졌어요", 5)
	if s.tun.d >= D.DEPTH - 0.0001:
		s.tun.d = D.DEPTH
		sfx.emit("jack")
		_say("바깥바람이 불어와요! 땅굴이 뚫렸어요", 10)
		dug_through.emit()
	return true


## 장판을 걷거나 덮는다
func cover(yes: bool) -> bool:
	if not s.tun.found or s.tun.open != yes:
		return false
	if not yes and not guest.is_empty():
		_say("빚쟁이가 있을 때는 걷으면 안 돼요")
		sfx.emit("no")
		return false
	s.tun.open = not yes
	s.tun.seen = true
	sfx.emit("paper")
	return true


func _step_soil(dt: float) -> void:
	s.tun.room = minf(D.SOIL_MAX, s.tun.room + D.SOIL / D.DAY * dt)
	if s.tun.room >= 1.5:
		s.tun.full = false


## 땅굴로 도망간다
func sneak() -> bool:
	if s.won or s.tun.d < D.DEPTH or not guest.is_empty():
		return false
	_finish("tunnel")
	return true


## 뽑은 도구를 챙긴다. 같은 도구는 더 오래 쓸 수 있게 된다
func keep_tool() -> void:
	var k: String = s.item.tool
	s.item = {}
	s.tools[k] = 1.0 if D.TOOL[k].dur == 0 else s.tools[k] + D.TOOL[k].dur
	sfx.emit("up")
	_say("%s 챙겼어요. %s" % [D.TOOL[k].n + ("을" if k == "spoon" else "를"), "왼쪽 벽 앞의 땅굴에서 써요" if s.tun.found else "어딘가 팔 곳이 있을지도 몰라요"], 6)


# ───────── 도깨비와 마지막 내기 ─────────
## 도깨비가 깨어 있는지. 내기를 하던 중이면 장신구가 없어져도 끝까지 기다린다
func goblin() -> bool:
	if s.won or s.lost:
		return false
	return not s.duel.is_empty() or s.t >= s.duel_t and range(D.DECO.size()).all(func(i): return s.deco.any(func(q): return q.i == i))


## 걸게 될 돈: 손에 든 돈과 투입기, 매매기의 돈 전부
func stake() -> float:
	return floorf(s.cash + s.pot.mach + s.pot.stock)


func duel_start() -> bool:
	if not goblin() or not s.duel.is_empty() or stake() < D.BET_MIN:
		return false
	s.duel = {v = stake(), me = 0, it = 0, n = 0, hit = false}
	s.cash = 0.0
	s.pot = {mach = 0.0, stock = 0.0}
	sfx.emit("cash")
	return true


## 도깨비가 쥔 엽전이 홀수인지 맞힌다
func duel_guess(odd: bool) -> void:
	if s.duel.is_empty() or s.duel.me > 1 or s.duel.it > 1:
		return
	s.duel.n = randi_range(1, 10)
	s.duel.hit = (s.duel.n % 2 == 1) == odd
	s.duel["me" if s.duel.hit else "it"] += 1
	sfx.emit("big" if s.duel.hit else "no")


## 두 판을 먼저 이긴 쪽이 나오면 끝낸다
func duel_end() -> void:
	if s.duel.is_empty() or s.duel.me < 2 and s.duel.it < 2:
		return
	var won_: bool = s.duel.me > 1
	s.duel = {}
	if won_:
		_finish("bet")
	else:
		s.duel_t = s.t + D.BET_REST
		sfx.emit("down")
		boomed.emit(0.0, 1.0)
		_say("도깨비가 돈을 몽땅 가져갔어요. 껄껄 웃으며 다시 잠들어요", 9)


## 카운터 너머의 나와 눈이 마주쳤다
func become() -> void:
	if not s.won and guest.get("mood", "") == "me":
		_finish("boss")


## 탈출문을 연다
func escape() -> bool:
	if s.won:
		return false
	if not free_now():
		_say("빚을 다 갚아야 나갈 수 있어요. 남은 빚 %s" % D.won(debt_left()), 5)
		sfx.emit("no")
		return false
	_finish("pay")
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
	if s.tag == m or not has_room(m):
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
			s.gauge.push += fill()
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
				s.gauge.plinko += w.g * fill()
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
		if not fx("soju") or randf() >= D.LUCKY:
			return false
	else:
		s.gauge[m] = 0.0
	_big(m)
	return true


## 꽝 한 번에 차는 게이지. 컵라면을 먹으면 두 배
func fill() -> float:
	return 2.0 if fx("ramen") else 1.0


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
			s.gauge.wheel += fill() * 4.6 / (maxf(bm, 10.0) * (1.0 - b.bet.size() / 37.0))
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
			s.gauge.slot += fill()
			return
		if r.hit.size() > 1 and s.lv.s_combo:
			popped.emit("%d줄! %d배" % [r.hit.size(), mini(r.hit.size(), D.COMBO[s.lv.s_combo])], "slot", true)
		if w.twice:
			m *= 2.0
		if m >= 50:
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


# ───────── 뽑기 ─────────
func gacha_cost(at := 0) -> int:
	return price() * D.CAP_COST[at % 3]


func draw_capsule(at := 0) -> void:
	if not cap.is_empty() or not s.item.is_empty():
		return
	var c := gacha_cost(at)
	if s.cash < c:
		_say("이 뽑기는 한 번에 %s이에요" % D.won(c))
		sfx.emit("no")
		return
	s.cash -= c
	spent += c
	cap = {t = 0.0, at = at, it = _capsule(D.ROW[at / 3], at % 3)}
	sfx.emit("coin")
	sfx.emit("stop")


func _capsule(row: String, col: int) -> Dictionary:
	if row == "deco":
		var dig_: bool = randf() < D.TOOL_RATE or s.dry_tool >= D.TOOL_PITY
		s.dry_tool = 0 if dig_ else s.dry_tool + 1
		var r := randf()
		var g := 0
		while g < 2 and r >= D.CAP_RARE[col][g]:
			r -= D.CAP_RARE[col][g]
			g += 1
		if dig_:
			return {tool = ["spoon", "hoe", "pick"][g], v = roundf(price() * D.DECO_VALUE[g])}
		var pool := range(D.DECO.size()).filter(func(i): return D.DECO[i].g == g)
		return {i = pool.pick_random(), v = roundf(price() * D.DECO_VALUE[g])}
	var good := randf() < D.CAP_FX[col]
	return {f = D.FOOD.filter(func(q): return q.k == row and (q.fx != "") == good).pick_random().id}


# ───────── 음식과 배고픔 ─────────
func food_price(id: String) -> int:
	return price() * D.SHOP_FOOD[id]


## 상점의 빵과 생수: 산 것은 음식 칸으로 간다
func buy_food(id: String) -> bool:
	if not guest.is_empty():
		_say(locked(id))
	elif s.bag.size() >= D.BAG:
		_say("음식 칸이 가득 찼어요. 하나 먹고 사요")
	elif s.cash < food_price(id):
		_say("돈이 모자라요")
	else:
		s.cash -= food_price(id)
		spent += food_price(id)
		s.bag.append(id)
		bought.emit(id)
		return true
	sfx.emit("no")
	return false


func keep_food() -> bool:
	if s.bag.size() >= D.BAG:
		_say("음식 칸이 가득 찼어요")
		return false
	s.bag.append(s.item.f)
	s.item = {}
	sfx.emit("buy")
	return true


func eat_item() -> void:
	var id: String = s.item.f
	s.item = {}
	eat(id)


func eat_bag(i: int) -> void:
	if i < s.bag.size() and dark <= 0:
		eat(s.bag.pop_at(i))


## 최근에 먹은 개수. 하나 더 먹으면 기절하는지 알려 줄 때도 쓴다
func eaten() -> int:
	s.ate = s.ate.filter(func(a): return s.t - a < D.GORGE_T)
	return s.ate.size()


func eat(id: String) -> void:
	var f := D.food(id)
	s.full = minf(D.FULL, s.full + f.full)
	s.meals += 1
	s.ate.append(s.t)
	sfx.emit("gulp" if f.k == "drink" or id == "water" else "bite")
	ate.emit(id)
	if eaten() >= D.GORGE:
		faint("너무 많이 먹어서")
		return
	if f.fx == "":
		_say("%s, 배가 찼어요" % f.n if eaten() < D.GORGE - 1 else "배가 빵빵해요! 1분 안에 하나 더 먹으면 기절해요", 4)
		return
	var x: Dictionary = D.FX[f.fx]
	if f.fx == "energy":
		s.fx.erase("tired")
	var n: int = s.fx[f.fx].n + 1 if s.fx.has(f.fx) else 1
	s.fx[f.fx] = {t = x.t, n = n}
	_say("%s! %s" % [f.n, x.good if n == 1 else x.bad] + ("" if eaten() < D.GORGE - 1 else "\n1분 안에 하나 더 먹으면 기절해요"), 5)


## 효과가 있으면 1, 겹쳐 먹어서 부작용까지 있으면 2
func fx(id: String) -> int:
	return mini(2, s.fx[id].n) if s.fx.has(id) else 0


func hungry() -> bool:
	return s.full < D.HUNGRY


## 긁는 너비: 배고프면 좁아지고 커피를 마시면 넓어진다
func reach() -> float:
	return (0.6 if hungry() else 1.0) * (1.5 if fx("coffee") else 1.0)


## 기계가 도는 빠르기
func pace() -> float:
	return 1.6 if fx("energy") else 0.6 if s.fx.has("tired") else 1.0


## 기절: 시간이 훌쩍 지나고 바닥 돈이 조금 없어진다
func faint(why: String) -> void:
	if dark > 0:
		return
	dark = 4.0
	s.faints += 1
	s.t += D.FAINT_SKIP
	if not free_now():
		s.clock += D.FAINT_SKIP
	s.fx = {}
	s.ate = []
	s.full = 45.0
	var lost := floorf(s.floor * D.FAINT_LOSS)
	s.floor -= lost
	sfx.emit("down")
	fainted.emit(why, lost)


func _step_food(dt: float) -> void:
	s.full -= D.HUNGER * dt
	if s.full <= 0:
		faint("너무 배가 고파서")
		return
	var h := hungry()
	if h and not was_hungry:
		_say("배가 고파서 손에 힘이 없어요. 무엇이든 먹어야 해요", 6)
		sfx.emit("growl")
	was_hungry = h
	for k in s.fx.keys():
		s.fx[k].t -= dt
		if s.fx[k].t <= 0:
			s.fx.erase(k)
			if k == "energy":
				s.fx.tired = {t = D.TIRED, n = 1}
				_say("약발이 떨어졌어요. 한동안 기계가 느려요", 4)


# ───────── 장신구 ─────────
func keep_item() -> bool:
	if s.item.is_empty():
		return true
	if s.deco.size() >= D.SHELF:
		_say("선반이 가득 찼어요. 하나 팔고 놓아요")
		return false
	var had := D.SETS.keys().filter(has_set)
	s.deco.append(s.item)
	s.item = {}
	sfx.emit("up")
	shelf_changed.emit()
	for k in D.SETS:
		if has_set(k) and k not in had:
			sfx.emit("jack")
			_say("%s 완성! %s" % [D.SETS[k].n, D.SETS[k].d], 7)
	return true


## 세트에 드는 장신구가 모두 선반에 있는지
func has_set(k: String) -> bool:
	return D.SETS[k].has.all(func(i): return s.deco.any(func(d): return d.i == i))


func _sell_deco(it: Dictionary) -> void:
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
	if s.won or s.lost:
		return
	if dark > 0:
		dark -= dt
		return
	s.t += dt
	_step_food(dt)
	if dark > 0:
		return
	_step_soil(dt)
	if goblin() != goblin_was:
		goblin_was = goblin()
		if goblin_was:
			sfx.emit("growl")
			boomed.emit(0.0, 0.6)
			_say("장신구가 모두 모이자 슬롯머신 위의 도깨비가 눈을 떴어요.\n도깨비 얼굴을 눌러 봐요", 12)
			goblin_came.emit()
	_step_debt(dt)
	_step_hot(dt)
	_step_stock(dt)
	var fast := dt * pace()
	if s.lv.feed:
		feed_t -= fast
		if feed_t <= 0:
			feed_t = D.FEED_TIME[s.lv.feed]
			var o := open_machines().filter(func(m): return not s.off.has(m))
			for i in o.size():
				turn += 1
				if feed(o[turn % o.size()], true):
					break
	_step_push(dt)
	_step_balls(fast)
	_step_wheel(fast)
	_step_slot(fast)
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
			sfx.emit(("jack" if (D.TOOL[s.item.tool] if s.item.has("tool") else D.DECO[s.item.i]).g == 2 else "big") if not s.item.has("f") else "big" if D.food(s.item.f).fx != "" else "hit")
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
		s.rats += 1
		if not s.tun.found and s.rats >= D.SNIFF and s.t >= D.SNIFF_T:
			s.tun.found = true
			sfx.emit("up")
			_say("찍찍! 생쥐가 왼쪽 벽 앞 타일을 긁고 있어요. 들춰 봐요", 10)
			found_tile.emit()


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
		if s.sh > 0:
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


## 네 번에 갚던 저장본을 여섯 번 일정으로 옮긴다. 지난 날만큼은 갚은 것으로 보고, 다음 갚는 날까지 나흘을 새로 준다
static func _split(f: Dictionary) -> void:
	if f.paid.size() >= 4:
		f.paid = [1, 1, 1, 1, 1, 1]
	else:
		var n := clampi(maxi(f.paid.size(), int(f.clock / (D.DAY * D.TERM))), 0, 5)
		while f.paid.size() < n:
			f.paid.append(1)
	f.round = f.paid.size()
	f.clock = f.round * D.DAY * D.TERM
	f.due = D.DAY * D.TERM * (f.round + 1)
	f.delayed = false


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
	if not d.has("split"): # 빚을 네 번에 갚던 저장본
		_split(f)
	for k in ["lv", "mlv", "n", "first", "gauge", "ratio", "pot", "tun", "tools"]:
		f[k].merge(fresh()[k])
	if before_pins and f.on.has("plinko"): # 칸을 늘리기 전 저장본: 쓰던 9칸과 위험도를 그대로 쓴다
		f.lv.pins = 4
	if before_shop: # 상점이 생기기 전 저장본: 쓰던 복권은 그대로 쓴다
		f.lv.kind = 2 if f.on.has("stock") else 1 if D.PLAY.any(func(m): return f.on.has(m)) else 0
	for u in D.UP: # 예전 저장본의 긁개 단계는 지금 있는 단계까지만
		f.lv[u.id] = clampi(int(f.lv[u.id]), 0, u.cost.size())
	f.on = fresh().on # 이제 모든 기계는 처음부터 열려 있다
	reset()
	s = f
	ticket_changed.emit()
	pile_changed.emit()
	shelf_changed.emit()
	next_ticket()
	return true
