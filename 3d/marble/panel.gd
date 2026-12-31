extends "res://chain/panel.gd"
## 구슬 배수 -> 코인푸셔 시험판의 글씨와 단추

const M := preload("res://marble/rules.gd")
var drop_b: Button
var ten_b: Button


func _ready() -> void:
	_style()
	var left := _side(PRESET_CENTER_LEFT, 14)
	cash.add_theme_font_size_override("font_size", 26)
	cash.add_theme_color_override("font_color", AMBER)
	left.add_child(cash)
	table.text = "움직이는 관을 보다가 누르면\n그 자리에서 구슬이 떨어져요.\n\n칸의 숫자만큼 동전이 쏟아지고,\n앞으로 밀려 떨어진 동전만\n내 돈이 돼요. 동전 1개는 %d원." % M.COIN
	left.add_child(table)
	left.add_child(HSeparator.new())
	left.add_child(stats)
	var right := _side(PRESET_CENTER_RIGHT, -14)
	drop_b = _btn(right, "", func(): pass)
	drop_b.button_down.connect(func(): game.drop()) # 떼는 순간이 아니라 누르는 순간
	var hint := Label.new()
	hint.text = "빈 곳을 누르거나\n스페이스를 눌러도 돼요"
	right.add_child(hint)
	right.add_child(HSeparator.new())
	ten_b = _btn(right, "구슬 10개 연속 (공짜 시험)", func(): game.test_drop(10))
	var row := HBoxContainer.new()
	right.add_child(row)
	for k in [1, 2, 4]:
		var b := _btn(row, "%d배속" % k, func(): main.set_speed(k))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		speeds.append(b)
	_btn(right, "돈 1,000원 받기", func(): game.cash += 1000)
	_btn(right, "기록 지우기", func(): game.clear_log())
	_btn(right, "끝내기", func(): get_tree().quit())


func _process(_dt: float) -> void:
	cash.text = "내 돈 %s원" % D.comma(game.cash)
	drop_b.text = "구슬 떨어뜨리기 %d원" % M.BET
	drop_b.disabled = not game.ready_() or game.cash < M.BET
	ten_b.disabled = not game.ready_()
	for i in 3:
		speeds[i].modulate = AMBER if main.speed == [1, 2, 4][i] else Color.WHITE
	var l: Dictionary = game.log
	var s := "떨어뜨린 구슬 %s개\n" % D.comma(l.drops + l.test)
	s += "쏟아진 동전 %s개\n" % D.comma(l.coins)
	s += "넣은 돈 %s원\n나온 돈 %s원\n" % [D.comma(l.paid), D.comma(l.push)]
	if l.test:
		s += "공짜 시험 구슬을 써서\n평균은 재지 않아요"
	elif l.paid:
		s += "평균 %d%%\n(적게 하면 크게 흔들려요)" % roundi(100.0 * l.push / l.paid)
	else:
		s += "평균은 떨어뜨리면 나와요\n"
	stats.text = s
