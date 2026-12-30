extends RefCounted
## 게임 규칙. 그림과 소리는 모르고, 일어난 일을 signal로 알려 준다.

const D := preload("res://scripts/data.gd")

signal sfx(name: String)
signal said(text: String, seconds: float)
signal popped(text: String, x: float, y: float, color: Color)
signal rained(x: float, y: float, tx: float, ty: float, n: int) ## 동전이 쏟아짐
signal boomed(flash: float, shake: float) ## 화면 반짝임, 흔들림
signal ticket_changed ## 테이블 위 복권이 바뀜
signal cell_opened(i: int)
signal item_ready ## 뽑기에서 장신구가 나옴
signal escaped

## 저장되는 상태
var s := {}

## 저장되지 않는 진행 중 상태
var hot := "" ## 지금 강화 2배인 기계
var hot_t := 0.0
var next_hot := 60.0
var stock_t := 0.0
var feed_t := 0.0
var turn := 0 ## 투입기가 다음에 넣을 기계 차례
var reel := [0, 1, 2]
var spin := {}
var slot_q := 0
var lever := 0.0
var balls: Array[Dictionary] = []
var lit := {k = 0, t = 0.0} ## 구슬이 들어가 반짝이는 칸
var wheel := {}
var wheel_q := 0
var ang := 0.0
var push_t := 0.0
var drops: Array[Dictionary] = []
var cap := {} ## 뽑기에서 나오는 중인 캡슐
var hold_ticket := false ## 복권을 끌고 있는 동안은 자동 교환을 멈춘다


func _init() -> void:
	reset()


static func fresh() -> Dictionary:
	var px := []
	for i in 70:
		px.append(100.0)
	return {
		cash = 100.0, saved = 0.0, t = 0.0, on = {},
		lv = {brush = 0, sell = 0, coin = 0, tier = 0, bot = 0, fast = 0},
		ratio = {mach = 20, stock = 0, save = 0}, pot = {mach = 0.0, stock = 0.0},
		q = [], cur = {}, made = 0, shard = 0, buff = {}, up = 0, up_t = 0.0, px = px, lp = 0.0, sh = 0.0, inv = 0.0,
		won = false, plays = 0, sold = 0, broke = 0.0, deco = [], pc = [], bet = 0, item = {},
	}


func reset() -> void:
	s = fresh()
	hot = ""
	hot_t = 0.0
	next_hot = 60.0
	stock_t = 0.0
	feed_t = 0.0
	spin = {}
	slot_q = 0
	wheel_q = 0
	wheel = {}
	cap = {}
	balls = []
	drops = []
	hold_ticket = false
	ticket_changed.emit()


# ───────── 계산 ─────────
func price() -> int:
	return D.PRICE[s.lv.tier]


## 다음 단계 가격. 더 살 게 없으면 -1
func cost(u: Dictionary) -> int:
	return u.cost[s.lv[u.id]] if s.lv[u.id] < u.cost.size() else -1


func stock() -> float:
	return 100.0 * exp(s.lp)


## 장신구 효과를 더한 수입 배수
func bonus(m: String) -> float:
	var a := 1.0
	for d in s.deco:
		var k: Dictionary = D.DECO[d.i]
		if k.m == m or k.m == "all":
			a += k.b
	return a


func buff(m: String) -> int:
	return s.buff[m].n if s.buff.has(m) else 0


func use_buff(m: String) -> void:
	if s.buff.has(m):
		s.buff[m].left -= 1
		if s.buff[m].left <= 0:
			s.buff.erase(m)


func open_machines() -> Array:
	return D.PLAY.filter(func(m): return s.on.has(m))


func ticket_done() -> bool:
	return not s.cur.is_empty() and not s.cur.open.has(false)


func ticket_value() -> float:
	var a := 0.0
	if s.cur.is_empty():
		return a
	for i in 3:
		if s.cur.open[i]:
			a += s.cur.cells[i].v
	return a * bonus("ticket")


func _say(text: String, seconds := 3.0) -> void:
	said.emit(text, seconds)


# ───────── 복권 ─────────
func _cell(k: String, p: int, gold: bool) -> Dictionary:
	var r := randf()
	if k == "cash":
		if gold:
			return {k = "won", v = p * (2.0 if r < 0.7 else 5.0)}
		if r < 0.42:
			return {k = "x", v = 0.0}
		return {k = "won", v = p * (0.5 if r < 0.72 else 1.0 if r < 0.93 else 3.0 if r < 0.99 else 12.0)}
	if k == "stock":
		if gold or r < 0.42:
			return {k = "up", v = 0.0}
		if r < 0.54:
			return {k = "down", v = 0.0}
		return {k = "won", v = p * 0.5} if r < 0.80 else {k = "x", v = 0.0}
	if gold or r < 0.5:
		return {k = "buff", m = open_machines().pick_random(), v = 0.0}
	return {k = "won", v = p * 0.5} if r < 0.76 else {k = "x", v = 0.0}


func buy(k: String) -> bool:
	if s.won:
		return false
	var p := price()
	if k == "stock" and not s.on.has("stock"):
		_say("주식 화면을 먼저 열어요")
		return false
	if k == "mach" and open_machines().is_empty():
		_say("기계를 하나 열면 살 수 있어요")
		return false
	if s.q.size() + (0 if s.cur.is_empty() else 1) >= 6:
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
	var cells := [_cell(k, p, gold), _cell(k, p, gold), _cell(k, p, gold)]
	if s.made < 2 and k == "cash": # 처음 두 장은 꼭 당첨
		cells = [{k = "won", v = p * 1.0}, {k = "x", v = 0.0} if s.made else {k = "won", v = p * 0.5}, {k = "won", v = p * 3.0}]
	s.made += 1
	s.q.append({k = k, p = p, gold = gold, open = [false, false, false], cells = cells, auto = -1.0})
	sfx.emit("buy")
	next_ticket()
	return true


func next_ticket() -> void:
	if s.cur.is_empty() and not s.q.is_empty():
		s.cur = s.q.pop_front()
	ticket_changed.emit()


func open_cell(i: int) -> void:
	var t: Dictionary = s.cur
	if t.is_empty() or t.open[i]:
		return
	t.open[i] = true
	var c: Dictionary = t.cells[i]
	var x: float = [238, 311, 384][i] + 33
	var y := 280.0
	cell_opened.emit(i)
	match c.k:
		"x":
			s.shard = mini(20, s.shard + 1)
			sfx.emit("blank")
			if s.shard == 10:
				_say("꽝 조각 10개! 다음 복권은 황금 복권", 4)
		"won":
			sfx.emit("big" if c.v >= t.p * 3 else "hit")
			popped.emit("+" + D.won(c.v), x, y, D.P.n1)
			if c.v >= t.p * 12:
				boomed.emit(1.0, 0.4)
		"up":
			var n := 2 if hot == "stock" else 1
			s.up = mini(5, s.up + n)
			s.up_t = 22.0
			sfx.emit("up")
			popped.emit("주가 상승 +%d" % n, x, y, D.P.s1)
		"down":
			s.up = maxi(0, s.up - 1)
			s.lp -= 0.14
			sfx.emit("down")
			popped.emit("폭락!", x, y, D.P.r1)
			boomed.emit(0.0, 0.25)
		"buff":
			var n := 2 if hot == c.m else 1
			s.buff[c.m] = {n = mini(5, buff(c.m) + n), left = 10}
			sfx.emit("up")
			popped.emit("%s 강화 +%d" % [D.M[c.m].n, n], x, y, D.P.r1)
	if ticket_done() and s.lv.sell:
		t.auto = 0.55


## 테이블 위 복권을 교환기에 넣는다
func sell() -> void:
	if s.cur.is_empty():
		return
	var v := ticket_value()
	s.sold += 1
	if v > 0:
		popped.emit("+" + D.won(v), 556, 196, D.P.g4)
		sfx.emit("cash")
	else:
		sfx.emit("blank")
	s.cur = {}
	income(v, 556, 246)
	next_ticket()


# ───────── 돈 ─────────
## 번 돈을 받는다. split이면 분배 비율대로 나눈다
func income(v: float, x: float, y: float, split := true) -> void:
	var w := v
	if split and s.lv.coin:
		var a: float = v * s.ratio.mach / 100.0
		s.pot.mach += a
		w -= a
		if s.lv.bot:
			a = v * s.ratio.stock / 100.0
			s.pot.stock += a
			w -= a
		a = v * s.ratio.save / 100.0
		s.saved += a
		w -= a
	s.cash += w
	if v > 0:
		rained.emit(x, y, 556.0, 350.0, mini(16, 2 + int(log(1.0 + v / price()) / log(2.0) * 3.0)))


func save_money() -> void:
	if s.cash < 100:
		return
	var a := floorf(s.cash / 100.0) * 100.0
	s.saved += a
	s.cash -= a
	sfx.emit("cash")
	popped.emit("저금 " + D.won(a), 446, 170, D.P.g4)


func ratio_rest() -> int:
	return 100 - s.ratio.mach - s.ratio.save - (s.ratio.stock if s.lv.bot else 0)


func change_ratio(k: String, d: int) -> void:
	if (k == "stock" and not s.lv.bot) or (d > 0 and ratio_rest() <= 0):
		return
	s.ratio[k] = clampi(s.ratio[k] + d, 0, 100)
	sfx.emit("buy")


func upgrade(u: Dictionary) -> void:
	var c := cost(u)
	if c < 0:
		return
	if s.cash < c:
		_say("돈이 모자라요")
		sfx.emit("no")
		return
	s.cash -= c
	s.lv[u.id] += 1
	sfx.emit("big")
	_say(u.n + " 설치!")
	if u.id == "sell" and ticket_done():
		s.cur.auto = 0.5


func unlock(m: String) -> void:
	if s.on.has(m):
		return
	var c: int = D.M[m].c
	if s.cash < c:
		_say("%s: %s 모으면 열려요" % [D.M[m].n, D.won(c)])
		sfx.emit("no")
		return
	s.cash -= c
	s.on[m] = true
	sfx.emit("jack")
	boomed.emit(0.8, 0.0)
	_say("손잡이를 눌러 뽑아요" if m == "gacha" else "주식 거래를 시작해요!" if m == "stock" else "동전을 끌어다 넣어 보세요!", 5)
	if m == "push":
		fill_push()


# ───────── 기계 ─────────
func has_room(m: String) -> bool:
	match m:
		"push": return s.pc.size() + drops.size() < 120 and drops.size() < 4
		"plinko": return balls.size() < 6
		"wheel": return wheel_q < 5
	return slot_q < 8


## 동전 하나 넣기. auto는 투입기가 넣을 때
func feed(m: String, auto := false) -> bool:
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
	if not auto or randf() < 0.4:
		sfx.emit("coin")
	match m:
		"push":
			var g := randf() < 0.035 + 0.03 * buff("push")
			drops.append({x = 20.0 + randf() * 120.0, v = p * (5.0 if g else 1.0), g = g, t = 0.0, p = p})
			use_buff("push")
		"plinko":
			var path := []
			for i in 6:
				path.append(randi() % 2)
			balls.append({path = path, p = p, t = 0.0, row = 0, b = 1.0 + 0.35 * buff("plinko")})
			use_buff("plinko")
		"wheel":
			wheel_q += 1
		"slot":
			slot_q += 1
			lever = 0.35
	return true


func pay(m: String, v: float, x: float, y: float) -> void:
	v *= bonus(m)
	if v <= 0:
		return
	popped.emit("+" + D.won(v), x, y, D.P.g4)
	income(v, x, y + 20)


## 동전 밀기 판에 처음 깔리는 동전. 한 개는 [x, y, 값, 금괴인지]
func fill_push() -> void:
	s.pc = []
	for i in 60:
		var g := i == 22 or i == 50
		s.pc.append([14.0 + (i % 15) * 9.4 + (i / 15 % 2) * 4, 80.0 + i / 15 * 6, price() * (5.0 if g else 1.0), g])


func push_edge() -> float:
	return 70.0 + sin(push_t * 1.7) * 8.0


func _step_push(dt: float) -> void:
	if not s.on.has("push"):
		return
	push_t += dt
	var e := push_edge()
	var c: Array = s.pc
	for i in range(drops.size() - 1, -1, -1):
		var d := drops[i]
		d.t += dt
		if d.t >= 0.4:
			c.append([d.x, e + 5.0, d.v, d.g])
			drops.remove_at(i)
	for a in c:
		if a[1] < e + 5.0:
			a[1] = e + 5.0
	c.sort_custom(func(a, b): return a[1] < b[1])
	# 겹친 동전끼리 밀어낸다
	var n := c.size()
	for k in 2:
		for i in n:
			var a: Array = c[i]
			for j in range(i + 1, n):
				var b: Array = c[j]
				var dy: float = (b[1] - a[1]) * 1.5
				if dy > 14.0:
					break
				var dx: float = b[0] - a[0]
				if dx > 9.0 or dx < -9.0 or dy > 9.0 or dy < -9.0:
					continue
				var d := sqrt(dx * dx + dy * dy)
				if d >= 9.0:
					continue
				if d == 0.0:
					d = 0.01
				var o := (9.0 - d) * 0.5
				var ux := dx / d
				var uy := dy / d
				a[0] -= ux * o
				b[0] += ux * o
				if uy >= 0.0:
					b[1] += uy * o * 1.1
					a[1] -= uy * o * 0.2
				else:
					a[1] -= uy * o * 1.1
					b[1] += uy * o * 0.2
	var v := 0.0
	var rest := []
	for a in c:
		a[0] = clampf(a[0], 13.0, 147.0)
		if a[1] > D.PUSH_FRONT:
			v += a[2] * 0.94
		else:
			rest.append(a)
	s.pc = rest
	if v > 0:
		sfx.emit("big" if v > price() * 3 else "clink")
		pay("push", v, 80, 100)


func _step_balls(dt: float) -> void:
	lit.t -= dt
	for i in range(balls.size() - 1, -1, -1):
		var b := balls[i]
		b.t += dt
		var r := int(b.t / 0.19)
		if r > b.row and r <= 6:
			b.row = r
			sfx.emit("peg")
		if b.t < 0.19 * 7:
			continue
		balls.remove_at(i)
		var k := 0
		for d in b.path:
			k += d
		var m := D.BINS[k]
		lit = {k = k, t = 0.5}
		if m >= 7:
			boomed.emit(0.6, 0.0)
		sfx.emit("big" if m >= 7 else "hit" if m >= 2 else "blank")
		pay("plinko", b.p * m * b.b, 221, 96)


func _step_wheel(dt: float) -> void:
	if not wheel.is_empty():
		wheel.t += dt
		var u := minf(1.0, wheel.t / 1.9)
		var old := ang
		ang = wheel.a + (wheel.z - wheel.a) * (1.0 - pow(1.0 - u, 3))
		if floori(old / 30.0) != floori(ang / 30.0):
			sfx.emit("peg")
		if u >= 1.0:
			ang = fmod(ang, 360.0)
			var w := wheel
			var c := D.RING[w.i]
			wheel = {}
			if c == w.bet:
				if c == 2:
					boomed.emit(0.8, 0.0)
				sfx.emit("jack" if c == 2 else "hit")
				pay("wheel", w.p * D.WH[c].m * w.b, 344, 60)
			else:
				sfx.emit("blank")
	elif wheel_q > 0:
		wheel_q -= 1
		var i := randi() % 12
		wheel = {a = ang, z = ceilf(ang / 360.0) * 360.0 + 1080.0 - (i * 30 + 15) + (randf() - 0.5) * 22.0, t = 0.0, i = i,
			bet = s.bet, p = price(), b = 1.0 + 0.3 * buff("wheel")}
		use_buff("wheel")


func _step_slot(dt: float) -> void:
	lever = maxf(0.0, lever - dt)
	if not spin.is_empty():
		spin.t += dt
		var stop := mini(3, int(spin.t / 1.1 * 3.01))
		if stop > spin.stop:
			spin.stop = stop
			sfx.emit("stop")
		if spin.t >= 1.1:
			var w := spin
			spin = {}
			reel = w.k
			if w.m > 0:
				var v: float = w.p * w.m
				if w.k[0] == 0:
					boomed.emit(1.0, 0.5)
					sfx.emit("jack")
					_say("잭팟! " + D.won(v * bonus("slot")))
				else:
					sfx.emit("hit")
				pay("slot", v, 508, 60)
	elif slot_q > 0:
		slot_q -= 1
		var b := buff("slot")
		var r := randf()
		var p7 := 0.03 + 0.025 * b
		var k: Array
		var m := 0.0
		if r < p7:
			k = [0, 0, 0]
			m = 6.0 * (1.0 + 0.4 * b)
		elif r < p7 + 0.08:
			k = [1, 1, 1]
			m = 3.0
		elif r < p7 + 0.32:
			k = [2, 2, 2]
			m = 1.9
		else:
			k = [randi() % 4, randi() % 4, randi() % 4]
			while k[0] == k[1] and k[1] == k[2]:
				k[2] = randi() % 4
		use_buff("slot")
		spin = {k = k, m = m, p = price(), t = 0.0, stop = 0}


# ───────── 뽑기와 장신구 ─────────
func draw_capsule() -> void:
	if not s.on.has("gacha") or not cap.is_empty() or not s.item.is_empty():
		return
	var c := price() * 3
	if s.cash < c:
		_say("뽑기는 %s이에요" % D.won(c))
		sfx.emit("no")
		return
	s.cash -= c
	var r := randf()
	var g := 0 if r < 0.6 else 1 if r < 0.92 else 2
	var pool := range(D.DECO.size()).filter(func(i): return D.DECO[i].g == g)
	cap = {t = 0.0, it = {i = pool.pick_random(), v = price() * D.DECO_VALUE[g]}}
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
	return true


func _sell_deco(it: Dictionary) -> void:
	popped.emit("+" + D.won(it.v), 320, 190, D.P.g4)
	sfx.emit("cash")
	income(it.v, 320, 220, false)


func sell_item() -> void:
	if not s.item.is_empty():
		_sell_deco(s.item)
		s.item = {}


func sell_shelf(i: int) -> void:
	if i < s.deco.size():
		_sell_deco(s.deco.pop_at(i))


# ───────── 주식 ─────────
func buy_stock(auto := false) -> void:
	if not s.on.has("stock"):
		return
	var p := price()
	var room: float = p * 40.0 - s.inv
	var a := minf(room, s.pot.stock if auto else s.cash if s.cash < p * 4 else s.cash / 2.0)
	if a < p * 0.5:
		if not auto:
			_say("이 이상은 살 수 없어요" if room < p else "돈이 모자라요")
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
	popped.emit(("+" if w >= 0 else "-") + D.won(absf(w)), 260, 170, D.P.n3 if w >= 0 else D.P.r3)
	s.sh = 0.0
	s.inv = 0.0
	sfx.emit("cash" if w >= 0 else "down")
	income(v, 380, 200, auto)


func _step_stock(dt: float) -> void:
	if s.up_t > 0:
		s.up_t -= dt
		if s.up_t <= 0:
			s.up = 0
	if not s.on.has("stock"):
		return
	stock_t += dt
	if stock_t <= 0.4:
		return
	stock_t -= 0.4
	s.lp += -0.012 * s.lp - 0.0008 + 0.0085 * s.up + (randf() + randf() + randf() - 1.5) * 0.036
	s.lp = clampf(s.lp, -1.4, 1.8)
	s.px.append(stock())
	if s.px.size() > 70:
		s.px.pop_front()
	if s.lv.bot:
		if s.sh > 0:
			var r: float = s.sh * stock() / s.inv
			if (r > 1.18 and s.up == 0) or r > 1.6 or r < 0.75:
				sell_stock(true)
		if s.pot.stock >= price() and (s.up > 0 or s.lp < -0.06):
			buy_stock(true)


# ───────── 시간 흐름 ─────────
func step(dt: float) -> void:
	if s.won:
		return
	s.t += dt
	if not s.cur.is_empty() and s.cur.auto >= 0 and not hold_ticket:
		s.cur.auto -= dt
		if s.cur.auto <= 0:
			sell()
	_step_hot(dt)
	_step_stock(dt)
	if s.lv.coin:
		feed_t -= dt
		if feed_t <= 0:
			feed_t = D.FEED_TIME[s.lv.fast]
			var o := open_machines()
			for i in o.size():
				turn += 1
				if feed(o[turn % o.size()], true):
					break
	_step_push(dt)
	_step_balls(dt)
	_step_wheel(dt)
	_step_slot(dt)
	if not cap.is_empty():
		cap.t += dt
		if cap.t > 1.1:
			s.item = cap.it
			cap = {}
			sfx.emit("jack" if D.DECO[s.item.i].g == 2 else "big")
			item_ready.emit()
	_step_broke(dt)
	if s.saved >= D.GOAL:
		s.won = true
		sfx.emit("jack")
		boomed.emit(2.0, 0.0)
		escaped.emit()


## 가끔 한 기계의 강화 효과가 2배가 된다
func _step_hot(dt: float) -> void:
	next_hot -= dt
	if hot != "":
		hot_t -= dt
		if hot_t <= 0:
			hot = ""
			next_hot = 30.0 + randf() * 20.0
	elif next_hot <= 0:
		var o := open_machines()
		if s.on.has("stock"):
			o.append("stock")
		if o.is_empty():
			next_hot = 10.0
			return
		hot = o.pick_random()
		hot_t = 18.0
		sfx.emit("up")
		_say("지금 %s 강화 효과 2배!" % D.M[hot].n, 5)


## 빈털터리가 되면 바닥에서 복권 한 장 값을 줍는다
func _step_broke(dt: float) -> void:
	var p := price()
	var busy: bool = not s.cur.is_empty() or not s.q.is_empty() or s.sh > 0 or not spin.is_empty() or slot_q > 0 \
		or not wheel.is_empty() or wheel_q > 0 or not balls.is_empty() or not drops.is_empty()
	if s.cash >= p or busy or s.pot.mach >= p or s.pot.stock >= p:
		s.broke = 0.0
		return
	s.broke += dt
	if s.broke > 4:
		s.broke = 0.0
		s.cash += p
		_say("바닥에서 돈을 주웠다!")
		sfx.emit("coin")
		rained.emit(500.0, 300.0, 556.0, 350.0, 3)


# ───────── 저장 ─────────
## 저장할 내용. 돌아가던 기계에 든 돈은 지갑으로, 나오던 캡슐은 그대로 돌려준다
func snapshot() -> Dictionary:
	var c := s.duplicate(true)
	var back := float((slot_q + wheel_q) * price())
	for b in balls:
		back += b.p
	for d in drops:
		back += d.p
	if not spin.is_empty():
		back += spin.p
	if not wheel.is_empty():
		back += wheel.p
	c.cash += back
	if not cap.is_empty():
		c.item = cap.it
	return c


## 저장본을 불러온다. 모양이 다르면 false를 돌려주고 새 게임을 유지한다
func restore(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	var f := fresh()
	for k in f:
		if d.has(k):
			if typeof(d[k]) != typeof(f[k]):
				return false
			f[k] = d[k]
	for k in ["lv", "ratio", "pot"]:
		f[k].merge(fresh()[k])
	reset()
	s = f
	next_ticket()
	return true
