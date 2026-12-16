extends StaticBody3D
## 야영지의 작업대. 가까이에서 C(또는 E)를 누르면 작업대 전용 제작(화승총, 화약, 탄환)까지 할 수 있다.

func _ready() -> void:
	add_to_group("workbench")
	var st := Shapes.begin()
	var wood := Color(0.48, 0.34, 0.21)
	Shapes.box(st, Vector3(1.8, 0.12, 0.85), Shapes.xf(Vector3(0, 0.86, 0)), wood)
	Shapes.box(st, Vector3(1.7, 0.04, 0.8), Shapes.xf(Vector3(0, 0.93, 0)), wood.lightened(0.08))
	for x in [-0.78, 0.78]:
		for z in [-0.32, 0.32]:
			Shapes.box(st, Vector3(0.12, 0.84, 0.12), Shapes.xf(Vector3(x, 0.42, z)), wood.darkened(0.15))
	Shapes.box(st, Vector3(1.5, 0.06, 0.6), Shapes.xf(Vector3(0, 0.28, 0)), wood.darkened(0.1))
	# 위에 놓인 것: 돌 모루, 도끼, 가죽 끈 뭉치
	Shapes.rock(st, 0.2, Shapes.xf(Vector3(-0.5, 1.02, 0.05)), Color(0.45, 0.45, 0.46), 2.2, 0.2)
	Shapes.stick(st, Vector3(0.15, 0.96, -0.2), Vector3(0.65, 0.97, 0.1), 0.02, 0.018, Color(0.5, 0.36, 0.22))
	Shapes.box(st, Vector3(0.08, 0.12, 0.16), Shapes.xf(Vector3(0.66, 0.99, 0.1), Vector3(0, 0.5, 0)), Color(0.45, 0.45, 0.47))
	Shapes.cyl(st, 0.09, 0.09, 0.07, Shapes.xf(Vector3(0.2, 0.97, 0.22)), Color(0.6, 0.5, 0.32), 8)
	Shapes.box(st, Vector3(0.5, 0.03, 0.35), Shapes.xf(Vector3(-0.1, 0.27, 0.05), Vector3(0, 0.3, 0)), Color(0.55, 0.42, 0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = Shapes.finish(st)
	mi.material_override = Shapes.material(0.9)
	add_child(mi)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.8, 0.95, 0.85)
	col.shape = shape
	col.position.y = 0.48
	add_child(col)


func describe() -> String:
	return "작업대"


func actions() -> Array[String]:
	return [Controls.hint("use", "제작하기 (화승총·화약·탄환은 여기서만)")]
