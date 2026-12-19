class_name DesertRules
extends RefCounted
## 월드 시계를 쓰므로 이어하기·LAN 합류 때에도 다음 폭풍까지 남은 시간이 같다.
const HOUR := SurvivalState.PERIOD / 24.0
## 2.13: 사용자 요청으로 폭풍을 두 배 길게 (12초 → 24초, 한 게임 시간 50초 중)
const STORM_DURATION := 24.0
const WARNING := 12.0
## 2.16: 대피소가 천막(3.4m)에서 오두막으로 바뀌었다. 오두막 안쪽 절반 너비(Cabin.INNER와 같다).
const CANOPY := 2.51
const THORN_DAMAGE := 3.0
const THORN_INTERVAL := 1.25


static func storm_level(clock: float) -> float:
	var phase := fposmod(clock, HOUR)
	return smoothstep(0.0, 2.0, phase) * (1.0 - smoothstep(STORM_DURATION - 2.0, STORM_DURATION, phase))


static func until_storm(clock: float) -> float:
	return HOUR - fposmod(clock, HOUR)


static func touches_cactus(feet: Vector3, base: Vector3, scale: float) -> bool:
	var d := feet - base
	var radius := 0.42 + 0.70 * scale
	return d.y >= -1.6 and d.y <= 2.14 * scale and d.x * d.x + d.z * d.z <= radius * radius


static func under_roof(p: Vector3, site: Vector3) -> bool:
	var d := p - site
	return absf(d.x) < CANOPY and absf(d.z) < CANOPY and d.y > -1.5 and d.y < 3.0


static func nearest(p: Vector3, sites: Array) -> Vector3:
	var best := Vector3.INF
	var dist := INF
	for site: Vector3 in sites:
		var d := p.distance_squared_to(site)
		if d < dist:
			dist = d
			best = site
	return best


## 오아시스와 유적 사이의 안쪽 길, 사막 가장자리 길에 각각 쉼터를 둔다.
static func sites(field: TerrainField, exclusions: Array[Vector3]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: int in [5, 10]:
		var radius := field.desert_r * (0.36 if n == 5 else 0.76)
		for i in n:
			var a := TAU * (i + 0.5) / n
			var center := field.desert_c + Vector2.from_angle(a) * radius
			# 바깥쪽이 지도 밖이거나 가파르면 가까운 평탄지로 옮긴다.
			for j in 72:
				var xz := center + Vector2.from_angle(j * 2.4) * (3.6 * sqrt(float(j)))
				if not field.inside(xz.x, xz.y, 46) or field.desert_at(xz.x, xz.y) < 0.72:
					continue
				var p := Vector3(xz.x, field.height_at(xz.x, xz.y), xz.y)
				if not _clear(field, p, exclusions) or nearest(p, out).distance_to(p) < 32.0:
					continue
				out.append(p)
				break
	return out


static func _clear(field: TerrainField, p: Vector3, exclusions: Array[Vector3]) -> bool:
	for ex in exclusions:
		if Vector2(p.x - ex.x, p.z - ex.y).length() < ex.z + 6.0:
			return false
	if p.y < TerrainField.WATER_Y + 2.0 or not field.lake_at(p.x, p.z).is_empty():
		return false
	for k in 8:
		var offset := Vector2.from_angle(k * PI / 4.0) * (4.0 if k % 2 == 0 else 5.5)
		if field.desert_at(p.x + offset.x, p.z + offset.y) < 0.69:
			return false
		if absf(field.height_at(p.x + offset.x, p.z + offset.y) - p.y) > 1.0:
			return false
	return true
