extends RefCounted
## 게임의 상태와 할 수 있는 일. 그림과 소리는 모른다

const D := preload("res://scripts/data.gd")
signal changed

var s := {}


func _init() -> void: reset()


func reset() -> void:
	var q := D.mk_quirk()
	var inv := []
	inv.resize(D.N)
	inv.fill(0)
	s = {v = 2, m = D.START, inv = inv, q = q, wall = D.mk_wall(q), packs = [], tools = {}, hot = randi_range(0, 4),
		mult = [1.0, 1.0, 1.0], fever = [0, 0, 0], duds = 0, pin = [], peek = 0,
		owe = 0, note = {}, op = 0, hit = 0, box = 0, best = 0, won = false, intro = false}


func val(c: int) -> int: return roundi(D.VAL[D.gr(c)] * (D.HOT if D.tail(c) % 5 == s.hot else 1.0))
func have() -> int: return s.inv.filter(func(x): return x > 0).size()
func worth() -> int: return range(D.N).reduce(func(a, c): return a + s.inv[c] * val(c), 0)
func dup_n() -> int: return s.inv.reduce(func(a, n): return a + maxi(0, n - 1), 0)
func dup_v() -> int: return range(D.N).reduce(func(a, c): return a + maxi(0, s.inv[c] - 1) * val(c), 0)
func move_day() -> void: s.hot = (s.hot + randi_range(1, 4)) % 5
func shelf() -> Array: return s.wall.filter(func(h): return h.left > 0).map(func(h): return h.p)
func hook_of(p: Dictionary) -> Dictionary:
	for h in s.wall: if h.left > 0 and h.p == p: return h
	return {}


# ── 꽂는 카드 ──
func has(fx: int) -> bool: return s.pin.any(func(c): return D.FX_OF[c] == fx)
func spare(c: int) -> int: return s.inv[c] - (1 if c in s.pin else 0) ## 팔기, 족보, 교환에 쓸 수 있는 장수
func spare_inv() -> Array: return range(D.N).map(func(c): return spare(c))


func pin(c: int) -> bool:
	if s.packs.size() or not D.FX_OF.has(c) or s.inv[c] < 1 or c in s.pin or s.pin.size() >= D.SLOTS: return false
	s.pin.append(c)
	changed.emit()
	return true


func unpin(c: int) -> bool:
	if s.packs.size() or not c in s.pin: return false
	s.pin.erase(c)
	changed.emit()
	return true


# ── 값 ──
func bus_cost() -> int: return 0 if has(D.FREE) else D.BUS
func box_cost() -> int: return D.BOX - (1500 if has(D.CHEAP) else 0)
func hand_pay(i: int) -> int: return roundi(D.HANDS[i].pay * (1.1 if has(D.HAND) else 1.0))


## 안 뜯고 팔 때 받는 값
func sealed(p: Dictionary) -> int:
	var a := D.post(p)
	var e := D.ev(p.line)
	return maxi(100, roundi((a[0] * e[0] + a[1] * e[1] + a[2] * e[2]) * 0.9 * (1.2 if has(D.SEAL) else 1.0) / 50.0) * 50)


## 꽂은 카드도 빼면 팔 수 있으니 모두 센다
func broke() -> bool:
	if s.packs.size(): return false
	var all: int = s.m + worth()
	var left := shelf()
	var need := D.LINES[0].cost as int
	if left.size(): need = left.map(func(p): return D.LINES[p.line].cost).min()
	else:
		var free_ride: bool = has(D.FREE) and all - val(1) >= need
		need += 0 if free_ride else D.BUS
	return all < need and not range(D.HANDS.size()).any(func(i): return D.hand_cards(D.HANDS[i], s.inv).size() > 0)


# ── 하는 일 ──
func bus() -> bool:
	if s.m < bus_cost(): return false
	s.m -= bus_cost()
	for l in 3:
		if not has(D.KEEP) or s.fever[l]: s.mult[l] = 1.0
		s.fever[l] = 0
	s.duds = 0
	s.peek = 0
	s.wall = D.mk_wall(s.q)
	move_day()
	changed.emit()
	return true


func buy_pack(p: Dictionary) -> bool:
	var h := hook_of(p)
	var cost: int = D.LINES[p.line].cost
	if h.is_empty() or s.m < cost or s.packs.size() > D.MAX_PACKS: return false
	s.m -= cost
	h.left -= 1
	h.p = D.mk_loose(h.line, s.q)
	s.packs.push_front(p)
	changed.emit()
	return true


func buy_box() -> bool:
	if s.m < box_cost() or s.packs.size() > D.MAX_PACKS: return false
	s.m -= box_cost()
	s.box += 1
	s.duds = 0
	var b := D.mk_box(s.q, has(D.LION) and randf() < 0.5)
	for k in [[D.WINS, 1, 2], [D.DUDS, 2, 5]]:
		if has(k[0]):
			var l := b.filter(func(p): return (p.kind > 0) == (k[1] == 1))
			l.shuffle()
			for p in l.slice(0, k[2]): p.mark = k[1]
	s.packs.append_array(b)
	move_day()
	changed.emit()
	return true


## 도구를 쓸 수 없는 까닭. 쓸 수 있으면 빈 글
func why_not(p: Dictionary, id: String) -> String:
	if id == "metal" and has(D.LION): return "지금 꽂은 113번 카드 때문에 탐지기를 쓸 수 없어요"
	if not p in s.packs and p.seen.is_empty() and s.peek >= D.PEEK: return "이 가게에서는 팩 %d개까지만 검사할 수 있어요" % D.PEEK
	return ""


func use(p: Dictionary, id: String) -> bool:
	if p.seen.has(id) or not s.tools.has(id) or why_not(p, id): return false
	if not p in s.packs and p.seen.is_empty(): s.peek += 1
	p.seen[id] = 2 if (id == "scale" and has(D.FINE)) or (id == "metal" and has(D.SURE)) else 1
	changed.emit()
	return true


func sell_pack(p: Dictionary) -> int:
	if not p in s.packs: return 0
	var v := sealed(p)
	s.packs.erase(p)
	s.m += v
	changed.emit()
	return v


## 뜯는다. 화면에 보여 줄 내용을 돌려준다
func open(p: Dictionary) -> Dictionary:
	s.packs.erase(p)
	var l: int = p.line
	var at := D.best_at(p)
	var c: int = p.cards[at]
	var o := {fresh = [], at = at, c = c, win = p.kind > 0, base = D.VAL[D.gr(c)], m0 = s.mult[l], in_fever = s.fever[l] > 0, bonus = 0, extra = 0, started = false, ended = false}
	for x in p.cards:
		o.fresh.append(s.inv[x] == 0)
		s.inv[x] += 1
	s.op += 1
	if o.win:
		s.hit += 1
		s.duds = 0
		o.bonus = roundi(o.base * (o.m0 - 1) * (1.3 if D.gr(c) == 3 and has(D.JACK) else 1.0) / 10.0) * 10
	else:
		if has(D.TIP): o.extra += D.LINES[l].cost / 20
		if has(D.TRIO):
			s.duds += 1
			if s.duds % 3 == 0: o.extra += D.LINES[l].cost * 3 / 10
	if o.in_fever:
		s.fever[l] -= 1
		if s.fever[l] == 0:
			o.ended = true
			s.mult[l] = snappedf(1 + (o.m0 - 1) / 4, 0.01) if has(D.LEFT) else 1.0
	elif o.win:
		s.fever[l] = D.FEVER + (1 if has(D.LONG) else 0)
		o.started = true
	else: s.mult[l] = minf(D.MAX_MULT, snappedf(o.m0 + D.LINES[l].up + (0.03 if has(D.UP) else 0.0), 0.01))
	s.m += o.bonus + o.extra
	o.m1 = s.mult[l]
	o.fever = s.fever[l]
	for f in 2:
		var k := "%d%d%d" % [l, f, p.f[f]]
		if not s.note.has(k): s.note[k] = [0, 0]
		s.note[k][0] += 1
		if p.kind: s.note[k][1] += 1
	s.best = maxi(s.best, o.bonus)
	changed.emit()
	return o


func sell_card(c: int) -> int:
	if spare(c) < 1: return 0
	s.inv[c] -= 1
	s.m += val(c)
	changed.emit()
	return val(c)


func sell_dups() -> int:
	var t := dup_v()
	for c in D.N: s.inv[c] = mini(1, s.inv[c])
	s.m += t
	changed.emit()
	return t


## 같은 카드 2장을 같은 등급의 없는 카드 1장으로. 3장 넘게 있을 때만. 새로 받은 카드, 안 되면 -1
func swap(a: int) -> int:
	var l := missing(D.gr(a))
	if s.inv[a] < 3 or D.gr(a) == 3 or l.is_empty(): return -1
	var z: int = l.pick_random()
	s.inv[a] -= 2
	s.inv[z] += 1
	changed.emit()
	return z


func missing(g: int) -> Array: return range(D.FIRST[g], D.FIRST[g + 1]).filter(func(c): return s.inv[c] == 0)


## 겹친 카드로 먼저 내고, 안 되면 꽂은 것만 빼고 낸다
func hand_take(i: int) -> Array:
	var c := D.hand_cards(D.HANDS[i], s.inv, true)
	return c if c.size() else D.hand_cards(D.HANDS[i], spare_inv())


func hand(i: int) -> Array:
	var c := hand_take(i)
	if c.is_empty(): return []
	for x in c: s.inv[x] -= 1
	s.m += hand_pay(i)
	changed.emit()
	return c


func buy_tool(id: String) -> bool:
	var t := D.tool(id)
	if s.tools.has(id) or s.m < t.cost: return false
	s.m -= t.cost
	s.tools[id] = true
	changed.emit()
	return true


func loan() -> bool:
	if s.owe or not broke(): return false
	s.owe = D.REPAY
	s.m += D.LOAN
	changed.emit()
	return true


func repay() -> bool:
	if not s.owe or s.m < s.owe: return false
	s.m -= s.owe
	s.owe = 0
	changed.emit()
	return true


func finished() -> bool: return not s.won and not s.owe and have() == D.N
func bankrupt() -> bool: return s.owe > 0 and broke()


func restore(d: Variant) -> bool:
	if not (d is Dictionary and d.get("v") == 2 and d.get("inv") is Array and d.inv.size() == D.N and d.get("m") is int and d.get("q") is Array and d.q.size() == 3 and d.get("wall") is Array and d.get("packs") is Array and d.get("pin") is Array):
		return false
	s.merge(d, true)
	return true
