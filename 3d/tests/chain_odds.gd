extends SceneTree
## 릴의 모든 자리를 세어 평균을 구한다. 구슬 값어치와 토큰이 앞으로 떨어지는 비율은 tests/chain.gd 로 잰 값을 넣는다
## godot --headless --path 3d -s res://tests/chain_odds.gd -- <구슬 값어치> <토큰 비율>

const D := preload("res://scripts/data.gd")
const G := preload("res://scripts/game.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var v := float(a[0])
	var g = load("res://chain/rules.gd").new()
	var st: Array = g.strips
	for mode in ["지금 슬롯", "구슬 더하고 상금 그대로", "체리 구슬 끔", "체리 구슬 켬"]:
		g.cherry = mode == "체리 구슬 켬"
		var cash := 0.0
		var ball := 0.0
		var miss := 0
		var some := 0
		var n := 0
		for i in D.REEL_LEN:
			for j in D.REEL_LEN:
				for k in D.REEL_LEN:
					n += 1
					var r: Dictionary = g.prize_of([i, j, k])
					if r.hit.is_empty():
						miss += 1
					cash += r.m if mode.begins_with("체리") else G.slot_eval(st, [i, j, k]).m
					ball += 0 if mode == "지금 슬롯" else r.n
					some += 1 if r.n else 0
		cash /= n
		ball /= n
		var pc := 0.0
		var pb := 0.0
		for i in 20000:
			var at: Array = G.slot_line(st, D.PIG)
			var r: Dictionary = g.prize_of(at)
			pc += (r.m if mode.begins_with("체리") else G.slot_eval(st, at).m) / 20000.0
			pb += 0.0 if mode == "지금 슬롯" else r.n / 20000.0
		var free := cash + ball * v
		var every: float = D.GAUGE.slot * n / miss + 1.0 # 꽝 게이지가 차는 데 걸리는 판
		cash += (pc - cash) / every
		ball += (pb - ball) / every
		var token: float = ball * 68.0 / 64.0 * g.TOKEN * float(a[1])
		print("%s: 슬롯 %.1f%% + 구슬 %.1f%% + 공짜 판 %.1f%% = %.1f%%  구슬 나오는 판 %.1f%%, 판마다 %.3f개, 공짜 판은 %.0f판에 한 번" % [mode, cash * 100, ball * v * 100, token * free * 100, (cash + ball * v + token * free) * 100, 100.0 * some / n, ball, 1.0 / maxf(token, 1e-9)])
	quit()
