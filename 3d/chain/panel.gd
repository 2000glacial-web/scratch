extends Control
## 시험 장면의 글씨와 단추

const D := preload("res://scripts/data.gd")
const Rules := preload("res://chain/rules.gd")
const CREAM := Color("f3e6c8")
const AMBER := Color("ffb84a")
const EDGE := Color("7a5a38")

var main: Node3D
var game: RefCounted
var cash := Label.new()
var table := Label.new()
var stats := Label.new()
var spin_b: Button
var auto_b: Button
var cherry_b: Button
var speeds: Array[Button] = []


func _box(c: Color, e: Color, pad := 9) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.border_color = e
	b.set_border_width_all(2)
	b.set_content_margin_all(pad)
	b.anti_aliasing = false
	return b


func _style() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = preload("res://fonts/Galmuri11.ttf")
	th.default_font_size = 18
	th.set_color("font_color", "Label", CREAM)
	th.set_color("font_color", "Button", CREAM)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", AMBER)
	th.set_color("font_disabled_color", "Button", Color("6f6452"))
	th.set_stylebox("normal", "Button", _box(Color("3a2a20"), EDGE))
	th.set_stylebox("hover", "Button", _box(Color("543a26"), AMBER))
	th.set_stylebox("pressed", "Button", _box(Color("251a14"), AMBER))
	th.set_stylebox("disabled", "Button", _box(Color("241d19"), Color("3d342b")))
	th.set_stylebox("panel", "PanelContainer", _box(Color(0.05, 0.035, 0.03, 0.85), EDGE, 14))
	th.set_constant("separation", "VBoxContainer", 8)
	theme = th


func _ready() -> void:
	_style()
	var left := _side(PRESET_CENTER_LEFT, 14)
	cash.add_theme_font_size_override("font_size", 26)
	cash.add_theme_color_override("font_color", AMBER)
	left.add_child(cash)
	left.add_child(table)
	left.add_child(HSeparator.new())
	left.add_child(stats)
	var right := _side(PRESET_CENTER_RIGHT, -14)
	spin_b = _btn(right, "", func(): game.pull())
	auto_b = _btn(right, "", func(): game.auto = not game.auto)
	right.add_child(HSeparator.new())
	_btn(right, "구슬 1개 떨어뜨리기", func(): game.test_balls(1))
	_btn(right, "구슬 10개 떨어뜨리기", func(): game.test_balls(10))
	right.add_child(HSeparator.new())
	cherry_b = _btn(right, "", func():
		game.cherry = not game.cherry
		game.clear_log())
	var row := HBoxContainer.new()
	right.add_child(row)
	for k in [1, 2, 4]:
		var b := _btn(row, "%d배속" % k, func(): main.set_speed(k))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		speeds.append(b)
	_btn(right, "돈 1,000원 받기", func(): game.cash += 1000)
	_btn(right, "기록 지우기", func(): game.clear_log())
	_btn(right, "끝내기", func(): get_tree().quit())


func _side(at: LayoutPreset, off: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(at)
	p.grow_vertical = GROW_DIRECTION_BOTH
	p.grow_horizontal = GROW_DIRECTION_END if off > 0 else GROW_DIRECTION_BEGIN
	p.offset_left = off
	p.offset_right = off
	add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 292
	p.add_child(v)
	return v


func _btn(to: Container, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(func():
		main.sound.play("buy")
		f.call())
	to.add_child(b)
	return b


func _process(_dt: float) -> void:
	cash.text = "내 돈 %s원" % D.comma(game.cash)
	spin_b.text = "슬롯 돌리기 %d원 (스페이스)" % Rules.BET
	spin_b.disabled = game.cash < Rules.BET or not game.spin.is_empty() or game.free_q > 0
	auto_b.text = "계속 돌리기: %s" % ("켜짐" if game.auto else "꺼짐")
	cherry_b.text = "체리도 구슬 1개: %s" % ("켜짐" if game.cherry else "꺼짐")
	for i in 3:
		speeds[i].modulate = AMBER if main.speed == [1, 2, 4][i] else Color.WHITE
	var rows := ["그림 셋이 한 줄로 맞으면"]
	for q in 6:
		var n: int = Rules.CHERRY_BALL if q == 5 and game.cherry else Rules.BALLS[q]
		var m := 0 if q == 5 and game.cherry else roundi(Rules.PAY[q] * Rules.BET)
		var got := []
		if n:
			got.append("구슬 %d개" % n)
		if m:
			got.append("%s원" % D.comma(m))
		rows.append("%s: %s" % [D.SLOT_NAME[q], " + ".join(got)])
	rows.append("동전 1개는 %d원이에요" % Rules.BET)
	rows.append("푸른 구슬과 은색 동전은 공짜")
	rows.append("판에서 나와서 토큰이 없어요")
	table.text = "\n".join(rows)
	var l: Dictionary = game.log
	var s := "돌린 판 %s, 공짜 판 %s\n" % [D.comma(l.spins), D.comma(l.free)]
	s += "구슬 %s개, 동전 %s개\n" % [D.comma(l.balls), D.comma(l.coins)]
	s += "넣은 돈 %s원\n" % D.comma(l.paid)
	s += "나온 돈 %s원\n" % D.comma(l.slot + l.push)
	if l.test:
		s += "시험 구슬을 써서\n평균은 재지 않아요"
	elif l.paid:
		s += "평균 %d%%\n(판이 적으면 크게 흔들려요)" % roundi(100.0 * (l.slot + l.push) / l.paid)
	else:
		s += "평균은 돌리면 나와요\n"
	stats.text = s
