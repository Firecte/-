extends Node
## 넓은 숲에서는 짐승·새·그림자·불티나비를 플레이어 둘레에만 살린다. 멀어지면 거두고 가까운 곳에 새로 낸다.
## 빛나는 균열(발굴 자리)은 날마다 야영지 둘레 300m 안에 새로 생긴다.

const NEAR := 140.0
const FAR := 190.0
const CAPS := {"rabbit": 6, "deer": 3, "boar": 2}
const FLOCKS := 3
const MOTH_PATCHES := 4
const DIG_SITES := 12

var world: Node
var rng := RandomNumberGenerator.new()
var animal_timer := 1.0
var flock_timer := 2.0
var wraith_timer := 10.0
var moth_timer := 3.0
var uid := 1


func setup(world_node: Node, seed_value: int) -> void:
	world = world_node
	rng.seed = seed_value * 17 + 101


func _process(delta: float) -> void:
	if world == null or not world.built:
		return
	var p: Vector3 = world.player_position()
	animal_timer -= delta
	if animal_timer <= 0.0:
		animal_timer = 2.5
		_animals(p)
	flock_timer -= delta
	if flock_timer <= 0.0:
		flock_timer = 6.0
		_flocks(p)
	if world.playing and not world.menu_open():
		wraith_timer -= delta
		if wraith_timer <= 0.0:
			wraith_timer = 16.0
			_wraiths(p)
	moth_timer -= delta
	if moth_timer <= 0.0:
		moth_timer = 8.0
		_moths(p)


func _ring_point(center: Vector3, min_r: float, max_r: float, accept: Callable) -> Vector3:
	var terrain: TerrainField = world.terrain
	return terrain.random_land(rng, Vector2(center.x, center.z), min_r, max_r, accept, 24)


func _animals(p: Vector3) -> void:
	var counts := {"rabbit": 0, "deer": 0, "boar": 0}
	for a in world.animals.get_children():
		if a.global_position.distance_to(p) > FAR and a.alive():
			a.queue_free()
			continue
		if a.alive():
			counts[a.kind] += 1
	var terrain: TerrainField = world.terrain
	for kind in CAPS:
		if counts[kind] >= CAPS[kind]:
			continue
		var at := _ring_point(p, 45.0, NEAR, func(v: Vector3) -> bool:
			var desert := terrain.desert_at(v.x, v.z)
			var forest := terrain.forest_at(v.x, v.z)
			if desert > 0.5 or terrain.normal_at(v.x, v.z).y < 0.8:
				return kind == "rabbit" and desert > 0.5 and rng.randf() < 0.2
			if kind == "boar":
				return forest > 0.35 and v.distance_to(Vector3.ZERO) > 60.0
			if kind == "deer":
				return forest > 0.15
			return true)
		if at == Vector3.INF:
			continue
		spawn_animal(kind, at)


func spawn_animal(kind: String, at: Vector3) -> Node:
	var a := CharacterBody3D.new()
	a.set_script(load("res://scripts/actors/animal.gd"))
	a.setup(kind, world, rng.randi())
	a.uid = uid
	uid += 1
	a.position = at + Vector3(0, 0.3, 0)
	world.animals.add_child(a)
	return a


func _flocks(p: Vector3) -> void:
	var n := 0
	for f in world.birds.get_children():
		if f.center.distance_to(p) > FAR + 40.0:
			f.queue_free()
		else:
			n += 1
	if n >= FLOCKS:
		return
	var terrain: TerrainField = world.terrain
	# 가까운 호수가 있으면 물오리, 아니면 까마귀
	var lake := {}
	for l in terrain.lakes:
		var c: Vector2 = l["c"]
		if c.distance_to(Vector2(p.x, p.z)) < NEAR + float(l["r"]) and l["kind"] != "pond":
			lake = l
			break
	if not lake.is_empty() and rng.randf() < 0.5:
		var c2: Vector2 = lake["c"]
		var a := rng.randf() * TAU
		var r: float = float(lake["r"]) * rng.randf_range(0.3, 0.7)
		var at := Vector3(c2.x + cos(a) * r, TerrainField.WATER_Y, c2.y + sin(a) * r)
		if terrain.is_water(at.x, at.z) and terrain.height_at(at.x, at.z) < TerrainField.WATER_Y - 0.6 and at.distance_to(p) > 30.0:
			_spawn_flock("duck", at, rng.randi_range(3, 5))
			return
	var at2 := _ring_point(p, 50.0, NEAR, func(v: Vector3) -> bool: return terrain.desert_at(v.x, v.z) < 0.4 and terrain.forest_at(v.x, v.z) < 0.6)
	if at2 != Vector3.INF:
		_spawn_flock("crow", at2, rng.randi_range(4, 7))


func _spawn_flock(kind: String, at: Vector3, count: int) -> void:
	var f := Node3D.new()
	f.set_script(load("res://scripts/actors/flock.gd"))
	f.setup(world, kind, at, count, rng.randi())
	world.birds.add_child(f)


func _wraiths(p: Vector3) -> void:
	var s: SurvivalState = world.state
	for w in world.wraiths.get_children():
		if w.global_position.distance_to(p) > FAR:
			w.queue_free()
	if not s.is_night():
		return
	var frost := 0
	var ash := 0
	for w in world.wraiths.get_children():
		if w.kind == "ash":
			ash += 1
		else:
			frost += 1
	var cap := mini(2 + s.day_number(), 7)
	if frost < cap:
		var ang := rng.randf() * TAU
		var at := p + Vector3(cos(ang), 0, sin(ang)) * 28.0
		spawn_wraith("frost", at)
	# 재귀는 둘째 밤부터, 근처에 타는 모닥불이 있을 때
	if s.day_number() >= 2 and ash < mini(1 + s.day_number() / 3, 3):
		for f in world.fires.get_children():
			if f.lit() and f.global_position.distance_to(p) < 70.0 and rng.randf() < 0.5:
				var a2 := rng.randf() * TAU
				spawn_wraith("ash", f.global_position + Vector3(cos(a2), 0, sin(a2)) * 26.0)
				break


func spawn_wraith(kind: String, at: Vector3) -> Node:
	var w := Node3D.new()
	w.set_script(load("res://scripts/actors/frost_wraith.gd"))
	w.world = world
	w.kind = kind
	at.x = clampf(at.x, -TerrainField.HALF + 30, TerrainField.HALF - 30)
	at.z = clampf(at.z, -TerrainField.HALF + 30, TerrainField.HALF - 30)
	at.y = world.terrain.height_at(at.x, at.z)
	w.position = at
	world.wraiths.add_child(w)
	return w


func _moths(p: Vector3) -> void:
	for m in world.moth_patches.get_children():
		if m.global_position.distance_to(p) > FAR:
			m.queue_free()
	if world.moth_patches.get_child_count() >= MOTH_PATCHES:
		return
	var terrain: TerrainField = world.terrain
	var at := _ring_point(p, 25.0, 110.0, func(v: Vector3) -> bool: return terrain.desert_at(v.x, v.z) < 0.3 and terrain.high_at(v.x, v.z) < 0.5)
	if at == Vector3.INF:
		return
	var patch := Node3D.new()
	patch.set_script(load("res://scripts/actors/moth_patch.gd"))
	patch.world = world
	patch.position = at
	world.moth_patches.add_child(patch)


## 오늘의 빛나는 균열: 같은 시드·같은 날이면 같은 곳.
func refresh_dig_sites(day: int) -> void:
	for d in world.dig_sites.get_children():
		d.queue_free()
	var day_rng := RandomNumberGenerator.new()
	day_rng.seed = hash([world.world_seed, day, 104729])
	var terrain: TerrainField = world.terrain
	var placed := 0
	for k in 400:
		if placed >= DIG_SITES:
			break
		var at := terrain.random_land(day_rng, Vector2.ZERO, 16.0, 300.0, func(v: Vector3) -> bool: return terrain.normal_at(v.x, v.z).y > 0.85, 4)
		if at == Vector3.INF:
			continue
		var site := StaticBody3D.new()
		site.set_script(load("res://scripts/actors/dig_site.gd"))
		site.position = at
		world.dig_sites.add_child(site)
		placed += 1
