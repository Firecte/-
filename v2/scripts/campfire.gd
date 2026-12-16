extends StaticBody3D
## 월드에 놓인 모닥불. 연료가 다하면 꺼지고 재로 남는다.

var state := CampfireState.new()
var light: OmniLight3D
var flame: MeshInstance3D
var flame_mat: StandardMaterial3D
var t := 0.0


func _ready() -> void:
	add_to_group("campfire")
	var logs := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.18, 0.9)
	logs.mesh = box
	logs.position.y = 0.09
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.22, 0.15, 0.11)
	logs.material_override = lm
	add_child(logs)
	flame = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.32
	cone.height = 0.8
	cone.radial_segments = 5
	flame.mesh = cone
	flame.position.y = 0.55
	flame_mat = StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.55, 0.15)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.45, 0.1)
	flame.material_override = flame_mat
	add_child(flame)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.position.y = 1.0
	light.shadow_enabled = true
	add_child(light)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.5
	shape.height = 0.6
	col.shape = shape
	col.position.y = 0.3
	add_child(col)
	_refresh()


func _process(delta: float) -> void:
	t += delta
	state.tick(delta)
	_refresh()


func _refresh() -> void:
	var s := state.strength()
	flame.visible = state.lit()
	light.visible = state.lit()
	var flicker := 1.0 + 0.08 * sin(t * 11.0) + 0.05 * sin(t * 23.0)
	flame.scale = Vector3(1, 0.6 + 0.8 * s, 1) * flicker
	light.light_energy = (1.4 + 2.2 * s) * flicker
	light.omni_range = 5.0 + 9.0 * s


func lit() -> bool:
	return state.lit()


func describe() -> String:
	if state.lit():
		return "모닥불 · 연료 %d%%  (좌클릭: 가지 넣기)" % int(state.fuel)
	return "꺼진 모닥불  (좌클릭: 불씨로 다시 붙이기)"
