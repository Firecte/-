extends CharacterBody3D
## 1인칭 이동, 등불, 조준 대상 상호작용.

const WALK := 4.2
const RUN := 7.0
const JUMP := 5.2
const GRAVITY := 16.0
const REACH := 4.0
const HIT_COOLDOWN := 0.45

var world: Node
var camera: Camera3D
var ray: RayCast3D
var lantern: OmniLight3D
var lantern_glow: MeshInstance3D
var glow_mat: StandardMaterial3D
var cooldown := 0.0
var t := 0.0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position.y = 0.875
	add_child(col)
	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 75
	camera.far = 220
	add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(self)
	camera.add_child(ray)
	# 등불은 화면 오른쪽 아래에 들고 있는 작은 불빛이다.
	lantern = OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.66, 0.32)
	lantern.position = Vector3(0.35, -0.35, -0.5)
	lantern.shadow_enabled = true
	camera.add_child(lantern)
	lantern_glow = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.06
	s.height = 0.12
	lantern_glow.mesh = s
	lantern_glow.position = Vector3(0.3, -0.32, -0.6)
	glow_mat = StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.6, 0.2)
	lantern_glow.material_override = glow_mat
	camera.add_child(lantern_glow)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0025)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025, -1.45, 1.45)


func _physics_process(delta: float) -> void:
	t += delta
	cooldown = maxf(0.0, cooldown - delta)
	var state: SurvivalState = world.state
	var input := Vector2.ZERO
	if not state.dead and world.playing:
		if Input.is_physical_key_pressed(KEY_W): input.y -= 1
		if Input.is_physical_key_pressed(KEY_S): input.y += 1
		if Input.is_physical_key_pressed(KEY_A): input.x -= 1
		if Input.is_physical_key_pressed(KEY_D): input.x += 1
	input = input.normalized()
	var running := input.length() > 0 and Input.is_physical_key_pressed(KEY_SHIFT)
	state.running = running
	var dir := (transform.basis * Vector3(input.x, 0, input.y))
	var speed := RUN if running else WALK
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE) and world.playing and not state.dead:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	var floor_y: float = world.terrain.height_at(global_position.x, global_position.z)
	if global_position.y < floor_y - 0.5:
		global_position.y = floor_y + 0.1
	_update_lantern(state)


func _update_lantern(state: SurvivalState) -> void:
	var e := state.ember / SurvivalState.EMBER_MAX
	var flicker := 1.0 + 0.06 * sin(t * 9.0) + 0.04 * sin(t * 21.0)
	if state.ember_out():
		# 잿불: 거의 꺼진 붉은 빛만 남는다.
		lantern.light_color = Color(0.8, 0.25, 0.1)
		lantern.light_energy = 0.25 * flicker
		glow_mat.albedo_color = Color(0.5, 0.12, 0.05)
	else:
		lantern.light_color = Color(1.0, 0.5 + 0.2 * e, 0.25 + 0.1 * e)
		lantern.light_energy = (0.6 + 1.6 * e) * flicker
		glow_mat.albedo_color = Color(1.0, 0.45 + 0.3 * e, 0.15)
	lantern.omni_range = state.light_radius()


## 조준한 대상(나무, 동물, 모닥불)을 돌려준다.
func target() -> Node:
	ray.force_raycast_update()
	if not ray.is_colliding():
		return null
	var n: Node = ray.get_collider()
	while n != null and not (n.is_in_group("tree") or n.is_in_group("animal") or n.is_in_group("campfire")):
		n = n.get_parent()
	return n


## 바닥에 모닥불을 놓을 위치. 몸 앞 1.6m.
func fire_spot() -> Vector3:
	var fwd := -transform.basis.z
	fwd.y = 0
	var p := global_position + fwd.normalized() * 1.6
	p.y = world.terrain.height_at(p.x, p.z)
	return p
