extends StaticBody3D
## 빛나는 균열. 땅속 불씨석의 열기가 갈라진 틈으로 새어 나온다.

var t := 0.0
var glow_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("dig_site")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.18, 0.13, 0.1)
	soil.roughness = 1.0
	glow_mat = StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.45, 0.15)
	var mound := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.75
	mm.bottom_radius = 1.0
	mm.height = 0.12
	mm.radial_segments = 9
	mound.mesh = mm
	mound.position.y = 0.04
	mound.material_override = soil
	add_child(mound)
	for i in 6:
		var a := rng.randf() * TAU
		var crack := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.05, 0.02, rng.randf_range(0.35, 0.75))
		crack.mesh = cm
		crack.material_override = glow_mat
		crack.position = Vector3(cos(a) * 0.25, 0.105, sin(a) * 0.25)
		crack.rotation.y = -a + PI * 0.5 + rng.randf_range(-0.4, 0.4)
		add_child(crack)
	var embers := Fx.sparks(0.5)
	embers.amount = 6
	embers.position.y = 0.1
	add_child(embers)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.9
	shape.height = 0.3
	col.shape = shape
	col.position.y = 0.1
	add_child(col)


func _process(delta: float) -> void:
	t += delta
	var pulse := 0.6 + 0.4 * sin(t * 2.2)
	glow_mat.albedo_color = Color(1.0, 0.35 + 0.2 * pulse, 0.1) * (0.7 + 0.5 * pulse)


func describe() -> String:
	return "빛나는 균열"


func actions() -> Array[String]:
	return ["E  땅을 파서 불씨석 찾기"]
