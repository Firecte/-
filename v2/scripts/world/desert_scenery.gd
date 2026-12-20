class_name DesertScenery
extends RefCounted
## 별도 난수로 만드는 바위 지대와 마른 나무. 채집물 번호·숲·대피소 배치는 그대로 둔다.
## 군락 사이에는 넓은 모래 언덕을 남기고, 물가와 주요 목적지의 접근로를 비운다.

static func sites(terrain: TerrainField, plan: Dictionary, seed_value: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 216731
	var result: Array[Vector3] = []
	for attempt in 160:
		if result.size() >= 20:
			break
		var p := terrain.desert_c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(38.0, terrain.desert_r * 0.94)
		if not terrain.inside(p.x, p.y, 30.0) or terrain.desert_at(p.x, p.y) < 0.72:
			continue
		if terrain.height_at(p.x, p.y) < TerrainField.WATER_Y + 2.0 or terrain.normal_at(p.x, p.y).y < 0.88:
			continue
		var clear := true
		for lake: Dictionary in terrain.lakes:
			if p.distance_to(lake.c) < float(lake.r) + 19.0:
				clear = false
		for site: Vector3 in plan.shelters:
			if p.distance_to(Vector2(site.x, site.z)) < 23.0:
				clear = false
		for ex: Vector3 in plan.exclusions:
			if p.distance_to(Vector2(ex.x, ex.y)) < ex.z + 15.0:
				clear = false
		for other in result:
			if p.distance_to(Vector2(other.x, other.z)) < 40.0:
				clear = false
		if clear:
			result.append(Vector3(p.x, terrain.height_at(p.x, p.y), p.y))
	return result


static func build(world: Node) -> void:
	var terrain: TerrainField = world.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = world.world_seed + 216987
	var placements := sites(terrain, world.plan, world.world_seed)
	for i in placements.size():
		var at := placements[i]
		var group := StaticBody3D.new()
		group.name = "DesertOutcrop%d" % i
		group.position = at
		group.add_to_group("desert_scenery")
		group.set_meta("radius", 12.0)
		var st := Shapes.begin()
		# 낮은 돌무더기와 풍화된 붉은 암봉을 번갈아 배치한다.
		for k in rng.randi_range(4, 7):
			var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 6.0)
			var base := Vector3(off.x, terrain.height_at(at.x + off.x, at.z + off.y) - at.y, off.y)
			var radius := rng.randf_range(1.1, 2.5)
			var rise := rng.randf_range(1.0, 2.2) if i % 3 != 0 else rng.randf_range(2.2, 3.4)
			var scale := Vector3(1.0, rise, rng.randf_range(0.7, 1.2))
			var color := Color("a57751").lerp(Color("665243"), rng.randf())
			Shapes.rock(st, radius, Shapes.xf(base + Vector3.UP * radius * rise * 0.32, Vector3(0, rng.randf() * TAU, 0), scale), color, rng.randf() * 30.0, 0.24, 0.45, 14, 9)
		# 보행 충돌도 바위 표면과 일치한다. 작은 풀·나뭇잎에는 충돌을 만들지 않는다.
		var rock_mesh := Shapes.finish(st)
		var col := CollisionShape3D.new()
		col.shape = rock_mesh.create_trimesh_shape()
		group.add_child(col)
		_add_mesh(group, rock_mesh)
		var plants := Shapes.begin()
		for k in 9:
			var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.5, 10.0)
			var base := Vector3(off.x, terrain.height_at(at.x + off.x, at.z + off.y) - at.y, off.y)
			for blade in 5:
				var end := base + Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.25, 0.65), rng.randf_range(-0.45, 0.45))
				Shapes.stick(plants, base, end, 0.025, 0.005, Color("938257"), 4)
		if i % 2 == 0:
			var base := Vector3(7.0, terrain.height_at(at.x + 7.0, at.z) - at.y, 0)
			_tree(plants, base, rng, i % 4 == 0)
			var trunk := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = 0.24
			cylinder.height = 2.7
			trunk.shape = cylinder
			trunk.position = base + Vector3.UP * 1.35
			group.add_child(trunk)
		_add_mesh(group, Shapes.finish(plants))
		world.props.add_child(group)


static func _add_mesh(parent: Node3D, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Shapes.material(0.98)
	mi.visibility_range_end = 480.0
	mi.visibility_range_end_margin = 35.0
	parent.add_child(mi)


## 넓고 낮은 수관의 사막 나무와 잎이 떨어진 고목.
static func _tree(st: SurfaceTool, base: Vector3, rng: RandomNumberGenerator, dry: bool) -> void:
	var fork := base + Vector3(0.2, 2.8, -0.1)
	var bark := Color("68513a")
	Shapes.stick(st, base, fork, 0.24, 0.12, bark, 9)
	for k in 7:
		var a := k * TAU / 7.0
		var tip := fork + Vector3(cos(a) * 2.0, rng.randf_range(0.6, 1.6), sin(a) * 2.0)
		Shapes.stick(st, fork, tip, 0.11, 0.025, bark, 7)
		if dry:
			Shapes.stick(st, tip.lerp(fork, 0.35), tip + Vector3(0.3, 0.6, 0.2), 0.04, 0.008, bark, 5)
		else:
			Shapes.rock(st, 1.3, Shapes.xf(tip, Vector3.ZERO, Vector3(1.1, 0.27, 1.0)), Color("667044").lerp(Color("92944f"), rng.randf()), float(k), 0.18, 1.0, 10, 5)


## 예전 저장의 집도 새 바위에 묻히지 않도록 집터 주변의 장식을 비운다.
static func clear_area(world: Node, at: Vector3, radius: float) -> void:
	for group in world.get_tree().get_nodes_in_group("desert_scenery"):
		if Vector2(group.position.x - at.x, group.position.z - at.z).length() < radius + float(group.get_meta("radius")):
			# 2.18: 바로 지우지 않고 프레임 끝에 지운다(클릭을 처리하는 도중 충돌체가 사라지지 않게)
			group.remove_from_group("desert_scenery")
			group.visible = false
			group.queue_free()
