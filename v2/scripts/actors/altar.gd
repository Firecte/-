extends StaticBody3D
## 불지기 제단. 미니게임에서 모은 불씨석으로 등불과 도구를 강화한다.

var gem: MeshInstance3D
var gem_mat: StandardMaterial3D
var light: OmniLight3D
var t := 0.0


func _ready() -> void:
	add_to_group("altar")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.47, 0.44)
	stone.roughness = 1.0
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.8, 0.9, 1.0)
	slab.mesh = sm
	slab.position.y = 0.45
	slab.material_override = stone
	add_child(slab)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(2.1, 0.16, 1.25)
	top.mesh = tm
	top.position.y = 0.98
	top.material_override = stone
	add_child(top)
	for side in [-1.0, 1.0]:
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.2
		bm.bottom_radius = 0.12
		bm.height = 0.14
		bowl.mesh = bm
		bowl.position = Vector3(side * 0.7, 1.13, 0.1)
		var bronze := StandardMaterial3D.new()
		bronze.albedo_color = Color(0.5, 0.33, 0.2)
		bronze.metallic = 0.5
		bowl.material_override = bronze
		add_child(bowl)
		var f := Fx.flame(0.35)
		f.position = Vector3(side * 0.7, 1.2, 0.1)
		add_child(f)
	gem = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.22
	gm.height = 0.44
	gm.radial_segments = 6
	gm.rings = 3
	gem.mesh = gm
	gem.position.y = 1.7
	gem_mat = StandardMaterial3D.new()
	gem_mat.albedo_color = Color(0.9, 0.3, 0.15)
	gem_mat.emission_enabled = true
	gem_mat.emission = Color(1.0, 0.4, 0.15)
	gem_mat.emission_energy_multiplier = 3.0
	gem.material_override = gem_mat
	add_child(gem)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.25)
	light.position.y = 1.8
	light.omni_range = 5.0
	light.light_energy = 1.4
	add_child(light)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.1, 2.0, 1.25)
	col.shape = shape
	col.position.y = 1.0
	add_child(col)


func _process(delta: float) -> void:
	t += delta
	gem.rotation.y += delta * 0.8
	gem.position.y = 1.7 + sin(t * 1.6) * 0.08
	gem_mat.emission_energy_multiplier = 2.6 + sin(t * 3.0) * 0.8


func describe() -> String:
	return "불지기 제단"


func actions() -> Array[String]:
	return ["E  불씨석으로 등불 강화하기"]
