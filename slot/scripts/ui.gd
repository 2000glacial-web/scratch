extends CanvasLayer
## 화면 위 글씨와 단추

const Game := preload("res://scripts/game.gd")
const FONT := preload("res://fonts/Jua-Regular.ttf")
const ART := preload("res://art/symbols.png")
const INK := Color("fff4dc")
const GOLD := Color("ffcf45")
const RED := Color("ff5a48")

signal spin_pressed
signal bet_pressed(v: int)
signal restart_pressed
signal option(k: String)

var root := Control.new()
var edge := ColorRect.new()
var purse: Label
var goal_bar: ProgressBar
var ground: Label
var times: Label
var ladder := Control.new()
var bets: Array[Button] = []
var spin: Button
var hint: Label
var hint_box: PanelContainer
var cover := ColorRect.new()
var box := VBoxContainer.new()
var open := ""
var shown := 0.0
var ground_now := 0 ## 지금 화면에 보여 줄 바닥 돈. 릴이 도는 동안은 결과를 미리 알리지 않는다
var _edge_power := 0.0
var _game: Game


func _ready() -> void:
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = FONT
	th.default_font_size = 20
	root.theme = th
	add_child(root)
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/edge.gdshader")
	edge.material = m
	root.add_child(edge)
	_top()
	_left()
	_right()
	_pays()
	hint_box = _panel(Color(0.06, 0.03, 0.04, 0.86), 12)
	hint = _text("", 19)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_box.add_child(hint)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.custom_minimum_size.x = 216
	hint_box.add_theme_stylebox_override("panel", _style(Color("8a3a12"), 14))
	_put(hint_box, Control.PRESET_TOP_LEFT, Vector2(18, 292))
	cover.color = Color(0.05, 0.01, 0.02, 0.8)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.visible = false
	root.add_child(cover)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(c)
	var p := _panel(Color("3a1016"), 20, GOLD)
	p.custom_minimum_size.x = 460
	c.add_child(p)
	box.add_theme_constant_override("separation", 12)
	p.add_child(box)


func _text(s: String, size: int, c := INK) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.03))
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _style(c: Color, r := 12, line := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	if line.a > 0:
		s.border_color = line
		s.set_border_width_all(3)
	return s


func _panel(c: Color, r := 12, line := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(c, r, line))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _put(c: Control, preset: int, off: Vector2) -> void:
	root.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.grow_horizontal = {0: 1, 1: 0, 2: 1, 3: 0}.get(preset, 2)
	c.grow_vertical = 1 if preset in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_CENTER_TOP] else 0
	c.position += off


func button(s: String, size: int, c: Color, f: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for k in [["normal", c], ["hover", c.lightened(0.14)], ["pressed", c.darkened(0.2)], ["disabled", c.darkened(0.55)]]:
		b.add_theme_stylebox_override(k[0], _style(k[1], 12))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(1, 0.95, 0.86, 0.38))
	b.pressed.connect(f)
	return b


func _top() -> void:
	ladder.custom_minimum_size = Vector2(246, 330)
	ladder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ladder.draw.connect(_draw_ladder)
	_put(ladder, Control.PRESET_TOP_RIGHT, Vector2(-18, 70))


## 바닥 돈이 얼마고 지금 몇 배인지. 다음 배수까지 얼마나 남았는지 온도계처럼 보여 준다
func _draw_ladder() -> void:
	if not _game: return
	var w := ladder.size.x
	var f := FONT
	ladder.draw_style_box(_style(Color(0.06, 0.03, 0.04, 0.82), 14), Rect2(0, 0, w, 330))
	ladder.draw_string(f, Vector2(18, 28), "바닥 돈 (아직 내 돈 아님)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("d9c7a8"))
	ladder.draw_string(f, Vector2(18, 65), Game.won(int(shown)), HORIZONTAL_ALIGNMENT_LEFT, w - 30, 36, GOLD if shown > 0 else INK)
	ladder.draw_string(f, Vector2(18, 96), "다음 당첨금", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("d9c7a8"))
	var n := Game.STEPS.size()
	var k := Game.step_of(ground_now, _game.bet)
	var y := func(i: float) -> float: return 302.0 - i * 44.0
	var at := float(k)
	if k < n - 1: at += clampf((float(ground_now) / _game.bet - Game.STEPS[k][0]) / (Game.STEPS[k + 1][0] - Game.STEPS[k][0]), 0, 1)
	ladder.draw_rect(Rect2(38, y.call(n - 1), 8, y.call(0) - y.call(n - 1)), Color(1, 1, 1, 0.16))
	ladder.draw_rect(Rect2(38, y.call(at), 8, y.call(0) - y.call(at)), GOLD)
	for i in n:
		var on := i <= k
		var c := Vector2(42, y.call(i))
		if i == k: ladder.draw_style_box(_style(Color("b3481c"), 10), Rect2(14, c.y - 21, w - 28, 42))
		ladder.draw_circle(c, 19 if i == k else 15, GOLD if on else Color("54424a"))
		var z := 18 if i == k else 15
		ladder.draw_string(f, c + Vector2(-24, z * 0.36), "%d배" % Game.STEPS[i][1], HORIZONTAL_ALIGNMENT_CENTER, 48, z, Color("2a1210") if on else Color("cbb9b0"))
		ladder.draw_string(f, c + Vector2(32, 6), "%s부터" % Game.won(Game.STEPS[i][0] * _game.bet) if i else "그보다 적으면", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK if on else Color("b9a79c"))


func _left() -> void:
	var p := _panel(Color(0.06, 0.03, 0.04, 0.86), 14)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	v.add_child(_text("내 돈", 18, Color("d9c7a8")))
	purse = _text("", 40, INK)
	v.add_child(purse)
	goal_bar = ProgressBar.new()
	goal_bar.custom_minimum_size = Vector2(250, 12)
	goal_bar.show_percentage = false
	goal_bar.max_value = Game.GOAL
	goal_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in [["background", Color(1, 1, 1, 0.16)], ["fill", Color("58c26a")]]:
		var s := _style(k[1], 6)
		s.content_margin_top = 0
		s.content_margin_bottom = 0
		goal_bar.add_theme_stylebox_override(k[0], s)
	v.add_child(goal_bar)
	v.add_child(_text("목표 %s" % Game.won(Game.GOAL), 17, Color("d9c7a8")))
	_put(p, Control.PRESET_BOTTOM_LEFT, Vector2(18, -18))


func _right() -> void:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	var l := _text("거는 돈", 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 5)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in Game.BETS:
		var q := button(Game.won(b).trim_suffix("원"), 17, Color("4a2a30"), func(): bet_pressed.emit(b))
		for k in ["normal", "hover", "pressed", "disabled"]:
			var s: StyleBoxFlat = q.get_theme_stylebox(k)
			s.content_margin_left = 9
			s.content_margin_right = 9
		bets.append(q)
		g.add_child(q)
	v.add_child(g)
	spin = button("돌리기", 34, Color("c8202b"), func(): spin_pressed.emit())
	spin.custom_minimum_size = Vector2(290, 74)
	v.add_child(spin)
	_put(v, Control.PRESET_BOTTOM_RIGHT, Vector2(-18, -18))
	var m := button("메뉴", 18, Color("4a2a30"), func(): show_menu())
	_put(m, Control.PRESET_TOP_RIGHT, Vector2(-18, 14))


func _icon(i: int, size := 30) -> TextureRect:
	var a := AtlasTexture.new()
	a.atlas = ART
	a.region = Rect2(i * 256, 0, 256, 256)
	var r := TextureRect.new()
	r.texture = a
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(size, size)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _pays() -> void:
	var p := _panel(Color(0.06, 0.03, 0.04, 0.78), 14)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(_text("한 줄에 셋 (가로 3줄, 대각선 2줄)", 15, Color("d9c7a8")))
	for i in [4, 3, 2, 1, 0]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		for k in 3: h.add_child(_icon(i, 27))
		var t := _text("   거는 돈의 %d배" % Game.PAY[i], 17)
		h.add_child(t)
		v.add_child(h)
	v.add_child(HSeparator.new())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	for k in 3: h.add_child(_icon(5, 27))
	h.add_child(_text("   아무 데나 셋이면", 17, RED))
	v.add_child(h)
	v.add_child(_text("바닥 돈을 모두 빨아들여요\n19판에 한 번쯤 (5.3%)", 16, RED))
	_put(p, Control.PRESET_TOP_LEFT, Vector2(18, 14))


func sync(g: Game, now: int, can_act: bool, dt: float) -> void:
	_game = g
	ground_now = now
	shown = lerpf(shown, now, 1.0 - exp(-dt * 10.0))
	if absf(shown - now) < 1.0: shown = now
	purse.text = Game.won(g.purse)
	goal_bar.value = g.purse
	ladder.queue_redraw()
	for i in bets.size():
		var b := Game.BETS[i]
		bets[i].disabled = not can_act or b > g.purse
		(bets[i].get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color("d98a1c") if b == g.bet else Color("4a2a30")
		(bets[i].get_theme_stylebox("disabled") as StyleBoxFlat).bg_color = Color("7d5218") if b == g.bet else Color("2a181c")
	spin.disabled = not can_act or not g.can_spin()


func say(s: String) -> void:
	hint.text = s
	hint_box.visible = s != "" and open == ""
	hint_box.reset_size()


func flash_edge(c: Color, p: float) -> void:
	edge.material.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	edge.material.set_shader_parameter("power", p)


func close() -> void:
	open = ""
	cover.visible = false


func _fill(kind: String, title: String, c: Color, lines: String, buttons: Array) -> void:
	open = kind
	cover.visible = true
	hint_box.visible = false
	for k in box.get_children():
		box.remove_child(k)
		k.queue_free()
	var t := _text(title, 42, c)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	if lines:
		var l := _text(lines, 21)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	for b in buttons: box.add_child(button(b[0], 24, b[2], b[1]))


func show_menu() -> void:
	if open and open != "menu": return
	_fill("menu", "메뉴", GOLD, "스페이스: 돌리기     누른 채 끌기: 빗자루", [
		["계속하기", close, Color("c8202b")],
		["소리: %s" % ("꺼짐" if get_meta("mute", false) else "켜짐"), func(): option.emit("mute"); show_menu(), Color("5a343b")],
		["당첨 효과: %s" % ("차분하게" if get_meta("calm", false) else "화려하게"), func(): option.emit("calm"); show_menu(), Color("5a343b")],
		["전체 화면 바꾸기 (F11)", func(): option.emit("full"), Color("5a343b")],
		["처음부터 다시", func(): show_sure(), Color("5a343b")],
		["게임 끄기", func(): option.emit("quit"), Color("5a343b")]])


func show_sure() -> void:
	_fill("menu", "처음부터 할까요?", GOLD, "지금 돈과 바닥 돈이 사라져요.", [
		["네, 처음부터", func(): restart_pressed.emit(), Color("c8202b")],
		["아니요", show_menu, Color("5a343b")]])


func show_end(g: Game) -> void:
	var won := g.over == "win"
	var s := "%d판을 돌렸어요.\n한 번에 가장 많이 딴 돈: %s\n청소기가 가져간 돈: %s" % [g.spins, Game.won(g.best), Game.won(g.lost)]
	if won: s += "\n가장 빠른 기록: %d판" % g.record
	_fill("end", "%s을 모았어요!" % Game.won(Game.GOAL) if won else "돈이 다 떨어졌어요", GOLD if won else RED, s, [
		["새로 시작", func(): restart_pressed.emit(), Color("c8202b")],
		["게임 끄기", func(): option.emit("quit"), Color("5a343b")]])
