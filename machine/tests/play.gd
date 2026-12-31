extends SceneTree
## 사람처럼 사고 붙이며 10분을 해 본다. 분마다 돈과 벽을 적는다
## godot --headless --fixed-fps 10 -s tests/play.gd -- <방식: mix, safe, wheel, lazy> <씨앗>
const D := preload("res://scripts/data.gd")
const Rig := preload("res://scripts/rig.gd")
## 벽 단계마다 사서 붙이는 차례 (y는 위에서 아래로)
const PLAN := {
	mix = [
		[["fork", 0, 1.1], ["slot", -1.0, 2.9], ["slot", 1.0, 2.9]],
		[["fork", 0, 1.1], ["slot", -1.0, 2.9], ["slot", 1.0, 2.9], ["pusher", -1.5, 4.8], ["pusher", 1.5, 4.8]],
		[["fork", 0, 1.1], ["slot", -0.8, 2.9], ["slot", 0.8, 2.9], ["pusher", -1.5, 4.8], ["pusher", 1.5, 4.8], ["wheel", 0, 6.7], ["slot", -1.7, 6.6], ["slot", 1.7, 6.6], ["fork", -3.3, 6.6]],
		[["fork", 0, 1.1], ["slot", -0.8, 2.9], ["slot", 0.8, 2.9], ["pusher", -1.5, 4.8], ["pusher", 1.5, 4.8], ["wheel", 0, 6.7], ["slot", -1.7, 6.6], ["slot", 1.7, 6.6], ["fork", -3.4, 6.6], ["pusher", 0, 8.6], ["pusher", 2.8, 8.6], ["pusher", -2.8, 8.6], ["fork", 0, 10.5], ["fork", 1.7, 10.5]]],
	safe = [
		[["pusher", -0.2, 0.9], ["pusher", 0.2, 2.1, -1], ["pusher", -0.2, 3.3]],
		[["pusher", 0, 0.9], ["pusher", 1.2, 2.2, -1], ["pusher", -0.6, 3.5], ["pusher", 1.0, 4.8, -1], ["pusher", -0.6, 6.1]],
		[["pusher", 0, 0.9], ["pusher", 1.5, 2.2, -1], ["pusher", -0.6, 3.5], ["pusher", 1.4, 4.8, -1], ["pusher", -0.6, 6.1], ["pusher", 1.4, 7.4, -1]],
		[["pusher", 0, 0.9], ["pusher", 1.5, 2.2, -1], ["pusher", -0.6, 3.5], ["pusher", 1.4, 4.8, -1], ["pusher", -0.6, 6.1], ["pusher", 1.4, 7.4, -1], ["pusher", -0.6, 8.7], ["pusher", 1.4, 10.0, -1]]],
	wheel = [
		[["pusher", -0.2, 0.9], ["pusher", 0.2, 2.1, -1]],
		[["pusher", 0, 0.9], ["wheel", 1.9, 2.7], ["pusher", 0.4, 4.6, -1]],
		[["pusher", 0, 0.9], ["wheel", 2.1, 2.9], ["pusher", 0.8, 4.7, -1], ["pusher", -0.6, 6.0], ["pusher", 1.4, 7.3, -1]],
		[["pusher", 0, 0.9], ["wheel", 2.1, 2.9], ["pusher", 0.8, 4.7, -1], ["pusher", -0.6, 6.0], ["pusher", 1.4, 7.3, -1], ["pusher", -0.6, 8.6], ["pusher", 1.4, 9.9, -1]]],
}
var r: Rig
var plan: Array


func _init() -> void:
	run.call_deferred()


## 돈이 되면 다음 것을 산다. 손이 느린 사람처럼 3초에 하나씩
func shop() -> void:
	var keep: int = D.VALUE[r.bet] * 12
	if r.hole + 1 < D.HOLE.size() and r.money >= D.HOLE[r.hole + 1] + D.VALUE[r.hole + 1] * 5:
		r.buy_hole()
		return
	var l: Array = plan[r.size]
	var have := r.parts.size()
	if have < l.size():
		var p: Array = l[have]
		if r.price(p[0]) + keep <= r.money:
			if not r.add_part(p[0], Vector2(p[1], r.top() - p[2]), p[3] if p.size() > 3 else 1):
				print("놓을 수 없음 ", r.size, p)
				quit()
	elif r.size + 1 < D.WALLS.size() and r.money >= D.WALLS[r.size + 1][2] + keep:
		r.buy_wall()
		for q in r.parts.duplicate(): # 떼어서 새 벽에 다시 붙인다
			r.remove_part(q)
	elif r.money > r.price("peg") * 100 and r.bet < r.hole:
		r.bet = r.hole


func run() -> void:
	var a := OS.get_cmdline_user_args()
	seed(int(a[1]) * 104729 + 5)
	r = Rig.new()
	root.add_child(r)
	plan = PLAN[a[0]]
	var broke := [0]
	var big := []
	r.event.connect(func(w, _p, n):
		if w == "broke":
			broke[0] += 1
		if w in ["seven", "boost"]:
			big.append("%d:%02d %s %d" % [r.time / 60, int(r.time) % 60, w, n]))
	var line := PackedStringArray()
	var tick := 0
	while tick < 36000:
		await physics_frame
		tick += 1
		r.holding = fmod(r.time, 20.0) < 16.0 # 가끔 손을 뗀다
		while r.bet > 0 and r.money < D.VALUE[r.bet] * 5:
			r.bet -= 1
		if tick % 180 == 0:
			if r.bet < r.hole and r.money >= D.VALUE[r.hole] * 30:
				r.bet = r.hole
			shop()
		if tick % 3600 == 0:
			line.append("%s(벽%d, %s, %d)" % [D.won(r.money), r.size + 1, D.won(D.VALUE[r.bet]), r.parts.size()])
	print("평균 %s %s: %s | 빈손 %d번 | %s" % [a[0], a[1], " ".join(line), broke[0], big])
	quit()
