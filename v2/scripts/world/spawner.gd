extends Node
## 짐승과 새는 2.0처럼 처음부터 맵 곳곳에 풀어 두고, 저마다 자유롭게 돌아다닌다(멀어져도 사라지지 않는다).
## 사냥으로 줄면 플레이어 눈에 띄지 않는 먼 곳에서 조금씩 다시 늘어난다.
## 서리귀·재귀와 불티나비는 플레이어 둘레에만 살린다. 빛나는 균열(발굴 자리)은 날마다 야영지 둘레 300m 안에 새로 생긴다.

const NEAR := 140.0
const FAR := 190.0
## 맵 전체에 사는 짐승 수(1km 땅). 무리 크기는 [최소, 최대].
## 2.16: 벌꿀오소리(사나움), 거북이·말·코끼리·아르마딜로(온순함)가 더해졌다.
const POPULATION := {"rabbit": 120, "deer": 60, "boar": 35, "badger": 18, "turtle": 30, "horse": 36, "elephant": 14, "armadillo": 26}
const GROUP := {"rabbit": [1, 3], "deer": [2, 4], "boar": [1, 2], "badger": [1, 1], "turtle": [1, 2], "horse": [2, 5],
	"elephant": [2, 4], "armadillo": [1, 2]}
## 시작하자마자 보이도록 출발지 둘레(24~80m)에 먼저 두는 수
const START_NEAR := {"rabbit": 5, "deer": 3}
const CROW_FLOCKS := 14
## 2.16: 사람에게 덤비는 새. 까치는 풀밭·숲 가장자리에 무리로, 독수리는 높은 땅과 사막 가장자리 하늘에 한 마리씩.
const MAGPIE_FLOCKS := 8
const EAGLES := 7
## 다시 늘어날 때는 이만큼 떨어진 곳에서 생긴다(눈앞에서 갑자기 나타나지 않게).
const REFILL_AWAY := 90.0
const MOTH_PATCHES := 4
const DIG_SITES := 12

var world: Node
var rng := RandomNumberGenerator.new()
var populated := false
var refill_timer := 20.0
var wraith_timer := 10.0
var moth_timer := 3.0
var uid := 1


func setup(world_node: Node, seed_value: int) -> void:
	world = world_node
	rng.seed = seed_value * 17 + 101


func _process(delta: float) -> void:
	if world == null or not world.built:
		return
	if not populated:
		populate()
	var p: Vector3 = world.player_position()
	refill_timer -= delta
	if refill_timer <= 0.0:
		refill_timer = 20.0
		_refill(p)
	if world.playing and not world.menu_open():
		wraith_timer -= delta
		if wraith_timer <= 0.0:
			wraith_timer = 16.0
			_wraiths(p)
	moth_timer -= delta
	if moth_timer <= 0.0:
		moth_timer = 8.0
		_moths(p)


# ── 짐승과 새 ─────────────────────────────────────────

## 맵 곳곳에 짐승 무리와 새 떼를 풀어 둔다. 같은 시드면 같은 자리(LAN 참가자도 같은 숲을 본다).
func populate() -> void:
	populated = true
	var terrain: TerrainField = world.terrain
	for kind in START_NEAR:
		var n: int = START_NEAR[kind]
		var guard := 0
		while n > 0 and guard < 30:
			guard += 1
			var at := terrain.random_land(rng, Vector2.ZERO, 24.0, 80.0, habitat(kind), 40)
			if at != Vector3.INF:
				n -= _spawn_group(kind, at, mini(n, _group_size(kind)))
	for kind in POPULATION:
		_fill(kind, POPULATION[kind] - count_alive(kind), Vector3.INF)
	# 새: 호수마다 물오리, 풀밭과 숲 가장자리에 까마귀
	for l in terrain.lakes:
		var flocks: int = {"big": 3, "mid": 2, "oasis": 1, "pond": 1}.get(l["kind"], 0)
		var c: Vector2 = l["c"]
		if l["kind"] == "pond" and c.length() > 60.0 and rng.randf() < 0.5:
			flocks = 0
		for k in flocks:
			_duck_flock(l)
	var crows := 0
	var guard2 := 0
	while crows < CROW_FLOCKS and guard2 < 300:
		guard2 += 1
		var at2 := _anywhere(_crow_ground)
		if at2 != Vector3.INF:
			_spawn_flock("crow", at2, rng.randi_range(4, 7))
			crows += 1
	for k in MAGPIE_FLOCKS:
		_add_magpies(Vector3.INF)
	for k in EAGLES:
		_add_eagle(Vector3.INF)


## 짐승이 살기 좋은 곳: 토끼는 어디나(사막에도 조금), 사슴은 숲과 풀밭, 멧돼지는 숲 속(출발지 60m 밖).
## 2.16: 거북이는 물가, 말은 트인 풀밭, 코끼리는 사막 가장자리 초원, 아르마딜로는 사막과 마른 풀밭,
## 벌꿀오소리는 숲과 사막 가장자리(출발지 80m 밖, 처음부터 물리지 않게).
func habitat(kind: String) -> Callable:
	var terrain: TerrainField = world.terrain
	return func(v: Vector3) -> bool:
		var desert := terrain.desert_at(v.x, v.z)
		var forest := terrain.forest_at(v.x, v.z)
		if terrain.normal_at(v.x, v.z).y < 0.8:
			return false
		match kind:
			"turtle":
				return desert < 0.6 and near_water(v)
			"horse":
				return desert < 0.3 and forest < 0.22 and v.distance_to(Vector3.ZERO) > 40.0
			"elephant":
				return ((desert > 0.12 and desert < 0.6) or (forest < 0.08 and rng.randf() < 0.3)) and v.distance_to(Vector3.ZERO) > 90.0
			"armadillo":
				return desert > 0.3 or (forest < 0.3 and rng.randf() < 0.25)
			"badger":
				return (forest > 0.15 or (desert > 0.2 and desert < 0.7)) and v.distance_to(Vector3.ZERO) > 80.0
		if desert > 0.5:
			return kind == "rabbit" and rng.randf() < 0.35
		if kind == "boar":
			return forest > 0.3 and v.distance_to(Vector3.ZERO) > 60.0
		if kind == "deer":
			return forest > 0.1 or rng.randf() < 0.3
		return true


## 거북이 자리: 아무 호수(사막 오아시스 제외)의 물가 한 점
func _shore_point(away_from: Vector3) -> Vector3:
	var terrain: TerrainField = world.terrain
	var lakes: Array = terrain.lakes.filter(func(l: Dictionary) -> bool: return l["kind"] != "oasis")
	if lakes.is_empty():
		return Vector3.INF
	var accept := habitat("turtle")
	for k in 12:
		var l: Dictionary = lakes[rng.randi_range(0, lakes.size() - 1)]
		var c: Vector2 = l["c"]
		var xz := c + Vector2.from_angle(rng.randf() * TAU) * (float(l["r"]) + rng.randf_range(-1.0, 9.0))
		if not terrain.inside(xz.x, xz.y, 40.0):
			continue
		var v := Vector3(xz.x, terrain.height_at(xz.x, xz.y), xz.y)
		if v.y < TerrainField.WATER_Y + 0.3:
			continue
		if away_from != Vector3.INF and Vector2(v.x - away_from.x, v.z - away_from.z).length() < REFILL_AWAY:
			continue
		if accept.call(v):
			return v
	return Vector3.INF


## 물가(7m 안쪽에 깊은 물)인지
func near_water(v: Vector3) -> bool:
	var terrain: TerrainField = world.terrain
	if terrain.is_water(v.x, v.z):
		return false
	for k in 8:
		var d := Vector2.from_angle(k * PI / 4.0) * 7.0
		if terrain.is_water(v.x + d.x, v.z + d.y) and terrain.height_at(v.x + d.x, v.z + d.y) < TerrainField.WATER_Y - 0.3:
			return true
	return false


func count_alive(kind: String) -> int:
	var n := 0
	for a in world.animals.get_children():
		if a.kind == kind and a.alive():
			n += 1
	return n


func _group_size(kind: String) -> int:
	var g: Array = GROUP[kind]
	return rng.randi_range(int(g[0]), int(g[1]))


## 맵 아무 곳(가장자리 산 제외)에서 조건에 맞는 땅 한 점. 고르게 퍼지도록 정사각형에서 뽑는다.
func _anywhere(accept: Callable, away_from: Vector3 = Vector3.INF, away: float = 0.0) -> Vector3:
	var terrain: TerrainField = world.terrain
	var lim := TerrainField.HALF - 45.0
	for k in 40:
		var x := rng.randf_range(-lim, lim)
		var z := rng.randf_range(-lim, lim)
		if not terrain.inside(x, z, 40.0):
			continue
		var h := terrain.height_at(x, z)
		if h < TerrainField.WATER_Y + 0.5:
			continue
		var v := Vector3(x, h, z)
		if away_from != Vector3.INF and Vector2(x - away_from.x, z - away_from.z).length() < away:
			continue
		if accept.is_valid() and not accept.call(v):
			continue
		return v
	return Vector3.INF


func _fill(kind: String, n: int, away_from: Vector3) -> void:
	var guard := 0
	while n > 0 and guard < 400:
		guard += 1
		var at := _shore_point(away_from) if kind == "turtle" else _anywhere(habitat(kind), away_from, REFILL_AWAY)
		if at != Vector3.INF:
			n -= _spawn_group(kind, at, mini(n, _group_size(kind)))


## 무리 하나: 가운데 둘레 6m 안에 흩어 놓는다. 실제로 놓은 수를 돌려준다.
func _spawn_group(kind: String, at: Vector3, size: int) -> int:
	var terrain: TerrainField = world.terrain
	var made := 0
	for i in size:
		var p := at
		if i > 0:
			var a := rng.randf() * TAU
			var r := rng.randf_range(1.5, 6.0)
			p = Vector3(at.x + cos(a) * r, 0, at.z + sin(a) * r)
			if terrain.height_at(p.x, p.z) < TerrainField.WATER_Y + 0.4:
				p = at
			p.y = terrain.height_at(p.x, p.z)
		spawn_animal(kind, p)
		made += 1
	return made


## 사냥으로 줄어든 짐승과 새 떼를 먼 곳에서 조금씩 채운다.
func _refill(p: Vector3) -> void:
	# 2.17: 참가자의 짐승은 방장이 채운다(새 떼는 각자)
	var animals_here: bool = world.net == null or not world.net.is_client()
	for kind in (POPULATION if animals_here else {}):
		var lack: int = POPULATION[kind] - count_alive(kind)
		if lack > 0:
			_fill(kind, mini(lack, int(GROUP[kind][1])), p)
	var crows := 0
	var ducks := 0
	var magpies := 0
	var eagles := 0
	for f in world.birds.get_children():
		if f.alive_count() > 0:
			match f.kind:
				"crow":
					crows += 1
				"magpie":
					magpies += 1
				"eagle":
					eagles += 1
				_:
					ducks += 1
	if magpies < MAGPIE_FLOCKS:
		_add_magpies(p)
	if eagles < EAGLES:
		_add_eagle(p)
	if crows < CROW_FLOCKS:
		var at := _anywhere(_crow_ground, p, REFILL_AWAY)
		if at != Vector3.INF:
			_spawn_flock("crow", at, rng.randi_range(4, 7))
	if ducks < 6:
		var terrain: TerrainField = world.terrain
		var lakes: Array = terrain.lakes.filter(func(l: Dictionary) -> bool: return l["kind"] != "pond")
		if not lakes.is_empty():
			var l: Dictionary = lakes[rng.randi_range(0, lakes.size() - 1)]
			var c: Vector2 = l["c"]
			if c.distance_to(Vector2(p.x, p.z)) > float(l["r"]) + 40.0:
				_duck_flock(l)


func _crow_ground(v: Vector3) -> bool:
	var terrain: TerrainField = world.terrain
	return terrain.desert_at(v.x, v.z) < 0.4 and terrain.forest_at(v.x, v.z) < 0.6 and terrain.normal_at(v.x, v.z).y > 0.85


## 까치 무리: 숲 가장자리 풀밭. 출발지 50m 안에는 두지 않는다.
func _add_magpies(away_from: Vector3) -> void:
	var terrain: TerrainField = world.terrain
	var at := _anywhere(func(v: Vector3) -> bool:
		return _crow_ground(v) and terrain.forest_at(v.x, v.z) > 0.08 and v.distance_to(Vector3.ZERO) > 50.0, away_from, REFILL_AWAY)
	if at != Vector3.INF:
		_spawn_flock("magpie", at, rng.randi_range(3, 5))


## 독수리: 높은 땅이나 사막 가장자리 하늘을 돈다. 출발지 120m 밖.
func _add_eagle(away_from: Vector3) -> void:
	var terrain: TerrainField = world.terrain
	var at := _anywhere(func(v: Vector3) -> bool:
		var desert := terrain.desert_at(v.x, v.z)
		return (terrain.high_at(v.x, v.z) > 0.3 or (desert > 0.2 and desert < 0.8)) and v.distance_to(Vector3.ZERO) > 120.0, away_from, REFILL_AWAY)
	if at != Vector3.INF:
		_spawn_flock("eagle", at, 1)


func _duck_flock(l: Dictionary) -> void:
	var terrain: TerrainField = world.terrain
	var c: Vector2 = l["c"]
	for k in 12:
		var a := rng.randf() * TAU
		var r: float = float(l["r"]) * rng.randf_range(0.25, 0.75)
		var at := Vector3(c.x + cos(a) * r, TerrainField.WATER_Y, c.y + sin(a) * r)
		if terrain.is_water(at.x, at.z) and terrain.height_at(at.x, at.z) < TerrainField.WATER_Y - 0.6:
			_spawn_flock("duck", at, rng.randi_range(3, 5) if l["kind"] != "pond" else rng.randi_range(2, 4))
			return


func _ring_point(center: Vector3, min_r: float, max_r: float, accept: Callable) -> Vector3:
	var terrain: TerrainField = world.terrain
	return terrain.random_land(rng, Vector2(center.x, center.z), min_r, max_r, accept, 24)


## force_uid: 참가자가 방장이 보낸 짐승을 만들 때 그 번호(2.17)
func spawn_animal(kind: String, at: Vector3, force_uid: int = -1) -> Node:
	var a := CharacterBody3D.new()
	a.set_script(load("res://scripts/actors/animal.gd"))
	a.setup(kind, world, rng.randi())
	if force_uid > 0:
		a.uid = force_uid
		uid = maxi(uid, force_uid + 1)
	else:
		a.uid = uid
		uid += 1
	a.position = at + Vector3(0, 0.3, 0)
	world.animals.add_child(a)
	return a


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
	var wolves := 0
	var wisps := 0
	for w in world.wraiths.get_children():
		match w.kind:
			"ash":
				ash += 1
			"wolf":
				wolves += 1
			"wisp":
				wisps += 1
			_:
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
	# 2.18 새 밤 짐승: 어스름이리 떼(첫 밤 둘, 셋째 밤부터 셋)와 홀림불(첫 밤 하나, 나중에 둘)
	if wolves == 0 and rng.randf() < 0.45:
		var pack := 2 if s.day_number() < 3 else 3
		var a3 := rng.randf() * TAU
		var c3 := p + Vector3(cos(a3), 0, sin(a3)) * 34.0
		for k in pack:
			spawn_wraith("wolf", c3 + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
	if wisps < (1 if s.day_number() < 2 else 2) and rng.randf() < 0.35:
		var a4 := rng.randf() * TAU
		spawn_wraith("wisp", p + Vector3(cos(a4), 0, sin(a4)) * 30.0)


func spawn_wraith(kind: String, at: Vector3) -> Node:
	var w := Node3D.new()
	w.set_script(load("res://scripts/actors/night_beast.gd" if kind in ["wolf", "wisp"] else "res://scripts/actors/frost_wraith.gd"))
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
