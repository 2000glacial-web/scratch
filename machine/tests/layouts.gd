extends RefCounted
## 시험에 쓰는 배치. [벽 단계, [부품, x, y(벽 위에서 아래로), 방향]...]
const ALL := {
	empty = [0],
	fork1 = [0, ["fork", 0, 1.5]],
	slot1 = [0, ["slot", 0, 1.5]],
	push1 = [0, ["pusher", 0, 1.5]],
	wheel1 = [0, ["wheel", 0, 1.6]],
	# 작은 벽
	fork2 = [0, ["fork", 0, 1.1], ["fork", 0, 2.8]],
	push3 = [0, ["pusher", -0.2, 0.9], ["pusher", 0.2, 2.1, -1], ["pusher", -0.2, 3.3]],
	slotmix = [0, ["fork", 0, 1.1], ["slot", -1.0, 2.9], ["slot", 1.0, 2.9]],
	wheelpush = [0, ["pusher", -0.3, 0.9], ["wheel", 1.0, 2.55], ["fork", -0.9, 2.9]],
	# 셋째 벽 (8.6 x 9)
	safe = [2, ["pusher", 0, 0.9], ["pusher", 1.5, 2.2, -1], ["pusher", -0.6, 3.5], ["pusher", 1.4, 4.8, -1], ["pusher", -0.6, 6.1], ["pusher", 1.4, 7.4, -1]],
	shot = [2, ["fork", 0, 1.1], ["fork", 0, 2.75], ["fork", 0, 4.4], ["fork", 0, 6.05], ["fork", 0, 7.7]],
	slots = [2, ["slot", 0, 1.2], ["slot", -0.8, 3.1], ["slot", 0.8, 3.1], ["slot", 0, 5.0], ["slot", -1.6, 5.0], ["slot", 1.6, 5.0], ["slot", -0.8, 7.0], ["slot", 0.8, 7.0]],
	wheelbig = [2, ["pusher", 0, 0.9], ["wheel", 2.1, 2.9], ["pusher", 0.8, 4.7, -1], ["pusher", -0.6, 6.0], ["pusher", 1.4, 7.3, -1]],
	pyramid = [2, ["fork", 0, 1.1], ["fork", 0, 2.75], ["slot", -0.8, 4.5], ["slot", 0.8, 4.5], ["pusher", -1.5, 6.1], ["pusher", 1.5, 6.1], ["wheel", 0, 7.8]],
	# 사진용: 5분쯤, 10분쯤
	five = [1, ["fork", 0, 1.1], ["slot", -1.0, 2.9], ["slot", 1.0, 2.9], ["pusher", -1.5, 4.8], ["pusher", 1.5, 4.8], ["peg", 0, 5.9], ["peg", -2.2, 1.6], ["peg", 2.2, 1.6]],
	ten = [3, ["fork", 0, 1.1], ["slot", -0.8, 2.9], ["slot", 0.8, 2.9], ["pusher", -1.5, 4.8], ["pusher", 1.5, 4.8], ["wheel", 0, 6.7], ["slot", -1.7, 6.6], ["slot", 1.7, 6.6], ["fork", -3.4, 6.6], ["fork", 3.4, 6.6], ["pusher", 0, 8.6], ["pusher", 2.8, 8.6], ["pusher", -2.8, 8.6], ["fork", 0, 10.5], ["fork", 1.7, 10.5], ["fork", -1.7, 10.5], ["peg", -4.6, 9.8], ["peg", 4.6, 9.8]],
}


static func build(r: Node3D, id: String) -> void:
	var l: Array = ALL[id]
	r.size = l[0]
	r.wall()
	r.money = 1 << 40
	for p in l.slice(1):
		if not r.add_part(p[0], Vector2(p[1], r.top() - p[2]), p[3] if p.size() > 3 else 1):
			push_error("%s: %s 을(를) 놓을 수 없음" % [id, p])
