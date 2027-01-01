extends Node3D
## 카드 한 장 (앞면, 뒷면, 얇은 두께)

const K := preload("res://scripts/kit.gd")
const W := 0.25
const H := 0.35
var c := -1
var mat := ShaderMaterial.new()


static func paint(tex: String, holo := 0.0, gain := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/card.gdshader")
	m.set_shader_parameter("tex", load("res://art/%s.png" % tex))
	m.set_shader_parameter("holo", holo)
	m.set_shader_parameter("gain", gain)
	return m


## c가 -1이면 앞뒤가 모두 뒷면인 덮개 카드
func _init(card := -1) -> void:
	K.box(self, Vector3(W, H, 0.0035), K.flat(Color(0.5, 0.48, 0.44)), Vector3.ZERO)
	K.plane(self, Vector2(W, H), mat, Vector3(0, 0, 0.002))
	K.plane(self, Vector2(W, H), paint("card_back"), Vector3(0, 0, -0.002), Vector3(0, 180, 0))
	show_card(card)


func show_card(card: int) -> void:
	c = card
	var m := paint("card_%d" % c if c >= 0 else "card_back", [0.0, 0.0, 0.8, 1.0][c & 3] if c >= 0 else 0.0)
	mat = m
	get_child(1).material_override = m
