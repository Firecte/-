extends Node3D
## 숲. 소나무, 단풍나무, 불탄 고목을 MultiMesh로 한 번에 그린다.
## 나무마다 충돌체와 상태(남은 가지, 송진 옹이, 흔든 날)를 따로 갖는다.

enum Kind { PINE, MAPLE, DEAD }

const TREE_COUNT := 430
const MAX_BRANCHES := 4
const REGROW := 120.0
const KIND_NAMES := ["소나무", "단풍나무", "불탄 고목"]

var world: Node
var terrain: TerrainField
var rng := RandomNumberGenerator.new()
var kinds: PackedInt32Array = PackedInt32Array()
var positions: PackedVector3Array = PackedVector3Array()
var scales: PackedFloat32Array = PackedFloat32Array()
var branches: PackedInt32Array = PackedInt32Array()
var regrow: PackedFloat32Array = PackedFloat32Array()
var shaken_day: PackedInt32Array = PackedInt32Array()
var knots := {}
var bodies: Array[StaticBody3D] = []
var multimeshes: Array[MultiMesh] = []
var instance_of: PackedInt32Array = PackedInt32Array()
var knot_mat: StandardMaterial3D
var mushroom_mat: StandardMaterial3D


func setup(world_node: Node, field: TerrainField, seed_value: int) -> void:
	world = world_node
	terrain = field
	rng.seed = seed_value


func _ready() -> void:
	_place_trees()
	_build_tree_meshes()
	_build_colliders()
	_scatter_ground()
	knot_mat = StandardMaterial3D.new()
	knot_mat.albedo_color = Color(1.0, 0.62, 0.18)
	knot_mat.emission_enabled = true
	knot_mat.emission = Color(1.0, 0.5, 0.1)
	knot_mat.emission_energy_multiplier = 1.6
	knot_mat.roughness = 0.2


func tree_count() -> int:
	return kinds.size()


func _place_trees() -> void:
	var grid := {}
	var tries := 0
	while kinds.size() < TREE_COUNT and tries < TREE_COUNT * 10:
		tries += 1
		var x := rng.randf_range(-TerrainField.HALF + 14, TerrainField.HALF - 14)
		var z := rng.randf_range(-TerrainField.HALF + 14, TerrainField.HALF - 14)
		if Vector2(x, z).length() < 13.0:
			continue
		var h := terrain.height_at(x, z)
		if h < terrain.WATER_Y + 0.6:
			continue
		# 군락: 노이즈가 낮은 곳은 빈터로 남긴다.
		var density := terrain.detail.get_noise_2d(x * 0.3, z * 0.3)
		if density < -0.2:
			continue
		var cell := Vector2i(int(floor(x / 3.0)), int(floor(z / 3.0)))
		var crowded := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key := cell + Vector2i(dx, dz)
				if grid.has(key) and Vector2(x, z).distance_to(grid[key]) < 2.6:
					crowded = true
		if crowded:
			continue
		grid[cell] = Vector2(x, z)
		var roll := rng.randf()
		var kind := Kind.PINE
		if roll > 0.5 and roll <= 0.86:
			kind = Kind.MAPLE
		elif roll > 0.86:
			kind = Kind.DEAD
		kinds.append(kind)
		positions.append(Vector3(x, h - 0.15, z))
		scales.append(rng.randf_range(0.8, 1.25))
		branches.append(MAX_BRANCHES)
		regrow.append(0.0)
		shaken_day.append(0)


# ── 모양 ─────────────────────────────────────────────

func _cone(radius: float, height: float, sides: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


func _cyl(top: float, bottom: float, height: float, sides: int = 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


func _blob(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 1.7
	s.radial_segments = 7
	s.rings = 4
	return s


## 여러 기본 도형을 한 표면으로 합친다.
func _merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		st.append_from(p[0], 0, p[1])
	# 면마다 법선을 따로 둬 각진 저폴리 느낌을 살린다.
	st.deindex()
	st.generate_normals()
	return st.commit()


func _tree_mesh(kind: int) -> ArrayMesh:
	var bark_parts := []
	var leaf_parts := []
	match kind:
		Kind.PINE:
			bark_parts.append([_cyl(0.12, 0.26, 6.0), Transform3D(Basis(), Vector3(0, 3.0, 0))])
			var y := 2.2
			var r := 1.9
			for i in 4:
				leaf_parts.append([_cone(r, 2.4, 7), Transform3D(Basis(Vector3.UP, i * 0.6), Vector3(0, y + 1.2, 0))])
				y += 1.25
				r *= 0.72
		Kind.MAPLE:
			bark_parts.append([_cyl(0.13, 0.24, 4.4), Transform3D(Basis(), Vector3(0, 2.2, 0))])
			bark_parts.append([_cyl(0.05, 0.1, 1.6), Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3(0.45, 3.4, 0))])
			bark_parts.append([_cyl(0.05, 0.1, 1.5), Transform3D(Basis(Vector3.FORWARD, -0.6), Vector3(-0.4, 3.1, 0.1))])
			leaf_parts.append([_blob(1.7), Transform3D(Basis(), Vector3(0, 4.7, 0))])
			leaf_parts.append([_blob(1.25), Transform3D(Basis(), Vector3(1.1, 4.0, 0.3))])
			leaf_parts.append([_blob(1.2), Transform3D(Basis(), Vector3(-1.0, 4.1, -0.4))])
			leaf_parts.append([_blob(1.0), Transform3D(Basis(), Vector3(0.2, 5.6, -0.2))])
		Kind.DEAD:
			bark_parts.append([_cyl(0.1, 0.3, 5.2), Transform3D(Basis(Vector3.FORWARD, 0.05), Vector3(0, 2.6, 0))])
			bark_parts.append([_cyl(0.03, 0.08, 1.8), Transform3D(Basis(Vector3.FORWARD, 0.9), Vector3(0.6, 3.6, 0))])
			bark_parts.append([_cyl(0.03, 0.07, 1.4), Transform3D(Basis(Vector3.FORWARD, -1.0), Vector3(-0.5, 3.0, 0.1))])
			bark_parts.append([_cyl(0.02, 0.05, 1.0), Transform3D(Basis(Vector3.RIGHT, 0.8), Vector3(0, 4.4, 0.35))])
	var mesh := ArrayMesh.new()
	var bark := _merge(bark_parts)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bark.surface_get_arrays(0))
	var bark_mat := ShaderMaterial.new()
	bark_mat.shader = load("res://shaders/bark.gdshader")
	bark_mat.set_shader_parameter("albedo", Color(0.2, 0.16, 0.14) if kind == Kind.DEAD else Color(0.36, 0.25, 0.18))
	mesh.surface_set_material(0, bark_mat)
	if not leaf_parts.is_empty():
		var leaves := _merge(leaf_parts)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, leaves.surface_get_arrays(0))
		var leaf_mat := ShaderMaterial.new()
		leaf_mat.shader = load("res://shaders/foliage.gdshader")
		leaf_mat.set_shader_parameter("albedo", Color(1, 1, 1))
		leaf_mat.set_shader_parameter("sway", 0.025 if kind == Kind.PINE else 0.035)
		leaf_mat.set_shader_parameter("sway_base", 2.0)
		mesh.surface_set_material(1, leaf_mat)
	return mesh


func _leaf_color(kind: int) -> Color:
	if kind == Kind.PINE:
		return Color(0.14, 0.3, 0.22).lerp(Color(0.2, 0.36, 0.2), rng.randf())
	# 단풍: 초록에서 귤빛, 붉은빛까지. 불씨의 숲다운 따뜻한 빛깔.
	var palette := [Color(0.85, 0.42, 0.12), Color(0.78, 0.22, 0.12), Color(0.92, 0.65, 0.2), Color(0.45, 0.5, 0.18)]
	return palette[rng.randi_range(0, palette.size() - 1)].lerp(Color(0.6, 0.35, 0.15), rng.randf() * 0.25)


func _build_tree_meshes() -> void:
	instance_of.resize(kinds.size())
	for kind in [Kind.PINE, Kind.MAPLE, Kind.DEAD]:
		var idx: Array[int] = []
		for i in kinds.size():
			if kinds[i] == kind:
				idx.append(i)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _tree_mesh(kind)
		mm.instance_count = idx.size()
		for n in idx.size():
			var i := idx[n]
			instance_of[i] = n
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scales[i])
			b = Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04)) * b
			mm.set_instance_transform(n, Transform3D(b, positions[i]))
			mm.set_instance_color(n, Color(1, 1, 1).lerp(Color(0.8, 0.75, 0.7), rng.randf()))
			mm.set_instance_custom_data(n, _leaf_color(kind))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)
		multimeshes.append(mm)


func _build_colliders() -> void:
	var script := load("res://scripts/world/tree_body.gd")
	for i in kinds.size():
		var body := StaticBody3D.new()
		body.set_script(script)
		body.forest = self
		body.index = i
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.32 * scales[i]
		shape.height = 5.0 * scales[i]
		col.shape = shape
		col.position.y = shape.height * 0.5
		body.add_child(col)
		body.position = positions[i]
		add_child(body)
		bodies.append(body)


# ── 바닥: 풀, 꽃, 돌, 버섯 ─────────────────────────────

func _scatter_ground() -> void:
	var grass_mat := ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/grass.gdshader")
	var tuft := _grass_mesh()
	tuft.surface_set_material(0, grass_mat)
	var chunk := 32.0
	var per_chunk := 150
	var x0 := -TerrainField.HALF + 10.0
	while x0 < TerrainField.HALF - 10.0:
		var z0 := -TerrainField.HALF + 10.0
		while z0 < TerrainField.HALF - 10.0:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = tuft
			var xs: Array[Transform3D] = []
			var cs: Array[Color] = []
			for k in per_chunk:
				var x := x0 + rng.randf() * chunk
				var z := z0 + rng.randf() * chunk
				var h := terrain.height_at(x, z)
				if h < terrain.WATER_Y + 0.15 or h > 13.0:
					continue
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.6, 1.3), 1) * rng.randf_range(0.7, 1.2))
				xs.append(Transform3D(b, Vector3(x, h - 0.02, z)))
				cs.append(Color(1, 1, 1).lerp(Color(1.3, 1.0, 0.6), rng.randf() * 0.6))
			mm.instance_count = xs.size()
			for k in xs.size():
				mm.set_instance_transform(k, xs[k])
				mm.set_instance_color(k, cs[k])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 70.0
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
			z0 += chunk
		x0 += chunk
	_scatter_rocks()
	_scatter_mushrooms()


func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 5:
		var a := float(b) / 5.0 * TAU + rng.randf() * 0.4
		var lean := Vector3(cos(a), 0, sin(a)) * 0.12
		var side := Vector3(-sin(a), 0, cos(a)) * 0.035
		var h := rng.randf_range(0.28, 0.5)
		var base := Vector3(cos(a), 0, sin(a)) * 0.04
		st.set_uv(Vector2(0, 1)); st.add_vertex(base - side)
		st.set_uv(Vector2(1, 1)); st.add_vertex(base + side)
		st.set_uv(Vector2(0.5, 0)); st.add_vertex(base + lean + Vector3(0, h, 0))
	st.generate_normals()
	return st.commit()


func _scatter_rocks() -> void:
	var rock := SphereMesh.new()
	rock.radius = 0.6
	rock.height = 0.9
	rock.radial_segments = 6
	rock.rings = 3
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/bark.gdshader")
	mat.set_shader_parameter("albedo", Color(0.45, 0.43, 0.41))
	rock.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = rock
	var xs: Array[Transform3D] = []
	for k in 160:
		var x := rng.randf_range(-TerrainField.HALF + 12, TerrainField.HALF - 12)
		var z := rng.randf_range(-TerrainField.HALF + 12, TerrainField.HALF - 12)
		if Vector2(x, z).length() < 10.0:
			continue
		var h := terrain.height_at(x, z)
		var s := rng.randf_range(0.4, 1.6)
		var b := Basis.from_euler(Vector3(rng.randf() * 0.5, rng.randf() * TAU, rng.randf() * 0.5)).scaled(Vector3(s, s * rng.randf_range(0.5, 0.9), s * rng.randf_range(0.8, 1.2)))
		xs.append(Transform3D(b, Vector3(x, h - 0.1 * s, z)))
		if s > 1.0:
			var body := StaticBody3D.new()
			var col := CollisionShape3D.new()
			var shape := SphereShape3D.new()
			shape.radius = 0.5 * s
			col.shape = shape
			body.add_child(col)
			body.position = Vector3(x, h, z)
			add_child(body)
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
		mm.set_instance_color(k, Color(1, 1, 1).lerp(Color(0.85, 0.9, 0.8), rng.randf()))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)


func _scatter_mushrooms() -> void:
	var cap := SphereMesh.new()
	cap.radius = 0.09
	cap.height = 0.09
	cap.is_hemisphere = true
	cap.radial_segments = 8
	cap.rings = 3
	mushroom_mat = StandardMaterial3D.new()
	mushroom_mat.albedo_color = Color(0.55, 0.8, 0.75)
	mushroom_mat.emission_enabled = true
	mushroom_mat.emission = Color(0.35, 0.95, 0.8)
	cap.material = mushroom_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cap
	var xs: Array[Transform3D] = []
	for i in kinds.size():
		if rng.randf() > 0.35:
			continue
		for k in rng.randi_range(2, 5):
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.5, 1.4)
			var p := positions[i] + Vector3(cos(a) * r, 0, sin(a) * r)
			p.y = terrain.height_at(p.x, p.z) + 0.04
			xs.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), p))
	mm.instance_count = xs.size()
	for k in xs.size():
		mm.set_instance_transform(k, xs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ── 상태 ─────────────────────────────────────────────

func _process(delta: float) -> void:
	for i in kinds.size():
		if branches[i] < MAX_BRANCHES:
			regrow[i] += delta
			if regrow[i] >= REGROW:
				regrow[i] = 0.0
				branches[i] += 1
	if mushroom_mat != null and world != null:
		mushroom_mat.emission_energy_multiplier = lerpf(1.8, 0.05, world.state.daylight())


## 새 아침마다 소나무 일부에 송진 옹이가 맺힌다.
func new_day(day: int) -> void:
	for i in knots.keys():
		var node: Node = knots[i]
		node.queue_free()
	knots.clear()
	var day_rng := RandomNumberGenerator.new()
	day_rng.seed = day * 7919 + 17
	for i in kinds.size():
		if kinds[i] == Kind.PINE and day_rng.randf() < 0.18:
			var knot := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.11
			s.height = 0.18
			knot.mesh = s
			knot.material_override = knot_mat
			var a := day_rng.randf() * TAU
			knot.position = positions[i] + Vector3(cos(a) * 0.24 * scales[i], 1.35, sin(a) * 0.24 * scales[i])
			add_child(knot)
			knots[i] = knot


func describe(i: int) -> String:
	var label: String = KIND_NAMES[kinds[i]]
	if knots.has(i):
		return label + " · 송진 옹이"
	if branches[i] > 0:
		return "%s · 가지 %d/%d" % [label, branches[i], MAX_BRANCHES]
	return label + " · 가지가 자라는 중"


func actions(i: int) -> Array[String]:
	var out: Array[String] = ["좌클릭  가지 꺾기"]
	if knots.has(i):
		out.append("E  송진 받기 (리듬)")
	elif kinds[i] == Kind.PINE:
		out.append("E  흔들어 솔방울 받기" if shaken_day[i] != world.state.day_number() else "오늘은 솔방울이 다 떨어졌어요")
	return out


## 좌클릭. 꺾은 재료의 보상 사전을 돌려준다.
func harvest(i: int) -> Dictionary:
	if branches[i] <= 0:
		return {}
	branches[i] -= 1
	match kinds[i]:
		Kind.PINE:
			return {"branch": 1, "resin": 1} if rng.randf() < 0.12 else {"branch": 1}
		Kind.MAPLE:
			return {"branch": 1, "berry": 1} if rng.randf() < 0.3 else {"branch": 1}
		_:
			return {"branch": 2} if rng.randf() < 0.5 else {"branch": 1}


func has_knot(i: int) -> bool:
	return knots.has(i)


func take_knot(i: int) -> void:
	if knots.has(i):
		var node: Node = knots[i]
		node.queue_free()
		knots.erase(i)


func can_shake(i: int) -> bool:
	return kinds[i] == Kind.PINE and not knots.has(i) and shaken_day[i] != world.state.day_number()


func mark_shaken(i: int) -> void:
	shaken_day[i] = world.state.day_number()


func top_of(i: int) -> Vector3:
	return positions[i] + Vector3(0, 4.0 * scales[i], 0)
