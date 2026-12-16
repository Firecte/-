extends StaticBody3D
## 봉화대. 높은 언덕 위 돌기둥에 불씨를 나눠 주면 영원히 타오른다.
## 밝힌 봉화대는 꺼지지 않는 모닥불이자 숲 전체의 불씨 소모를 줄여 준다.

var lit := false
var world: Node
var index := 0
var flame: GPUParticles3D
var sparks: GPUParticles3D
var light: OmniLight3D
var rune_mat: StandardMaterial3D
var pillar_mat: ShaderMaterial
var bowl_core: MeshInstance3D
var crackle: AudioStreamPlayer3D
var t := 0.0


func _ready() -> void:
	add_to_group("beacon")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.46, 0.44, 0.42)
	stone.roughness = 1.0
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.3
	bm.bottom_radius = 1.6
	bm.height = 0.5
	bm.radial_segments = 8
	base.mesh = bm
	base.position.y = 0.25
	base.material_override = stone
	add_child(base)
	var column := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.6
	cm.height = 2.6
	cm.radial_segments = 8
	column.mesh = cm
	column.position.y = 1.8
	column.material_override = stone
	add_child(column)
	var bowl := MeshInstance3D.new()
	var bw := CylinderMesh.new()
	bw.top_radius = 1.0
	bw.bottom_radius = 0.45
	bw.height = 0.5
	bw.radial_segments = 10
	bowl.mesh = bw
	bowl.position.y = 3.35
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.45, 0.3, 0.18)
	bronze.metallic = 0.6
	bronze.roughness = 0.5
	bowl.material_override = bronze
	add_child(bowl)
	for i in 4:
		var a := float(i) / 4.0 * TAU + PI / 4.0
		var menhir := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.45, 1.6, 0.3)
		menhir.mesh = mm
		menhir.position = Vector3(cos(a) * 2.6, 0.7, sin(a) * 2.6)
		menhir.rotation.y = -a
		menhir.rotation.z = 0.08
		menhir.material_override = stone
		add_child(menhir)
	var rune := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 1.65
	rm.outer_radius = 1.8
	rm.rings = 24
	rune.mesh = rm
	rune.position.y = 0.52
	rune_mat = StandardMaterial3D.new()
	rune_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune_mat.albedo_color = Color(0.35, 0.55, 0.75)
	rune.material_override = rune_mat
	add_child(rune)
	bowl_core = MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.6
	core.height = 0.4
	bowl_core.mesh = core
	bowl_core.position.y = 3.55
	var cmat := StandardMaterial3D.new()
	cmat.emission_enabled = true
	cmat.albedo_color = Color(0.2, 0.05, 0.02)
	cmat.emission = Color(1.0, 0.4, 0.1)
	cmat.emission_energy_multiplier = 4.0
	bowl_core.material_override = cmat
	add_child(bowl_core)
	flame = Fx.flame(2.3)
	flame.position.y = 3.5
	add_child(flame)
	sparks = Fx.sparks(1.8)
	sparks.position.y = 3.7
	add_child(sparks)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.position.y = 4.6
	light.omni_range = 26.0
	light.light_energy = 4.0
	light.shadow_enabled = true
	add_child(light)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.4
	shape.height = 3.8
	col.shape = shape
	col.position.y = 1.9
	add_child(col)
	if world != null and world.sound != null:
		crackle = world.sound.loop_3d(self, "crackle", 2.0, 30.0)
	_refresh()


func ignite() -> void:
	lit = true
	_refresh()
	Fx.burst(self, global_position + Vector3(0, 3.6, 0), "ember")


func _process(delta: float) -> void:
	t += delta
	if lit:
		var flicker := 1.0 + 0.07 * sin(t * 9.0) + 0.05 * sin(t * 17.0)
		light.light_energy = 4.2 * flicker
	else:
		rune_mat.albedo_color = Color(0.3, 0.45, 0.65) * (0.6 + 0.4 * sin(t * 1.5))


func _refresh() -> void:
	flame.emitting = lit
	sparks.emitting = lit
	light.visible = lit
	bowl_core.visible = lit
	if crackle != null:
		crackle.volume_db = 0.0 if lit else -80.0
	rune_mat.albedo_color = Color(1.0, 0.55, 0.2) if lit else Color(0.3, 0.45, 0.65)


func radius() -> float:
	return CampfireState.BEACON_RADIUS


func describe() -> String:
	return "봉화대 · 타오르는 중" if lit else "꺼진 봉화대"


func actions() -> Array[String]:
	if lit:
		return ["영원히 타오르는 불 · 곁에서 불씨가 자랍니다"]
	return ["E  불씨 %d를 나눠 밝히기 (불씨 %d 이상)" % [int(SurvivalState.BEACON_EMBER_COST), int(SurvivalState.BEACON_EMBER_COST + 10.0)]]
