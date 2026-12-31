extends RefCounted
## 복권 다섯 종류의 규칙: 칸의 자리, 결과 뽑기, 값, 언제 끝나는지. 그리는 것은 ticket.gd가 한다

const D := preload("res://scripts/data.gd")
const UP := 12 ## 강화 칸의 번호. 그림 칸은 0부터 많아야 11까지


## 한 장에 있는 칸 수
static func cells(k: String) -> int:
	return {cash = 6, count = 12, lucky = 8, dodge = 9, jack = 3}[k]


## 칸의 자리 (은박 점 단위, 가로 190 세로 90)
static func rect(k: String, i: int) -> Rect2i:
	match k:
		"count": return Rect2i(i % 4 * 95 / 2, i / 4 * 30, 47 + i % 2, 30)
		"lucky":
			if i < 2: # 윗줄은 행운 숫자
				return Rect2i(i * 95, 0, 95, 30)
			return Rect2i([0, 63, 127][(i - 2) % 3], 30 + (i - 2) / 3 * 30, [63, 64, 63][(i - 2) % 3], 30)
		"dodge": return Rect2i([3, 66, 130][i % 3], i / 3 * 30 + 3, 57, 24) # 옆 칸을 건드리지 않게 사이를 띄운다
		"jack": return Rect2i([0, 63, 127][i], 0, [63, 64, 63][i], 90)
	return Rect2i((i / 3) * 95, (i % 3) * 30, 95, 30)


## 무엇이 나왔는지 알아볼 수 있는 자리. 금액은 빼고 그림이나 숫자만
static func marks(k: String, i: int) -> Array[Rect2i]:
	var o := rect(k, i).position
	match k:
		"cash": return [Rect2i(o + Vector2i(2, 4), Vector2i(22, 22)), Rect2i(o + Vector2i(25, 4), Vector2i(22, 22))]
		"lucky": return [Rect2i(o + (Vector2i(36, 4) if i < 2 else Vector2i(2, 4)), Vector2i(22, 22))]
	return []


## 표의 확률대로 상금의 배수를 뽑는다
static func prize(k: String) -> int:
	var r := randf()
	for z in D.TICKET[k].prize:
		r -= z[1]
		if r < 0:
			return z[0]
	return 0


## 한 장의 결과를 뽑는다. v는 그 칸이 열리면 받는 돈
static func make(k: String, p: int) -> Array:
	var out := []
	var m := prize(k)
	var pics: Array = D.TICKET[k].pics
	match k:
		"cash": # 그림 두 개가 같으면 당첨
			for i in 6:
				var g := {v = 0.0, a = pics.pick_random(), b = 0}
				if i == 0 and m > 0:
					g.v = float(m * p)
					g.b = g.a
				else:
					g.b = pics[(pics.find(g.a) + 1 + randi() % (pics.size() - 1)) % pics.size()]
					g.lv = p * D.TICKET[k].prize.pick_random()[0]
				out.append(g)
			out.shuffle()
		"count": # 첫 그림이 나온 수만큼. m은 배수가 아니라 개수
			for i in 12:
				out.append({v = roundf(D.COUNT_UNIT * p) if i < m else 0.0, a = pics[0] if i < m else pics[1 + randi() % (pics.size() - 1)]})
			out.shuffle()
		"lucky": # 앞의 둘은 행운 숫자, 나머지는 내 숫자
			var n := range(1, 40)
			n.shuffle()
			for i in 8:
				out.append({v = 0.0, a = n[i], lv = p * D.TICKET[k].prize.pick_random()[0]})
			if m > 0:
				var w := randi_range(2, 7)
				out[w].a = out[randi() % 2].a
				out[w].v = float(m * p)
		"dodge": # 꽝 칸이 숨어 있다
			for i in 9:
				out.append({v = 0.0, bad = i < D.DODGE_BAD})
			out.shuffle()
		"jack": # 셋이 모두 같으면 당첨. 그림마다 상금이 정해져 있다
			var a: int = pics[D.TICKET[k].prize.map(func(z): return z[0]).find(m)] if m > 0 else -1
			for i in 3:
				out.append({v = 0.0, a = a if m > 0 else pics.pick_random()})
			if m > 0:
				out[2].v = float(m * p)
			elif out[0].a == out[1].a and out[1].a == out[2].a:
				out[2].a = pics[(pics.find(out[2].a) + 1) % pics.size()]
	return out


## 꽝 피하기에서 지금까지 피한 칸 수. 꽝을 만났으면 -1
static func safe(t: Dictionary) -> int:
	return -1 if t.get("bust", false) else t.get("safe", 0)


## 지금 팔면 받는 돈
static func value(t: Dictionary) -> float:
	match t.k:
		"dodge":
			return roundf(D.DODGE[safe(t) - 1] * t.p) if safe(t) > 0 else 0.0
		"jack":
			return 0.0 if t.open.has(false) else t.games[2].v
	var a := 0.0
	for i in t.games.size():
		if t.open[i]:
			a += t.games[i].v
	return a


## 더 긁어도 돈이 달라지지 않는지
static func ended(t: Dictionary) -> bool:
	if not t.open.has(false):
		return true
	match t.k:
		"cash": return value(t) > 0
		"lucky": return value(t) > 0 and t.open[0] and t.open[1]
		"dodge": return safe(t) < 0 or safe(t) == D.DODGE.size()
	return false


## 꽝이 틀림없는지: 사람이 이미 본 것(known: 칸과 자리마다 보이는지)만으로 안다
static func hopeless(t: Dictionary, seen: Callable) -> bool:
	match t.k:
		"cash":
			return range(6).all(seen) and not t.games.any(func(g): return g.a == g.b)
		"lucky":
			return range(8).all(seen) and not range(2, 8).any(func(i): return t.games[i].a in [t.games[0].a, t.games[1].a])
		"jack":
			var l := range(3).filter(func(i): return t.open[i]).map(func(i): return t.games[i].a)
			return l.any(func(a): return a != l[0])
	return false


## 종류마다 다른 규칙 한 줄
static func rule(k: String, p: int) -> String:
	match k:
		"count": return "별이 나온 수만큼, 하나에 %s" % D.won(roundf(D.COUNT_UNIT * p))
		"lucky": return "내 숫자가 행운 숫자와 같으면 당첨"
		"dodge": return "긁을수록 커지지만 꽝이 %d칸 있어요" % D.DODGE_BAD
		"jack": return "그림 3개가 모두 같으면 당첨"
	return "그림 2개가 같으면 당첨"


## 가장 크게 나올 수 있는 배수
static func top(k: String) -> float:
	return D.DODGE[-1] if k == "dodge" else D.COUNT_UNIT * D.TICKET.count.prize[-1][0] if k == "count" else D.TICKET[k].prize[-1][0]


## 확률표 한 줄
static func odds(k: String) -> String:
	if k == "dodge":
		return "피한 칸마다 " + ", ".join(D.DODGE.map(func(v): return D.short(v) + "배")) + ". 언제든 멈추고 팔 수 있어요"
	return "  ".join(D.TICKET[k].prize.map(func(z): return "%s %s%%" % ["%d개" % z[0] if k == "count" else "본전" if z[0] == 1 else "%d배" % z[0], D.short(z[1] * 100.0)]))
