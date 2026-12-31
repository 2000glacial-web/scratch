extends Control
## 화면 양옆의 글씨와 단추

const D := preload("res://scripts/data.gd")
const Part := preload("res://scripts/part.gd")
const CREAM := Color("f3e6c8")
const AMBER := Color("ffb84a")
const EDGE := Color("7a5a38")
const TELL := {
	peg = "동전의 길을 바꿔요",
	fork = "네 번에 한 번쯤 동전 %d개,\n나머지는 꽝" % D.FORK_X,
	slot = "그림 셋이 같으면 동전 %d개,\n7 셋이면 %d개" % [D.SLOT_X, D.SLOT_7],
	pusher = "%d초 모아 한꺼번에 밀어요.\n%d개마다 하나 더 나와요" % [int(D.PUSH_T), D.PUSH_EACH],
	wheel = "동전 %d개를 먹고 한 번 돌아요.\n금색(%d칸 중 1칸)이면\n기계 안 동전이 모두 10배" % [D.WHEEL_EAT, D.POCKETS],
}

var main: Node3D
var rig: Node3D
var left: PanelContainer
var right: PanelContainer
var cash := Label.new()
var bets: Array[Button] = []
var hole_b: Button
var wall_b: Button
var in_b: Button
var hand_b: Button
var stats := Label.new()
var cards := {}
var speeds: Array[Button] = []
var loud := Label.new()
var loud_t := 0.0
var tip := Label.new()


func _box(c: Color, e: Color, pad := 7) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.border_color = e
	b.set_border_width_all(2)
	b.set_content_margin_all(pad)
	b.anti_aliasing = false
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = preload("res://fonts/Galmuri11.ttf")
	th.default_font_size = 15
	th.set_color("font_color", "Label", CREAM)
	for k in [["font_color", CREAM], ["font_hover_color", Color.WHITE], ["font_pressed_color", AMBER], ["font_disabled_color", Color("7d7160")]]:
		th.set_color(k[0], "Button", k[1])
	th.set_stylebox("normal", "Button", _box(Color("3a2a20"), EDGE))
	th.set_stylebox("hover", "Button", _box(Color("543a26"), AMBER))
	th.set_stylebox("pressed", "Button", _box(Color("251a14"), AMBER))
	th.set_stylebox("disabled", "Button", _box(Color("241d19"), Color("3d342b")))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("panel", "PanelContainer", _box(Color(0.05, 0.035, 0.03, 0.88), EDGE, 11))
	th.set_constant("separation", "VBoxContainer", 6)
	th.set_constant("separation", "HBoxContainer", 6)
	theme = th
	_left()
	_right()
	loud.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	loud.grow_horizontal = GROW_DIRECTION_BOTH
	loud.offset_top = 8
	loud.add_theme_font_size_override("font_size", 26)
	loud.add_theme_color_override("font_color", AMBER)
	loud.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	loud.add_theme_constant_override("outline_size", 12)
	loud.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(loud)


func _side(at: LayoutPreset, off: float, wide: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(at)
	p.grow_vertical = GROW_DIRECTION_BOTH
	p.grow_horizontal = GROW_DIRECTION_END if off > 0 else GROW_DIRECTION_BEGIN
	p.offset_left = off
	p.offset_right = off
	add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = wide
	p.add_child(v)
	if off > 0:
		left = p
	else:
		right = p
	return v


func _btn(p: Node, text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(func():
		main.sound.play("buy")
		f.call())
	p.add_child(b)
	return b


func _left() -> void:
	var v := _side(PRESET_CENTER_LEFT, 12, 226)
	var l := Label.new()
	l.text = "내 돈"
	v.add_child(l)
	cash.add_theme_font_size_override("font_size", 30)
	cash.add_theme_color_override("font_color", AMBER)
	v.add_child(cash)
	v.add_child(HSeparator.new())
	l = Label.new()
	l.text = "어떤 동전을 넣을까"
	v.add_child(l)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for i in D.HOLE.size():
		var b := _btn(g, D.won(D.VALUE[i]), func(): rig.bet = i)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 34
		bets.append(b)
	hole_b = _btn(v, "", func(): rig.buy_hole())
	v.add_child(HSeparator.new())
	in_b = Button.new()
	in_b.focus_mode = FOCUS_NONE
	in_b.text = "동전 넣기\n(누르고 있기, 스페이스)"
	in_b.custom_minimum_size.y = 62
	in_b.add_theme_stylebox_override("normal", _box(Color("7a2a18"), AMBER))
	in_b.add_theme_stylebox_override("hover", _box(Color("96361e"), AMBER))
	in_b.button_down.connect(func(): rig.holding = true)
	in_b.button_up.connect(func(): rig.holding = false)
	v.add_child(in_b)
	hand_b = _btn(v, "한 줌 넣기 (20개)", func(): rig.queue = 0 if rig.queue > 0 else 20)
	v.add_child(HSeparator.new())
	stats.add_theme_font_size_override("font_size", 14)
	v.add_child(stats)


func _right() -> void:
	var v := _side(PRESET_CENTER_RIGHT, -12, 268)
	var l := Label.new()
	l.text = "부품: 벽으로 끌어다 붙여요"
	l.add_theme_color_override("font_color", AMBER)
	v.add_child(l)
	for k in D.KINDS:
		_card(v, k)
	tip.text = "붙인 부품도 끌어서 옮겨요\n오른쪽 단추나 R: 좌우 뒤집기\n여기로 끌어 오면 떼어서 보관"
	tip.add_theme_font_size_override("font_size", 13)
	tip.modulate = Color(1, 1, 1, 0.75)
	v.add_child(tip)
	wall_b = _btn(v, "", func(): rig.buy_wall())
	wall_b.custom_minimum_size.y = 42
	var row := HBoxContainer.new()
	v.add_child(row)
	l = Label.new()
	l.text = "시험"
	l.modulate.a = 0.6
	row.add_child(l)
	for k in [1, 2, 4]:
		var b := _btn(row, "%d배속" % k, func(): main.set_speed(k))
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		speeds.append(b)
	var q := _btn(row, "끝내기", func(): get_tree().quit())
	q.add_theme_font_size_override("font_size", 13)


## 부품 한 칸: 실제 3D 모습, 이름, 하는 일, 값
func _card(p: Node, kind: String) -> void:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.y = 84
	b.button_down.connect(func(): main.grab_new(kind))
	p.add_child(b)
	var view := SubViewport.new()
	view.size = Vector2i(152, 152)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	b.add_child(view)
	var part := Part.new()
	view.add_child(part)
	part.setup(kind)
	part.rotation_degrees = Vector3(8, -14, 0)
	for l: Label3D in part.find_children("*", "Label3D", true, false):
		l.free()
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = maxf(part.half().x, part.half().y) * 2.25
	c.position.z = 6
	view.add_child(c)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 0.9)
	e.ambient_light_energy = 0.7
	c.environment = e
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-45, -30, 0)
	s.light_color = Color(1.0, 0.88, 0.7)
	s.light_energy = 1.6
	view.add_child(s)
	var pic := TextureRect.new()
	pic.texture = view.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.position = Vector2(4, 4)
	pic.size = Vector2(76, 76)
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var name_ := Label.new()
	name_.position = Vector2(86, 7)
	b.add_child(name_)
	var tell := Label.new()
	tell.text = TELL[kind]
	tell.position = Vector2(86, 28)
	tell.add_theme_font_size_override("font_size", 12)
	tell.add_theme_constant_override("line_spacing", 1)
	tell.modulate = Color(1, 1, 1, 0.8)
	b.add_child(tell)
	var cost := Label.new()
	cost.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	cost.grow_horizontal = GROW_DIRECTION_BEGIN
	cost.offset_right = -9
	cost.offset_left = -9
	cost.offset_top = 7
	b.add_child(cost)
	cards[kind] = {b = b, name = name_, cost = cost, pic = pic}


func covers(at: Vector2) -> bool:
	return right.get_global_rect().grow(8).has_point(at)


func shout(s: String) -> void:
	loud.text = s
	loud_t = 3.2


func _process(dt: float) -> void:
	loud_t -= dt / main.speed
	loud.modulate.a = clampf(loud_t, 0.0, 1.0)
	cash.text = D.won(rig.money)
	for i in bets.size():
		var b := bets[i]
		b.visible = i <= rig.hole
		b.disabled = rig.money < D.VALUE[i]
		b.modulate = Color(1.35, 1.1, 0.7) if rig.bet == i else Color.WHITE
		b.add_theme_color_override("font_color", D.COLOR[i].lerp(Color.WHITE, 0.35))
		b.add_theme_color_override("font_hover_color", D.COLOR[i].lerp(Color.WHITE, 0.5))
	hole_b.visible = rig.hole + 1 < D.HOLE.size()
	if hole_b.visible:
		hole_b.text = "%s 동전 넣게 하기\n%s" % [D.won(D.VALUE[rig.hole + 1]), D.won(D.HOLE[rig.hole + 1])]
		hole_b.disabled = rig.money < D.HOLE[rig.hole + 1]
	wall_b.visible = rig.size + 1 < D.WALLS.size()
	if wall_b.visible:
		wall_b.text = "벽 넓히기  %s" % D.won(D.WALLS[rig.size + 1][2])
		wall_b.disabled = rig.money < D.WALLS[rig.size + 1][2]
	hand_b.text = "멈추기 (%d개 남음)" % rig.queue if rig.queue > 0 else "한 줌 넣기 (20개)"
	var a: int = rig.minute(rig.paid_in)
	var z: int = rig.minute(rig.paid_out)
	stats.text = "최근 1분\n넣은 돈 %s\n나온 돈 %s\n기계 안 동전 %d개" % [D.won(a), D.won(z), rig.coins.size()]
	for k in cards:
		var c: Dictionary = cards[k]
		var kept: int = rig.stored[k]
		var ok: bool = rig.money >= rig.price(k)
		c.name.text = D.NAME[k]
		c.cost.text = "보관 %d개" % kept if kept else D.won(rig.price(k))
		c.cost.add_theme_color_override("font_color", AMBER if ok else Color("a0523c"))
		c.b.disabled = not ok
		c.pic.modulate.a = 1.0 if ok else 0.45
	for i in 3:
		speeds[i].modulate = AMBER if main.speed == [1, 2, 4][i] else Color.WHITE
	if not in_b.button_pressed and not Input.is_key_pressed(KEY_SPACE):
		rig.holding = false
