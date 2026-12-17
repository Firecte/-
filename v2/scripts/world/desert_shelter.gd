class_name DesertShelter
extends RefCounted
## 사방이 열린 천막. 네 모서리만 막아서 달려서 들어올 수 있다.

static func build(field: TerrainField, at: Vector3) -> Node3D:
	var root := StaticBody3D.new()
	root.name = "DesertShelter"
	root.position = at
	var st := Shapes.begin()
	var timber := Color("593827")
	var rope := Color("ebc28b")
	var canvas := Color("ffdf9f")
	var trim := Color("137582")
	var r := DesertRules.CANOPY
	for x in [-r, r]:
		for z in [-r, r]:
			var foot := Vector3(x, field.height_at(at.x + x, at.z + z) - at.y - 0.12, z)
			var top := Vector3(x, 3.5, z)
			Shapes.stick(st, foot, top, 0.14, 0.10, timber, 8)
			_solid(root, (foot + top) * 0.5, Vector3(0.24, top.y - foot.y, 0.24))
			for h in [0.32, 0.46, 0.6]:
				Shapes.cyl(st, 0.135, 0.135, 0.09, Shapes.xf(top - Vector3.UP * h), rope, 8)
		Shapes.box(st, Vector3(0.16, 0.16, r * 2 + 0.55), Shapes.xf(Vector3(x, 3.1, 0)), timber)
	# 두 겹 색띠가 있는 경사진 지붕과 멀리서도 보이는 깃발
	for side in [-1, 1]:
		var rot := Vector3(0, 0, -side * 0.26)
		var mid := Vector3(side * 1.84, 3.63, 0)
		Shapes.box(st, Vector3(3.86, 0.11, 7.8), Shapes.xf(mid, rot), canvas)
		_solid(root, mid, Vector3(3.86, 0.11, 7.8), rot)
		for z in [-3.6, -3.15, 3.15, 3.6]:
			Shapes.box(st, Vector3(3.87, 0.13, 0.2), Shapes.xf(mid + Vector3(0, 0, z), rot), trim)
		Shapes.box(st, Vector3(0.12, 0.39, 7.8), Shapes.xf(Vector3(side * 3.65, 2.98, 0)), trim)
		Shapes.box(st, Vector3(0.13, 0.07, 7.81), Shapes.xf(Vector3(side * 3.65, 2.82, 0)), rope)
		Shapes.box(st, Vector3(7.3, 0.14, 0.15), Shapes.xf(Vector3(0, 3.09, r * side)), timber)
	Shapes.stick(st, Vector3(-r, 3, r), Vector3(-r, 6.35, r), 0.09, 0.06, timber)
	Shapes.box(st, Vector3(2.2, 1.1, 0.05), Shapes.xf(Vector3(-r + 1.1, 5.68, r)), trim)
	Shapes.box(st, Vector3(0.25, 1.1, 0.06), Shapes.xf(Vector3(-r + 0.38, 5.68, r)), canvas)
	var mesh := MeshInstance3D.new()
	mesh.mesh = Shapes.finish(st)
	mesh.material_override = Shapes.material(0.95)
	root.add_child(mesh)
	return root


static func _solid(root: StaticBody3D, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	col.rotation = rot
	root.add_child(col)
