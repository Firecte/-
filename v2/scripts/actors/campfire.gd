extends StaticBody3D
## 월드에 놓인 모닥불. 돌로 두른 화덕에 장작이 타고, 연료가 다하면 재로 남는다.

var state := CampfireState.new()
var world: Node
var light: OmniLight3D
var flame: GPUParticles3D
var sparks: GPUParticles3D
var smoke: GPUParticles3D
var core: MeshInstance3D
var core_mat: StandardMaterial3D
var crackle: AudioStreamPlayer3D
var t := 0.0

static var _stone_mesh: Mesh
static var _stone_mat: StandardMaterial3D
static var _log_mesh: Mesh
static var _log_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("campfire")
	_shared()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	for i in 8:
		var a := float(i) / 8.0 * TAU + rng.randf() * 0.2
		var s := MeshInstance3D.new()
		s.mesh = _stone_mesh
		s.material_override = _stone_mat
		s.position = Vector3(cos(a) * 0.62, 0.06, sin(a) * 0.62)
		s.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		s.scale = Vector3(rng.randf_range(0.8, 1.2), rng.randf_range(0.6, 0.9), rng.randf_range(0.8, 1.2))
		add_child(s)
	for i in 3:
		var l := MeshInstance3D.new()
		l.mesh = _log_mesh
		l.material_override = _log_mat
		l.rotation = Vector3(deg_to_rad(68), float(i) / 3.0 * TAU, 0)
		l.position = Vector3(0, 0.22, 0)
		add_child(l)
	core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.2
	core.mesh = sm
	core.position.y = 0.08
	core_mat = StandardMaterial3D.new()
	core_mat.emission_enabled = true
	core_mat.albedo_color = Color(0.25, 0.08, 0.03)
	core_mat.emission = Color(1.0, 0.35, 0.08)
	core.material_override = core_mat
	add_child(core)
	flame = Fx.flame(1.0)
	flame.position.y = 0.2
	add_child(flame)
	sparks = Fx.sparks(1.0)
	sparks.position.y = 0.4
	add_child(sparks)
	smoke = Fx.smoke(1.0)
	add_child(smoke)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.position.y = 1.1
	light.shadow_enabled = true
	light.omni_attenuation = 1.4
	add_child(light)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.75
	shape.height = 0.7
	col.shape = shape
	col.position.y = 0.35
	add_child(col)
	if world != null and world.sound != null:
		crackle = world.sound.loop_3d(self, "crackle", -4.0, 16.0)
	_refresh()


static func _shared() -> void:
	if _stone_mesh != null:
		return
	var s := SphereMesh.new()
	s.radius = 0.17
	s.height = 0.3
	s.radial_segments = 6
	s.rings = 3
	_stone_mesh = s
	_stone_mat = StandardMaterial3D.new()
	_stone_mat.albedo_color = Color(0.42, 0.4, 0.38)
	_stone_mat.roughness = 1.0
	var c := CylinderMesh.new()
	c.top_radius = 0.07
	c.bottom_radius = 0.09
	c.height = 0.9
	c.radial_segments = 6
	_log_mesh = c
	_log_mat = StandardMaterial3D.new()
	_log_mat.albedo_color = Color(0.2, 0.13, 0.09)
	_log_mat.roughness = 1.0


func _process(delta: float) -> void:
	t += delta
	state.tick(delta, world.state.rain if world != null else 0.0)
	_refresh()


func _refresh() -> void:
	var s := state.strength()
	var lit := state.lit()
	flame.emitting = lit
	sparks.emitting = lit and s > 0.15
	smoke.emitting = true
	light.visible = lit
	if crackle != null:
		crackle.volume_db = lerpf(-30.0, -3.0, s) if lit else -80.0
	var flicker := 1.0 + 0.09 * sin(t * 11.0) + 0.06 * sin(t * 23.7) + 0.04 * sin(t * 4.1)
	flame.amount_ratio = 0.35 + 0.65 * s
	flame.scale = Vector3.ONE * (0.7 + 0.6 * s)
	light.light_energy = (1.6 + 2.4 * s) * flicker
	light.omni_range = 6.0 + 9.0 * s
	core_mat.emission_energy_multiplier = (1.5 + 3.0 * s) * flicker if lit else 0.15 + 0.1 * sin(t * 2.0)


func lit() -> bool:
	return state.lit()


func radius() -> float:
	return CampfireState.WARM_RADIUS


func describe() -> String:
	if state.lit():
		return "모닥불 · 연료 %d%%" % int(state.fuel)
	return "꺼진 모닥불"


func actions() -> Array[String]:
	if state.lit():
		var out: Array[String] = [Controls.hint("attack", "연료 넣기 (통나무가 가장 오래 타요)")]
		if world != null and (world.state.count("meat") > 0 or world.state.count("fish") > 0):
			out.append(Controls.hint("use", "고기·생선 굽기"))
		else:
			out.append(Controls.hint("use", "숯가마 (가지 %d개)" % CampfireState.KILN_BRANCHES))
		return out
	return [Controls.hint("attack", "불씨로 다시 붙이기")]


func smother(amount: float) -> void:
	var was := state.lit()
	state.smother(amount)
	if was and not state.lit() and world != null:
		world.sound.play_at(world, global_position, "fire_out", 2.0, 30.0)
		world.state.note("재귀가 모닥불을 덮어 꺼뜨렸습니다!")
