extends Node3D
## 숲. 1km 땅에 소나무·단풍나무·불탄 고목 수천 그루를 128m 구역별 MultiMesh로 그린다.
## 나무마다 충돌체와 상태(꺾을 가지, 베인 정도, 쓰러진 날, 송진 옹이, 흔든 날)를 따로 갖는다.
## 도끼로 베기 시작한 나무만 따로 떼어(felled_tree) 홈을 파고 쓰러뜨린다.

enum Kind { PINE, MAPLE, DEAD }

## 2.14: 나무마다 0~3개의 곁가지가 실제로 달려 있다(Twigs). 꺾으면 그 자리가 비고 하루에 하나씩 다시 난다.
const MAX_BRANCHES := Twigs.MAX
const REGROW_DAYS := 4
const KIND_NAMES := ["소나무", "단풍나무", "불탄 고목"]
const CELL := 128.0
const CELLS := 8
const SPACING := 5.5
const HITS := [5, 4, 3]
const GRID := 8.0

var world: Node
var terrain: TerrainField
var rng := RandomNumberGenerator.new()
var kinds := PackedInt32Array()
var positions := PackedVector3Array()
var scales := PackedFloat32Array()
var yaws := PackedFloat32Array()
var leafs := PackedColorArray()
var tints := PackedColorArray()
var branches := PackedInt32Array()
## 나무마다 달릴 수 있는 가지 수(0~3)와 지금 달린 자리(비트 k = k번째 자리)
var branch_max := PackedByteArray()
var twig_bits := PackedByteArray()
var twig_mm := {}
var twig_inst := PackedInt32Array()
## 지금 그려지는 가지 자리 (검사용: 헤드리스에서는 MultiMesh 변환을 읽을 수 없다)
var twig_drawn := PackedByteArray()
var forest_seed := 0
var felled_day := PackedInt32Array()
var shaken_day := PackedInt32Array()
var cell_key := PackedInt32Array()
var inst_of := PackedInt32Array()
var cell_mm := {}
var bodies := {}
var body_pool: Array[StaticBody3D] = []
var solid := PackedByteArray()
var body_script: Script
var body_timer := 0.0
var meshes: Array[ArrayMesh] = []
var knots := {}
var cutting := {}
var stumps := {}
var grid := {}
var exclusions: Array[Vector3] = []
var knot_mat: StandardMaterial3D
var stump_mat: StandardMaterial3D
## 저장·LAN으로 베던 나무를 되살리는 중이면 소리·떨어지는 물건·깔림을 건너뛴다.
var restoring := false


func setup(world_node: Node, field: TerrainField, seed_value: int, keep_clear: Array[Vector3]) -> void:
	world = world_node
	terrain = field
	rng.seed = seed_value
	forest_seed = seed_value
	exclusions = keep_clear


func _ready() -> void:
	_place_trees()
	for k in 3:
		meshes.append(_tree_mesh(k))
	_build_multimeshes()
	_build_twigs()
	_build_colliders()
	knot_mat = StandardMaterial3D.new()
	knot_mat.albedo_color = Color(1.0, 0.62, 0.18)
	knot_mat.emission_enabled = true
	knot_mat.emission = Color(1.0, 0.5, 0.1)
	knot_mat.emission_energy_multiplier = 1.6
	knot_mat.roughness = 0.2
	stump_mat = StandardMaterial3D.new()
	stump_mat.vertex_color_use_as_albedo = true
	# 2.19: 서 있는 줄기(나무껍질 셰이더)와 같은 짙기로 보이게 색을 sRGB로 읽는다
	stump_mat.vertex_color_is_srgb = true
	stump_mat.roughness = 0.92


func tree_count() -> int:
	return kinds.size()


func standing(i: int) -> bool:
	return felled_day[i] < 0 and not cutting.has(i)


# ── 심기 ─────────────────────────────────────────────

func _clear_of(x: float, z: float) -> bool:
	for e in exclusions:
		if Vector2(x - e.x, z - e.y).length() < e.z:
			return false
	return true


func _place_trees() -> void:
	var x := -TerrainField.HALF + 46.0
	while x < TerrainField.HALF - 46.0:
		var z := -TerrainField.HALF + 46.0
		while z < TerrainField.HALF - 46.0:
			var px := x + rng.randf_range(-2.3, 2.3)
			var pz := z + rng.randf_range(-2.3, 2.3)
			var roll := rng.randf()
			var pick := rng.randf()
			z += SPACING
			if Vector2(px, pz).length() < 15.0 or not _clear_of(px, pz):
				continue
			var h := terrain.height_at(px, pz)
			if h < TerrainField.WATER_Y + 0.8:
				continue
			if terrain.normal_at(px, pz).y < 0.78:
				continue
			var forest := terrain.forest_at(px, pz)
			var desert := terrain.desert_at(px, pz)
			var high := terrain.high_at(px, pz)
			var prob := (0.035 + forest * 0.6) * clampf(1.0 - desert * 1.6, 0.0, 1.0)
			if high > 0.3:
				prob = 0.13 * (1.0 - smoothstep(16.0, 30.0, h))
			if desert > 0.06 and desert < 0.45:
				prob = maxf(prob, 0.04)
			if roll > prob:
				continue
			var kind := Kind.PINE
			if high > 0.3:
				kind = Kind.PINE if pick < 0.72 else Kind.DEAD
			elif desert > 0.06:
				kind = Kind.DEAD if pick < 0.65 else Kind.MAPLE
			elif pick > 0.5 and pick <= 0.9:
				kind = Kind.MAPLE
			elif pick > 0.9:
				kind = Kind.DEAD
			var i := kinds.size()
			kinds.append(kind)
			positions.append(Vector3(px, h - 0.15, pz))
			scales.append(rng.randf_range(0.82, 1.28))
			yaws.append(rng.randf() * TAU)
			leafs.append(_leaf_color(kind))
			tints.append(Color(1, 1, 1).lerp(Color(0.8, 0.75, 0.7), rng.randf()))
			# 가지 수는 따로 정한다(숲 배치에 쓰는 rng를 건드리면 같은 시드의 숲이 달라진다)
			var twig_n := Twigs.count_for(i, forest_seed)
			branch_max.append(twig_n)
			twig_bits.append((1 << twig_n) - 1)
			branches.append(twig_n)
			felled_day.append(-1)
			shaken_day.append(0)
			var g := Vector2i(int(floor(px / GRID)), int(floor(pz / GRID)))
			if not grid.has(g):
				grid[g] = PackedInt32Array()
			grid[g].append(i)
		x += SPACING


func _leaf_color(kind: int) -> Color:
	if kind == Kind.PINE:
		return Color(0.14, 0.3, 0.22).lerp(Color(0.2, 0.36, 0.2), rng.randf())
	# 단풍: 초록에서 귤빛, 붉은빛까지. 불씨의 숲다운 따뜻한 빛깔.
	var palette := [Color(0.85, 0.42, 0.12), Color(0.78, 0.22, 0.12), Color(0.92, 0.65, 0.2), Color(0.45, 0.5, 0.18)]
	return palette[rng.randi_range(0, palette.size() - 1)].lerp(Color(0.6, 0.35, 0.15), rng.randf() * 0.25)


# ── 모양 ─────────────────────────────────────────────

## 솔가지 끝을 번갈아 길고 짧게 드리워 층마다 다른 윤곽을 만든다.
func _boughs(radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	for i in 18:
		var a := i * TAU / 18.0
		var length := radius * (0.67 if i % 2 else 1.0 + 0.09 * sin(i * 4.1))
		rim.append(Vector3(cos(a) * length, -0.75 - length * 0.24 + 0.12 * sin(i), sin(a) * length))
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		for v: Vector3 in [a, b, Vector3.UP * 1.2, b, a, Vector3.DOWN * 1.02]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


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


## 여러 기본 도형을 한 표면으로 합친다. 면마다 법선을 따로 둬 각진 저폴리 느낌을 살린다.
func _merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		st.append_from(p[0], 0, p[1])
	st.deindex()
	st.generate_normals()
	return st.commit()


func _tree_mesh(kind: int) -> ArrayMesh:
	var bark_parts := []
	var leaf_parts := []
	match kind:
		Kind.PINE:
			bark_parts.append([_cyl(0.12, 0.26, 6.0), Transform3D(Basis(), Vector3(0, 3.0, 0))])
			var y := 1.85
			var r := 1.9
			for i in 6:
				leaf_parts.append([_boughs(r), Transform3D(Basis(Vector3.UP, i * 0.6), Vector3(0, y + 1.2, 0))])
				y += 0.82
				r *= 0.815
		Kind.MAPLE:
			bark_parts.append([_cyl(0.13, 0.24, 4.4), Transform3D(Basis(), Vector3(0, 2.2, 0))])
			bark_parts.append([_cyl(0.05, 0.1, 1.6), Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3(0.45, 3.4, 0))])
			bark_parts.append([_cyl(0.05, 0.1, 1.5), Transform3D(Basis(Vector3.FORWARD, -0.6), Vector3(-0.4, 3.1, 0.1))])
			leaf_parts.append([_blob(1.7), Transform3D(Basis(), Vector3(0, 4.7, 0))])
			leaf_parts.append([_blob(1.25), Transform3D(Basis(), Vector3(1.1, 4.0, 0.3))])
			leaf_parts.append([_blob(1.2), Transform3D(Basis(), Vector3(-1.0, 4.1, -0.4))])
			leaf_parts.append([_blob(1.0), Transform3D(Basis(), Vector3(0.2, 5.6, -0.2))])
		Kind.DEAD:
			bark_parts.append([_cyl(0.1, 0.3, 5.2), Transform3D(Basis(), Vector3(0, 2.6, 0))])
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


func _transform(i: int) -> Transform3D:
	var b := Basis(Vector3.UP, yaws[i]).scaled(Vector3.ONE * scales[i])
	return Transform3D(b, positions[i])


func _build_multimeshes() -> void:
	cell_key.resize(kinds.size())
	inst_of.resize(kinds.size())
	var members := {}
	for i in kinds.size():
		var cx := clampi(int((positions[i].x + TerrainField.HALF) / CELL), 0, CELLS - 1)
		var cz := clampi(int((positions[i].z + TerrainField.HALF) / CELL), 0, CELLS - 1)
		var key := (cz * CELLS + cx) * 3 + kinds[i]
		cell_key[i] = key
		if not members.has(key):
			members[key] = []
		inst_of[i] = members[key].size()
		members[key].append(i)
	for key in members:
		var list: Array = members[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[key % 3]
		mm.instance_count = list.size()
		for n in list.size():
			var i: int = list[n]
			mm.set_instance_transform(n, _transform(i))
			mm.set_instance_color(n, tints[i])
			mm.set_instance_custom_data(n, leafs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 560.0
		mmi.visibility_range_end_margin = 40.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		cell_mm[key] = mm


## 충돌체는 플레이어 둘레 나무에만 붙인다. 넓은 맵의 나무 수천 그루에 모두 붙이면 무겁다.
const BODY_RADIUS := 72.0


func _build_colliders() -> void:
	body_script = load("res://scripts/world/tree_body.gd")
	solid.resize(kinds.size())
	solid.fill(1)
	_stream_bodies()


func _process(delta: float) -> void:
	body_timer -= delta
	if body_timer <= 0.0:
		body_timer = 0.35
		_stream_bodies()


func _stream_bodies() -> void:
	var focus: Vector3 = world.player_position() if world != null and world.has_method("player_position") else Vector3.ZERO
	var want := {}
	for i in trees_near(focus, BODY_RADIUS):
		if solid[i] == 1:
			want[i] = true
	for i in bodies.keys():
		if not want.has(i):
			_release_body(i)
	for i in want:
		if bodies.has(i):
			continue
		var b := _take_body()
		b.index = i
		var col := b.get_child(0) as CollisionShape3D
		var shape := col.shape as CylinderShape3D
		shape.radius = 0.3 * scales[i]
		shape.height = 5.0 * scales[i]
		col.position.y = shape.height * 0.5
		col.disabled = false
		b.position = positions[i]
		add_child(b)
		bodies[i] = b


# 풀에 반납한 충돌체는 트리에서 떨어져 있어 월드와 함께 자동으로 해제되지 않는다.
func _exit_tree() -> void:
	for body: StaticBody3D in body_pool:
		body.free()
	body_pool.clear()


func _take_body() -> StaticBody3D:
	if not body_pool.is_empty():
		return body_pool.pop_back()
	var body := StaticBody3D.new()
	body.set_script(body_script)
	body.forest = self
	var col := CollisionShape3D.new()
	col.shape = CylinderShape3D.new()
	body.add_child(col)
	return body


func _release_body(i: int) -> void:
	var b: StaticBody3D = bodies[i]
	bodies.erase(i)
	remove_child(b)
	body_pool.append(b)


func _set_visible(i: int, on: bool) -> void:
	var mm: MultiMesh = cell_mm[cell_key[i]]
	if on:
		mm.set_instance_transform(inst_of[i], _transform(i))
	else:
		mm.set_instance_transform(inst_of[i], Transform3D(Basis().scaled(Vector3.ZERO), positions[i]))
	_show_twigs(i)


# ── 곁가지 (2.14) ────────────────────────────────────

## k번째 가지의 월드 자리
func twig_transform(i: int, k: int) -> Transform3D:
	return _transform(i) * Twigs.slot(i, forest_seed, k, kinds[i])


func has_twig(i: int, k: int) -> bool:
	return k >= 0 and k < branch_max[i] and (twig_bits[i] & (1 << k)) != 0


func _build_twigs() -> void:
	twig_inst.resize(kinds.size() * Twigs.MAX)
	twig_inst.fill(-1)
	twig_drawn.resize(kinds.size() * Twigs.MAX)
	twig_drawn.fill(0)
	var counts := {}
	for i in kinds.size():
		var key := cell_key[i]
		for k in branch_max[i]:
			var n: int = counts.get(key, 0)
			twig_inst[i * Twigs.MAX + k] = n
			counts[key] = n + 1
	for key in counts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Twigs.mesh(key % 3)
		mm.instance_count = counts[key]
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 150.0
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		twig_mm[key] = mm
	for i in kinds.size():
		for k in branch_max[i]:
			var mm: MultiMesh = twig_mm[cell_key[i]]
			var n := twig_inst[i * Twigs.MAX + k]
			mm.set_instance_color(n, tints[i])
			mm.set_instance_custom_data(n, leafs[i])
		_show_twigs(i)


## 서 있는 나무면 달린 가지만 보이고, 베는 중이거나 벤 나무면 모두 숨긴다.
func _show_twigs(i: int) -> void:
	if twig_inst.is_empty() or branch_max[i] == 0:
		return
	var mm: MultiMesh = twig_mm[cell_key[i]]
	var up := standing(i)
	for k in branch_max[i]:
		var n := twig_inst[i * Twigs.MAX + k]
		if up and has_twig(i, k):
			mm.set_instance_transform(n, twig_transform(i, k))
			twig_drawn[i * Twigs.MAX + k] = 1
		else:
			mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ZERO), positions[i]))
			twig_drawn[i * Twigs.MAX + k] = 0


func _set_twigs(i: int, bits: int) -> void:
	bits &= (1 << branch_max[i]) - 1
	twig_bits[i] = bits
	var n := 0
	for k in branch_max[i]:
		if bits & (1 << k):
			n += 1
	branches[i] = n
	_show_twigs(i)


## 가지 수만 알 때(2.13 저장): 앞자리부터 n개가 달린 것으로 본다.
func _bits_for_count(i: int, n: int) -> int:
	return (1 << clampi(n, 0, branch_max[i])) - 1


## 카메라가 바라보는 쪽에 가장 가까운, 아직 달린 가지. 없으면 -1.
func pick_twig(i: int, eye: Vector3, forward: Vector3) -> int:
	var best := -1
	var best_dot := -2.0
	for k in branch_max[i]:
		if not has_twig(i, k):
			continue
		var mid := twig_transform(i, k) * Twigs.MID
		var d := forward.dot((mid - eye).normalized())
		if d > best_dot:
			best_dot = d
			best = k
	return best


## 가지 하나를 꺾는다. 그 자리를 비우고 꺾이는 모습을 보여 준다.
## to_hand가 참이면(내가 꺾음) 꺾인 가지가 내 손으로 오고 얻을 물건을 돌려준다. 동료가 꺾었으면 떨어져 사라진다.
func snap_twig(i: int, k: int, to_hand: bool, on_break: Callable = Callable()) -> Dictionary:
	if not has_twig(i, k) or not standing(i):
		return {}
	var at := twig_transform(i, k)
	_set_twigs(i, twig_bits[i] & ~(1 << k))
	if world != null and not restoring:
		var node := Node3D.new()
		node.set_script(load("res://scripts/world/twig_snap.gd"))
		node.setup(world, kinds[i], at, leafs[i], to_hand, on_break)
		add_child(node)
	if not to_hand:
		return {}
	match kinds[i]:
		Kind.PINE:
			return {"branch": 1, "resin": 1} if rng.randf() < 0.08 else {"branch": 1}
		Kind.DEAD:
			return {"branch": 2} if rng.randf() < 0.4 else {"branch": 1}
	return {"branch": 1}


func _set_solid(i: int, on: bool) -> void:
	solid[i] = 1 if on else 0
	if not on and bodies.has(i):
		_release_body(i)
	elif on:
		body_timer = 0.0


# ── 주변 찾기 ────────────────────────────────────────

func trees_near(p: Vector3, radius: float) -> Array[int]:
	var out: Array[int] = []
	var r := int(ceil(radius / GRID))
	var g := Vector2i(int(floor(p.x / GRID)), int(floor(p.z / GRID)))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := g + Vector2i(dx, dz)
			if not grid.has(key):
				continue
			for i in grid[key]:
				if felled_day[i] < 0 and Vector2(positions[i].x - p.x, positions[i].z - p.z).length() < radius:
					out.append(i)
	return out


## 잎이 무성한 나무 아래면 비를 덜 맞는다.
func sheltered(p: Vector3) -> bool:
	for i in trees_near(p, 3.2):
		if kinds[i] != Kind.DEAD and not cutting.has(i):
			if Vector2(positions[i].x - p.x, positions[i].z - p.z).length() < 2.3 * scales[i]:
				return true
	return false


# ── 상호작용 ─────────────────────────────────────────

func describe(i: int) -> String:
	var label: String = KIND_NAMES[kinds[i]]
	if cutting.has(i):
		var node: Node = cutting[i]
		return "%s · 베는 중 %d/%d" % [label, node.hp_max - node.hp, node.hp_max]
	if knots.has(i):
		return label + " · 송진 옹이"
	if branches[i] > 0:
		return "%s · 꺾을 곁가지 %d" % [label, branches[i]]
	if branch_max[i] == 0:
		return label + " · 곁가지 없음"
	return label + " · 가지를 다 꺾음"


## 2.19: 이 나무를 누르면 도끼로 베는가. 도끼를 들었으면 벤다. 맨손(또는 보이기만 하는 도구)이면
## 곁가지가 남아 있는 동안은 먼저 꺾고, 다 꺾었거나 이미 베는 중이면 가진 도끼를 꺼내 벤다.
func will_chop(i: int) -> bool:
	var player: Node = world.player
	if player == null or not world.state.has_tool("axe"):
		return false
	if player.held == "axe":
		return true
	if not player.held_auto_axe():
		return false
	return cutting.has(i) or branches[i] <= 0


func actions(i: int) -> Array[String]:
	var s: SurvivalState = world.state
	var out: Array[String] = []
	if will_chop(i):
		out.append(Controls.hint("attack", "도끼로 베기"))
	elif branches[i] > 0:
		out.append(Controls.hint("attack", "곁가지 잡아 꺾기" + (" · 도끼를 들면 베기" if s.has_tool("axe") else "")))
	if knots.has(i):
		out.append("E  송진 받기" if s.has_tool("knife") else "송진을 받으려면 돌칼이 필요해요")
	elif kinds[i] == Kind.PINE and not cutting.has(i):
		if shaken_day[i] == s.day_number():
			out.append("오늘은 솔방울이 다 떨어졌어요")
		else:
			out.append("E  흔들어 솔방울 받기" if s.has_tool("basket") else "솔방울을 받으려면 바구니가 필요해요")
	return out


## 맨손으로 가지를 꺾는다(어느 가지인지 모를 때: 맨 위의 것). 2.14부터는 pick_twig·snap_twig를 쓴다.
func snap(i: int, to_hand: bool = true) -> Dictionary:
	for k in range(branch_max[i] - 1, -1, -1):
		if has_twig(i, k):
			return snap_twig(i, k, to_hand)
	return {}


## 도끼질. 첫 도끼질에 나무를 MultiMesh에서 떼어 낸다. 다 베면 true.
func chop(i: int, from: Vector3) -> bool:
	if felled_day[i] >= 0:
		return false
	var node: Node3D
	if cutting.has(i):
		node = cutting[i]
	else:
		node = Node3D.new()
		node.set_script(load("res://scripts/world/felled_tree.gd"))
		var hits := maxi(2, int(round(HITS[kinds[i]] * scales[i])))
		node.setup(self, i, kinds[i], scales[i], yaws[i], leafs[i], meshes[kinds[i]], hits)
		# 달려 있던 곁가지도 줄기와 함께 기울고 쓰러진다
		for k in branch_max[i]:
			if has_twig(i, k):
				var tw := MeshInstance3D.new()
				tw.mesh = Twigs.mesh(kinds[i])
				tw.transform = Twigs.slot(i, forest_seed, k, kinds[i])
				tw.set_instance_shader_parameter("solo_leaf", Color(leafs[i].r, leafs[i].g, leafs[i].b, 1.0))
				node.visual.add_child(tw)
		add_child(node)
		node.global_position = positions[i]
		cutting[i] = node
		_set_visible(i, false)
	var fell: bool = node.chop(from)
	# 도끼질에 우듬지가 흔들려 열매나 솔방울이 떨어지기도 한다.
	if not fell and not restoring:
		var top := positions[i] + Vector3(0, 3.6 * scales[i], 0)
		if kinds[i] == Kind.MAPLE and rng.randf() < 0.3:
			world.spawn_drops(top, {"berry": 1}, 1.6)
		elif kinds[i] == Kind.PINE and rng.randf() < 0.2:
			world.spawn_drops(top, {"pinecone": 1}, 1.6)
	return fell


func on_cut_through(i: int, _node: Node) -> void:
	_set_solid(i, false)
	_make_stump(i)
	if knots.has(i):
		take_knot(i)
	if not restoring:
		world.sound.play_at(self, positions[i] + Vector3(0, 2, 0), "creak", 2.0, 40.0)


func on_fall_start(i: int, _node: Node) -> void:
	if not restoring:
		world.sound.play_at(self, positions[i] + Vector3(0, 3, 0), "tree_fall", 0.0, 50.0)


func on_landed(i: int, node: Node, crown: Vector3) -> void:
	if restoring:
		return
	world.sound.play_at(self, crown, "tree_crash", 4.0, 70.0)
	Fx.burst(world, crown + Vector3(0, 0.6, 0), "leaf")
	Fx.burst(world, crown, "dust")
	world.shake_camera(crown, 1.0)
	var drops := {}
	match kinds[i]:
		Kind.PINE:
			drops = {"branch": rng.randi_range(2, 3), "pinecone": rng.randi_range(1, 3)}
			if rng.randf() < 0.35:
				drops["resin"] = 1
		Kind.MAPLE:
			drops = {"branch": rng.randi_range(2, 3), "berry": rng.randi_range(2, 4)}
		Kind.DEAD:
			drops = {"branch": rng.randi_range(3, 4)}
			if rng.randf() < 0.3:
				drops["charcoal"] = 1
	# 잎 덩어리 밑에 숨지 않게 우듬지 양옆으로 나눠 떨어뜨린다.
	var side := Vector3(-(crown - positions[i]).z, 0, (crown - positions[i]).x).normalized()
	var reach := 1.9 * scales[i] + 0.5
	var left := {}
	var right := {}
	var flip := false
	for id in drops:
		for n in int(drops[id]):
			var half: Dictionary = left if flip else right
			half[id] = int(half.get(id, 0)) + 1
			flip = not flip
	for half_side in [[left, -1.0], [right, 1.0]]:
		var at: Vector3 = crown + side * reach * float(half_side[1])
		at.y = world.terrain.height_at(at.x, at.z) + 0.6
		world.spawn_drops(at, half_side[0], 1.0)
	# 쓰러지는 줄기에 깔리면 다친다.
	var p: Vector3 = world.player_position()
	var base: Vector3 = positions[i]
	var d: Vector3 = (crown - base)
	d.y = 0
	var along := Vector2(p.x - base.x, p.z - base.z).dot(Vector2(d.x, d.z).normalized())
	var off := absf(Vector2(p.x - base.x, p.z - base.z).cross(Vector2(d.x, d.z).normalized()))
	if along > 0.8 and along < node.height() and off < 1.0 and absf(p.y - base.y) < 3.0:
		world.player_crushed(d.normalized())


func on_split(i: int, node: Node, by_me: bool = true) -> void:
	var pts: Array[Vector3] = node.trunk_points(3)
	var logs := 2 + int(round(scales[i] * 1.2))
	for k in logs:
		world.spawn_drops(pts[k % pts.size()] + Vector3(0, 0.5, 0), {"log": 1}, 0.8)
	world.spawn_drops(pts[pts.size() - 1] + Vector3(0, 0.6, 0), {"branch": 1}, 1.2)
	Fx.burst(world, pts[1], "leaf")
	world.sound.play_at(self, pts[1], "log_split", 0.0, 30.0)
	cutting.erase(i)
	felled_day[i] = world.state.day_number()
	# 2.14: 동료가 자른 통나무는 내 '벤 나무'와 '나무꾼의 하루' 임무에 세지 않는다.
	if by_me:
		world.state.stats["felled"] += 1
		world.tutorial_event("felled")


func _make_stump(i: int) -> void:
	if stumps.has(i):
		return
	var kind := kinds[i]
	var tr: Vector3 = load("res://scripts/world/felled_tree.gd").TRUNKS[kind]
	var cut_y: float = 0.55
	var r0 := tr.x
	var r1 := lerpf(tr.x, tr.y, cut_y / tr.z)
	var bark := Color(0.16, 0.13, 0.11) if kind == Kind.DEAD else Color(0.26, 0.18, 0.13)
	bark = bark * tints[i]
	var wood := Color(0.86, 0.71, 0.5)
	# 2.19: 벤 면 가장자리는 짙게(나이테처럼 가운데가 밝다)
	var rim := Color(0.6, 0.43, 0.27)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a0 := float(k) / 6.0 * TAU
		var a1 := float(k + 1) / 6.0 * TAU
		var b0 := Vector3(sin(a0) * r0, -0.25, cos(a0) * r0)
		var b1 := Vector3(sin(a1) * r0, -0.25, cos(a1) * r0)
		var t0 := Vector3(sin(a0) * r1, cut_y, cos(a0) * r1)
		var t1 := Vector3(sin(a1) * r1, cut_y, cos(a1) * r1)
		# 2.19: 앞면이 바깥·위를 보도록 시계 방향으로 감는다(전에는 뒤집혀 속이 빈 통처럼 보였다)
		for v in [b0, t0, t1, b0, t1, b1]:
			st.set_color(bark)
			st.add_vertex(v)
		for v in [Vector3(0, cut_y + 0.02, 0), t1, t0]:
			st.set_color(wood if v.x == 0.0 and v.z == 0.0 else rim)
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = stump_mat
	mi.transform = _transform(i)
	add_child(mi)
	stumps[i] = mi


## 새 아침: 가지가 다시 자라고, 소나무 일부에 송진 옹이가 맺히고, 오래전에 벤 나무가 다시 선다.
## 하루가 지나면 가지가 하나씩 다시 나고, 오래전에 벤 나무는 다시 자란다.
## grow가 거짓이면(저장을 불러올 때) 가지는 늘리지 않고 옹이와 다시 자람만 맞춘다.
func new_day(day: int, grow: bool = true) -> void:
	for i in kinds.size():
		if grow and branches[i] < branch_max[i]:
			# 빈 자리 중 가장 낮은 곳에 하나가 다시 난다
			for k in branch_max[i]:
				if not has_twig(i, k):
					_set_twigs(i, twig_bits[i] | (1 << k))
					break
		if felled_day[i] >= 0 and day - felled_day[i] >= REGROW_DAYS and not cutting.has(i):
			_regrow(i)
	for i in knots.keys():
		var node: Node = knots[i]
		node.queue_free()
	knots.clear()
	var day_rng := RandomNumberGenerator.new()
	day_rng.seed = day * 7919 + 17 + world.world_seed
	for i in kinds.size():
		if kinds[i] == Kind.PINE and standing(i) and day_rng.randf() < 0.16:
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


func _regrow(i: int) -> void:
	felled_day[i] = -1
	twig_bits[i] = (1 << branch_max[i]) - 1
	branches[i] = branch_max[i]
	if stumps.has(i):
		stumps[i].queue_free()
		stumps.erase(i)
	_set_visible(i, true)
	_set_solid(i, true)


## 저장한 상태로 되돌린다: 벤 나무는 그루터기만, 꺾인 가지.
## twig_left(2.14, 달린 자리 비트)가 있으면 그것을, 없으면(2.13 저장) 가지 수로 맞춘다.
func apply_saved(felled: Dictionary, branch_left: Dictionary, twig_left: Dictionary = {}) -> void:
	for key in felled:
		var i := int(key)
		if i < 0 or i >= kinds.size():
			continue
		felled_day[i] = int(felled[key])
		_set_visible(i, false)
		_set_solid(i, false)
		_make_stump(i)
	for key in branch_left:
		var i := int(key)
		if i >= 0 and i < kinds.size() and not twig_left.has(key):
			_set_twigs(i, _bits_for_count(i, int(branch_left[key])))
	for key in twig_left:
		var i := int(key)
		if i >= 0 and i < kinds.size():
			_set_twigs(i, clampi(int(twig_left[key]), 0, 7))


func saved_felled() -> Dictionary:
	var out := {}
	for i in kinds.size():
		if felled_day[i] >= 0:
			out[str(i)] = felled_day[i]
	return out


## 베는 중이거나 쓰러져 누운(아직 자르지 않은) 나무
func saved_cutting() -> Dictionary:
	var out := {}
	for i in cutting:
		var node: Node = cutting[i]
		if not is_instance_valid(node) or node.phase >= 5:
			continue
		out[str(i)] = {"hits": node.hp_max - node.hp, "down": node.phase > 0, "split": node.split_hits}
	return out


## 저장이나 LAN 호스트가 알려 준 대로 베던 나무를 되살린다. 쓰러진 나무는 바로 누운 모습이 된다.
func apply_cutting(d: Dictionary) -> void:
	restoring = true
	for key in d:
		var i := int(key)
		var info: Variant = d[key]
		if i < 0 or i >= kinds.size() or felled_day[i] >= 0 or not info is Dictionary:
			continue
		var from := positions[i] + Vector3(1, 0, 0)
		var down := bool(info.get("down", false))
		var hits := clampi(int(info.get("hits", 0)), 0, 20)
		var k := 0
		while k < 20 and (hits > 0 or down):
			chop(i, from)
			hits -= 1
			k += 1
			if cutting.has(i) and cutting[i].phase > 0:
				break
		if down and cutting.has(i):
			var node: Node = cutting[i]
			for step in 3000:
				if node.phase >= 4:
					break
				node._process(1.0 / 60.0)
			node.split_hits = clampi(int(info.get("split", 0)), 0, node.split_need - 1)
	restoring = false


func saved_branches() -> Dictionary:
	var out := {}
	for i in kinds.size():
		if branches[i] < branch_max[i]:
			out[str(i)] = branches[i]
	return out


## 꺾인 자리가 있는 나무의 달린 가지 비트
func saved_twigs() -> Dictionary:
	var out := {}
	for i in kinds.size():
		if branches[i] < branch_max[i]:
			out[str(i)] = twig_bits[i]
	return out


func has_knot(i: int) -> bool:
	return knots.has(i)


func take_knot(i: int) -> void:
	if knots.has(i):
		var node: Node = knots[i]
		node.queue_free()
		knots.erase(i)


func can_shake(i: int) -> bool:
	return kinds[i] == Kind.PINE and standing(i) and not knots.has(i) and shaken_day[i] != world.state.day_number()


func mark_shaken(i: int) -> void:
	shaken_day[i] = world.state.day_number()


func top_of(i: int) -> Vector3:
	return positions[i] + Vector3(0, 4.0 * scales[i], 0)
