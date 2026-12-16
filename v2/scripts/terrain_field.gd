class_name TerrainField
extends RefCounted
## 블록이 아닌 매끈한 높이 지형. 1.x의 복셀 대신 낮은 폴리곤 숲을 만든다.

const SIZE := 256
const HALF := SIZE / 2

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
	var rim := smoothstep(HALF - 24.0, HALF - 2.0, maxf(absf(x), absf(z)))
	return lerpf(1.0, h, calm) + rim * 18.0


func inside(x: float, z: float, margin: float = 6.0) -> bool:
	return absf(x) < HALF - margin and absf(z) < HALF - margin


func build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2
	for zi in range(-HALF, HALF, step):
		for xi in range(-HALF, HALF, step):
			var corners := [
				Vector3(xi, 0, zi), Vector3(xi + step, 0, zi),
				Vector3(xi, 0, zi + step), Vector3(xi + step, 0, zi + step),
			]
			for c in corners:
				c.y = height_at(c.x, c.z)
			for tri in [[0, 1, 2], [1, 3, 2]]:
				var a: Vector3 = corners[tri[0]]
				var b: Vector3 = corners[tri[1]]
				var c2: Vector3 = corners[tri[2]]
				var n := (b - a).cross(c2 - a).normalized()
				if n.y < 0:
					n = -n
				var col := _ground_color((a.y + b.y + c2.y) / 3.0, n.y, a.x + a.z)
				for v in [a, b, c2]:
					st.set_color(col)
					st.set_normal(n)
					st.add_vertex(v)
	st.index()
	return st.commit()


func _ground_color(h: float, up: float, salt: float) -> Color:
	var moss := Color(0.23, 0.36, 0.22)
	var ash := Color(0.33, 0.30, 0.27)
	var rock := Color(0.42, 0.40, 0.38)
	var c := moss.lerp(ash, clampf((h - 6.0) / 10.0, 0.0, 1.0))
	c = c.lerp(rock, clampf((0.85 - up) * 4.0, 0.0, 1.0))
	var jitter := fmod(absf(sin(salt * 12.9898) * 43758.5), 1.0) * 0.05
	return c.lightened(jitter)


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
