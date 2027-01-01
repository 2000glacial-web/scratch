extends RefCounted
## 게임의 상태와 할 수 있는 일. 그림과 소리는 모른다

const D := preload("res://scripts/data.gd")
signal changed

var s := {}


func _init() -> void: reset()


func reset() -> void:
	var q := D.mk_quirk()
	var inv := []
	inv.resize(16)
	inv.fill(0)
	s = {v = 1, m = D.START, inv = inv, q = q, shelf = D.mk_shelf(q), packs = [], tools = {}, bl = randi_range(0, 2), hot = randi_range(0, 3),
		owe = 0, note = {}, op = 0, hit = 0, box = 0, best = 0, won = false, intro = false}


func val(c: int) -> int: return roundi(D.VAL[D.gr(c)] * (D.HOT if D.suit(c) == s.hot else 1.0))
func have() -> int: return s.inv.filter(func(x): return x > 0).size()
func worth() -> int: return range(16).reduce(func(a, c): return a + s.inv[c] * val(c), 0)
func dup_n() -> int: return s.inv.reduce(func(a, n): return a + maxi(0, n - 1), 0)
func dup_v() -> int: return range(16).reduce(func(a, c): return a + maxi(0, s.inv[c] - 1) * val(c), 0)
func move_day() -> void: s.hot = (s.hot + randi_range(1, 3)) % 4


func broke() -> bool:
	var need: int = D.PACK + (0 if s.shelf.size() else D.BUS)
	return s.packs.is_empty() and s.m < need and s.m + worth() < need and not D.HANDS.any(func(h): return D.hand_cards(h, s.inv).size() > 0)


func bus() -> bool:
	if s.m < D.BUS: return false
	s.m -= D.BUS
	s.shelf = D.mk_shelf(s.q)
	s.bl = randi_range(0, 2)
	move_day()
	changed.emit()
	return true


func buy_pack(p: Dictionary) -> bool:
	if s.m < D.PACK or not p in s.shelf: return false
	s.m -= D.PACK
	s.shelf.erase(p)
	s.packs.push_front(p)
	changed.emit()
	return true


func buy_box() -> bool:
	if s.m < D.BOX or s.packs.size() > D.MAX_PACKS: return false
	s.m -= D.BOX
	s.box += 1
	s.packs.append_array(D.mk_box(s.q, s.bl))
	s.bl = randi_range(0, 2)
	move_day()
	changed.emit()
	return true


func use(p: Dictionary, id: String) -> bool:
	if p.seen.has(id) or not s.tools.has(id): return false
	p.seen[id] = true
	changed.emit()
	return true


func sell_pack(p: Dictionary) -> int:
	if not p in s.packs: return 0
	var v := D.sealed(p)
	s.packs.erase(p)
	s.m += v
	changed.emit()
	return v


## 뜯는다. 카드마다 처음 보는 카드인지 돌려준다
func open(p: Dictionary) -> Array:
	s.packs.erase(p)
	var fresh := []
	for c in p.cards:
		fresh.append(s.inv[c] == 0)
		s.inv[c] += 1
	s.op += 1
	if p.kind: s.hit += 1
	for f in 2:
		var k := "%d%d%d" % [p.line, f, p.f[f]]
		if not s.note.has(k): s.note[k] = [0, 0]
		s.note[k][0] += 1
		if p.kind: s.note[k][1] += 1
	s.best = maxi(s.best, val(p.cards[2]))
	changed.emit()
	return fresh


func sell_card(c: int) -> int:
	if s.inv[c] < 1: return 0
	s.inv[c] -= 1
	s.m += val(c)
	changed.emit()
	return val(c)


func sell_dups() -> int:
	var t := dup_v()
	for c in 16: s.inv[c] = mini(1, s.inv[c])
	s.m += t
	changed.emit()
	return t


## 같은 카드 2장을 같은 등급의 없는 카드 1장으로. 3장 넘게 있을 때만
func swap(a: int, z: int) -> bool:
	if s.inv[a] < 3 or s.inv[z] > 0 or D.gr(a) != D.gr(z) or D.gr(a) == 3: return false
	s.inv[a] -= 2
	s.inv[z] += 1
	changed.emit()
	return true


func hand(i: int) -> Array:
	var c := D.hand_cards(D.HANDS[i], s.inv)
	if c.is_empty(): return []
	for x in c: s.inv[x] -= 1
	s.m += D.HANDS[i].pay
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


func finished() -> bool: return not s.won and not s.owe and have() == 16
func bankrupt() -> bool: return s.owe > 0 and broke()


func restore(d: Variant) -> bool:
	if not (d is Dictionary and d.get("v") == 1 and d.get("inv") is Array and d.inv.size() == 16 and d.get("m") is int and d.get("q") is Array and d.q.size() == 3 and d.get("shelf") is Array and d.get("packs") is Array):
		return false
	s.merge(d, true)
	return true
