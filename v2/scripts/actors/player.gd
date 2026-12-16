extends CharacterBody3D
## 1인칭 이동과 손에 든 도구. 오른손에는 불씨를 담은 등불, 왼손에는 손도끼(또는 잠자리채, 낚싯대).

const WALK := 4.2
const RUN := 7.0
const WADE := 2.6
const JUMP := 5.2
const GRAVITY := 16.0
const REACH := 4.0
const HIT_COOLDOWN := 0.42
const EYE := 1.62

var world: Node
var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var view: Node3D
var lantern_rig: Node3D
var lantern: OmniLight3D
var lantern_core: MeshInstance3D
var core_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var lantern_flame: GPUParticles3D
var tool_rig: Node3D
var tools := {}
var tool := "hatchet"
var cooldown := 0.0
var busy := false
var t := 0.0
var bob := 0.0
var step_phase := 0.0
var swing_t := 0.0
var sway := Vector2.ZERO
var land_dip := 0.0
var was_on_floor := true
var mouse_sensitivity := 0.0025
var base_fov := 75.0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position.y = 0.875
	add_child(col)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	camera = Camera3D.new()
	camera.fov = base_fov
	camera.near = 0.05
	camera.far = 260
	head.add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(self)
	camera.add_child(ray)
	view = Node3D.new()
	camera.add_child(view)
	_build_lantern()
	_build_tools()


func _no_shadow(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadow(c)


func _piece(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


func _build_lantern() -> void:
	lantern_rig = Node3D.new()
	lantern_rig.position = Vector3(0.34, -0.36, -0.62)
	view.add_child(lantern_rig)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.14, 0.13)
	iron.metallic = 0.7
	iron.roughness = 0.45
	var cap := CylinderMesh.new()
	cap.top_radius = 0.02
	cap.bottom_radius = 0.075
	cap.height = 0.06
	cap.radial_segments = 8
	_piece(lantern_rig, cap, iron, Vector3(0, 0.115, 0))
	var plate := CylinderMesh.new()
	plate.top_radius = 0.07
	plate.bottom_radius = 0.075
	plate.height = 0.02
	plate.radial_segments = 8
	_piece(lantern_rig, plate, iron, Vector3(0, 0.08, 0))
	_piece(lantern_rig, plate, iron, Vector3(0, -0.08, 0))
	var post := CylinderMesh.new()
	post.top_radius = 0.006
	post.bottom_radius = 0.006
	post.height = 0.16
	for i in 4:
		var a := float(i) / 4.0 * TAU + PI / 4.0
		_piece(lantern_rig, post, iron, Vector3(cos(a) * 0.065, 0, sin(a) * 0.065))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.045
	_piece(lantern_rig, ring, iron, Vector3(0, 0.17, 0), Vector3(PI * 0.5, 0, 0))
	glass_mat = StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(1.0, 0.75, 0.45, 0.22)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(1.0, 0.55, 0.2)
	glass_mat.roughness = 0.1
	var glass := CylinderMesh.new()
	glass.top_radius = 0.058
	glass.bottom_radius = 0.058
	glass.height = 0.15
	glass.radial_segments = 12
	_piece(lantern_rig, glass, glass_mat, Vector3.ZERO)
	core_mat = StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.7, 0.3)
	var core := SphereMesh.new()
	core.radius = 0.022
	core.height = 0.05
	lantern_core = _piece(lantern_rig, core, core_mat, Vector3(0, -0.02, 0))
	lantern_flame = Fx.flame(0.08)
	lantern_flame.amount = 16
	lantern_flame.position = Vector3(0, -0.03, 0)
	lantern_flame.local_coords = true
	lantern_rig.add_child(lantern_flame)
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.66, 0.32)
	lantern.shadow_enabled = true
	lantern.shadow_bias = 0.08
	lantern.omni_attenuation = 1.2
	lantern.position = Vector3(0, 0.0, 0.0)
	lantern_rig.add_child(lantern)
	_no_shadow(lantern_rig)


func _build_tools() -> void:
	tool_rig = Node3D.new()
	tool_rig.position = Vector3(-0.36, -0.34, -0.55)
	view.add_child(tool_rig)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	wood.roughness = 0.8
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.55, 0.56, 0.58)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var handle := CylinderMesh.new()
	handle.top_radius = 0.016
	handle.bottom_radius = 0.02
	handle.height = 0.42
	var hatchet := Node3D.new()
	_piece(hatchet, handle, wood, Vector3(0, 0, 0))
	var blade := BoxMesh.new()
	blade.size = Vector3(0.025, 0.09, 0.13)
	_piece(hatchet, blade, steel, Vector3(0, 0.17, -0.06))
	hatchet.rotation = Vector3(0.35, 0, 0.25)
	tool_rig.add_child(hatchet)
	tools["hatchet"] = hatchet
	var net := Node3D.new()
	var long_handle := CylinderMesh.new()
	long_handle.top_radius = 0.012
	long_handle.bottom_radius = 0.016
	long_handle.height = 0.7
	_piece(net, long_handle, wood, Vector3(0, 0.12, 0))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.12
	hoop.outer_radius = 0.135
	_piece(net, hoop, wood, Vector3(0, 0.6, 0), Vector3(0, 0, PI * 0.5))
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = Color(0.95, 0.92, 0.85, 0.45)
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bag := SphereMesh.new()
	bag.radius = 0.12
	bag.height = 0.3
	_piece(net, bag, mesh_mat, Vector3(-0.08, 0.6, 0), Vector3(0, 0, PI * 0.5))
	net.rotation = Vector3(0.5, 0, 0.3)
	net.visible = false
	tool_rig.add_child(net)
	tools["net"] = net
	var rod := Node3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.006
	pole.bottom_radius = 0.018
	pole.height = 1.3
	_piece(rod, pole, wood, Vector3(0, 0.55, 0))
	var reel := CylinderMesh.new()
	reel.top_radius = 0.035
	reel.bottom_radius = 0.035
	reel.height = 0.03
	_piece(rod, reel, steel, Vector3(0.03, 0.05, 0), Vector3(0, 0, PI * 0.5))
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3(0, 1.2, 0)
	rod.add_child(tip)
	rod.rotation = Vector3(-0.9, 0, 0.2)
	rod.visible = false
	tool_rig.add_child(rod)
	tools["rod"] = rod
	_no_shadow(tool_rig)


func set_tool(tool_name: String) -> void:
	tool = tool_name
	for k in tools:
		tools[k].visible = k == tool_name


func rod_tip() -> Vector3:
	return tools["rod"].get_node("Tip").global_position


func swing() -> void:
	swing_t = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not busy:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity, -1.45, 1.45)
		sway += Vector2(event.relative.x, event.relative.y) * 0.0006


func in_water() -> bool:
	return global_position.y < world.terrain.WATER_Y - 0.15


func deep_water() -> bool:
	return global_position.y < world.terrain.WATER_Y - 1.0


func _physics_process(delta: float) -> void:
	t += delta
	cooldown = maxf(0.0, cooldown - delta)
	var state: SurvivalState = world.state
	var input := Vector2.ZERO
	var can_move: bool = not state.dead and world.playing and not busy and not world.menu_open()
	if can_move:
		if Input.is_physical_key_pressed(KEY_W): input.y -= 1
		if Input.is_physical_key_pressed(KEY_S): input.y += 1
		if Input.is_physical_key_pressed(KEY_A): input.x -= 1
		if Input.is_physical_key_pressed(KEY_D): input.x += 1
	input = input.normalized()
	var wading := in_water()
	var running := input.length() > 0 and Input.is_physical_key_pressed(KEY_SHIFT) and not wading
	state.running = running
	state.drenched = deep_water()
	var dir := transform.basis * Vector3(input.x, 0, input.y)
	var speed := WADE if wading else (RUN if running else WALK)
	var accel := 12.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * speed * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * speed * delta)
	if is_on_floor():
		if can_move and Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	var floor_y: float = world.terrain.height_at(global_position.x, global_position.z)
	if global_position.y < floor_y - 0.5:
		global_position.y = floor_y + 0.1
	if not world.terrain.inside(global_position.x, global_position.z, 4.0):
		global_position.x = clampf(global_position.x, -TerrainField.HALF + 4.0, TerrainField.HALF - 4.0)
		global_position.z = clampf(global_position.z, -TerrainField.HALF + 4.0, TerrainField.HALF - 4.0)
	if is_on_floor() and not was_on_floor:
		land_dip = 0.08
		if world.sound != null:
			world.sound.play("step", -6.0, 0.1)
	was_on_floor = is_on_floor()
	_animate(delta, Vector2(velocity.x, velocity.z).length(), running, wading)
	_update_lantern(state)


func _animate(delta: float, speed: float, running: bool, wading: bool) -> void:
	var moving := speed > 0.5 and is_on_floor()
	if moving:
		var before := step_phase
		step_phase += delta * speed * 1.45
		if floor(before / PI) != floor(step_phase / PI) and world.sound != null:
			world.sound.play("splash" if wading else "step", -14.0 if wading else -9.0, 0.15)
	bob = lerpf(bob, 1.0 if moving else 0.0, minf(1.0, delta * 8.0))
	land_dip = maxf(0.0, land_dip - delta * 0.4)
	var amp := 0.045 if running else 0.03
	head.position = Vector3(cos(step_phase * 0.5) * amp * 0.6 * bob, EYE + absf(sin(step_phase)) * amp * bob - land_dip, 0)
	camera.fov = lerpf(camera.fov, base_fov + (6.0 if running else 0.0), minf(1.0, delta * 6.0))
	sway = sway.lerp(Vector2.ZERO, minf(1.0, delta * 6.0))
	view.position = Vector3(-sway.x * 0.6, sway.y * 0.6 + sin(step_phase) * 0.012 * bob, 0)
	view.rotation = Vector3(0, 0, sway.x * 0.8)
	lantern_rig.rotation = Vector3(sin(step_phase * 0.5) * 0.06 * bob, 0, sin(step_phase) * 0.05 * bob - sway.x * 1.5)
	swing_t = maxf(0.0, swing_t - delta * 4.0)
	var s := sin(swing_t * PI)
	tool_rig.rotation = Vector3(-s * 1.3, s * 0.3, s * 0.4)
	tool_rig.position = Vector3(-0.36 + s * 0.12, -0.34 + s * 0.05, -0.55 - s * 0.15)


func _update_lantern(state: SurvivalState) -> void:
	var e := minf(1.0, state.ember / SurvivalState.BASE_EMBER_MAX)
	var flicker := 1.0 + 0.06 * sin(t * 9.0) + 0.04 * sin(t * 21.0) + 0.03 * sin(t * 3.3)
	if state.ember_out():
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		lantern.light_color = Color(0.8, 0.22, 0.08)
		lantern.light_energy = 0.18 + 0.12 * pulse
		core_mat.albedo_color = Color(0.5, 0.1, 0.04) * (0.6 + 0.4 * pulse)
		glass_mat.emission_energy_multiplier = 0.05
		lantern_flame.emitting = false
	else:
		lantern.light_color = Color(1.0, 0.52 + 0.18 * e, 0.26 + 0.1 * e)
		lantern.light_energy = (0.7 + 1.7 * e) * flicker
		core_mat.albedo_color = Color(1.0, 0.5 + 0.35 * e, 0.2 + 0.2 * e) * (1.2 + e)
		glass_mat.emission_energy_multiplier = (0.3 + 1.2 * e) * flicker
		lantern_flame.emitting = true
		lantern_flame.amount_ratio = 0.3 + 0.7 * e
	lantern.omni_range = state.light_radius()
	lantern_core.scale = Vector3.ONE * (0.6 + 0.8 * e)


## 조준한 대상(나무, 동물, 모닥불, 봉화대, 제단, 균열)을 돌려준다.
func target() -> Node:
	ray.force_raycast_update()
	if not ray.is_colliding():
		return null
	var n: Node = ray.get_collider()
	while n != null:
		if n.has_method("describe"):
			return n
		n = n.get_parent()
	return null


func target_distance() -> float:
	if not ray.is_colliding():
		return INF
	return camera.global_position.distance_to(ray.get_collision_point())


## 시선이 닿는 수면 위의 점. 낚시할 수 있는 곳이 없으면 null.
func water_point() -> Variant:
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z
	if dir.y > -0.02:
		dir.y = -0.02
		dir = dir.normalized()
	var water_y: float = world.terrain.WATER_Y
	var k := (water_y - origin.y) / dir.y
	if k <= 0.0 or k > 11.0:
		return null
	var p := origin + dir * k
	if world.terrain.height_at(p.x, p.z) > water_y - 0.4:
		return null
	if ray.is_colliding() and target_distance() < k:
		return null
	return p


## 바닥에 모닥불을 놓을 위치. 몸 앞 1.6m.
func fire_spot() -> Vector3:
	var fwd := -transform.basis.z
	fwd.y = 0
	var p := global_position + fwd.normalized() * 1.6
	p.y = world.terrain.height_at(p.x, p.z)
	return p
