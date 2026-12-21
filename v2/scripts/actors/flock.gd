extends Node3D
## 새 떼: 까마귀(풀밭과 숲 가장자리)와 물오리(호수).
## 다가가거나 총소리가 나면 날아오른다. 오리는 같은 호수 안에 내려앉는다.
## 창을 던지거나 총으로 맞히면 떨어지고, 고기와 깃털을 줍는다.
## 2.16: 사람에게 덤비는 새가 더해졌다(멧돼지처럼).
##   까치는 둥지 둘레로 다가오면 날아올라 머리 위를 돌며 번갈아 내리꽂아 쫀다. 한 마리가 떨어지거나
##   멀리 벗어나면 모두 날아가 버린다.
##   독수리는 높은 하늘을 맴돌다 아래에 사람이 보이면 내리꽂아 발톱으로 할퀴고 다시 솟아오른다.
##   지붕 있는 곳(오두막·지은 집) 안에서는 덤비지 않는다. 손에 든 것으로 가까이 온 새를 칠 수도 있다.
## 2.19: 까마귀 떼는 사람이 없는 밭에 내려앉아 작물을 쪼아 먹는다(builder._bird_raids가 부른다).
##   다가가거나 허수아비가 서면 날아간다.

const KINDS := {
	"crow": {"name": "까마귀", "loot": {"meat": 1, "feather": 2}, "sense": 9.0, "radius": 0.32},
	"duck": {"name": "물오리", "loot": {"meat": 1, "feather": 1, "tallow": 1}, "sense": 11.0, "radius": 0.36},
	"magpie": {"name": "까치", "loot": {"meat": 1, "feather": 2}, "sense": 8.0, "radius": 0.36, "damage": 4.0},
	"eagle": {"name": "독수리", "loot": {"meat": 2, "feather": 5}, "sense": 30.0, "radius": 0.75, "damage": 12.0},
}
## 까치가 한 번에 덤비는 시간(초)과 둥지에서 이만큼 벗어나면 그만둔다(m)
const HARASS_TIME := 16.0
const HARASS_LEASH := 26.0
## 독수리가 맴도는 높이와 반지름
const SOAR_ALT := 24.0
const SOAR_R := 16.0
## 손으로 칠 수 있는 거리
const MELEE_REACH := 2.7

var world: Node
var kind := "crow"
var rng := RandomNumberGenerator.new()
var birds: Array[Dictionary] = []
var mode := "rest"
var center := Vector3.ZERO
var target := Vector3.ZERO
var fly_t := 0.0
var flight_duration := 0.0
var t := 0.0
var lake := {}
var calm := 0.0
var harass_t := 0.0
var wander_t := 30.0
## 2.19 밭을 쪼아 먹으러 온 떼: 그 밭(farm_plot), 내려앉아 쫀 시간, 밭을 노리고 새로 날아온 떼인가(떠나면 사라진다)
var raid_plot: Node = null
var raid_t := 0.0
var visitor := false
## 내려앉아 이만큼 쪼면 작물을 먹는다(초)
const RAID_PECK := 6.0


func setup(world_node: Node, kind_name: String, at: Vector3, count: int, seed_value: int) -> void:
	world = world_node
	kind = kind_name
	rng.seed = seed_value
	center = at
	for i in count:
		birds.append({"pos": at + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5)), "vel": Vector3.ZERO,
			"alive": true, "phase": rng.randf() * TAU, "offset": Vector3(rng.randf_range(-3, 3), rng.randf_range(-1, 1.5), rng.randf_range(-3, 3)),
			"peck": 0.0, "hop": 0.0, "fall": 0.0, "yaw": rng.randf() * TAU,
			"att": "", "cool": 0.0, "dive_t": 0.0, "ang": rng.randf() * TAU})
	if kind == "eagle":
		mode = "soar"
		calm = rng.randf_range(4.0, 10.0)
		for b in birds:
			b.pos = at + Vector3(cos(b.ang) * SOAR_R, SOAR_ALT + rng.randf_range(0.0, 6.0), sin(b.ang) * SOAR_R)


func _ready() -> void:
	add_to_group("flock")
	if kind == "duck":
		lake = world.terrain.lake_at(center.x, center.z)
	for b in birds:
		if kind == "duck":
			b.pos = DuckFlight.on_water(world.terrain, center, b.pos - center)
		_build(b)


func _build(b: Dictionary) -> void:
	var node := Node3D.new()
	add_child(node)
	var st := Shapes.begin()
	var pal := _palette()
	var body: Color = pal.body
	var head: Color = pal.head
	var beak: Color = pal.beak
	Shapes.ball(st, 0.11, Shapes.xf(Vector3(0, 0.14, 0.02), Vector3.ZERO, Vector3(0.9, 0.85, 1.6)), body, 8, 5, true)
	if kind == "magpie":
		# 흰 배와 어깨
		Shapes.ball(st, 0.09, Shapes.xf(Vector3(0, 0.11, 0.0), Vector3.ZERO, Vector3(0.95, 0.8, 1.3)), Color(0.95, 0.95, 0.93), 8, 5, true)
	Shapes.ball(st, 0.065, Shapes.xf(Vector3(0, 0.24, -0.15)), head, 7, 4, true)
	if kind == "eagle":
		# 갈고리 부리
		Shapes.stick(st, Vector3(0, 0.24, -0.2), Vector3(0, 0.225, -0.26), 0.026, 0.014, beak, 5)
		Shapes.stick(st, Vector3(0, 0.225, -0.26), Vector3(0, 0.195, -0.265), 0.014, 0.004, beak, 5)
	else:
		Shapes.stick(st, Vector3(0, 0.235, -0.2), Vector3(0, 0.22, -0.26 if kind == "duck" else -0.28), 0.022, 0.006, beak, 5)
	Shapes.ball(st, 0.012, Shapes.xf(Vector3(0.05, 0.255, -0.18)), pal.eye, 4, 2, true)
	Shapes.ball(st, 0.012, Shapes.xf(Vector3(-0.05, 0.255, -0.18)), pal.eye, 4, 2, true)
	var tail_len := 0.3 if kind != "magpie" else 0.5
	Shapes.quad(st, Vector3(-0.05, 0.15, 0.15), Vector3(0.05, 0.15, 0.15), Vector3(0.07, 0.13, tail_len), Vector3(-0.07, 0.13, tail_len), pal.tail)
	if kind != "duck":
		Shapes.stick(st, Vector3(0.03, 0.06, 0.0), Vector3(0.03, -0.0, 0.02), 0.008, 0.006, Color(0.2, 0.2, 0.2), 4)
		Shapes.stick(st, Vector3(-0.03, 0.06, 0.0), Vector3(-0.03, -0.0, 0.02), 0.008, 0.006, Color(0.2, 0.2, 0.2), 4)
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.finish(st)
	mi.material_override = Shapes.material(0.8)
	mi.visibility_range_end = 240.0
	node.add_child(mi)
	var wings: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.07 * side, 0.18, 0.0)
		node.add_child(pivot)
		var ws := Shapes.begin()
		var wc: Color = pal.wing
		Shapes.quad(ws, Vector3(0, 0, -0.07), Vector3(0.26 * side, 0.01, -0.03), Vector3(0.3 * side, 0.0, 0.08), Vector3(0, 0, 0.1), wc)
		if kind == "magpie":
			Shapes.quad(ws, Vector3(0.04 * side, 0.002, -0.05), Vector3(0.16 * side, 0.004, -0.04), Vector3(0.16 * side, 0.004, 0.04), Vector3(0.04 * side, 0.002, 0.05), Color(0.95, 0.95, 0.93))
		elif kind == "eagle":
			# 끝이 갈라진 날개깃
			for k in 4:
				var z := -0.04 + k * 0.035
				Shapes.quad(ws, Vector3(0.28 * side, 0.0, z), Vector3(0.38 * side, 0.0, z - 0.01), Vector3(0.38 * side, 0.0, z + 0.015), Vector3(0.28 * side, 0.0, z + 0.025), wc.darkened(0.3))
		if kind == "duck":
			Shapes.quad(ws, Vector3(0.1 * side, 0.002, -0.02), Vector3(0.2 * side, 0.004, -0.01), Vector3(0.2 * side, 0.004, 0.05), Vector3(0.1 * side, 0.002, 0.05), Color(0.2, 0.35, 0.7))
		var wm := MeshInstance3D.new()
		wm.mesh = Shapes.finish(ws)
		wm.material_override = Shapes.material(0.8)
		wm.visibility_range_end = 240.0
		pivot.add_child(wm)
		wings.append(pivot)
	node.scale = Vector3.ONE * float(pal.scale)
	b["node"] = node
	b["wings"] = wings


func _palette() -> Dictionary:
	match kind:
		"crow":
			return {"body": Color(0.1, 0.1, 0.12), "head": Color(0.08, 0.08, 0.1), "beak": Color(0.15, 0.14, 0.14),
				"eye": Color(0.9, 0.85, 0.6), "wing": Color(0.09, 0.09, 0.11), "tail": Color(0.085, 0.085, 0.1), "scale": 1.2}
		"magpie":
			return {"body": Color(0.06, 0.07, 0.1), "head": Color(0.04, 0.04, 0.06), "beak": Color(0.1, 0.1, 0.1),
				"eye": Color(0.05, 0.05, 0.05), "wing": Color(0.08, 0.12, 0.25), "tail": Color(0.1, 0.18, 0.3), "scale": 1.15}
		"eagle":
			return {"body": Color(0.3, 0.2, 0.12), "head": Color(0.86, 0.78, 0.6), "beak": Color(0.95, 0.75, 0.2),
				"eye": Color(0.9, 0.7, 0.15), "wing": Color(0.27, 0.18, 0.11), "tail": Color(0.75, 0.7, 0.6), "scale": 2.6}
	return {"body": Color(0.55, 0.45, 0.32), "head": Color(0.12, 0.38, 0.22), "beak": Color(0.92, 0.68, 0.2),
		"eye": Color(0.05, 0.05, 0.05), "wing": Color(0.62, 0.55, 0.45), "tail": Color(0.55, 0.45, 0.32).darkened(0.15), "scale": 1.3}


func describe_bird() -> String:
	return KINDS[kind]["name"]


func alive_count() -> int:
	var n := 0
	for b in birds:
		if b.alive:
			n += 1
	return n


## 날아오른다. from 쪽에서 멀어지는 곳에 새로 내려앉을 자리를 고른다.
func take_off(from: Vector3) -> void:
	if kind == "eagle":
		return
	raid_plot = null
	raid_t = 0.0
	if mode == "harass":
		_end_harass(from)
		return
	if mode == "fly":
		return
	var away := center - from
	away.y = 0
	var dir := away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0)
	if kind == "duck":
		if not _plan_ducks(dir):
			calm = 1.0
			return
	else:
		_plan_crows(dir)
	mode = "fly"
	fly_t = 0.0
	world.sound.play_at(world, center, "wings_" + kind, 2.0, 45.0)


## 2.19: 밭으로 날아가 내려앉는다
func start_raid(plot: Node) -> void:
	raid_plot = plot
	raid_t = 0.0
	var p: Vector3 = plot.global_position
	target = Vector3(p.x, world.terrain.height_at(p.x, p.z), p.z)
	if mode != "fly":
		mode = "fly"
		fly_t = 0.0
		world.sound.play_at(world, center, "wings_crow", 0.0, 45.0)


## 2.19: 밭에서 쫓겨난다(사람이 오거나 허수아비가 섰다). 날고 있었으면 다른 곳으로 방향을 바꾼다.
func end_raid(from: Vector3) -> void:
	if mode == "fly":
		raid_plot = null
		raid_t = 0.0
		var away := target - from
		away.y = 0
		_plan_crows(away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0))
	else:
		take_off(from)


## 까치: 둥지 둘레로 온 사람에게 날아올라 머리 위를 돌며 번갈아 내리꽂는다.
func _start_harass() -> void:
	mode = "harass"
	harass_t = 0.0
	for b in birds:
		if b.alive:
			b.att = "circle"
			b.cool = rng.randf_range(0.6, 2.4)
			b.vel = Vector3(0, 3.0, 0)
	world.sound.play_at(world, center, "wings_magpie", 3.0, 45.0)


func _end_harass(from: Vector3) -> void:
	var away := center - from
	away.y = 0
	_plan_crows(away.normalized() if away.length() > 0.1 else Vector3(1, 0, 0))
	mode = "fly"
	fly_t = 0.0
	for b in birds:
		b.att = ""


## 지금 사람에게 덤빌 수 있는지(탈것·지붕 아래·쓰러짐이면 못 한다)
func _can_attack() -> bool:
	return world.playing and not world.state.dead and world.player.vehicle == null and not world.indoors()


func _plan_ducks(away: Vector3) -> bool:
	var field: TerrainField = world.terrain
	target = DuckFlight.destination(field, lake, center, away, rng)
	if target == Vector3.INF:
		return false
	var distance := center.distance_to(target)
	flight_duration = 1.25 + distance / 7.0
	for b in birds:
		if not b.alive:
			continue
		b.start = b.pos
		# 이륙할 때의 간격을 유지해 작은 연못에서도 서로 교차하지 않는다.
		var offset: Vector3 = (b.pos - center).limit_length(minf(3.0, distance * 0.28))
		b.goal = DuckFlight.on_water(field, target, offset)
		b.goal.y = DuckFlight.SURFACE
		b.height = minf(8.5, distance * 0.18) * (1.0 + 0.08 * b.offset.y)
		# 큰 호수의 섬 가장자리가 비행 경로에 남았으면 충분히 높이 넘는다.
		for j in range(1, 20):
			var u := j * 0.05
			var p: Vector3 = b.start.lerp(b.goal, u)
			var clearance := field.height_at(p.x, p.z) - DuckFlight.SURFACE + 0.22
			b.height = maxf(b.height, clearance / (4.0 * u * (1.0 - u)))
	return true


func _plan_crows(dir: Vector3) -> void:
	target = Vector3.INF
	var terrain: TerrainField = world.terrain
	for k in 30:
		var a := atan2(dir.z, dir.x) + rng.randf_range(-1.2, 1.2)
		var d := rng.randf_range(45.0, 95.0)
		var p := center + Vector3(cos(a), 0, sin(a)) * d
		if not terrain.inside(p.x, p.z, 40.0):
			continue
		var water := terrain.is_water(p.x, p.z) and terrain.height_at(p.x, p.z) < TerrainField.WATER_Y - 0.5
		if water:
			continue
		target = Vector3(p.x, terrain.height_at(p.x, p.z), p.z)
		break
	if target == Vector3.INF:
		target = center


func _process(delta: float) -> void:
	t += delta
	if world == null:
		return
	var player: Vector3 = world.player_position()
	var sense: float = KINDS[kind]["sense"] * (1.6 if world.state.running else 1.0)
	calm = maxf(0.0, calm - delta)
	if mode == "rest" and calm <= 0.0 and player.distance_to(center) < sense:
		if kind == "magpie" and _can_attack():
			_start_harass()
		else:
			take_off(player)
	if mode == "harass":
		harass_t += delta
		if harass_t > HARASS_TIME or Vector2(player.x - center.x, player.z - center.z).length() > HARASS_LEASH or not _can_attack():
			_end_harass(player)
	if kind == "eagle":
		_eagle_mode(delta, player)
	var divers := 0
	for b in birds:
		if b.alive and b.att == "dive":
			divers += 1
	for b in birds:
		if not b.alive:
			_fall(b, delta)
			continue
		if kind == "eagle":
			_eagle(b, delta, player)
		elif mode == "harass":
			divers += _harass(b, delta, player, divers)
		elif mode == "rest":
			_rest(b, delta)
		elif kind == "duck":
			_fly_duck(b, delta)
		else:
			_fly_crow(b, delta)
		var node: Node3D = b.node
		node.position = b.pos
		node.rotation.y = b.yaw
	if mode == "fly":
		fly_t += delta
		if fly_t >= flight_duration and _all_landed():
			mode = "rest"
			center = target
			calm = 2.0
			if raid_plot != null and is_instance_valid(raid_plot) and world.builds != null:
				world.builds.crows_landed(raid_plot)
			if kind == "duck" and center.distance_to(player) < 55.0:
				for b in birds:
					if b.alive:
						Fx.burst(world, b.goal, "splash")
	if kind == "crow":
		_raid(delta, player)
	if alive_count() == 0 and _all_fallen():
		queue_free()


## 2.19: 밭에 내려앉은 떼는 잠시 쪼다 작물을 먹고 날아간다. 밭을 노리고 온 떼는 떠난 뒤 멀어지면 사라진다.
func _raid(delta: float, player: Vector3) -> void:
	if raid_plot != null:
		if not is_instance_valid(raid_plot) or not raid_plot.is_inside_tree():
			raid_plot = null
			return
		var rp: Vector3 = raid_plot.global_position
		if mode == "rest" and Vector2(center.x - rp.x, center.z - rp.z).length() < 2.0:
			raid_t += delta
			if raid_t >= RAID_PECK:
				var plot := raid_plot
				raid_plot = null
				if world.builds != null:
					world.builds.bird_peck(plot)
				var a := rng.randf() * TAU
				take_off(center + Vector3(cos(a), 0, sin(a)))
	elif visitor and mode == "rest" and center.distance_to(player) > 60.0:
		queue_free()


func _rest(b: Dictionary, delta: float) -> void:
	var ground: float = TerrainField.WATER_Y if kind == "duck" else world.terrain.height_at(b.pos.x, b.pos.z)
	b.peck = maxf(0.0, b.peck - delta)
	b.hop = maxf(0.0, b.hop - delta)
	if rng.randf() < delta * (2.2 if raid_plot != null else 0.5):
		if kind != "duck" and rng.randf() < 0.6:
			b.peck = 0.5
		else:
			b.hop = 0.6
			b.yaw += rng.randf_range(-1.2, 1.2)
	var step := Vector3.ZERO
	if b.hop > 0.0:
		step = Vector3(-sin(b.yaw), 0, -cos(b.yaw)) * (0.9 if kind != "duck" else 0.5) * delta
	var to_center: Vector3 = center - b.pos
	to_center.y = 0
	if to_center.length() > (1.1 if raid_plot != null else 3.5):
		step += to_center.normalized() * 0.6 * delta
		b.yaw = atan2(-to_center.x, -to_center.z)
	if kind != "duck" or DuckFlight.open_water(world.terrain, b.pos + step):
		b.pos += step
	else:
		b.hop = 0.0
	var lift := absf(sin(b.hop * 10.0)) * 0.06 if kind != "duck" else sin(t * 2.0 + b.phase) * 0.02
	b.pos.y = ground + lift - (0.05 if kind == "duck" else 0.0)
	var node: Node3D = b.node
	node.rotation.x = -0.6 if b.peck > 0.25 else 0.0
	for i in 2:
		b.wings[i].rotation.z = 0.0
		if kind == "duck":
			b.wings[i].rotation.y = 1.25 if i == 0 else -1.25
			b.wings[i].scale.x = 0.68


func _fly_duck(b: Dictionary, delta: float) -> void:
	var u := minf(1.0, (fly_t + delta) / flight_duration)
	var bob := sin(t * 2.0 + b.phase) * 0.02
	var pos := DuckFlight.position(b.start, b.goal, b.height, u, bob)
	b.vel = (pos - b.pos) / maxf(delta, 0.0001)
	b.pos = pos
	var dir: Vector3 = b.goal - b.start
	b.yaw = rotate_toward(b.yaw, atan2(-dir.x, -dir.z), delta * 9.0)
	var glide := smoothstep(0.52, 0.76, u)
	var flap := lerpf(sin(t * 22.0 + b.phase) * 0.9 + 0.2, 0.32 + sin(t * 8.0 + b.phase) * 0.08, glide)
	var spread := smoothstep(0.0, 0.22, fly_t + delta) * smoothstep(0.0, 0.28, flight_duration - fly_t - delta)
	for i in 2:
		b.wings[i].rotation.y = (1.25 if i == 0 else -1.25) * (1.0 - spread)
		b.wings[i].scale.x = lerpf(0.68, 1.0, spread)
	flap *= spread
	b.wings[0].rotation.z = -flap
	b.wings[1].rotation.z = flap
	(b.node as Node3D).rotation.x = clampf(b.vel.y * 0.045, -0.24, 0.3)


func _fly_crow(b: Dictionary, delta: float) -> void:
	var terrain: TerrainField = world.terrain
	var alt: float = 14.0 + b.offset.y
	var goal: Vector3 = target + _goal_offset(b)
	var flat := Vector2(goal.x - b.pos.x, goal.z - b.pos.z)
	var dist := flat.length()
	var cruise: float = terrain.height_at(b.pos.x, b.pos.z) + alt
	var want_y: float = cruise if (fly_t < 2.0 or dist > 8.0) else terrain.height_at(goal.x, goal.z)
	var speed := 9.0 if dist > 6.0 else maxf(1.5, dist * 1.4)
	var dir := Vector3(flat.x, 0, flat.y).normalized() if dist > 0.05 else Vector3.ZERO
	if fly_t < 1.0:
		dir = (dir + Vector3(cos(b.phase), 0, sin(b.phase)) * 0.6).normalized()
	var want := dir * speed
	want.y = clampf((want_y - b.pos.y) * 1.6, -4.0, 6.0)
	b.vel = (b.vel as Vector3).lerp(want, minf(1.0, delta * 2.5))
	b.pos += b.vel * delta
	if Vector2(b.vel.x, b.vel.z).length() > 0.3:
		b.yaw = atan2(-b.vel.x, -b.vel.z)
	var landed: bool = dist < 1.0 and absf(b.pos.y - want_y) < 0.3
	var flap := 0.0 if landed else sin(t * 22.0 + b.phase) * 0.9 + 0.2
	if not landed and b.vel.y < -0.5 and dist < 12.0:
		flap = 0.35 + sin(t * 8.0 + b.phase) * 0.1
	b.wings[0].rotation.z = -flap
	b.wings[1].rotation.z = flap
	(b.node as Node3D).rotation.x = clampf(-b.vel.y * 0.05, -0.4, 0.4)


## 까치 한 마리: 머리 위를 돌다(circle) 차례가 되면 내리꽂고(dive) 다시 솟는다(climb).
## 새로 내리꽂기 시작했으면 1을 돌려준다(한 번에 둘까지만).
func _harass(b: Dictionary, delta: float, player: Vector3, divers: int) -> int:
	var started := 0
	var head := player + Vector3(0, 1.55, 0)
	var want := Vector3.ZERO
	match b.att:
		"circle":
			b.ang += delta * (1.3 + 0.2 * b.offset.x / 3.0)
			var goal: Vector3 = player + Vector3(cos(b.ang) * 4.2, 4.6 + b.offset.y * 0.6, sin(b.ang) * 4.2)
			want = (goal - b.pos).limit_length(1.0) * 9.0
			b.cool -= delta
			if b.cool <= 0.0 and divers < 2:
				b.att = "dive"
				b.dive_t = 0.0
				started = 1
				world.sound.play_at(world, b.pos, "magpie_swoop", 2.0, 30.0)
		"dive":
			b.dive_t += delta
			var to: Vector3 = head - b.pos
			want = to.normalized() * 12.0
			if to.length() < 0.8:
				world.player_struck(b.pos, float(KINDS[kind]["damage"]), "까치에게 쪼였습니다", 0.25)
				_climb_from(b)
			elif b.dive_t > 1.8:
				_climb_from(b)
		"climb":
			b.dive_t += delta
			var out: Vector3 = b.pos - player
			out.y = 0
			want = out.normalized() * 6.0 + Vector3(0, 6.0, 0)
			if b.dive_t > 0.9:
				b.att = "circle"
	b.vel = (b.vel as Vector3).lerp(want, minf(1.0, delta * (6.0 if b.att == "dive" else 3.0)))
	b.pos += b.vel * delta
	b.pos.y = maxf(b.pos.y, world.terrain.height_at(b.pos.x, b.pos.z) + 0.6)
	_steer_look(b, delta)
	return started


func _climb_from(b: Dictionary) -> void:
	b.att = "climb"
	b.dive_t = 0.0
	b.cool = rng.randf_range(2.0, 3.8)


## 독수리 떼(한 마리)의 상태: soar(맴돌기) → dive(내리꽂기) → climb(솟기) → soar
func _eagle_mode(delta: float, player: Vector3) -> void:
	if mode == "soar":
		wander_t -= delta
		if wander_t <= 0.0:
			wander_t = rng.randf_range(25.0, 45.0)
			var terrain: TerrainField = world.terrain
			for k in 10:
				var p := center + Vector3(rng.randf_range(-70, 70), 0, rng.randf_range(-70, 70))
				if terrain.inside(p.x, p.z, 60.0):
					center = Vector3(p.x, terrain.height_at(p.x, p.z), p.z)
					break
		if calm > 0.0 or not _can_attack():
			return
		for b in birds:
			if b.alive and Vector2(player.x - b.pos.x, player.z - b.pos.z).length() < float(KINDS[kind]["sense"]):
				mode = "dive"
				b.att = "dive"
				b.dive_t = 0.0
				world.sound.play_at(world, b.pos, "eagle_cry", 6.0, 120.0)
				return


func _eagle(b: Dictionary, delta: float, player: Vector3) -> void:
	var terrain: TerrainField = world.terrain
	var want := Vector3.ZERO
	var flap := 0.0
	match mode:
		"soar":
			b.ang += delta * 0.32
			var ground := terrain.height_at(center.x, center.z)
			var goal := Vector3(center.x + cos(b.ang) * SOAR_R, ground + SOAR_ALT + b.offset.y * 2.0, center.z + sin(b.ang) * SOAR_R)
			want = (goal - b.pos).limit_length(1.0) * 8.0
			flap = 0.6 if b.pos.y < goal.y - 2.0 else (0.35 if fmod(t + b.phase, 7.0) < 0.8 else 0.0)
		"dive":
			b.dive_t += delta
			var to: Vector3 = player + Vector3(0, 1.4, 0) - b.pos
			want = to.normalized() * minf(22.0, 9.0 + b.dive_t * 12.0)
			if to.length() < 1.2:
				if _can_attack():
					world.player_struck(b.pos, float(KINDS[kind]["damage"]), "독수리 발톱에 할퀴였습니다", 0.6)
					world.sound.play_at(world, b.pos, "eagle_cry", 0.0, 60.0)
				_eagle_climb(b, rng.randf_range(12.0, 18.0))
			elif b.dive_t > 5.0 or not _can_attack():
				_eagle_climb(b, 6.0)
		"climb":
			b.dive_t += delta
			var up := terrain.height_at(center.x, center.z) + SOAR_ALT
			var flat := Vector3(b.vel.x, 0, b.vel.z).normalized() if Vector2(b.vel.x, b.vel.z).length() > 0.5 else Vector3(1, 0, 0)
			want = flat * 9.0 + Vector3(0, 7.0, 0)
			flap = 1.0
			if b.pos.y > up - 4.0 or b.dive_t > 6.0:
				mode = "soar"
				center = Vector3(b.pos.x, terrain.height_at(b.pos.x, b.pos.z), b.pos.z)
				b.ang = atan2(b.pos.z - center.z, b.pos.x - center.x)
	b.vel = (b.vel as Vector3).lerp(want, minf(1.0, delta * (4.0 if mode == "dive" else 1.5)))
	b.pos += b.vel * delta
	b.pos.y = maxf(b.pos.y, terrain.height_at(b.pos.x, b.pos.z) + 0.8)
	if Vector2(b.vel.x, b.vel.z).length() > 0.3:
		b.yaw = rotate_toward(b.yaw, atan2(-b.vel.x, -b.vel.z), delta * 3.0)
	var w := sin(t * 9.0 + b.phase) * 0.8 * flap
	if mode == "dive":
		# 날개를 반쯤 접고 내리꽂는다
		w = -0.9
	b.wings[0].rotation.z = -w
	b.wings[1].rotation.z = w
	(b.node as Node3D).rotation.x = clampf(-b.vel.y * 0.05, -0.9, 0.5)
	# 맴돌 때는 안쪽으로 기울인다
	(b.node as Node3D).rotation.z = 0.25 if mode == "soar" else 0.0


func _eagle_climb(b: Dictionary, rest: float) -> void:
	mode = "climb"
	b.att = ""
	b.dive_t = 0.0
	calm = rest


func _steer_look(b: Dictionary, delta: float) -> void:
	if Vector2(b.vel.x, b.vel.z).length() > 0.3:
		b.yaw = rotate_toward(b.yaw, atan2(-b.vel.x, -b.vel.z), delta * 8.0)
	var flap: float = sin(t * 24.0 + b.phase) * 0.9 + 0.2
	if b.att == "dive":
		flap = 0.5
	b.wings[0].rotation.z = -flap
	b.wings[1].rotation.z = flap
	(b.node as Node3D).rotation.x = clampf(-b.vel.y * 0.06, -0.7, 0.4)


## 손에 든 것으로 가까이 온 새를 친다. 맞힌 새의 번호, 없으면 -1.
func melee_target(origin: Vector3, dir: Vector3) -> int:
	var best := -1
	var best_d := MELEE_REACH
	for i in birds.size():
		var b: Dictionary = birds[i]
		if not b.alive:
			continue
		var c: Vector3 = b.pos + Vector3(0, 0.18, 0)
		var to := c - origin
		var d := to.length()
		if d < best_d and d > 0.01 and dir.dot(to / d) > 0.55:
			best_d = d
			best = i
	return best


## 2.19: 밭에 내려앉을 때는 한데 모여 앉는다
func _goal_offset(b: Dictionary) -> Vector3:
	return b.offset * Vector3(0.25, 1.0, 0.25) if raid_plot != null else b.offset


func _all_landed() -> bool:
	for b in birds:
		if b.alive:
			if kind == "duck":
				if b.pos.distance_to(b.goal) > 0.04:
					return false
				continue
			var goal: Vector3 = target + _goal_offset(b)
			if fly_t <= 4.0 or Vector2(goal.x - b.pos.x, goal.z - b.pos.z).length() > 1.2:
				return false
	return true


func _fall(b: Dictionary, delta: float) -> void:
	if b.fall < 0.0:
		return
	var ground: float = TerrainField.WATER_Y if world.terrain.is_water(b.pos.x, b.pos.z) else world.terrain.height_at(b.pos.x, b.pos.z)
	b.vel.y -= 14.0 * delta
	b.pos += b.vel * delta
	var node: Node3D = b.node
	node.rotation.z += delta * 8.0
	if b.pos.y <= ground + 0.05:
		b.pos.y = ground + 0.05
		b.fall = -1.0
		world.spawn_drops(b.pos + Vector3(0, 0.3, 0), (KINDS[kind]["loot"] as Dictionary).duplicate(), 0.8, "local")
		node.queue_free()


func _all_fallen() -> bool:
	for b in birds:
		if b.fall >= 0.0:
			return false
	return true


## 시선이 맞히는 새. {"index", "dist"} 또는 빈 사전.
func hit_test(origin: Vector3, dir: Vector3, max_d: float, slack: float = 0.0) -> Dictionary:
	var best := {}
	var best_d := max_d
	var rad: float = KINDS[kind]["radius"] + slack
	for i in birds.size():
		var b: Dictionary = birds[i]
		if not b.alive:
			continue
		var c: Vector3 = b.pos + Vector3(0, 0.18, 0)
		var oc := origin - c
		var bb := oc.dot(dir)
		var disc := bb * bb - (oc.dot(oc) - rad * rad)
		if disc < 0.0:
			continue
		var d := -bb - sqrt(disc)
		if d > 0.0 and d < best_d:
			best_d = d
			best = {"index": i, "dist": d}
	return best


## 공 모양 판정(던진 창). 맞은 새의 번호, 없으면 -1.
func hit_sphere(p: Vector3, r: float) -> int:
	for i in birds.size():
		var b: Dictionary = birds[i]
		if b.alive and (b.pos + Vector3(0, 0.18, 0)).distance_to(p) < r + KINDS[kind]["radius"]:
			return i
	return -1


func kill(i: int) -> void:
	var b: Dictionary = birds[i]
	if not b.alive:
		return
	b.alive = false
	b.vel = Vector3((b.vel as Vector3).x * 0.3, 1.0, (b.vel as Vector3).z * 0.3)
	world.state.stats["birds"] += 1
	world.tutorial_event("bird")
	world.sound.play_at(world, b.pos, "bird_hit", 2.0, 40.0)
	Fx.burst(world, b.pos + Vector3(0, 0.2, 0), "feather")
	take_off(b.pos)
