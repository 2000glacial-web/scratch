extends SceneTree
## 봇이 처음부터 120종 완성까지 해 본다: godot --headless --path searchpack -s res://tests/bot.gd -- <판 수> <씨앗>
const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Bot := preload("res://scripts/bot.gd")
const SEC := {buy = 2.5, use = 0.6, box = 2.0, bus = 2.0, hand = 3.0, swap = 4.0, dups = 2.0, sell = 3.0, tool = 4.0, loan = 3.0, repay = 3.0, pin = 4.0, unpin = 4.0} ## 손으로 걸리는 시간 (어림)


func _init() -> void: run()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a else 100
	var base := int(a[1]) if a.size() > 1 else 0
	if n == 0:
		lines()
		return
	var mins := []
	var opens := []
	var lost := 0
	var loans := 0
	var half := []
	var byline := [0, 0, 0]
	for i in n:
		seed(base + i + 1)
		var g := Game.new()
		var t := 0.0
		var h := 0.0
		for k in 30000:
			if k == 29990: print("끝나지 않음 ", base + i + 1, " ", g.have(), " ", g.s.m, " ", Bot.next(g)[0], " ", D.GR.map(func(x): return g.missing(D.GR.find(x)).size()))
			if g.finished(): break
			if h == 0.0 and g.have() >= 100: h = t
			var x := Bot.next(g)
			if x[0] == "stop":
				lost += 1
				break
			var ok: Variant = true
			if x[0] == "open":
				t += 2.5 + x[1].cards.size() * 0.9 # 뜯고 한 장씩 넘기기
				byline[x[1].line] += 1
				g.open(x[1])
			else:
				t += SEC[x[0]]
				match x[0]:
					"loan":
						ok = g.loan()
						loans += 1
					"repay": ok = g.repay()
					"swap": ok = g.swap(x[1]) >= 0
					"hand": ok = g.hand(x[1]).size() > 0
					"tool": ok = g.buy_tool(x[1])
					"use": ok = g.use(x[1][0], x[1][1])
					"buy": ok = g.buy_pack(x[1])
					"box": ok = g.buy_box()
					"dups": ok = g.sell_dups() > 0
					"sell": ok = g.sell_card(x[1]) > 0
					"bus": ok = g.bus()
					"pin": ok = g.pin(x[1])
					"unpin": ok = g.unpin(x[1])
			if not ok or g.s.m < 0:
				print("잘못된 일: ", x[0], " ", x[1] if x.size() > 1 else "")
				quit(1)
				return
		if g.finished():
			mins.append(t / 60)
			half.append(h / 60)
			opens.append(g.s.op)
	mins.sort()
	opens.sort()
	half.sort()
	print("%d판: 완성 %d, 파산 %d, 외상 %d번, 뜯은 팩 5장 %d 7장 %d 10장 %d" % [n, mins.size(), lost, loans, byline[0] / n, byline[1] / n, byline[2] / n])
	if mins: print("분(어림) 10%% %.0f / 중간 %.0f / 90%% %.0f, 100종까지 중간 %.0f분, 뜯은 팩 중간 %d" % [mins[mins.size() / 10], mins[mins.size() / 2], mins[mins.size() * 9 / 10], half[half.size() / 2], opens[opens.size() / 2]])
	quit()


## 팩마다 무작정 뜯을 때의 손익 (유행과 족보 빼고)
func lines() -> void:
	for l in 4:
		var g := Game.new()
		g.s.m = 0
		var n := 20000
		var spent := 0
		var cards := 0
		for i in n:
			if l == 3:
				if i % 20 == 0:
					g.s.packs = D.mk_box(g.s.q)
					spent += D.BOX
				g.s.packs.shuffle()
			else:
				g.s.packs = [D.mk_loose(l, g.s.q)]
				spent += D.LINES[l].cost
			var p: Dictionary = g.s.packs[0]
			for c in p.cards: cards += D.VAL[D.gr(c)]
			g.open(p)
		print("%s: 한 팩에 카드 %d + 배수 상금 %d = 값의 %.0f%%" % ["상자" if l == 3 else D.LINES[l].n, cards / n, g.s.m / n, 100.0 * (cards + g.s.m) / spent])
	quit()
