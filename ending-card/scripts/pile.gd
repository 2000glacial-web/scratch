extends Node3D
## 헤집는 더미. 화면의 팩 80~120개만 진짜 물리로 움직인다

const Packs := preload("res://scripts/packs.gd")
const WIDE := 1.2
const NEAR := 0.66
const FAR := -0.68
const REACH := 0.34 ## 손이 미치는 거리
var bodies: Array[RigidBody3D] = []
var skin := Packs.new()
var lamps := MultiMeshInstance3D.new() ## 탐지기에 울린 팩의 빨간 불. 묻혀 있어도 비쳐 보인다
var hot := {} ## 지금 마우스가 닿은 팩
var ring := {} ## 돋보기에 걸린 팩
var t := 0.0
var _shape := BoxShape3D.new()
var _slip := PhysicsMaterial.new()
var floating := false


func _ready() -> void:
	_shape.size = Vector3(0.245, 0.385, 0.03)
	_slip.friction = 0.42
	_slip.bounce = 0.0
	skin.setup(200, 10, 12)
	add_child(skin)
	var b := SphereMesh.new()
	b.radius = 0.02
	b.height = 0.04
	b.radial_segments = 12
	b.rings = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.render_priority = 5
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = b
	mm.instance_count = 200
	mm.visible_instance_count = 0
	lamps.multimesh = mm
	lamps.custom_aabb = skin.custom_aabb
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamps)


static func lying(yaw: float, face_up: bool) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2 if face_up else PI / 2) * (Basis() if face_up else Basis(Vector3.BACK, PI))


## 더미에서 굴러떨어지듯 팩 하나를 더한다
func drop(p: Dictionary, at := Vector3.INF, speed := Vector3.INF) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	b.collision_layer = 5 # 4는 마우스로 집는 것
	b.collision_mask = 1
	b.mass = 0.05
	b.physics_material_override = _slip
	b.linear_damp = 1.4
	b.angular_damp = 3.0
	var s := CollisionShape3D.new()
	s.shape = _shape
	b.add_child(s)
	b.set_meta("p", p)
	b.set_meta("fold", fposmod(hash(p.cards) * 0.0001237, 1.0))
	b.set_meta("lit", false)
	if at == Vector3.INF:
		at = Vector3(randf_range(-WIDE + 0.2, WIDE - 0.2), randf_range(0.75, 1.0), randf_range(-0.56, -0.35))
		speed = Vector3(randf_range(-0.5, 0.5), -0.6, randf_range(0.3, 3.0))
	b.transform = Transform3D(lying(randf_range(-0.55, 0.55), randf() > 0.12), at)
	b.linear_velocity = speed
	b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	add_child(b)
	bodies.append(b)
	return b


func take(b: RigidBody3D) -> Dictionary:
	bodies.erase(b)
	var p: Dictionary = b.get_meta("p")
	p["lit"] = b.get_meta("lit")
	b.queue_free()
	_wake()
	return p


func clear() -> void:
	for b in bodies: b.queue_free()
	bodies.clear()
	floating = false


func _wake() -> void:
	for b in bodies: b.sleeping = false


## 화면의 한 점에 있는 팩
func under(from: Vector3, dir: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 9.0, 4)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r


## at에 가까운 팩 n개 (위에 있는 것 먼저)
func near(first: RigidBody3D, n: int) -> Array[RigidBody3D]:
	var a := bodies.duplicate()
	var o := first.global_position
	a.sort_custom(func(x, y): return _far(x, o) < _far(y, o))
	var r: Array[RigidBody3D] = []
	for b in a.slice(0, n): r.append(b)
	return r


func _far(b: RigidBody3D, o: Vector3) -> float:
	var d := b.global_position - o
	return Vector2(d.x, d.z).length() - d.y * 1.5


## 손으로 헤집는다. 위쪽 팩은 손을 따라 밀려나고 아래 팩은 제자리에 남는다
func rake(at: Vector3, speed: Vector3) -> int:
	var hit: Array[RigidBody3D] = []
	var top := -1.0
	for b in bodies:
		var d := b.global_position - at
		if Vector2(d.x, d.z).length() < REACH:
			hit.append(b)
			top = maxf(top, b.global_position.y)
	var v := Vector3(speed.x, 0, speed.z).limit_length(3.2)
	if v.length() < 0.05: return 0
	for b in hit:
		var d := b.global_position - at
		var w := smoothstep(REACH, REACH * 0.55, Vector2(d.x, d.z).length()) * smoothstep(0.17, 0.05, top - b.global_position.y)
		if w < 0.02: continue
		b.sleeping = false
		var want := v * 0.95 + Vector3(d.x, 0, d.z) * 2.0
		want.y = 0.35 * v.length() * 0.5
		b.linear_velocity = b.linear_velocity.lerp(want, 0.75 * w)
		b.angular_velocity += Vector3(0, d.x * v.z - d.z * v.x, 0) * -3.0 * w
	return hit.size()


## 모두 살짝 튀어 오른다 (대박)
func jump(power: float) -> void:
	for b in bodies:
		b.sleeping = false
		b.linear_velocity += Vector3(randf_range(-0.3, 0.3), randf_range(0.6, 1.3), randf_range(-0.3, 0.3)) * power
		b.angular_velocity += Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)) * power


func float_up() -> void:
	floating = true
	for b in bodies:
		b.sleeping = false
		b.can_sleep = false
		b.gravity_scale = 0.0
		b.linear_damp = 0.2
		b.angular_damp = 0.1
		b.linear_velocity = Vector3(randf_range(-0.05, 0.05), randf_range(0.06, 0.3), randf_range(-0.05, 0.05))
		b.angular_velocity = Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))


func _physics_process(_dt: float) -> void:
	for b in bodies: # 상자 밖으로 나간 팩은 다시 위에서 떨어뜨린다
		var q := b.position
		if not floating and (q.y < -0.3 or absf(q.x) > WIDE + 0.2 or q.z > NEAR + 0.2 or q.z < FAR - 0.25):
			b.position = Vector3(randf_range(-1, 1), 0.7, randf_range(-0.5, 0.3))
			b.linear_velocity = Vector3.ZERO
			b.reset_physics_interpolation()


func _process(dt: float) -> void:
	t += dt
	skin.begin()
	var k := 0
	for b in bodies:
		var x := b.get_global_transform_interpolated()
		skin.put(x, b.get_meta("p").look, b.get_meta("fold"), 1.0 if hot.has(b) else 0.0, 0.0, 1.0 if ring.has(b) else 0.0)
		if b.get_meta("lit"):
			lamps.multimesh.set_instance_transform(k, Transform3D(Basis(), x.origin + Vector3.UP * 0.05))
			var e := 0.55 + 0.45 * sin(t * 9.0 + k)
			lamps.multimesh.set_instance_color(k, Color(1, 0.12 + 0.3 * e, 0.08 + 0.2 * e, 0.55 + 0.45 * e))
			k += 1
	lamps.multimesh.visible_instance_count = k
	skin.done()
