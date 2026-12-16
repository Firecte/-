class_name Shapes
extends RefCounted
## 낮은 다각형 모형을 꼭짓점 색으로 합쳐 만드는 도우미.
## 줍는 물건, 채집물, 짐승, 새, 탈것, 유적이 함께 쓴다. 면마다 법선을 따로 줘서 각진 느낌을 살린다.

static var _mats := {}


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool) -> ArrayMesh:
	return st.commit()


## 꼭짓점 색을 바탕색으로 쓰는 재질. 거칠기별로 하나씩 나눠 쓴다.
static func material(rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%0.2f/%0.2f" % [rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


static func xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scale), pos)


## 기본 도형을 변환해 붙인다. flat이면 면 법선을 쓴다.
static func add(st: SurfaceTool, mesh: PrimitiveMesh, t: Transform3D, col: Color, flat: bool = true) -> void:
	var arr := mesh.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var nb := t.basis.inverse().transposed()
	var count := idx.size() if idx.size() > 0 else v.size()
	var k := 0
	while k + 2 < count:
		var ia := idx[k] if idx.size() > 0 else k
		var ib := idx[k + 1] if idx.size() > 0 else k + 1
		var ic := idx[k + 2] if idx.size() > 0 else k + 2
		var a := t * v[ia]
		var b := t * v[ib]
		var c := t * v[ic]
		if flat:
			var fn := (c - a).cross(b - a)
			var ref := (nb * (n[ia] + n[ib] + n[ic]))
			if fn.dot(ref) < 0.0:
				fn = -fn
			fn = fn.normalized() if fn.length_squared() > 1e-12 else ref.normalized()
			for p in [a, b, c]:
				st.set_color(col)
				st.set_normal(fn)
				st.add_vertex(p)
		else:
			for pair in [[a, ia], [b, ib], [c, ic]]:
				st.set_color(col)
				st.set_normal((nb * n[pair[1]]).normalized())
				st.add_vertex(pair[0])
		k += 3


static func box(st: SurfaceTool, size: Vector3, t: Transform3D, col: Color) -> void:
	var m := BoxMesh.new()
	m.size = size
	add(st, m, t, col)


static func cyl(st: SurfaceTool, top: float, bottom: float, height: float, t: Transform3D, col: Color, sides: int = 7) -> void:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	add(st, m, t, col)


static func ball(st: SurfaceTool, radius: float, t: Transform3D, col: Color, sides: int = 7, rings: int = 4, smooth: bool = false) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = sides
	m.rings = rings
	add(st, m, t, col, not smooth)


## 울퉁불퉁한 바위. 같은 자리의 꼭짓점은 같은 만큼 밀려서 틈이 생기지 않는다.
static func rock(st: SurfaceTool, radius: float, t: Transform3D, col: Color, seed_v: float, rough: float = 0.28, flat_bottom: float = 0.45, sides: int = 8, rings: int = 5) -> void:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = sides
	m.rings = rings
	var arr := m.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in v.size():
		var d := v[i].normalized() if v[i].length() > 0.0001 else Vector3.UP
		var bump := sin(d.x * 5.1 + seed_v) * sin(d.y * 4.3 + seed_v * 1.7) * sin(d.z * 6.2 + seed_v * 0.3)
		bump += 0.5 * sin(d.x * 11.0 - seed_v * 2.1) * sin(d.z * 9.0 + seed_v)
		var p := d * radius * (1.0 + rough * bump)
		p.y = maxf(p.y, -radius * flat_bottom)
		v[i] = p
	var k := 0
	while k + 2 < idx.size():
		var a := t * v[idx[k]]
		var b := t * v[idx[k + 1]]
		var c := t * v[idx[k + 2]]
		var fn := (c - a).cross(b - a)
		var center := t * Vector3.ZERO
		if fn.dot((a + b + c) / 3.0 - center) < 0.0:
			fn = -fn
		if fn.length_squared() > 1e-12:
			fn = fn.normalized()
			var shade := col.darkened(0.08 * (1.0 - fn.y))
			for p in [a, b, c]:
				st.set_color(shade)
				st.set_normal(fn)
				st.add_vertex(p)
		k += 3


## 두 점을 잇는 막대. 뼈대, 갈대, 다리, 날개깃에 쓴다.
static func stick(st: SurfaceTool, a: Vector3, b: Vector3, r_a: float, r_b: float, col: Color, sides: int = 5) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.0001:
		return
	var up := dir / length
	var side := up.cross(Vector3.FORWARD if absf(up.y) > 0.9 else Vector3.UP).normalized()
	var fwd := side.cross(up).normalized()
	var basis := Basis(side, up, fwd)
	cyl(st, r_b, r_a, length, Transform3D(basis, (a + b) * 0.5), col, sides)


## 평평한 다각형 판(나뭇잎, 지느러미, 깃털). 양면.
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for face in [[a, b, c, n], [a, c, d, n], [a, c, b, -n], [a, d, c, -n]]:
		for i in 3:
			st.set_color(col)
			st.set_normal(face[3])
			st.add_vertex(face[i])
