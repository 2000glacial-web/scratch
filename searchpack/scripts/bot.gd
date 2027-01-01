extends RefCounted
## 사람 대신 할 일을 고른다. 시험 모드의 '손 대신 하기'와 자동 점검이 함께 쓴다

const D := preload("res://scripts/data.gd")


## 수첩에서 그 라인의 인쇄 버릇을 짐작한다. 아직 모르면 빈 목록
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


## 사기 전에 셈한 팩의 값어치
static func _ev(s: Dictionary, p: Dictionary) -> float:
	var a := D.post(p, D.LOOSE)
	var h := habit(s, p.line)
	if h:
		var yes: bool = p.f[h[0]] == h[1]
		for i in 3: a[i] *= (D.QUIRK_HIT if yes else 1 - D.QUIRK_HIT) if i else (D.QUIRK_DUD if yes else 1 - D.QUIRK_DUD)
		var t: float = a[0] + a[1] + a[2]
		a = a.map(func(x): return x / t)
	return a[0] * D.EV[0] + a[1] * D.EV[1] + a[2] * D.EV[2]


## [할 일, 대상]
static func next(g: RefCounted) -> Array:
	var s: Dictionary = g.s
	if g.broke(): return ["stop"] if s.owe else ["loan"]
	if s.owe and s.m >= s.owe + 3000: return ["repay"]
	if g.have() < 16:
		for c in 16: # 남는 카드로 빈칸 메우기
			if s.inv[c] >= 3 and D.gr(c) < 3:
				for q in 4:
					if s.inv[q * 4 + D.gr(c)] == 0: return ["swap", [c, q * 4 + D.gr(c)]]
	for i in range(D.HANDS.size() - 1, -1, -1):
		var c := D.hand_cards(D.HANDS[i], s.inv, true)
		if c.size() and D.HANDS[i].pay > c.reduce(func(a, x): return a + g.val(x), 0): return ["hand", i]
	if s.packs.size(): return ["open", s.packs[0]]
	for t in D.TOOLS:
		if not s.tools.has(t.id) and s.m > t.cost * 1.25 + 4000: return ["tool", t.id]
	var eye: bool = s.tools.has("scale") or s.tools.has("metal") or (s.shelf.size() > 0 and habit(s, s.shelf[0].line).size() > 0)
	for p in s.shelf:
		for id in s.tools:
			if not p.seen.has(id): return ["use", [p, id]]
	if eye and s.m >= D.PACK:
		for p in s.shelf: if _ev(s, p) > 1100: return ["buy", p]
	if s.m >= D.BOX + 1500 and not eye: return ["box"]
	if g.dup_n() and s.m < 3000: return ["dups"]
	if s.m < D.PACK + D.BUS: # 마지막 돈까지 쓴다
		if s.shelf.size() and s.m >= D.PACK: return ["buy", s.shelf[0]]
		for c in 16: if s.inv[c]: return ["sell", c]
	if s.shelf.size() and not eye: return ["buy", s.shelf[0]]
	return ["bus"]
