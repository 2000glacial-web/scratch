extends Control
## 빚 달력. strip이면 화면 위의 작은 줄, 아니면 벽과 장부 창에 거는 큰 종이

const D := preload("res://scripts/data.gd")
const INK := Color("3a2f28")
const RED := Color("c3261c")
var game: RefCounted
var strip := false
var font: Font = preload("res://fonts/Galmuri11.ttf")
var big: Font = preload("res://fonts/Galmuri14.ttf")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if strip:
		_strip()
	else:
		_paper()


func _cross(r: Rect2, c: Color, w: float) -> void:
	var q := r.grow(-r.size.x * 0.2)
	draw_line(q.position, q.end, c, w)
	draw_line(Vector2(q.end.x, q.position.y), Vector2(q.position.x, q.end.y), c, w)


## 이번에 갚을 날까지 다섯 칸
func _strip() -> void:
	var from: int = game.s.round * D.TERM
	var today: int = game.day() - 1
	var bad: bool = game.in_danger()
	var n: int = D.TERM + (1 if game.s.delayed else 0)
	for i in n:
		var r := Rect2(i * 22, 1, 18, 18)
		var d := from + i
		draw_rect(r, Color("5a2018") if bad else Color("2a2620"))
		if d == today and game.guest.is_empty(): # 오늘은 지난 만큼 차오른다
			var u := fmod(game.s.clock, D.DAY) / D.DAY
			draw_rect(Rect2(r.position, Vector2(18 * u, 18)), Color("ff6a4a") if bad else Color("ffb84a"))
		elif d < today or not game.guest.is_empty():
			draw_rect(r, Color("8a5a2a"))
			_cross(r, Color("1c1510"), 2)
		draw_rect(r, Color("ff5a40") if i == n - 1 else Color("a8906a"), false, 2)


func _paper() -> void:
	var s: Dictionary = game.s
	var w := size.x
	var u := w / 320.0
	draw_rect(Rect2(Vector2.ZERO, size), Color("e9dfc2"))
	draw_rect(Rect2(0, 0, w, 58 * u), RED)
	draw_string(big, Vector2(0, 41 * u), "빚 %s" % D.won(D.GOAL), HORIZONTAL_ALIGNMENT_CENTER, w, int(32 * u), Color("fff2d6"))
	var today: int = game.day()
	var bad: bool = game.in_danger()
	var free: bool = game.free_now()
	for row in D.DEBT.size():
		var y := (70 + row * 72) * u
		var done: int = s.paid[row] if row < s.paid.size() else -1
		for i in D.TERM:
			var d := row * D.TERM + i + 1
			var r := Rect2((12 + i * 38) * u, y, 34 * u, 34 * u)
			if d == today and not free:
				draw_rect(r, Color("ffd36a") if not bad else Color("ff9a80"))
			draw_rect(r, INK if d != today else RED, false, 2 * u)
			draw_string(font, r.position + Vector2(0, 24 * u), str(d), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(18 * u), RED if i == D.TERM - 1 else INK)
			if d < today:
				_cross(r, Color(INK, 0.75), 3 * u)
			if i == D.TERM - 1:
				draw_arc(r.get_center(), 21 * u, 0, TAU, 20, RED, 3 * u)
		var x := 208 * u
		draw_string(font, Vector2(x, y + 22 * u), D.won(D.DEBT[row]), HORIZONTAL_ALIGNMENT_LEFT, w - x, int(20 * u), INK)
		draw_string(font, Vector2(12 * u, y + 55 * u), "%d번째 갚는 날" % (row + 1), HORIZONTAL_ALIGNMENT_LEFT, w, int(15 * u), Color("8a7a60"))
		if done >= 0:
			draw_string(big, Vector2(x, y + 50 * u), "갚음" if done else "못 갚음", HORIZONTAL_ALIGNMENT_LEFT, w - x, int(24 * u), Color("2d7a3c") if done else RED)
		elif row == s.paid.size() and bad:
			draw_string(font, Vector2(x, y + 50 * u), "이대로면 모자라요", HORIZONTAL_ALIGNMENT_LEFT, w - x, int(13 * u), RED)
	var y := 372 * u
	draw_line(Vector2(12 * u, y - 14 * u), Vector2(w - 12 * u, y - 14 * u), INK, 2 * u)
	draw_string(font, Vector2(12 * u, y + 10 * u), "남은 빚", HORIZONTAL_ALIGNMENT_LEFT, w, int(18 * u), INK)
	draw_string(big, Vector2(0, y + 12 * u), D.won(game.debt_left()), HORIZONTAL_ALIGNMENT_RIGHT, w - 12 * u, int(24 * u), RED if not free else Color("2d7a3c"))
	draw_string(font, Vector2(12 * u, y + 40 * u), "경고", HORIZONTAL_ALIGNMENT_LEFT, w, int(18 * u), INK)
	for i in D.STRIKES:
		var r := Rect2((200 + i * 36) * u, y + 22 * u, 26 * u, 26 * u)
		draw_rect(r, INK, false, 2 * u)
		if i < s.strikes:
			_cross(r, RED, 4 * u)
