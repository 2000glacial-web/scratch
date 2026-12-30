extends Node3D
## 왼쪽 벽의 장신구 선반. 돈을 벌어 주지는 않지만 방이 달라진다

const K := preload("res://scripts/kit.gd")
const D := preload("res://scripts/data.gd")

signal sfx(name: String)

var game: RefCounted
var items := Node3D.new()
var flags := Node3D.new() ## 여행 세트의 깃발
var lamps: Array[OmniLight3D] = []
var globes: Array[Node3D] = []
var t := 0.0


func _ready() -> void:
	position = Vector3(-2.33, 0, -0.42)
	rotation_degrees.y = 66
	var set_ := Node3D.new()
	add_child(set_)
	for i in 4:
		var y := 0.78 + i * 0.42
		K.box(set_, Vector3(0.72, 0.03, 0.24), K.tex("wood", 1.4), Vector3(0, y, 0))
		for x in [-0.3, 0.3]:
			K.box(set_, Vector3(0.025, 0.07, 0.2), K.tex("rust", 2.0, 0.5), Vector3(x, y - 0.045, 0))
	for x in [-0.34, 0.34]:
		K.box(set_, Vector3(0.03, 1.7, 0.03), K.tex("rust", 2.0, 0.5), Vector3(x, 1.4, -0.12))
	K.bake(set_)
	add_child(items)
	flags.top_level = true
	add_child(flags)
	var rope := K.flat(Color(0.5, 0.42, 0.3))
	for i in 15:
		var u := (i - 7) / 7.0
		var at := Vector3(-2.3, 2.7 + 0.1 * cos(u * TAU), 1.28 - u * 1.75)
		var m := PrismMesh.new()
		m.size = Vector3(0.17, 0.2, 0.004)
		K.mesh(flags, m, K.flat([Color(0.75, 0.12, 0.08), Color(0.85, 0.6, 0.15), Color(0.15, 0.4, 0.6), Color(0.8, 0.75, 0.62), Color(0.2, 0.45, 0.25)][i % 5], 0.0, 0.9), at - Vector3(0, 0.11, 0), Vector3(0, 90, 180))
		K.box(flags, Vector3(0.008, 0.008, 0.26), rope, at)


func refresh() -> void:
	for c in items.get_children():
		items.remove_child(c)
		c.queue_free()
	lamps.clear()
	globes.clear()
	for i in game.s.deco.size():
		var d: Dictionary = game.s.deco[i]
		var n := Node3D.new()
		n.position = Vector3((i % 2 - 0.5) * 0.34, 2.055 - (i / 2) * 0.42, 0.02)
		n.scale = Vector3.ONE * 1.3
		n.rotation_degrees.y = 10
		items.add_child(n)
		var m := Node3D.new()
		n.add_child(m)
		make(m, d.i)
		K.spot(n, "deco%d" % i, Vector3(0.24, 0.27, 0.2), Vector3(0, 0.12, 0))
		if d.i == 3 and lamps.size() < 3: # 버섯 램프는 정말로 그 자리를 밝힌다
			var l := OmniLight3D.new()
			l.position = Vector3(0, 0.12, 0.22)
			l.light_color = Color(1.0, 0.5, 0.26)
			l.omni_range = 1.7
			l.light_energy = 1.1
			l.light_specular = 0.2
			l.visible = not d.get("off", false)
			n.add_child(l)
			lamps.append(l)
		elif d.i == 6:
			globes.append(m)
		elif d.i == 7:
			var l := OmniLight3D.new()
			l.position = Vector3(0, 0.2, 0.2)
			l.light_color = Color(1.0, 0.78, 0.3)
			l.omni_range = 0.55
			l.light_energy = 0.5
			n.add_child(l)
	flags.visible = game.has_set("trip")


## 장신구를 누르면 저마다 다르게 반응한다. 할 말이 있으면 돌려준다
func poke(i: int) -> String:
	if i >= game.s.deco.size():
		return ""
	var d: Dictionary = game.s.deco[i]
	var m: Node3D = items.get_child(i).get_child(0)
	if m.has_meta("tw"):
		m.get_meta("tw").kill()
		m.transform = Transform3D.IDENTITY
	if d.i == 0:
		sfx.emit("stop")
		return "꿈쩍도 하지 않아요"
	if d.i == 3:
		sfx.emit("stop")
		d.off = not d.get("off", false)
		refresh()
		return ""
	var w := create_tween()
	m.set_meta("tw", w)
	match d.i:
		1:
			sfx.emit("peg")
			for k in 6:
				w.tween_property(m, "rotation:z", 0.16 * (1 if k % 2 else -1) * (1 - k / 6.0), 0.05)
			w.tween_property(m, "rotation:z", 0.0, 0.05)
			return "앗, 따가워요!"
		2:
			sfx.emit("quack")
			w.tween_property(m, "scale", Vector3(1.15, 0.75, 1.15), 0.08)
			w.tween_property(m, "scale", Vector3(0.94, 1.12, 0.94), 0.1)
			w.parallel().tween_property(m, "position:y", 0.05, 0.1)
			w.tween_property(m, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			w.parallel().tween_property(m, "scale", Vector3.ONE, 0.12)
		4:
			sfx.emit("meow")
			w.tween_property(m, "rotation:x", 0.3, 0.16)
			w.tween_property(m, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		5:
			sfx.emit("paper")
			for k in 5:
				w.tween_property(m, "rotation", Vector3(0.05, 0.3 * (1 if k % 2 else -1), 0.13 * (1 if k % 2 else -1)) * (1 - k / 5.0), 0.14)
			w.tween_property(m, "rotation", Vector3.ZERO, 0.1)
		6:
			sfx.emit("spin")
			w.tween_property(m, "rotation:y", TAU * 5.0, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		7:
			sfx.emit("oink")
			for k in 3:
				w.tween_property(m, "position:y", 0.035, 0.07)
				w.tween_property(m, "position:y", 0.0, 0.07)
	return ""


func _process(dt: float) -> void:
	t += dt
	for g in globes:
		if not (g.has_meta("tw") and g.get_meta("tw").is_running()):
			g.rotation.y = fmod(g.rotation.y + dt * 0.4, TAU)
	for l in lamps:
		l.light_energy = 1.1 + 0.08 * sin(t * 3.0) + 0.04 * sin(t * 11.0)


## 블렌더로 빚은 모형 (tools/models.py). D.DECO와 같은 차례
const MODEL: Array[String] = ["stone", "cactus", "duck", "mushroom", "cat", "clover", "globe", "pig"]


## what은 장신구 번호나 모형 이름(음식)
static func make(n: Node3D, what: Variant) -> void:
	n.add_child(model(MODEL[what] if what is int else what))


static func model(name_: String) -> Node3D:
	return dress(load("res://art/models/%s.glb" % name_).instantiate())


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
