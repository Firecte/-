class_name DuckFlight
extends RefCounted
## 이륙한 호수 안에서 날아갈 자리와 물에 닿을 때까지의 궤적을 정한다.

const SURFACE := TerrainField.WATER_Y - 0.05


static func open_water(field: TerrainField, p: Vector3) -> bool:
	return field.inside(p.x, p.z) and field.height_at(p.x, p.z) < TerrainField.WATER_Y - 0.28


## 물가와 섬에 걸린 개체는 무리의 안전한 중심 쪽으로 당긴다.
static func on_water(field: TerrainField, center: Vector3, offset: Vector3) -> Vector3:
	offset.y = 0.0
	for i in range(8, 0, -1):
		var p := center + offset * (float(i) / 8.0)
		if open_water(field, p):
			return p
	return center


static func destination(field: TerrainField, lake: Dictionary, origin: Vector3, away: Vector3, rng: RandomNumberGenerator) -> Vector3:
	if lake.is_empty():
		return Vector3.INF
	var c: Vector2 = lake.c
	var best := Vector3.INF
	var score := -INF
	var phase := rng.randf_range(0.0, TAU)
	for i in 32:
		var a := phase + i * TAU / 32.0
		var p := c + Vector2.from_angle(a) * float(lake.r) * rng.randf_range(0.47, 0.72)
		var goal := Vector3(p.x, TerrainField.WATER_Y, p.y)
		var delta := goal - origin
		if delta.length() < 5.0 or not open_water(field, goal):
			continue
		# 섬과 물가를 가로지르는 길보다 열린 물 위를 우선한다.
		var value := delta.length() + 0.55 * delta.dot(away)
		for j in range(1, 10):
			if not open_water(field, origin.lerp(goal, j * 0.1)):
				value -= float(lake.r) * 2.0
				break
		if value > score:
			score = value
			best = goal
	return best


## 물 위를 달리며 속도를 내고, 활강 후 물에 닿을 때 수직 속도가 0이 된다.
static func position(start: Vector3, end: Vector3, height: float, progress: float, bob: float) -> Vector3:
	var u := smoothstep(0.0, 1.0, progress)
	var p := start.lerp(end, u)
	p.y = lerpf(start.y, SURFACE + bob, u) + 4.0 * height * u * (1.0 - u)
	return p
