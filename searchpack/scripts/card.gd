extends Node3D
## 카드 한 장 (앞면, 뒷면, 얇은 두께)

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
const W := 0.25
const H := 0.35
var c := -1
var mat: ShaderMaterial


static func paint(tex: String, holo := 0.0, gain := 0.5, grade := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/card.gdshader")
	m.set_shader_parameter("tex", load("res://art/%s.png" % tex))
	m.set_shader_parameter("holo", holo)
	m.set_shader_parameter("gain", gain)
	m.set_shader_parameter("grade", grade)
	return m


static func face(card: int) -> ShaderMaterial: return paint("card_%d" % card, [0.0, 0.0, 0.25, 0.3][D.gr(card)], 0.52, D.gr(card))


func _init(card: int) -> void:
	c = card
	mat = face(c)
	K.box(self, Vector3(W, H, 0.0014), K.flat(Color(0.5, 0.48, 0.44)), Vector3.ZERO)
	K.plane(self, Vector2(W, H), mat, Vector3(0, 0, 0.0008))
	K.plane(self, Vector2(W, H), paint("card_back"), Vector3(0, 0, -0.0008), Vector3(0, 180, 0))


## 대박 카드에서 튀어나오는 금빛 숫자
static func number(n: int) -> Node3D:
	var r := Node3D.new()
	var t := TextMesh.new()
	t.text = str(n)
	t.font = K.font
	t.font_size = 64
	t.pixel_size = 0.0045
	t.depth = 0.06
	t.curve_step = 1.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.74, 0.16)
	m.metallic = 0.55
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.05)
	m.emission_energy_multiplier = 0.3
	K.mesh(r, t, m, Vector3.ZERO)
	return r
