extends Node3D
## 새 떼: 까마귀(풀밭과 숲 가장자리)와 물오리(호수).
## 다가가거나 총소리가 나면 날아오른다. 오리는 같은 호수 안에 내려앉는다.
## 창을 던지거나 총으로 맞히면 떨어지고, 고기와 깃털을 줍는다.

const KINDS := {
	"crow": {"name": "까마귀", "loot": {"meat": 1, "feather": 2}, "sense": 9.0, "radius": 0.32},
	"duck": {"name": "물오리", "loot": {"meat": 1, "feather": 1, "tallow": 1}, "sense": 11.0, "radius": 0.36},
}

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


func setup(world_node: Node, kind_name: String, at: Vector3, count: int, seed_value: int) -> void:
	world = world_node
	kind = kind_name
	rng.seed = seed_value
	center = at
	for i in count:
		birds.append({"pos": at + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5)), "vel": Vector3.ZERO,
			"alive": true, "phase": rng.randf() * TAU, "offset": Vector3(rng.randf_range(-3, 3), rng.randf_range(-1, 1.5), rng.randf_range(-3, 3)),
			"peck": 0.0, "hop": 0.0, "fall": 0.0, "yaw": rng.randf() * TAU})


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
	var body := Color(0.1, 0.1, 0.12) if kind == "crow" else Color(0.55, 0.45, 0.32)
	var head := Color(0.08, 0.08, 0.1) if kind == "crow" else Color(0.12, 0.38, 0.22)
	var beak := Color(0.15, 0.14, 0.14) if kind == "crow" else Color(0.92, 0.68, 0.2)
	Shapes.ball(st, 0.11, Shapes.xf(Vector3(0, 0.14, 0.02), Vector3.ZERO, Vector3(0.9, 0.85, 1.6)), body, 8, 5, true)
	Shapes.ball(st, 0.065, Shapes.xf(Vector3(0, 0.24, -0.15)), head, 7, 4, true)
	Shapes.stick(st, Vector3(0, 0.235, -0.2), Vector3(0, 0.22, -0.28 if kind == "crow" else -0.26), 0.022, 0.006, beak, 5)
	Shapes.ball(st, 0.012, Shapes.xf(Vector3(0.05, 0.255, -0.18)), Color(0.9, 0.85, 0.6) if kind == "crow" else Color(0.05, 0.05, 0.05), 4, 2, true)
	Shapes.ball(st, 0.012, Shapes.xf(Vector3(-0.05, 0.255, -0.18)), Color(0.9, 0.85, 0.6) if kind == "crow" else Color(0.05, 0.05, 0.05), 4, 2, true)
	Shapes.quad(st, Vector3(-0.05, 0.15, 0.15), Vector3(0.05, 0.15, 0.15), Vector3(0.07, 0.13, 0.3), Vector3(-0.07, 0.13, 0.3), body.darkened(0.15))
	if kind == "crow":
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
		var wc := body.darkened(0.1) if kind == "crow" else Color(0.62, 0.55, 0.45)
		Shapes.quad(ws, Vector3(0, 0, -0.07), Vector3(0.26 * side, 0.01, -0.03), Vector3(0.3 * side, 0.0, 0.08), Vector3(0, 0, 0.1), wc)
		if kind == "duck":
			Shapes.quad(ws, Vector3(0.1 * side, 0.002, -0.02), Vector3(0.2 * side, 0.004, -0.01), Vector3(0.2 * side, 0.004, 0.05), Vector3(0.1 * side, 0.002, 0.05), Color(0.2, 0.35, 0.7))
		var wm := MeshInstance3D.new()
		wm.mesh = Shapes.finish(ws)
		wm.material_override = Shapes.material(0.8)
		wm.visibility_range_end = 240.0
		pivot.add_child(wm)
		wings.append(pivot)
	node.scale = Vector3.ONE * (1.2 if kind == "crow" else 1.3)
	b["node"] = node
	b["wings"] = wings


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
		take_off(player)
	for b in birds:
		if not b.alive:
			_fall(b, delta)
			continue
		if mode == "rest":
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
			if kind == "duck" and center.distance_to(player) < 55.0:
				for b in birds:
					if b.alive:
						Fx.burst(world, b.goal, "splash")
	if alive_count() == 0 and _all_fallen():
		queue_free()


func _rest(b: Dictionary, delta: float) -> void:
	var ground: float = TerrainField.WATER_Y if kind == "duck" else world.terrain.height_at(b.pos.x, b.pos.z)
	b.peck = maxf(0.0, b.peck - delta)
	b.hop = maxf(0.0, b.hop - delta)
	if rng.randf() < delta * 0.5:
		if kind == "crow" and rng.randf() < 0.6:
			b.peck = 0.5
		else:
			b.hop = 0.6
			b.yaw += rng.randf_range(-1.2, 1.2)
	var step := Vector3.ZERO
	if b.hop > 0.0:
		step = Vector3(-sin(b.yaw), 0, -cos(b.yaw)) * (0.9 if kind == "crow" else 0.5) * delta
	var to_center: Vector3 = center - b.pos
	to_center.y = 0
	if to_center.length() > 3.5:
		step += to_center.normalized() * 0.6 * delta
		b.yaw = atan2(-to_center.x, -to_center.z)
	if kind != "duck" or DuckFlight.open_water(world.terrain, b.pos + step):
		b.pos += step
	else:
		b.hop = 0.0
	var lift := absf(sin(b.hop * 10.0)) * 0.06 if kind == "crow" else sin(t * 2.0 + b.phase) * 0.02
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
	var goal: Vector3 = target + b.offset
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


func _all_landed() -> bool:
	for b in birds:
		if b.alive:
			if kind == "duck":
				if b.pos.distance_to(b.goal) > 0.04:
					return false
				continue
			var goal: Vector3 = target + b.offset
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
