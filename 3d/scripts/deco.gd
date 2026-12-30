extends Node3D
## 왼쪽 벽 선반과 장신구 8가지

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")
var game: RefCounted
var items := Node3D.new()


func _ready() -> void:
	position = Vector3(-2.1, 0.32, -0.6)
	scale = Vector3.ONE * 0.54
	rotation_degrees.y = 35
	for y in [1.32, 1.72, 2.12]:
		K.box(self, Vector3(0.58, 0.03, 0.2), K.tex("wood", 1.4), Vector3(0, y, 0))
		for x in [-0.26, 0.26]:
			K.box(self, Vector3(0.025, 0.1, 0.16), K.tex("rust", 2.0, 0.5), Vector3(x, y - 0.06, 0))
	for x in [-0.28, 0.28]:
		K.box(self, Vector3(0.03, 3.3, 0.03), K.tex("rust", 2.0, 0.5), Vector3(x, 2.9, -0.1))
	add_child(items)


func refresh() -> void:
	for c in items.get_children():
		c.queue_free()
	for i in game.s.deco.size():
		var n := Node3D.new()
		n.position = Vector3((i % 2 - 0.5) * 0.28, 2.135 - (i / 2) * 0.4, 0.02)
		n.scale = Vector3.ONE * 1.25
		n.rotation_degrees.y = -20
		items.add_child(n)
		make(n, game.s.deco[i].i)


## 블렌더로 빚은 모형 (tools/models.py). D.DECO와 같은 차례
const MODEL: Array[PackedScene] = [preload("res://art/models/stone.glb"), preload("res://art/models/cactus.glb"), preload("res://art/models/duck.glb"), preload("res://art/models/mushroom.glb"), preload("res://art/models/cat.glb"), preload("res://art/models/clover.glb"), preload("res://art/models/globe.glb"), preload("res://art/models/pig.glb")]


static func make(n: Node3D, i: int) -> void:
	n.add_child(dress(MODEL[i].instantiate()))


## 모형의 색은 꼭짓점에 칠해져 있다. 버섯 갓처럼 빛나는 재질은 그 색으로 빛나게 한다
static func dress(m: Node3D) -> Node3D:
	for c: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for k in c.mesh.get_surface_count():
			var a: StandardMaterial3D = c.mesh.surface_get_material(k)
			a.vertex_color_use_as_albedo = true
			if a.resource_name == "glow":
				a.emission_enabled = true
				a.emission = Color(1.0, 0.22, 0.1)
				a.emission_energy_multiplier = 0.35
	return m
