extends Control
## 3D 화면은 굵은 점으로 그려서 작은 글씨가 깨진다. 그래서 간판과 값표의 글씨는 같은 자리에 화면 그대로의 선명도로 한 번 더 그린다.
## 고개를 돌리거나 물건이 앞을 지나는 동안에는 3D 글씨로 돌아간다

const K := preload("res://scripts/kit.gd")

var cam: Camera3D
var labels: Array[Label3D] = [] ## 또렷하게 그릴 글씨
var on := false


## "crisp" 묶음에 든 글씨를 화면 그대로의 선명도로 그린다
func _process(_dt: float) -> void:
	labels.assign(get_tree().get_nodes_in_group("crisp"))
	for l in labels:
		l.layers = 0
	queue_redraw()


func _draw() -> void:
	var see := get_viewport_rect().grow(50)
	for l in labels:
		if l.text == "" or not l.is_visible_in_tree():
			continue
		var b := l.global_transform
		if cam.is_position_behind(b.origin):
			continue
		var o := cam.unproject_position(b.origin)
		if not see.has_point(o):
			continue
		var u := 0.05
		var x := (cam.unproject_position(b * Vector3(u, 0, 0)) - cam.unproject_position(b * Vector3(-u, 0, 0))) / (2 * u) * l.pixel_size * l.font_size
		var y := (cam.unproject_position(b * Vector3(0, -u, 0)) - cam.unproject_position(b * Vector3(0, u, 0))) / (2 * u) * l.pixel_size * l.font_size
		var fs := maxi(8, roundi(y.length())) # 글씨 크기만큼의 픽셀로 찍고, 기울기만 준다
		if absf(x.y) < x.x * 0.02 and absf(y.x) < y.y * 0.02: # 똑바로 선 글씨는 점에 딱 맞춘다
			x = Vector2(x.length(), 0)
			y = Vector2(0, y.length())
			o = o.round()
		draw_set_transform_matrix(Transform2D(x / fs, y / fs, o))
		var w := K.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var c := l.modulate
		if l.outline_size > 0:
			draw_string_outline(K.font, Vector2(roundf(-w / 2.0), roundf((K.font.get_ascent(fs) - K.font.get_descent(fs)) / 2.0)), l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, fs / 5), l.outline_modulate)
		draw_string(K.font, Vector2(roundf(-w / 2.0), roundf((K.font.get_ascent(fs) - K.font.get_descent(fs)) / 2.0)), l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0)))
