class_name Landmarks
extends RefCounted
## 숲의 이정표: 출발 야영지(모닥불·제단·작업대), 봉화대 셋(숲 언덕, 사막 유적, 호수 섬),
## 버려진 자동차, 나루터의 배, 수상비행기, 옛 야영지 터. 시드마다 자리가 달라진다.

const BEACON_NAMES := ["숲 언덕 봉화대", "사막 유적 봉화대", "호수 섬 봉화대"]


## 나무를 심기 전에 자리를 정한다. 나무가 비켜 갈 곳(exclusions)도 함께 돌려준다.
static func plan(terrain: TerrainField, seed_value: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 31 + 5
	var out := {}
	out["fire"] = Vector3(2.5, 0, -2.0)
	out["altar"] = Vector3(-4.5, 0, -5.5)
	out["bench"] = Vector3(5.2, 0, 2.6)
	var hill := terrain.highest_in_ring(95.0, 210.0, true)
	var desert := terrain.random_land(r, terrain.desert_c, 0.0, 28.0, func(v: Vector3) -> bool: return terrain.lake_at(v.x, v.z).is_empty() and terrain.normal_at(v.x, v.z).y > 0.85, 120)
	if desert == Vector3.INF:
		desert = Vector3(terrain.desert_c.x, terrain.height_at(terrain.desert_c.x, terrain.desert_c.y), terrain.desert_c.y)
	var big := terrain.lake_of_kind("big")
	var island := Vector3.ZERO
	if not big.is_empty():
		var ic: Vector2 = big["island"]
		island = Vector3(ic.x, terrain.height_at(ic.x, ic.y), ic.y)
	out["beacons"] = [hill, desert, island]
	# 버려진 자동차: 야영지와 사막 사이
	var mid := terrain.desert_c * 0.45
	var wreck := terrain.random_land(r, mid, 0.0, 40.0, func(v: Vector3) -> bool: return terrain.normal_at(v.x, v.z).y > 0.9 and terrain.lake_at(v.x, v.z).is_empty(), 120)
	if wreck == Vector3.INF:
		wreck = Vector3(mid.x, terrain.height_at(mid.x, mid.y), mid.y)
	out["wreck"] = wreck
	out["wreck_yaw"] = r.randf() * TAU
	out["boat"] = _dock(terrain, big)
	out["plane"] = _dock(terrain, terrain.lake_of_kind("mid"))
	# 옛 야영지 터 넷: 고철과 마른 가지가 남아 있다
	var camps: Array = []
	for k in 4:
		var a := float(k) / 4.0 * TAU + r.randf_range(-0.5, 0.5)
		var p := terrain.random_land(r, Vector2(cos(a), sin(a)) * r.randf_range(140.0, 330.0), 0.0, 40.0,
			func(v: Vector3) -> bool: return terrain.normal_at(v.x, v.z).y > 0.88 and terrain.lake_at(v.x, v.z).is_empty(), 60)
		if p != Vector3.INF:
			camps.append(p)
	out["old_camps"] = camps
	var ex: Array[Vector3] = [Vector3(0, 0, 18.0), Vector3(hill.x, hill.z, 10.0), Vector3(desert.x, desert.z, 24.0),
		Vector3(island.x, island.z, 9.0), Vector3(wreck.x, wreck.z, 9.0)]
	for key in ["boat", "plane"]:
		var d: Dictionary = out[key]
		if not d.is_empty():
			ex.append(Vector3(d.shore.x, d.shore.z, 9.0))
	for c in camps:
		ex.append(Vector3(c.x, c.z, 8.0))
	out["shelters"] = DesertRules.sites(terrain, ex)
	# 나무 배제 영역은 2.11과 동일하게 유지한다. 대피소는 나무가 나지 않는 곳만 고른다.
	out["exclusions"] = ex
	return out


## 호숫가에서 야영지 쪽으로 가장 가까운 물가와, 배를 띄울 깊은 물.
static func _dock(terrain: TerrainField, lake: Dictionary) -> Dictionary:
	if lake.is_empty():
		return {}
	var c: Vector2 = lake["c"]
	var rad: float = lake["r"]
	var dir := (-c).normalized()
	var best := {}
	for k in 24:
		var a := float(k) / 24.0 * TAU
		var d := dir.rotated(a * 0.5 * (1.0 if k % 2 == 0 else -1.0))
		var shore := Vector3.INF
		var water := Vector3.INF
		var s := rad * 0.4
		while s < rad * 1.6:
			var p := c + d * s
			var h := terrain.height_at(p.x, p.y)
			if h > TerrainField.WATER_Y + 0.25:
				shore = Vector3(p.x, h, p.y)
				break
			s += 1.0
		if shore == Vector3.INF:
			continue
		var back := s - 5.0
		while back > 0.0:
			var p2 := c + d * back
			if terrain.height_at(p2.x, p2.y) < TerrainField.WATER_Y - 1.0:
				water = Vector3(p2.x, TerrainField.WATER_Y, p2.y)
				break
			back -= 1.0
		if water == Vector3.INF:
			continue
		# 배는 나루 끝 옆에, 비행기는 나루 끝 너머에 띄운다. 둘 다 호수 쪽을 본다.
		var side := Vector2(-d.y, d.x)
		var berth := Vector3.INF
		for off: float in [1.85, -1.85, 2.6, -2.6]:
			var b2 := Vector2(water.x, water.z) + side * off - d * 0.6
			if terrain.height_at(b2.x, b2.y) < TerrainField.WATER_Y - 0.8:
				berth = Vector3(b2.x, TerrainField.WATER_Y, b2.y)
				break
		var far := Vector3.INF
		for ahead: float in [4.2, 5.5, 7.0]:
			var f2 := Vector2(water.x, water.z) - d * ahead
			if terrain.height_at(f2.x, f2.y) < TerrainField.WATER_Y - 1.0:
				far = Vector3(f2.x, TerrainField.WATER_Y, f2.y)
				break
		if berth == Vector3.INF:
			berth = Vector3(water.x - d.x * 3.0, TerrainField.WATER_Y, water.z - d.y * 3.0)
		if far == Vector3.INF:
			far = Vector3(water.x - d.x * 4.2, TerrainField.WATER_Y, water.z - d.y * 4.2)
		best = {"shore": shore, "water": water, "berth": berth, "far": far, "yaw": atan2(d.x, d.y)}
		break
	return best


static func build(world: Node, p: Dictionary) -> void:
	var terrain: TerrainField = world.terrain
	_oasis_palms(world, terrain.lake_of_kind("oasis"))
	DesertScenery.build(world)
	# 2.16: 사막 대피소는 문을 열고 들어가는 오두막(문은 사막 가운데 쪽)
	for site: Vector3 in p.shelters:
		world.props.add_child(Cabin.desert(world, site, Cabin.face_yaw(site, terrain.desert_c)))
	# 야영지
	var fire_pos: Vector3 = p.fire
	world.add_campfire(fire_pos)
	var altar := StaticBody3D.new()
	altar.set_script(load("res://scripts/actors/altar.gd"))
	altar.position = Vector3(p.altar.x, terrain.height_at(p.altar.x, p.altar.z), p.altar.z)
	altar.rotation.y = 0.5
	world.add_child(altar)
	world.altar = altar
	var bench := StaticBody3D.new()
	bench.set_script(load("res://scripts/actors/workbench.gd"))
	bench.position = Vector3(p.bench.x, terrain.height_at(p.bench.x, p.bench.z), p.bench.z)
	bench.rotation.y = -2.2
	world.add_child(bench)
	world.workbench = bench
	world.props.add_child(_log_seat(terrain, Vector3(5.0, 0, -3.5), 0.9))
	world.props.add_child(_log_seat(terrain, Vector3(0.0, 0, -5.2), -0.2))
	# 봉화대
	for i in 3:
		var at: Vector3 = p.beacons[i]
		var b := StaticBody3D.new()
		b.set_script(load("res://scripts/actors/beacon.gd"))
		b.world = world
		b.index = i
		b.position = Vector3(at.x, terrain.height_at(at.x, at.z) - 0.3, at.z)
		world.beacons.add_child(b)
	# 사막 유적: 부서진 기둥과 낮은 벽, 고철과 유황
	var ruin: Vector3 = p.beacons[1]
	world.props.add_child(_ruins(terrain, ruin, world.world_seed))
	var r := RandomNumberGenerator.new()
	r.seed = world.world_seed * 13 + 3
	for k in 6:
		var a := float(k) / 6.0 * TAU + r.randf_range(-0.3, 0.3)
		var d := r.randf_range(9.0, 17.0)
		var at2 := Vector3(ruin.x + cos(a) * d, 0, ruin.z + sin(a) * d)
		at2.y = terrain.height_at(at2.x, at2.z)
		world.scatter.add_fixed("scrap" if k % 3 != 2 else "sulfur", at2, r.randf() * TAU, r.randf_range(0.9, 1.2))
	# 버려진 자동차
	var wreck: Vector3 = p.wreck
	for k in 3:
		var a2 := r.randf() * TAU
		var at3 := Vector3(wreck.x + cos(a2) * 4.5, 0, wreck.z + sin(a2) * 4.5)
		at3.y = terrain.height_at(at3.x, at3.z)
		world.scatter.add_fixed("scrap", at3, r.randf() * TAU)
	world.add_vehicle("car", Vector3(wreck.x, terrain.height_at(wreck.x, wreck.z), wreck.z), p.wreck_yaw)
	# 나루터와 배, 수상비행기
	for key in ["boat", "plane"]:
		var d2: Dictionary = p[key]
		if d2.is_empty():
			continue
		world.props.add_child(_dock_planks(terrain, d2.shore, d2.water))
		world.add_vehicle(key, d2.berth if key == "boat" else d2.far, d2.yaw)
	# 옛 야영지 터
	for c in p.old_camps:
		world.props.add_child(_old_camp(terrain, c))
		world.scatter.add_fixed("scrap", c + Vector3(1.8, 0, 0.6), r.randf() * TAU, 0.9)
		world.scatter.add_fixed("scrap", c + Vector3(-1.2, 0, -1.9), r.randf() * TAU, 0.8)
		world.scatter.add_fixed("stick", c + Vector3(0.6, 0, -1.4), r.randf() * TAU)
	# 2.18: 풀줄기를 쉽게 구하게 야영지 둘레(8~26m)와 옛 야영지 곁에 억센 풀 무더기를 둔다.
	# (고정 채집물 번호는 뒤에 붙여 예전 저장의 번호가 바뀌지 않게 한다)
	var g := RandomNumberGenerator.new()
	g.seed = world.world_seed * 29 + 11
	var spots: Array[Vector3] = []
	for k in 7:
		var a3 := float(k) / 7.0 * TAU + g.randf_range(-0.35, 0.35)
		var d3 := g.randf_range(8.0, 26.0)
		spots.append(Vector3(cos(a3) * d3, 0, sin(a3) * d3))
	for c in p.old_camps:
		spots.append(c + Vector3(3.2, 0, 2.4))
	for c2 in spots:
		for j in 3:
			var at4: Vector3 = c2 + Vector3(g.randf_range(-1.6, 1.6), 0, g.randf_range(-1.6, 1.6))
			if not terrain.inside(at4.x, at4.z, 20.0) or terrain.is_water(at4.x, at4.z):
				continue
			at4.y = terrain.height_at(at4.x, at4.z)
			if at4.y < TerrainField.WATER_Y + 0.15 or terrain.desert_at(at4.x, at4.z) > 0.5:
				continue
			world.scatter.add_fixed("tuft", at4, g.randf() * TAU, g.randf_range(0.95, 1.2))


static func _mesh_node(mesh: Mesh, pos: Vector3, yaw: float = 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Shapes.material(0.92)
	m.position = pos
	m.rotation.y = yaw
	return m


static func _log_seat(terrain: TerrainField, at: Vector3, yaw: float) -> Node3D:
	var st := Shapes.begin()
	Shapes.cyl(st, 0.24, 0.26, 1.8, Shapes.xf(Vector3(0, 0.22, 0), Vector3(0, 0, PI * 0.5)), Color(0.38, 0.27, 0.17), 8)
	Shapes.cyl(st, 0.22, 0.22, 0.02, Shapes.xf(Vector3(0.9, 0.22, 0), Vector3(0, 0, PI * 0.5)), Color(0.8, 0.64, 0.42), 8)
	Shapes.cyl(st, 0.24, 0.24, 0.02, Shapes.xf(Vector3(-0.9, 0.22, 0), Vector3(0, 0, PI * 0.5)), Color(0.78, 0.62, 0.4), 8)
	return _mesh_node(Shapes.finish(st), Vector3(at.x, terrain.height_at(at.x, at.z) - 0.05, at.z), yaw)


static func _ruins(terrain: TerrainField, c: Vector3, seed_value: int) -> Node3D:
	var node := Node3D.new()
	node.name = "Ruins"
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 7 + 11
	var sand := Color(0.78, 0.62, 0.45)
	for k in 9:
		var a := float(k) / 9.0 * TAU + r.randf_range(-0.12, 0.12)
		var d := r.randf_range(6.5, 8.0)
		var x := c.x + cos(a) * d
		var z := c.z + sin(a) * d
		var h := terrain.height_at(x, z)
		var st := Shapes.begin()
		var tall := r.randf_range(0.8, 4.2)
		Shapes.box(st, Vector3(0.9, tall, 0.9), Shapes.xf(Vector3(0, tall * 0.5 - 0.3, 0), Vector3(r.randf_range(-0.06, 0.06), 0, r.randf_range(-0.08, 0.08))), sand.darkened(r.randf() * 0.15))
		Shapes.box(st, Vector3(1.1, 0.25, 1.1), Shapes.xf(Vector3(0, -0.1, 0)), sand.darkened(0.2))
		if tall > 3.0:
			Shapes.box(st, Vector3(1.2, 0.3, 1.2), Shapes.xf(Vector3(0, tall - 0.2, 0)), sand.lightened(0.05))
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.9, tall, 0.9)
		col.shape = shape
		col.position.y = tall * 0.5 - 0.3
		body.add_child(col)
		body.position = Vector3(x, h, z)
		body.rotation.y = r.randf() * TAU
		var mi := _mesh_node(Shapes.finish(st), Vector3.ZERO)
		body.add_child(mi)
		node.add_child(body)
	# 무너진 벽 조각들
	for k in 5:
		var a2 := r.randf() * TAU
		var d2 := r.randf_range(10.0, 16.0)
		var x2 := c.x + cos(a2) * d2
		var z2 := c.z + sin(a2) * d2
		var st2 := Shapes.begin()
		var w := r.randf_range(2.0, 4.0)
		var hh := r.randf_range(0.6, 1.4)
		Shapes.box(st2, Vector3(w, hh, 0.6), Shapes.xf(Vector3(0, hh * 0.5 - 0.2, 0)), sand.darkened(0.1))
		Shapes.box(st2, Vector3(w * 0.5, hh * 0.5, 0.62), Shapes.xf(Vector3(w * 0.2, hh, 0)), sand)
		node.add_child(_mesh_node(Shapes.finish(st2), Vector3(x2, terrain.height_at(x2, z2), z2), r.randf() * TAU))
	return node


static func _dock_planks(terrain: TerrainField, shore: Vector3, water: Vector3) -> Node3D:
	var d := Vector3(water.x - shore.x, 0, water.z - shore.z)
	var length := d.length() + 1.0
	var yaw := atan2(d.x, d.z)
	var st := Shapes.begin()
	var wood := Color(0.45, 0.32, 0.2)
	var n := int(length / 0.45)
	for k in n:
		Shapes.box(st, Vector3(1.8, 0.07, 0.38), Shapes.xf(Vector3(0, 0, k * 0.45)), wood.darkened((k % 3) * 0.06))
	for k in int(length / 2.0) + 1:
		for s in [-0.85, 0.85]:
			Shapes.cyl(st, 0.07, 0.08, 2.4, Shapes.xf(Vector3(s, -1.1, k * 2.0)), wood.darkened(0.25), 6)
	var node := _mesh_node(Shapes.finish(st), Vector3(shore.x, maxf(shore.y, TerrainField.WATER_Y + 0.35), shore.z), yaw)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 0.1, length)
	col.shape = shape
	col.position = Vector3(0, 0, length * 0.5)
	body.add_child(col)
	node.add_child(body)
	return node


static func _old_camp(terrain: TerrainField, c: Vector3) -> Node3D:
	var st := Shapes.begin()
	# 무너진 가죽 천막과 꺼진 화덕
	var hide := Color(0.52, 0.4, 0.3)
	Shapes.stick(st, Vector3(-1.2, 0, -0.8), Vector3(0, 1.6, 0), 0.04, 0.03, Color(0.4, 0.3, 0.2))
	Shapes.stick(st, Vector3(1.2, 0, -0.8), Vector3(0, 1.6, 0), 0.04, 0.03, Color(0.4, 0.3, 0.2))
	Shapes.stick(st, Vector3(0, 1.6, 0), Vector3(0.2, 0.6, 1.8), 0.035, 0.03, Color(0.4, 0.3, 0.2))
	Shapes.quad(st, Vector3(-1.2, 0.02, -0.8), Vector3(0, 1.6, 0), Vector3(0.2, 0.6, 1.8), Vector3(-1.4, 0.05, 1.2), hide)
	Shapes.quad(st, Vector3(1.2, 0.02, -0.8), Vector3(1.1, 0.05, 1.0), Vector3(0.2, 0.6, 1.8), Vector3(0, 1.6, 0), hide.darkened(0.12))
	for k in 7:
		var a := float(k) / 7.0 * TAU
		Shapes.rock(st, 0.16, Shapes.xf(Vector3(2.2 + cos(a) * 0.55, 0.05, 1.2 + sin(a) * 0.55)), Color(0.4, 0.39, 0.37), float(k) * 1.3, 0.3)
	Shapes.box(st, Vector3(0.5, 0.06, 0.5), Shapes.xf(Vector3(2.2, 0.03, 1.2)), Color(0.08, 0.07, 0.07))
	return _mesh_node(Shapes.finish(st), Vector3(c.x, terrain.height_at(c.x, c.z), c.z), c.x * 0.1)


## 오아시스 장식은 별도 난수로 만든다. 자원과 벌목 가능한 나무의 번호는 바뀌지 않는다.
static func _oasis_palms(world: Node, lake: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = world.world_seed + 73
	var t: TerrainField = world.terrain
	var c: Vector2 = lake.c
	var group := StaticBody3D.new()
	group.name = "OasisPalms"
	group.position = Vector3(c.x, TerrainField.WATER_Y, c.y)
	var st := Shapes.begin()
	for i in 24:
		var out := Vector2.from_angle((i / 6) * PI * 0.5 + 0.35 + (i % 6) * 0.16)
		var p := c + out * float(lake.r) * r.randf_range(1.09, 1.55)
		var base := Vector3(p.x, t.height_at(p.x, p.y) - 0.15, p.y)
		if base.y < TerrainField.WATER_Y or DesertRules.nearest(base, world.plan.shelters).distance_to(base) < 6.0:
			continue
		base -= group.position
		var height := r.randf_range(4.1, 7.5)
		var lean := Vector3(-out.x, 0, -out.y) * r.randf_range(0.42, 1.4)
		var crown := base + Vector3.UP * height + lean
		var bend := base + Vector3.UP * height * 0.6 + lean * 0.3
		Shapes.stick(st, base, bend, 0.22, 0.14, Color("69412b"), 7)
		Shapes.stick(st, bend, crown, 0.15, 0.12, Color("956343"), 7)
		var col := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.19
		shape.height = base.distance_to(bend)
		col.shape = shape
		col.position = (base + bend) * 0.5
		col.quaternion = Quaternion(Vector3.UP, (bend - base).normalized())
		group.add_child(col)
		for f in 15:
			var a := f * 2.4 + i
			var dir := Vector3(cos(a), 0, sin(a))
			var side := dir.cross(Vector3.UP) * 0.32
			var reach := dir * r.randf_range(1.75, 3.1)
			var color := Color("365329").lerp(Color("9fba42"), f / 15.0)
			var end := crown + reach + Vector3.UP * (-1.45 + f * 0.18)
			var mid := crown.lerp(end, 0.5) + Vector3.UP * 0.94
			Shapes.quad(st, crown, mid + side, end, mid - side, color)
	if group.get_child_count() > 0:
		group.add_child(_mesh_node(Shapes.finish(st), Vector3.ZERO))
		world.props.add_child(group)
	else:
		group.free()
