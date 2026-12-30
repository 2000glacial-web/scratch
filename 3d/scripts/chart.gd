extends Control
## 주가 그래프. 테이블 위 작은 모니터와 크게 보는 창이 함께 쓴다

const D := preload("res://scripts/data.gd")
var game: RefCounted
static var note := "" ## 방금 판 결과. 잠깐 화면에 뜬다
static var note_end := 0
var font: Font = preload("res://fonts/Galmuri11.ttf")


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b2030"))
	var s: Dictionary = game.s
	var f := int(size.y / 7.5)
	if not s.on.has("stock"):
		draw_string(font, Vector2(0, size.y * 0.45), "주식", HORIZONTAL_ALIGNMENT_CENTER, size.x, f * 2, Color("62c4ea"))
		draw_string(font, Vector2(0, size.y * 0.72), "켜는 값 " + D.won(D.M.stock.c), HORIZONTAL_ALIGNMENT_CENTER, size.x, f + 2, Color("e2cba0"))
		return
	for i in range(1, 5):
		draw_line(Vector2(0, size.y * i / 5), Vector2(size.x, size.y * i / 5), Color("17405c"))
	var lo := 1e9
	var hi := 0.0
	for v in s.px:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	lo = minf(lo, 80.0)
	hi = maxf(hi, 125.0)
	var y := func(v: float) -> float: return lerpf(size.y * 0.92, size.y * 0.24, (v - lo) / (hi - lo))
	var pts := PackedVector2Array()
	for i in s.px.size():
		pts.append(Vector2(size.x * i / (s.px.size() - 1), y.call(s.px[i])))
	var up: bool = s.px[-1] >= s.px[-12]
	if s.sh > 0: # 내가 산 값
		var a: float = y.call(clampf(s.inv / s.sh, lo, hi))
		draw_dashed_line(Vector2(0, a), Vector2(size.x, a), Color("ffd23f"), maxf(1.0, size.y / 160.0), size.x / 40)
	draw_polyline(pts, Color("8fd66a") if up else Color("ff7a5c"), maxf(2.0, size.y / 90.0))
	if Time.get_ticks_msec() < note_end:
		draw_string(font, Vector2(0, size.y * 0.93), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, int(f * 1.3), Color("ffd23f") if note[0] == "+" else Color("ff7a5c"))
	draw_string(font, Vector2(f * 0.4, f * 1.3), "방구석전자", HORIZONTAL_ALIGNMENT_LEFT, -1, f, Color("62c4ea"))
	draw_string(font, Vector2(0, f * 1.3), "%d%s" % [s.px[-1], " ▲".repeat(s.up)], HORIZONTAL_ALIGNMENT_RIGHT, size.x - f * 0.4, f, Color("fff1d0"))
