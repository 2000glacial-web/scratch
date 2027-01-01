extends RefCounted
## 사람 대신 할 일을 고른다. 시험 모드의 '손 대신 하기'와 자동 점검이 함께 쓴다

const D := preload("res://scripts/data.gd")
const PINS := [110, 113, 90, 111, 92, 60, 0, 62, 112, 61, 91, 2, 3, 93, 63, 1] ## 꽂고 싶은 순서


## 수첩에서 그 팩의 인쇄 버릇을 짐작한다. 아직 모르면 빈 목록
static func habit(s: Dictionary, line: int) -> Array:
	var best := []
	var top := 0.0
	for f in 2:
		var a: Array = s.note.get("%d%d0" % [line, f], [0, 0])
		var b: Array = s.note.get("%d%d1" % [line, f], [0, 0])
		if a[0] + b[0] < 24 or a[0] == 0 or b[0] == 0: continue
		var gap: float = float(a[1]) / a[0] - float(b[1]) / b[0]
		if absf(gap) > top:
			top = absf(gap)
			best = [f, 0 if gap > 0 else 1]
	return best


static func odds(s: Dictionary, p: Dictionary, pr := []) -> Array:
	var a := D.post(p, pr)
	var h := habit(s, p.line)
	if h:
		var yes: bool = p.f[h[0]] == h[1]
		for i in 3: a[i] *= (D.QUIRK_HIT if yes else 1 - D.QUIRK_HIT) if i else (D.QUIRK_DUD if yes else 1 - D.QUIRK_DUD)
		var t: float = a[0] + a[1] + a[2]
		a = a.map(func(x): return x / t)
	return a


## 사기 전에 셈한 팩의 값어치 - 값
static func gain(s: Dictionary, p: Dictionary) -> float:
	var a := odds(s, p, D.LINES[p.line].p)
	var e := D.ev(p.line)
	var m: float = s.mult[p.line] - 1
	var rich: float = [0.0, 0.1, 0.25][p.line] * D.LINES[p.line].cost if s.m > 40000 else 0.0 # 꽝이어도 배수가 오르는 몫
	return a[0] * e[0] + a[1] * (e[1] + D.VAL[2] * m) + a[2] * (e[2] + D.VAL[3] * m) - D.LINES[p.line].cost + rich


## 조용한 팩부터, 쓸 만한 배수로 피버가 터졌으면 당첨 같은 팩부터
static func pick(s: Dictionary) -> Dictionary:
	var best := {}
	var top := 0.0
	for p in s.packs:
		var a := odds(s, p)
		var v: float = a[1] + 5 * a[2]
		if not (s.fever[p.line] and s.mult[p.line] >= 1.6): v = -v
		if best.is_empty() or v > top:
			best = p
			top = v
	return best


## [할 일, 대상]
static func next(g: RefCounted) -> Array:
	var s: Dictionary = g.s
	if g.broke(): return ["stop"] if s.owe else ["loan"]
	if s.owe and s.m >= s.owe + 5000: return ["repay"]
	for c in D.FIRST[3]: if s.inv[c] >= 3 and g.missing(D.gr(c)).size(): return ["swap", c]
	for i in range(D.HANDS.size() - 1, -1, -1):
		var c := D.hand_cards(D.HANDS[i], s.inv, true)
		if c.size() and D.HANDS[i].pay > c.reduce(func(a, x): return a + g.val(x), 0): return ["hand", i]
	if s.packs.size():
		for p in s.packs: for id in s.tools: if not p.seen.has(id) and g.why_not(p, id) == "": return ["use", [p, id]]
		return ["open", pick(s)]
	for t in D.TOOLS: if not s.tools.has(t.id) and s.m > t.cost + 20000: return ["tool", t.id]
	if s.m >= 2000: for c in PINS:
		if s.inv[c] and not c in s.pin:
			if c == 112 and s.tools.has("metal"): continue
			if s.pin.size() < D.SLOTS: return ["pin", c]
			var worst: int = s.pin.reduce(func(a, x): return x if PINS.find(x) > PINS.find(a) else a)
			if PINS.find(worst) > PINS.find(c): return ["unpin", worst]
	var left: Array = g.shelf()
	if s.peek < D.PEEK: # 가장 그럴듯한 팩부터 도구로 본다
		for p in left: if p.line == 2 or s.m < 40000: for id in s.tools: if not p.seen.has(id) and g.why_not(p, id) == "": return ["use", [p, id]]
	var best := {}
	for p in left:
		if s.m >= D.LINES[p.line].cost * (1 if p.line == 0 else 3) and (best.is_empty() or gain(s, p) / D.LINES[p.line].cost > gain(s, best) / D.LINES[best.line].cost): best = p
	var early: bool = D.LINES.size() > 0 and habit(s, 1).is_empty() and s.m > 30000 # 비싼 팩도 몇 개는 뜯어 봐야 버릇을 안다
	if best and (gain(s, best) > 0 or early): return ["buy", best]
	if s.m >= g.box_cost(): return ["box"]
	if g.dup_n(): return ["dups"]
	if s.m < 1000 + g.bus_cost():
		if left.size() and s.m >= 1000 and best: return ["buy", best]
		for c in D.N: if g.spare(c): return ["sell", c]
		if s.pin: return ["unpin", s.pin[0]]
	if best and randf() < 0.7: return ["buy", best]
	return ["bus"]
