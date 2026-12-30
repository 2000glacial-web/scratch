extends Control
## 룰렛 베팅판. 실제 유럽식 판처럼 숫자, 숫자 사이의 선, 바깥 칸을 눌러 건다

const D := preload("res://scripts/data.gd")
const C := Vector2(50, 46) ## 숫자 한 칸
const X0 := 50.0 ## 0번 칸의 너비
var game: RefCounted
var font: Font = preload("res://fonts/Galmuri11.ttf")
var over := []
var spots := [] ## 바깥 칸: [자리, 이름, 숫자들]


func _ready() -> void:
	custom_minimum_size = Vector2(X0 + C.x * 13 + 4, C.y * 5 + 4)
	for r in 3: # 세로줄 (2대 1)
		spots.append([Rect2(X0 + C.x * 12, C.y * r, C.x, C.y), "2:1", range(3 - r, 37, 3)])
	for i in 3:
		spots.append([Rect2(X0 + C.x * 4 * i, C.y * 3, C.x * 4, C.y), "%d~%d" % [i * 12 + 1, i * 12 + 12], range(i * 12 + 1, i * 12 + 13)])
	var out := [["1~18", range(1, 19)], ["짝수", range(2, 37, 2)], ["빨강", Array(D.RED)], ["검정", Array(D.BLACK)], ["홀수", range(1, 37, 2)], ["19~36", range(19, 37)]]
	for i in 6:
		spots.append([Rect2(X0 + C.x * 2 * i, C.y * 4, C.x * 2, C.y), out[i][0], out[i][1]])
	mouse_exited.connect(func(): over = []; queue_redraw())


func num_rect(n: int) -> Rect2:
	return Rect2(0, 0, X0, C.y * 3) if n == 0 else Rect2(X0 + (n - 1) / 3 * C.x, (2 - (n - 1) % 3) * C.y, C.x, C.y)


## 누른 자리가 뜻하는 내기. 숫자 가운데는 한 숫자, 두 칸 사이 선은 두 숫자, 네 칸이 만나는 곳은 네 숫자,
## 숫자판 아래쪽 선은 세 숫자(한 줄) 또는 여섯 숫자(두 줄)
func bet_at(p: Vector2) -> Array:
	var y3 := C.y * 3
	if p.x >= X0 and p.x < X0 + C.x * 12 and p.y >= 0 and p.y < y3 + 7:
		var col := int((p.x - X0) / C.x)
		var fx := (p.x - X0) / C.x - col
		var side := -1 if fx < 0.2 else 1 if fx > 0.8 else 0
		if p.y > y3 - 7: # 아래쪽 선
			var a := range(col * 3 + 1, col * 3 + 4)
			if side != 0 and col + side >= 0 and col + side < 12:
				a += range((col + side) * 3 + 1, (col + side) * 3 + 4)
			elif side < 0: # 0, 1, 2, 3
				a.push_front(0)
			a.sort()
			return a
		var row := int(p.y / C.y)
		var fy := p.y / C.y - row
		var up := -1 if fy < 0.2 and row > 0 else 1 if fy > 0.8 and row < 2 else 0
		var out := [col * 3 + 3 - row]
		if up != 0:
			out.append(col * 3 + 3 - row - up)
		if side != 0 and col + side >= 0 and col + side < 12:
			for n in out.duplicate():
				out.append(n + side * 3)
		elif side < 0: # 0과 맞닿은 선
			out.append(0)
		out.sort()
		return out
	if Rect2(0, 0, X0, y3).has_point(p):
		return [0]
	for q in spots:
		if q[0].has_point(p):
			var a: Array = q[2].duplicate()
			a.sort()
			return a
	return []


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		over = bet_at(e.position)
		queue_redraw()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not over.is_empty():
		game.s.wager = over.duplicate()
		game.sfx.emit("coin")


func _text(r: Rect2, t: String, px: int) -> void:
	draw_string(font, r.position + Vector2(0, r.size.y / 2 + px * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, Color("fff1d0"))


func _draw() -> void:
	var w: Array = game.s.wager
	draw_rect(Rect2(Vector2.ZERO, size), Color("0f4a2c"))
	for n in 37:
		var r := num_rect(n)
		draw_rect(r.grow(-2), Color("1f8a4a") if n == 0 else Color("b3242a") if n in D.RED else Color("17141a"))
		if n in over:
			draw_rect(r.grow(-2), Color(1, 1, 1, 0.25))
		_text(r, str(n), 20)
		draw_rect(r, Color("d9c79a"), false, 1.5)
	for q in spots:
		var c := Color("b3242a") if q[1] == "빨강" else Color("17141a") if q[1] == "검정" else Color("14603a")
		draw_rect(q[0].grow(-2), c.lightened(0.2) if q[2].size() == over.size() and q[2].all(func(n): return n in over) else c)
		_text(q[0], q[1], 18)
		draw_rect(q[0], Color("d9c79a"), false, 1.5)
	# 칩: 바깥 내기는 그 칸에, 숫자 내기는 건 숫자들의 가운데에
	var at := Vector2.ZERO
	for q in spots:
		if q[2].size() == w.size() and q[2].all(func(n): return n in w):
			at = q[0].position + Vector2(q[0].size.x - 15, 15)
	if at == Vector2.ZERO:
		for n in w:
			at += num_rect(n).get_center() / w.size()
		if w.size() in [3, 6] and not 0 in w:
			at.y = C.y * 3
	draw_circle(at, 13, Color("2a1405"))
	draw_circle(at, 11.5, Color("ffb84a"))
	draw_circle(at, 6.5, Color("fff1d0"))


func _process(_dt: float) -> void:
	queue_redraw()
