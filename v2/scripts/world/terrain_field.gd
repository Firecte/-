class_name TerrainField
extends RefCounted
## 2.1 지형. 1km × 1km 땅에 숲, 풀밭, 호수와 섬, 사막과 오아시스, 바위 언덕이 있다.
## 시드마다 호수와 사막, 언덕의 자리가 달라진다. 높이는 2m 격자에 한 번 계산해 두고
## 걷기·배치·렌더링·충돌이 모두 같은 격자를 쓴다. (격자 계산은 여러 스레드로 나눈다)

const SIZE := 1024
const HALF := 512
const STEP := 2
const N := SIZE / STEP + 1
const WATER_Y := -3.8
const START_CLEAR := 22.0
const CHUNK := 64
const CHUNKS := SIZE / CHUNK

var seed_value := 4589
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var ridge := FastNoiseLite.new()
var dunes := FastNoiseLite.new()
var wobble := FastNoiseLite.new()
var woods := FastNoiseLite.new()
## 호수: {"c": Vector2, "r": float, "depth": float, "kind": String, "island": Vector2, "island_r": float}
var lakes: Array[Dictionary] = []
var desert_c := Vector2.ZERO
var desert_r := 190.0
var high_c := Vector2.ZERO
var high_r := 170.0
var heights := PackedFloat32Array()
var desert_map := PackedFloat32Array()
var high_map := PackedFloat32Array()
var wood_map := PackedFloat32Array()
var grid_ready := false
var _rows: Array = []
var _mutex := Mutex.new()


func _init(seed_in: int = 4589) -> void:
	seed_value = seed_in
	rng.seed = seed_in
	noise.seed = seed_in
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0075
	noise.fractal_octaves = 4
	detail.seed = seed_in + 17
	detail.frequency = 0.08
	ridge.seed = seed_in + 31
	ridge.frequency = 0.011
	ridge.fractal_octaves = 3
	dunes.seed = seed_in + 47
	dunes.frequency = 0.022
	dunes.fractal_octaves = 2
	wobble.seed = seed_in + 59
	wobble.frequency = 0.012
	woods.seed = seed_in + 73
	woods.frequency = 0.014
	woods.fractal_octaves = 2
	_plan_layout()


# ── 배치 계획 ────────────────────────────────────────

func _polar(a: float, r: float) -> Vector2:
	return Vector2(cos(a), sin(a)) * r


func _plan_layout() -> void:
	var a0 := rng.randf() * TAU
	desert_c = _polar(a0, rng.randf_range(300.0, 335.0))
	desert_r = rng.randf_range(175.0, 200.0)
	high_c = _polar(a0 + PI + rng.randf_range(-0.5, 0.5), rng.randf_range(290.0, 330.0))
	high_r = rng.randf_range(160.0, 185.0)
	# 출발지 옆 작은 못: 처음 낚시를 배우는 곳 (제단 반대쪽)
	_add_lake(_polar(rng.randf_range(-0.9, 0.3), 27.0), 10.5, 2.6, "pond")
	# 섬이 있는 큰 호수: 세 번째 봉화대가 섬에 선다
	var big_a := a0 + PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0) + rng.randf_range(-0.3, 0.3)
	var big := _add_lake(_polar(big_a, rng.randf_range(205.0, 235.0)), rng.randf_range(64.0, 74.0), 6.5, "big")
	var ia := rng.randf() * TAU
	big["island"] = big["c"] + _polar(ia, big["r"] * 0.32)
	big["island_r"] = 13.0
	# 수상비행기가 떠 있는 호수
	var mid_a := big_a + PI * rng.randf_range(0.7, 1.0)
	for k in 20:
		var c := _polar(mid_a + rng.randf_range(-0.4, 0.4), rng.randf_range(150.0, 230.0))
		if _lake_room(c, 46.0) and c.distance_to(desert_c) > desert_r + 50.0:
			_add_lake(c, rng.randf_range(40.0, 46.0), 4.5, "mid")
			break
	# 사막 오아시스
	_add_lake(desert_c + _polar(rng.randf() * TAU, 30.0), 16.0, 2.4, "oasis")
	# 작은 못 몇 개
	var extra := 0
	for k in 60:
		if extra >= 3:
			break
		var c := _polar(rng.randf() * TAU, rng.randf_range(90.0, 420.0))
		var r := rng.randf_range(12.0, 20.0)
		if not _lake_room(c, r) or c.distance_to(desert_c) < desert_r + 20.0 or c.distance_to(high_c) < high_r * 0.6:
			continue
		_add_lake(c, r, 2.8, "pond")
		extra += 1


func _add_lake(c: Vector2, r: float, depth: float, kind: String) -> Dictionary:
	var lake := {"c": c, "r": r, "depth": depth, "kind": kind, "island": Vector2.ZERO, "island_r": 0.0, "id": lakes.size()}
	lakes.append(lake)
	return lake


func _lake_room(c: Vector2, r: float) -> bool:
	if c.length() < START_CLEAR + r + 18.0 or maxf(absf(c.x), absf(c.y)) > HALF - 70.0 - r:
		return false
	for l in lakes:
		if c.distance_to(l["c"]) < r + float(l["r"]) + 45.0:
			return false
	return true


func lake_of_kind(kind: String) -> Dictionary:
	for l in lakes:
		if l["kind"] == kind:
			return l
	return {}


# ── 높이 ─────────────────────────────────────────────

## 해석적 높이와 생물군 무게. x=높이, y=사막, z=바위 언덕, w=숲.
func sample(x: float, z: float) -> Vector4:
	var p := Vector2(x, z)
	var w := wobble.get_noise_2d(x, z)
	var desert := 1.0 - smoothstep(desert_r * 0.68, desert_r * 1.04, p.distance_to(desert_c) + w * 46.0)
	var high := 1.0 - smoothstep(high_r * 0.5, high_r, p.distance_to(high_c) + w * 40.0)
	var h := noise.get_noise_2d(x, z) * 13.0 + detail.get_noise_2d(x, z) * 0.7 + 2.0
	if high > 0.0:
		var r := 1.0 - absf(ridge.get_noise_2d(x, z))
		h += high * (r * r * r * 46.0 + 4.0)
	if desert > 0.0:
		var dn := 1.0 - absf(dunes.get_noise_2d(x * 1.15, z * 0.5))
		var sand := 2.5 + dn * dn * 5.5 + noise.get_noise_2d(x, z) * 3.0
		h = lerpf(h, sand, desert)
	# 호수 밖의 땅은 물 위에 둔다 (물이 없는 웅덩이가 생기지 않게)
	h = maxf(h, WATER_Y + 0.9 + 0.3 * detail.get_noise_2d(x * 0.5, z * 0.5))
	# 출발지 빈터
	var d0 := p.length()
	h = lerpf(1.0, h, smoothstep(8.0, START_CLEAR + 12.0, d0))
	for lake in lakes:
		var c: Vector2 = lake["c"]
		var r: float = lake["r"]
		var dl := p.distance_to(c)
		if dl > r * 2.3 + 10.0:
			continue
		var ang := atan2(z - c.y, x - c.x)
		var rr := r * (1.0 + 0.16 * wobble.get_noise_2d(cos(ang) * 60.0 + float(lake["id"]) * 211.0, sin(ang) * 60.0))
		var dn := dl / rr
		var shore := 1.0 - smoothstep(0.86, 2.0, dn)
		h = lerpf(h, minf(h, WATER_Y + 1.0), shore)
		var bowl := 1.0 - smoothstep(0.22, 1.0, dn)
		h = lerpf(h, minf(h, WATER_Y - float(lake["depth"])), bowl)
		if float(lake["island_r"]) > 0.0:
			var di := p.distance_to(lake["island"])
			var ir: float = lake["island_r"]
			var top := WATER_Y + 1.6 + 2.6 * (1.0 - smoothstep(0.0, ir, di))
			h = lerpf(h, maxf(h, top), 1.0 - smoothstep(ir * 0.85, ir * 1.45, di))
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(HALF - 52.0, HALF - 4.0, edge) * 48.0
	var forest := smoothstep(-0.28, 0.3, woods.get_noise_2d(x, z)) * (1.0 - desert) * (1.0 - high * 0.55)
	return Vector4(h, desert, high, forest)


func height_raw(x: float, z: float) -> float:
	return sample(x, z).x


## 격자를 여러 스레드로 나눠 계산한다. 끝나면 height_at이 격자를 쓴다.
func build_grid() -> void:
	_rows.resize(N)
	var task := WorkerThreadPool.add_group_task(_grid_row, N, -1, true, "terrain grid")
	WorkerThreadPool.wait_for_group_task_completion(task)
	heights = PackedFloat32Array()
	desert_map = PackedFloat32Array()
	high_map = PackedFloat32Array()
	wood_map = PackedFloat32Array()
	for zi in N:
		var row: Array = _rows[zi]
		heights.append_array(row[0])
		desert_map.append_array(row[1])
		high_map.append_array(row[2])
		wood_map.append_array(row[3])
	_rows.clear()
	grid_ready = true


func _grid_row(zi: int) -> void:
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var gs := PackedFloat32Array()
	var ws := PackedFloat32Array()
	hs.resize(N)
	ds.resize(N)
	gs.resize(N)
	ws.resize(N)
	var z := float(zi * STEP - HALF)
	for xi in N:
		var s := sample(float(xi * STEP - HALF), z)
		hs[xi] = s.x
		ds[xi] = s.y
		gs[xi] = s.z
		ws[xi] = s.w
	_mutex.lock()
	_rows[zi] = [hs, ds, gs, ws]
	_mutex.unlock()


func _grid_index(x: float, z: float) -> Vector3:
	var gx := clampf((x + HALF) / STEP, 0.0, N - 1.001)
	var gz := clampf((z + HALF) / STEP, 0.0, N - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	return Vector3(iz * N + ix, gx - ix, gz - iz)


## 렌더링 메시와 같은 대각선으로 나눈 삼각형 위의 높이.
func height_at(x: float, z: float) -> float:
	if not grid_ready:
		return height_raw(x, z)
	var g := _grid_index(x, z)
	var i := int(g.x)
	var fx := g.y
	var fz := g.z
	if fx + fz <= 1.0:
		var h00 := heights[i]
		return h00 + (heights[i + 1] - h00) * fx + (heights[i + N] - h00) * fz
	var h11 := heights[i + N + 1]
	return h11 + (heights[i + N] - h11) * (1.0 - fx) + (heights[i + 1] - h11) * (1.0 - fz)


func _bilinear(arr: PackedFloat32Array, x: float, z: float) -> float:
	var g := _grid_index(x, z)
	var i := int(g.x)
	var top := lerpf(arr[i], arr[i + 1], g.y)
	var bottom := lerpf(arr[i + N], arr[i + N + 1], g.y)
	return lerpf(top, bottom, g.z)


func desert_at(x: float, z: float) -> float:
	return _bilinear(desert_map, x, z) if grid_ready else sample(x, z).y


func high_at(x: float, z: float) -> float:
	return _bilinear(high_map, x, z) if grid_ready else sample(x, z).z


func forest_at(x: float, z: float) -> float:
	return _bilinear(wood_map, x, z) if grid_ready else sample(x, z).w


func normal_at(x: float, z: float) -> Vector3:
	var hx := height_at(x + 1.0, z) - height_at(x - 1.0, z)
	var hz := height_at(x, z + 1.0) - height_at(x, z - 1.0)
	return Vector3(-hx, 2.0, -hz).normalized()


func inside(x: float, z: float, margin: float = 6.0) -> bool:
	return absf(x) < HALF - margin and absf(z) < HALF - margin


func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < WATER_Y


func lake_at(x: float, z: float) -> Dictionary:
	var p := Vector2(x, z)
	for l in lakes:
		if p.distance_to(l["c"]) < float(l["r"]) * 1.5:
			return l
	return {}


## 이름이 붙은 장소. 지도와 알림에 쓴다.
func region_name(x: float, z: float) -> String:
	if is_water(x, z):
		return "호수"
	if desert_at(x, z) > 0.5:
		return "붉은 모래 사막"
	if high_at(x, z) > 0.5:
		return "바위 언덕"
	if Vector2(x, z).length() < 40.0:
		return "불씨 야영지"
	if forest_at(x, z) > 0.45:
		return "깊은 숲"
	return "풀밭"


# ── 색 ───────────────────────────────────────────────

func ground_color(h: float, up: float, desert: float, high: float, forest: float, salt: float) -> Color:
	var jitter := fmod(absf(sin(salt * 12.9898) * 43758.5), 1.0)
	var moss := Color(0.135, 0.226, 0.085)
	var meadow := Color(0.29, 0.38, 0.105)
	var dry := Color(0.47, 0.41, 0.14)
	var c := meadow.lerp(dry, clampf(jitter * 0.6 - 0.15, 0.0, 1.0))
	c = c.lerp(moss, clampf(forest * 1.3, 0.0, 1.0))
	c = c.lerp(Color(0.21, 0.28, 0.17), clampf(forest - 0.6, 0.0, 1.0) * 1.2)
	var sand := Color(0.74, 0.395, 0.16).lerp(Color(0.86, 0.51, 0.235), jitter)
	c = c.lerp(sand, smoothstep(0.25, 0.75, desert))
	var stone := Color(0.47, 0.45, 0.42).lerp(Color(0.38, 0.37, 0.36), jitter)
	c = c.lerp(stone, smoothstep(0.3, 0.9, high) * clampf((h - 4.0) / 10.0, 0.0, 1.0))
	if h > 26.0:
		c = c.lerp(Color(0.86, 0.88, 0.9), smoothstep(26.0, 34.0, h) * clampf(up * 1.4 - 0.4, 0.0, 1.0))
	if h < WATER_Y + 0.8:
		c = c.lerp(Color(0.56, 0.5, 0.37), clampf((WATER_Y + 0.8 - h) / 0.8, 0.0, 1.0))
	if h < WATER_Y - 0.4:
		c = c.lerp(Color(0.33, 0.33, 0.27), clampf((WATER_Y - 0.4 - h) / 2.0, 0.0, 1.0))
	c = c.lerp(stone, clampf((0.8 - up) * 4.0, 0.0, 1.0) * (1.0 - desert * 0.7))
	return c.lightened(jitter * 0.035)


# ── 메시와 충돌 ──────────────────────────────────────

## 같은 꼭짓점은 색과 법선도 공유한다. 이웃 덩어리와 상세도가 달라도
## 원본 2m 격자로 경사를 구하므로 경계의 음영이 이어진다.
func chunk_arrays(cx: int, cz: int, cells: int, skirt: bool = false) -> Array:
	var per := CHUNK / STEP
	var stride := per / cells
	var width := cells + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	for j in width:
		var zi := cz * per + j * stride
		for i in width:
			var xi := cx * per + i * stride
			var k := zi * N + xi
			var dx := heights[maxi(0, xi - 1) + zi * N] - heights[mini(N - 1, xi + 1) + zi * N]
			var dz := heights[maxi(0, zi - 1) * N + xi] - heights[mini(N - 1, zi + 1) * N + xi]
			var n := Vector3(dx, STEP * 2, dz).normalized()
			var point := Vector3(xi * STEP - HALF, heights[k], zi * STEP - HALF)
			var col := ground_color(point.y, n.y, desert_map[k], high_map[k], wood_map[k], point.x * 0.37 + point.z * 0.71)
			col.a = desert_map[k]
			verts.append(point)
			norms.append(n)
			cols.append(col)
			if i < cells and j < cells:
				var a := j * width + i
				indices.append_array([a, a + 1, a + width, a + 1, a + width + 1, a + width])
	if skirt:
		# 거친 외곽 메시와 가까운 메시 사이의 틈을 가린다.
		var rim := PackedInt32Array()
		for i in cells:
			rim.append(i)
		for i in cells:
			rim.append(i * width + cells)
		for i in cells:
			rim.append(width * width - 1 - i)
		for i in cells:
			rim.append((cells - i) * width)
		var start := verts.size()
		for i in rim.size():
			var a := rim[i]
			var j := (i + 1) % rim.size()
			verts.append(verts[a] + Vector3.DOWN * 4.0)
			norms.append(norms[a])
			cols.append(cols[a])
			indices.append_array([a, rim[j], start + i, rim[j], start + j, start + i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = indices
	return arr


func build_shape() -> HeightMapShape3D:
	var shape := HeightMapShape3D.new()
	shape.map_width = N
	shape.map_depth = N
	shape.map_data = heights
	return shape


## 지도 그림: 지형 격자를 보간하고 높이에 따라 언덕 그늘을 넣는다.
## HUD는 1536px 원본을 캐시해 미니맵 확대에서도 해안선이 깨지지 않는다.
func map_image(px: int = 512) -> Image:
	# 2.17: 1536px 지도를 픽셀마다 GDScript로 그리면 10초 가까이 걸려 로딩이 길어졌다(2.16 동료판).
	# 지형은 어차피 2m 격자(N×N)를 보간한 것이므로, 격자 점마다 색을 한 번 구한 뒤 엔진(C++)의
	# 3차 보간으로 키운다. 해안선은 계단 없이 부드럽고, 시간은 1초 안쪽이다.
	if not grid_ready:
		build_grid()
	var data := PackedByteArray()
	data.resize(N * N * 3)
	for zi in N:
		var z := float(zi * STEP - HALF)
		var up := maxi(0, zi - 1) * N
		var down := mini(N - 1, zi + 1) * N
		for xi in N:
			var i := zi * N + xi
			var h := heights[i]
			var col: Color
			if h < WATER_Y:
				var deep := clampf((WATER_Y - h) / 6.0, 0.0, 1.0)
				col = Color(0.36, 0.6, 0.66).lerp(Color(0.12, 0.3, 0.42), deep)
			else:
				var hx := heights[zi * N + mini(N - 1, xi + 1)] - heights[zi * N + maxi(0, xi - 1)]
				var hz := heights[down + xi] - heights[up + xi]
				var shade := clampf(1.0 - (hx + hz) * 0.12, 0.6, 1.25)
				var x := float(xi * STEP - HALF)
				col = ground_color(h, 1.0, desert_map[i], high_map[i], wood_map[i], x * 0.37 + z * 0.71)
				col = Color(col.r * shade, col.g * shade, col.b * shade)
			data[i * 3] = clampi(int(col.r * 255.0 + 0.5), 0, 255)
			data[i * 3 + 1] = clampi(int(col.g * 255.0 + 0.5), 0, 255)
			data[i * 3 + 2] = clampi(int(col.b * 255.0 + 0.5), 0, 255)
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RGB8, data)
	if px != N:
		img.resize(px, px, Image.INTERPOLATE_CUBIC)
	return img


# ── 배치 도우미 ──────────────────────────────────────

## 조건에 맞는 마른 땅. 실패하면 Vector3.INF
func random_land(r: RandomNumberGenerator, center: Vector2, min_r: float, max_r: float, accept: Callable = Callable(), tries: int = 60) -> Vector3:
	for k in tries:
		var p := center + _polar(r.randf() * TAU, r.randf_range(min_r, max_r))
		if not inside(p.x, p.y, 40.0):
			continue
		var h := height_at(p.x, p.y)
		if h < WATER_Y + 0.5:
			continue
		var v := Vector3(p.x, h, p.y)
		if accept.is_valid() and not accept.call(v):
			continue
		return v
	return Vector3.INF


## 고리 안에서 가장 높은 곳. 사막과 물은 피한다.
func highest_in_ring(min_r: float, max_r: float, avoid_desert: bool = true) -> Vector3:
	var best := Vector3(0, -1000, 0)
	for s in 900:
		var a := float(s) / 900.0 * TAU * 7.0
		var r := lerpf(min_r, max_r, fmod(float(s) * 0.6180339, 1.0))
		var x := cos(a) * r
		var z := sin(a) * r
		if avoid_desert and desert_at(x, z) > 0.2:
			continue
		var h := height_at(x, z)
		if h > best.y and normal_at(x, z).y > 0.8:
			best = Vector3(x, h, z)
	return best
