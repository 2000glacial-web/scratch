extends RefCounted
## 각진 부품 세트. 방과 기계가 같은 재질과 모양을 돌려 쓴다.

static var _mat := {}
static var font: FontFile = preload("res://fonts/Jua-Regular.ttf")


## 무늬가 있는 재질. 크기에 맞춰 무늬가 늘어나지 않도록 세 방향에서 입힌다
static func tex(name: String, scale := 1.0, metal := 0.0, rough := 0.8, tint := Color.WHITE) -> StandardMaterial3D:
	var k := "%s/%s/%s/%s/%s" % [name, scale, metal, rough, tint]
	if not _mat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/%s.png" % name)
		m.albedo_color = tint
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.metallic = metal
		m.roughness = rough
		if metal > 0:
			m.roughness_texture = load("res://art/rough.png")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		_mat[k] = m
	return _mat[k]


static func flat(c: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var k := "%s/%s/%s" % [c, metal, rough]
	if not _mat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metal
		m.roughness = rough
		_mat[k] = m
	return _mat[k]


## 스스로 빛나는 재질 (매번 새로 만들어서 따로 켜고 끌 수 있다)
static func glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.35
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


static func glass(c := Color(0.6, 0.8, 0.8, 0.10)) -> StandardMaterial3D:
	var k := "glass%s" % c
	if not _mat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat[k] = m
	return _mat[k]


static func mesh(p: Node3D, m: Mesh, mat: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.position = at
	i.rotation_degrees = rot
	p.add_child(i)
	return i


static func box(p: Node3D, size: Vector3, mat: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(p, b, mat, at, rot)


static func cyl(p: Node3D, r: float, h: float, mat: Material, at: Vector3, rot := Vector3.ZERO, top := -1.0, seg := 10) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return mesh(p, c, mat, at, rot)


static func ball(p: Node3D, r: float, mat: Material, at: Vector3, sc := Vector3.ONE, seg := 10) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = seg
	s.rings = seg / 2
	var m := mesh(p, s, mat, at)
	m.scale = sc
	return m


static func plane(p: Node3D, size: Vector2, mat: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	return mesh(p, q, mat, at, rot)


## 움직이지 않는 부품들을 재질별로 한 덩어리로 합친다 (그리는 횟수를 줄인다)
static func bake(root: Node3D) -> ArrayMesh:
	var by := {}
	for c in root.get_children():
		if c is MeshInstance3D and c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			if not by.has(c.material_override):
				by[c.material_override] = SurfaceTool.new()
			by[c.material_override].append_from(c.mesh, 0, c.transform)
			root.remove_child(c)
			c.free()
	var out := ArrayMesh.new()
	for m in by:
		by[m].commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	var i := MeshInstance3D.new()
	i.mesh = out
	root.add_child(i)
	return out


## 3D 글씨. e가 1보다 크면 빛나며 번진다
static func label(p: Node3D, text: String, px: float, c: Color, at: Vector3, rot := Vector3.ZERO, e := 1.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = 60
	l.pixel_size = px / 60.0
	l.outline_size = 0
	l.modulate = Color(c.r * e, c.g * e, c.b * e)
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.position = at
	l.rotation_degrees = rot
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	p.add_child(l)
	return l


## 마우스로 누를 수 있는 곳
static func spot(p: Node3D, id: String, size: Vector3, at: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	b.set_meta("id", id)
	var s := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = size
	s.shape = x
	b.add_child(s)
	b.position = at
	b.rotation_degrees = rot
	p.add_child(b)
	return b


## 돈이 부딪히는 보이지 않는 벽
static func wall(p: Node3D, size: Vector3, at: Vector3, layer := 1) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var s := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = size
	s.shape = x
	b.add_child(s)
	b.position = at
	p.add_child(b)
