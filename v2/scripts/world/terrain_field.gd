class_name TerrainField
extends RefCounted
## 블록이 아닌 매끈한 높이 지형. 1.x의 복셀 대신 각진 저폴리 숲과 호수를 만든다.

const SIZE := 256
const HALF := SIZE / 2
const WATER_Y := -3.8
const STEP := 2
## 출발지 가까이에 낚시를 배울 작은 못을 판다.
const POND := Vector2(17.0, -15.0)

var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()


func _init(seed_value: int = 4589) -> void:
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	detail.seed = seed_value + 17
	detail.frequency = 0.08


func height_at(x: float, z: float) -> float:
	var h := noise.get_noise_2d(x, z) * 16.0 + detail.get_noise_2d(x, z) * 0.8
	# 출발지 주변은 평평한 빈터로 만든다.
	var calm := smoothstep(6.0, 22.0, Vector2(x, z).length())
	h = lerpf(1.0, h, calm)
	# 호수: 둘레 땅을 물가 높이로 완만하게 낮춘 뒤 가운데를 그릇처럼 판다.
	# 비탈을 35° 안팎으로 두어 물에 빠져도 걸어 나올 수 있다. (낮추기만 하고 높이지는 않는다)
	var d := Vector2(x, z).distance_to(POND)
	var shore := 1.0 - smoothstep(9.0, 24.0, d)
	h = lerpf(h, minf(h, WATER_Y + 1.2), shore)
	var bowl := 1.0 - smoothstep(2.5, 11.0, d)
	h = lerpf(h, minf(h, WATER_Y - 2.6), bowl)
	var rim := smoothstep(HALF - 24.0, HALF - 2.0, maxf(absf(x), absf(z)))
	return h + rim * 18.0


func inside(x: float, z: float, margin: float = 6.0) -> bool:
	return absf(x) < HALF - margin and absf(z) < HALF - margin


func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < WATER_Y


func build_mesh() -> ArrayMesh:
	var n := SIZE / STEP + 1
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for zi in n:
		for xi in n:
			heights[zi * n + xi] = height_at(xi * STEP - HALF, zi * STEP - HALF)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zi in n - 1:
		for xi in n - 1:
			var x0 := float(xi * STEP - HALF)
			var z0 := float(zi * STEP - HALF)
			var a := Vector3(x0, heights[zi * n + xi], z0)
			var b := Vector3(x0 + STEP, heights[zi * n + xi + 1], z0)
			var c := Vector3(x0, heights[(zi + 1) * n + xi], z0 + STEP)
			var d := Vector3(x0 + STEP, heights[(zi + 1) * n + xi + 1], z0 + STEP)
			_tri(st, a, b, c)
			_tri(st, b, d, c)
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.y < 0.0:
		n = -n
	var col := _ground_color((a.y + b.y + c.y) / 3.0, n.y, a.x * 0.37 + a.z * 0.71)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)


func _ground_color(h: float, up: float, salt: float) -> Color:
	var moss := Color(0.26, 0.36, 0.2)
	var meadow := Color(0.4, 0.42, 0.22)
	var ash := Color(0.36, 0.3, 0.26)
	var rock := Color(0.44, 0.42, 0.4)
	var sand := Color(0.52, 0.46, 0.34)
	var jitter := fmod(absf(sin(salt * 12.9898) * 43758.5), 1.0)
	var c := moss.lerp(meadow, jitter * 0.5)
	c = c.lerp(ash, clampf((h - 7.0) / 9.0, 0.0, 1.0))
	if h < WATER_Y + 0.9:
		c = c.lerp(sand, clampf((WATER_Y + 0.9 - h) / 0.9, 0.0, 1.0))
	c = c.lerp(rock, clampf((0.82 - up) * 4.0, 0.0, 1.0))
	return c.lightened(jitter * 0.04)


func build_shape() -> HeightMapShape3D:
	var shape := HeightMapShape3D.new()
	var n := SIZE + 1
	shape.map_width = n
	shape.map_depth = n
	var data := PackedFloat32Array()
	data.resize(n * n)
	for zi in n:
		for xi in n:
			data[zi * n + xi] = height_at(xi - HALF, zi - HALF)
	shape.map_data = data
	return shape


## 산마루. 봉화대를 세울 곳으로 구역마다 가장 높은 지점을 찾는다.
func high_points(count: int, min_radius: float, max_radius: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in count:
		var best := Vector3(0, -1000, 0)
		var a0 := float(k) / count * TAU
		for s in 220:
			var a := a0 + (float(s % 20) / 20.0) * (TAU / count) * 0.8
			var r := lerpf(min_radius, max_radius, float(s / 20) / 11.0)
			var x := cos(a) * r
			var z := sin(a) * r
			var h := height_at(x, z)
			if h > best.y:
				best = Vector3(x, h, z)
		out.append(best)
	return out
