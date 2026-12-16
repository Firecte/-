extends StaticBody3D
## 불지기 제단. 미니게임에서 모은 불씨석으로 등불과 도구를 강화한다.

var gem: MeshInstance3D
var gem_mat: StandardMaterial3D
var light: OmniLight3D
var orbit: Node3D
var rune_mat: ShaderMaterial
var t := 0.0


func _ready() -> void:
	add_to_group("altar")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.47, 0.44)
	stone.roughness = 1.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.36, 0.34, 0.33)
	dark.roughness = 1.0
	# 두 단의 낮은 돌 단. 아래 단은 비탈에서도 뜨지 않도록 땅속까지 내려간다.
	_box(Vector3(3.2, 0.6, 2.3), Vector3(0, -0.18, 0), dark)
	_box(Vector3(2.6, 0.12, 1.8), Vector3(0, 0.18, 0), stone)
	# 룬이 새겨진 제단 몸돌과 윗돌
	var rune := ShaderMaterial.new()
	rune.shader = load("res://shaders/rune_stone.gdshader")
	rune.set_shader_parameter("stone", Color(0.52, 0.48, 0.45))
	rune.set_shader_parameter("rune", Color(1.0, 0.5, 0.2))
	rune.set_shader_parameter("cylindrical", false)
	rune.set_shader_parameter("cells", Vector2(2.6, 2.4))
	rune.set_shader_parameter("y_min", -0.25)
	rune.set_shader_parameter("y_max", 0.25)
	rune_mat = rune
	_box(Vector3(1.6, 0.8, 0.85), Vector3(0, 0.64, 0), rune)
	_box(Vector3(1.95, 0.14, 1.05), Vector3(0, 1.11, 0), stone)
	_box(Vector3(0.9, 0.06, 0.6), Vector3(0, 1.21, 0), dark)
	# 앞쪽 두 모서리의 화로 기둥
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.5, 0.33, 0.2)
	bronze.metallic = 0.5
	bronze.roughness = 0.45
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.12
		pm.bottom_radius = 0.17
		pm.height = 0.85
		pm.radial_segments = 8
		pillar.mesh = pm
		pillar.position = Vector3(side * 1.05, 0.66, 0.55)
		pillar.material_override = stone
		add_child(pillar)
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.2
		bm.bottom_radius = 0.1
		bm.height = 0.14
		bm.radial_segments = 10
		bowl.mesh = bm
		bowl.position = Vector3(side * 1.05, 1.15, 0.55)
		bowl.material_override = bronze
		add_child(bowl)
		var coal := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.15
		cm.height = 0.12
		coal.mesh = cm
		coal.position = Vector3(side * 1.05, 1.22, 0.55)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.15, 0.05, 0.02)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.35, 0.08)
		cmat.emission_energy_multiplier = 2.0
		coal.material_override = cmat
		add_child(coal)
		var f := Fx.flame(0.3)
		f.position = Vector3(side * 1.05, 1.27, 0.55)
		add_child(f)
	# 떠 있는 불씨석: 위아래로 긴 팔면체와 그 둘레를 도는 작은 돌 셋
	gem = MeshInstance3D.new()
	gem.mesh = _octahedron(0.2, 0.34)
	gem.position.y = 1.75
	gem_mat = StandardMaterial3D.new()
	gem_mat.albedo_color = Color(0.9, 0.3, 0.15)
	gem_mat.emission_enabled = true
	gem_mat.emission = Color(1.0, 0.4, 0.15)
	gem_mat.emission_energy_multiplier = 3.0
	gem_mat.roughness = 0.25
	gem.material_override = gem_mat
	add_child(gem)
	orbit = Node3D.new()
	orbit.position.y = 1.75
	add_child(orbit)
	for i in 3:
		var bit := MeshInstance3D.new()
		bit.mesh = _octahedron(0.05, 0.08)
		bit.material_override = gem_mat
		var a := float(i) / 3.0 * TAU
		bit.position = Vector3(cos(a) * 0.42, 0.0, sin(a) * 0.42)
		orbit.add_child(bit)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.25)
	light.position.y = 1.8
	light.omni_range = 5.0
	light.light_energy = 1.4
	add_child(light)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.95, 2.0, 1.05)
	col.shape = shape
	col.position.y = 1.0
	add_child(col)
	for side in [-1.0, 1.0]:
		var pc := CollisionShape3D.new()
		var ps := CylinderShape3D.new()
		ps.radius = 0.2
		ps.height = 1.4
		pc.shape = ps
		pc.position = Vector3(side * 1.05, 0.7, 0.55)
		add_child(pc)


func _box(size_v: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_v
	mi.mesh = bm
	mi.position = at
	mi.material_override = m
	add_child(mi)
	return mi


## 위아래로 긴 팔면체(보석 모양). 면마다 평평한 음영.
static func _octahedron(r: float, h: float) -> ArrayMesh:
	var top := Vector3(0, h, 0)
	var bottom := Vector3(0, -h, 0)
	var ring: Array[Vector3] = []
	for i in 6:
		var a := float(i) / 6.0 * TAU
		ring.append(Vector3(cos(a) * r, 0, sin(a) * r))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := ring[i]
		var b := ring[(i + 1) % 6]
		# Godot는 시계 방향을 앞면으로 본다.
		st.add_vertex(top)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(bottom)
		st.add_vertex(b)
		st.add_vertex(a)
	st.generate_normals()
	return st.commit()


func _process(delta: float) -> void:
	t += delta
	gem.rotation.y += delta * 0.8
	gem.position.y = 1.7 + sin(t * 1.6) * 0.08
	gem_mat.emission_energy_multiplier = 2.6 + sin(t * 3.0) * 0.8
	orbit.rotation.y -= delta * 1.4
	orbit.position.y = gem.position.y
	rune_mat.set_shader_parameter("glow", 0.9 + 0.4 * sin(t * 2.0))


func describe() -> String:
	return "불지기 제단"


func actions() -> Array[String]:
	return ["E  불씨석으로 등불 강화하기"]
