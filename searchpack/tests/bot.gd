extends SceneTree
## 봇이 처음부터 16종 완성까지 해 본다: godot --headless --path searchpack -s res://tests/bot.gd -- <판 수>
const D := preload("res://scripts/data.gd")
const Game := preload("res://scripts/game.gd")
const Bot := preload("res://scripts/bot.gd")
const SEC := {open = 6.0, buy = 3.0, use = 0.6, box = 2.0, bus = 2.0, hand = 3.0, swap = 4.0, dups = 2.0, sell = 3.0, tool = 4.0, loan = 3.0, repay = 3.0} ## 손으로 걸리는 시간 (어림)


func _init() -> void:
	var n := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args() else 200
	var mins := []
	var opens := []
	var lost := 0
	var loans := 0
	for i in n:
		seed(i + 1)
		var g := Game.new()
		var t := 0.0
		for k in 60000:
			if g.finished(): break
			var a := Bot.next(g)
			if a[0] == "stop":
				lost += 1
				break
			t += SEC[a[0]]
			var ok: Variant = true
			match a[0]:
				"loan":
					ok = g.loan()
					loans += 1
				"repay": ok = g.repay()
				"swap": ok = g.swap(a[1][0], a[1][1])
				"hand": ok = g.hand(a[1]).size() > 0
				"open": g.open(a[1])
				"tool": ok = g.buy_tool(a[1])
				"use": ok = g.use(a[1][0], a[1][1])
				"buy": ok = g.buy_pack(a[1])
				"box": ok = g.buy_box()
				"dups": ok = g.sell_dups() > 0
				"sell": ok = g.sell_card(a[1]) > 0
				"bus": ok = g.bus()
			if not ok or g.s.m < 0:
				print("잘못된 일: ", a[0])
				quit(1)
				return
		if g.finished():
			mins.append(t / 60)
			opens.append(g.s.op)
	mins.sort()
	opens.sort()
	print("%d판: 완성 %d, 파산 %d, 외상 %d번" % [n, mins.size(), lost, loans])
	if mins: print("걸린 시간(분, 어림) 10%% %.0f / 중간 %.0f / 90%% %.0f, 뜯은 팩 중간 %d" % [mins[mins.size() / 10], mins[mins.size() / 2], mins[mins.size() * 9 / 10], opens[opens.size() / 2]])
	quit()
