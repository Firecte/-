extends CharacterBody3D
## 1인칭 이동, 양손(hands.gd), 왼쪽 허리에 찬 불씨 등불.
## 도구 칸(2.18): 맨손 다음에 가진 도구를 얻은 차례대로 채운다(Hotbar). 숫자 키와 휠로 고른다.
## 맨손 칸(과 낚싯대·삽처럼 손에 보이기만 하는 도구)에서는 1.6처럼 대상에 맞는 도구를 저절로 꺼내 쓴다.

const WALK := 4.3
## 2.18: 7.0은 너무 빨랐다(사용자 의견) → 6.1
const RUN := 6.1
const WADE := 2.6
const SWIM := 2.3
const JUMP := 5.2
const GRAVITY := 16.0
const REACH := 3.3
const EYE := 1.62
## 2.18부터 칸은 고정이 아니다(Hotbar.ORDER가 들 수 있는 것 전부)
const SLOTS := Hotbar.ORDER
## 2.18 오르기: 이 높이까지의 턱(돌·뿌리)은 걸어서 바로 올라서고, 더 높은 돌은 잠깐 밀면 짚고 올라선다
const STEP_UP := 0.55
const MANTLE := 1.45
## 이보다 덜 가파른 비탈(법선 y)은 기어오른다
const SCRAMBLE_Y := 0.22
const BELT := Vector3(-0.3, 0.95, -0.26)

var world: Node
var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var view: Node3D
var hands: Node3D
var collider: CollisionShape3D
var belt: Node3D
var lantern_rig: Node3D
var lantern: OmniLight3D
var lantern_core: MeshInstance3D
var core_mat: StandardMaterial3D
var glass_mat: StandardMaterial3D
var lantern_flame: GPUParticles3D
var held := "hand"
var cooldown := 0.0
var busy := false
var vehicle: Node = null
var vehicle_yaw := 0.0
var t := 0.0
var bob := 0.0
var step_phase := 0.0
var sway := Vector2.ZERO
var land_dip := 0.0
var was_on_floor := true
var mouse_sensitivity := 0.0025
var base_fov := 75.0
var shake := 0.0
var hit_pulse := 0.0
var pendulum := Vector2.ZERO
var pendulum_v := Vector2.ZERO
var last_velocity := Vector3.ZERO
var swimming := false
var focus_target: Variant = null
## 2.18 오르기: 벽을 민 시간, 올라선 뒤 카메라를 부드럽게 따라 올리는 높이
var push_t := 0.0
var lift_dip := 0.0
var _hotbar_t := 0.0
## 2.19: 횃불 칸을 골라 쥐었을 때만 불을 붙인다(휠로 지나가기만 하면 꺼진 횃불을 든다). 좌클릭하면 붙인다.
var torch_wanted := false


func _ready() -> void:
	add_to_group("player")
	# 2.18: 45°(기본)보다 가파른 언덕도 걸어 오른다. 더 가파른 곳은 _climb가 기어오른다.
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	collider = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	collider.shape = cap
	collider.position.y = 0.875
	add_child(collider)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	camera = Camera3D.new()
	camera.fov = base_fov
	camera.near = 0.04
	camera.far = 900.0
	head.add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(self)
	# 2.16: 밭(층 4)은 몸으로는 지나가고 조준만 닿는다
	ray.collision_mask = 1 | 8
	camera.add_child(ray)
	view = Node3D.new()
	camera.add_child(view)
	hands = Node3D.new()
	hands.set_script(load("res://scripts/actors/hands.gd"))
	view.add_child(hands)
	_build_lantern()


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


## 허리띠 고리에 매단 등불. 걸을 때 흔들리고, 내려다보면 보인다.
func _build_lantern() -> void:
	belt = Node3D.new()
	belt.position = BELT
	add_child(belt)
	var strap := BoxMesh.new()
	strap.size = Vector3(0.02, 0.1, 0.02)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.32, 0.22, 0.14)
	leather.roughness = 0.9
	_piece(belt, strap, leather, Vector3(0, -0.05, 0))
	lantern_rig = Node3D.new()
	lantern_rig.position = Vector3(0, -0.2, 0)
	belt.add_child(lantern_rig)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.14, 0.13)
	iron.metallic = 0.7
	iron.roughness = 0.45
	# 위에서 내려다봐도 유리 속 불씨가 보이도록 뚜껑은 작게, 윗테는 고리로 둔다.
	var cap := CylinderMesh.new()
	cap.top_radius = 0.012
	cap.bottom_radius = 0.034
	cap.height = 0.05
	cap.radial_segments = 8
	_piece(lantern_rig, cap, iron, Vector3(0, 0.1, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.056
	rim.outer_radius = 0.07
	rim.rings = 16
	rim.ring_segments = 4
	_piece(lantern_rig, rim, iron, Vector3(0, 0.078, 0))
	var plate := CylinderMesh.new()
	plate.top_radius = 0.07
	plate.bottom_radius = 0.075
	plate.height = 0.02
	plate.radial_segments = 8
	_piece(lantern_rig, plate, iron, Vector3(0, -0.08, 0))
	var post := CylinderMesh.new()
	post.top_radius = 0.006
	post.bottom_radius = 0.006
	post.height = 0.16
	for i in 4:
		var a := float(i) / 4.0 * TAU + PI / 4.0
		_piece(lantern_rig, post, iron, Vector3(cos(a) * 0.065, 0, sin(a) * 0.065))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.025
	ring.outer_radius = 0.034
	_piece(lantern_rig, ring, iron, Vector3(0, 0.16, 0), Vector3(PI * 0.5, 0, 0))
	glass_mat = StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(1.0, 0.75, 0.45, 0.3)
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
	core.radius = 0.026
	core.height = 0.056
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
	lantern.omni_attenuation = 1.1
	lantern.position = Vector3(0.06, 0.12, -0.08)
	lantern_rig.add_child(lantern)
	_no_shadow(belt)


# ── 도구 칸 ──────────────────────────────────────────

func owns(slot: String) -> bool:
	return Hotbar.owned(world.state, slot)


## light: 꺼진 횃불을 쥐면 불을 붙인다(숫자 키·좌클릭). 휠로 지날 때는 거짓.
func select(slot: String, light: bool = true) -> void:
	if not owns(slot) or vehicle != null:
		if slot != "hand" and world.state != null and Hotbar.ORDER.has(slot):
			world.state.note("%s 없습니다. 제작 창({craft})에서 만들어 보세요" % Korean.josa(Hotbar.label(slot), "이"))
		return
	if slot == "torch":
		torch_wanted = light or world.state.torch_time > 0.0
	if held == slot:
		if slot == "torch" and light and world.state.torch_time <= 0.0:
			world.light_torch()
		return
	held = slot
	hands.set_held(slot)
	if world.sound != null:
		world.sound.play("equip", -8.0, 0.08)
	if slot == "torch" and light and world.state.torch_time <= 0.0:
		world.light_torch()
	hands.torch_lit = world.state.torch_time > 0.0


## 2.18: 아래 칸의 k번째(0부터). 비어 있으면 그대로.
func select_index(k: int) -> void:
	sync_hotbar()
	var bar: Array = world.state.hotbar
	if k >= 0 and k < bar.size():
		select(str(bar[k]))


## 휠: 칸을 돌려 다음(이전) 도구를 꺼낸다
func cycle(dir: int) -> void:
	sync_hotbar()
	var bar: Array = world.state.hotbar
	if bar.size() <= 1:
		return
	var i := maxi(0, bar.find(held))
	# 2.19: 휠로 횃불 칸을 지나기만 해서는 불을 붙이지 않는다(횃불 하나를 쓰므로)
	select(str(bar[posmod(i + dir, bar.size())]), false)


## 가진 것이 바뀌면 칸을 고친다. 든 것을 잃었으면 맨손으로.
func sync_hotbar() -> void:
	var s: SurvivalState = world.state
	s.hotbar = Hotbar.sync(s.hotbar, s)
	if held != "hand" and not owns(held) and vehicle == null:
		held = "hand"
		hands.set_held("hand")


## 맨손처럼 대상에 맞는 도구를 저절로 꺼내 쓰는가(맨손, 또는 손에 보이기만 하는 도구)
func hand_like() -> bool:
	return held == "hand" or held in Hotbar.PASSIVE


## 나무를 도끼로 벨 수 있는지(도끼를 들었거나, 맨손 칸에서 도끼를 가졌을 때)
func held_auto_axe() -> bool:
	return held == "axe" or (hand_like() and world.state.has_tool("axe"))


func held_auto(tool: String) -> bool:
	return held == tool or (hand_like() and world.state.has_tool(tool))


# ── 입력 ─────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not busy:
		_look(event.relative.x * mouse_sensitivity, event.relative.y * mouse_sensitivity)
		sway += Vector2(event.relative.x, event.relative.y) * 0.0006


func _look(dx: float, dy: float) -> void:
	if Settings.invert_y:
		dy = -dy
	rotate_y(-dx)
	camera.rotation.x = clampf(camera.rotation.x - dy, -1.45, 1.45)


func in_water() -> bool:
	return global_position.y < TerrainField.WATER_Y - 0.15 and world.terrain.is_water(global_position.x, global_position.z)


func deep_water() -> bool:
	return global_position.y < TerrainField.WATER_Y - 1.05 and world.terrain.is_water(global_position.x, global_position.z)


## 반동과 별도로 기울기만 잠깐 바꾼다. 시선의 상하·좌우 각은 유지한다.
func hit_reaction(strength: float) -> void:
	if Settings.hit_shake:
		hit_pulse = maxf(hit_pulse, strength)
		shake = maxf(shake, strength * 0.8)


func _physics_process(delta: float) -> void:
	t += delta
	hit_pulse = maxf(0.0, hit_pulse - delta * 3.2) if Settings.hit_shake else 0.0
	camera.rotation.z = sin(t * 46.0) * 0.032 * hit_pulse
	cooldown = maxf(0.0, cooldown - delta)
	var state: SurvivalState = world.state
	var can_move: bool = not state.dead and world.playing and not busy and not world.menu_open() and not world.chatting()
	# 타이틀과 사망 화면에서는 손을 내린다.
	view.visible = world.playing and not state.dead
	if can_move and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (can_move and Input.get_connected_joypads().size() > 0):
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if look.length() > 0.0:
			_look(look.x * 2.6 * Settings.pad_sensitivity * delta, look.y * 2.0 * Settings.pad_sensitivity * delta)
	if vehicle != null:
		_ride(delta)
		_update_lantern(state, delta)
		return
	var input := Vector2.ZERO
	if can_move:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wading := in_water()
	swimming = deep_water()
	var running := input.length() > 0.1 and Input.is_action_pressed("run") and not wading and can_move
	state.running = running
	state.drenched = swimming
	var dir := transform.basis * Vector3(input.x, 0, input.y)
	var speed := SWIM if swimming else (WADE if wading else (RUN * Characters.run_factor(world.state.character) if running else WALK))
	var accel := 12.0 if is_on_floor() or swimming else 3.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * speed * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * speed * delta)
	if swimming:
		var float_y := TerrainField.WATER_Y - 1.3
		velocity.y = move_toward(velocity.y, clampf((float_y - global_position.y) * 3.0, -2.0, 2.0), 10.0 * delta)
		if can_move and Input.is_action_pressed("jump"):
			velocity.y = 1.5
	elif is_on_floor():
		if can_move and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
			if world.sound != null:
				world.sound.play("jump", -12.0, 0.1)
	else:
		velocity.y -= GRAVITY * delta
	last_velocity = velocity
	move_and_slide()
	if can_move and not swimming and not wading and dir.length() > 0.1:
		_climb(dir, delta)
	else:
		push_t = 0.0
	var floor_y: float = world.terrain.height_at(global_position.x, global_position.z)
	if global_position.y < floor_y - 0.5:
		global_position.y = floor_y + 0.1
	if not world.terrain.inside(global_position.x, global_position.z, 24.0):
		global_position.x = clampf(global_position.x, -TerrainField.HALF + 24.0, TerrainField.HALF - 24.0)
		global_position.z = clampf(global_position.z, -TerrainField.HALF + 24.0, TerrainField.HALF - 24.0)
	if is_on_floor() and not was_on_floor:
		land_dip = 0.08
		if world.sound != null:
			world.sound.play(surface_step(), -4.0, 0.1)
	was_on_floor = is_on_floor()
	_animate(delta, Vector2(velocity.x, velocity.z).length(), running, wading)
	hands.look_down = clampf((-camera.rotation.x - 0.55) / 0.45, 0.0, 1.0)
	_update_lantern(state, delta)


## 2.18 오르기: 앞을 막은 것이 낮은 턱이면 올라서고, 비탈이면 기어오르고, 높은 돌이면 짚고 올라선다.
## 집 벽·나무처럼 높은 것은 그대로 막힌다(짚을 곳이 MANTLE보다 높다).
func _climb(dir: Vector3, delta: float) -> void:
	var wall := Vector3.ZERO
	var flat := Vector2(dir.x, dir.z).normalized()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if not c.get_collider() is StaticBody3D:
			continue
		if n.y < 0.72 and n.y > -0.3 and Vector2(n.x, n.z).normalized().dot(flat) < -0.35:
			wall = n
			break
	if wall == Vector3.ZERO:
		push_t = 0.0
		return
	push_t += delta
	var fwd := Vector3(flat.x, 0, flat.y) * 0.32
	for h in [0.28, STEP_UP]:
		if _lift(h, fwd):
			return
	if wall.y > SCRAMBLE_Y:
		# 가파른 언덕·바위 비탈: 천천히 기어오른다
		velocity.y = maxf(velocity.y, 2.4)
		return
	if push_t > 0.22:
		for h in [0.95, MANTLE]:
			if _lift(h, fwd):
				push_t = 0.0
				hands.grab()
				if world.sound != null:
					world.sound.play("step_stone", -6.0, 0.1)
				return


## h만큼 올라서 fwd만큼 나아갈 수 있으면 올라선다
func _lift(h: float, fwd: Vector3) -> bool:
	var from := global_transform
	if test_move(from, Vector3(0, h, 0)):
		return false
	var up := from.translated(Vector3(0, h, 0))
	if test_move(up, fwd):
		return false
	global_position += Vector3(0, h + 0.02, 0) + fwd * 0.4
	velocity.y = minf(velocity.y, 0.0)
	lift_dip += h
	return true


## 발밑 바닥에 맞는 발소리
func surface_step() -> String:
	var p := global_position
	if in_water():
		return "step_water"
	var terrain: TerrainField = world.terrain
	if terrain.desert_at(p.x, p.z) > 0.5:
		return "step_sand"
	if terrain.high_at(p.x, p.z) > 0.5 or terrain.normal_at(p.x, p.z).y < 0.8:
		return "step_stone"
	if terrain.forest_at(p.x, p.z) > 0.45:
		return "step_leaves"
	return "step_grass"


func _animate(delta: float, speed: float, running: bool, wading: bool) -> void:
	var moving := speed > 0.5 and (is_on_floor() or swimming)
	if moving:
		var before := step_phase
		step_phase += delta * speed * (1.45 if not swimming else 0.8)
		if floor(before / PI) != floor(step_phase / PI) and world.sound != null:
			if swimming:
				world.sound.play("swim", -10.0, 0.15)
			else:
				world.sound.play(surface_step(), -9.0 if not running else -6.0, 0.15)
	bob = lerpf(bob, 1.0 if moving else 0.0, minf(1.0, delta * 8.0))
	land_dip = maxf(0.0, land_dip - delta * 0.4)
	var amp := 0.045 if running else 0.03
	if swimming:
		amp = 0.02
	lift_dip = move_toward(lift_dip, 0.0, delta * (2.5 + lift_dip * 6.0))
	head.position = Vector3(cos(step_phase * 0.5) * amp * 0.6 * bob, EYE + absf(sin(step_phase)) * amp * bob - land_dip - lift_dip, 0)
	hands.swimming = swimming
	var zoom := 0.0
	if hands.aiming and held == "gun":
		zoom = -22.0
	camera.fov = lerpf(camera.fov, base_fov + (6.0 if running else 0.0) + zoom, minf(1.0, delta * 8.0))
	sway = sway.lerp(Vector2.ZERO, minf(1.0, delta * 6.0))
	view.position = Vector3(-sway.x * 0.6, sway.y * 0.6, 0)
	view.rotation = Vector3(0, 0, sway.x * 0.8)
	hands.step = step_phase
	hands.bob = bob
	# 카메라 흔들림(나무가 쓰러질 때, 총을 쏠 때)
	shake = maxf(0.0, shake - delta * 2.2)
	camera.h_offset = (sin(t * 47.0) + sin(t * 31.0) * 0.6) * 0.03 * shake * shake
	camera.v_offset = (sin(t * 53.0) + sin(t * 23.0) * 0.5) * 0.03 * shake * shake


func _update_lantern(state: SurvivalState, delta: float) -> void:
	# 진자: 몸이 가속하면 반대로 기울었다가 되돌아온다.
	var local_acc := (transform.basis.inverse() * (velocity - last_velocity)) / maxf(delta, 0.001)
	pendulum_v += Vector2(local_acc.z * 0.02, -local_acc.x * 0.02) * delta
	pendulum_v += -pendulum * 30.0 * delta
	pendulum_v *= exp(-2.2 * delta)
	pendulum += pendulum_v * delta
	pendulum = pendulum.limit_length(0.6)
	var walk_swing := sin(step_phase) * 0.12 * bob
	lantern_rig.rotation = Vector3(pendulum.x + walk_swing * 0.4, 0, pendulum.y + walk_swing)
	lantern_rig.position = Vector3(0, -0.2, 0)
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
		lantern.light_energy = (0.8 + 1.8 * e) * flicker
		core_mat.albedo_color = Color(1.0, 0.5 + 0.35 * e, 0.2 + 0.2 * e) * (1.2 + e)
		glass_mat.emission_energy_multiplier = (0.3 + 1.2 * e) * flicker
		lantern_flame.emitting = true
		lantern_flame.amount_ratio = 0.3 + 0.7 * e
	lantern.omni_range = state.light_radius()
	lantern_core.scale = Vector3.ONE * (0.6 + 0.8 * e)
	hands.torch_lit = state.torch_time > 0.0
	_hotbar_t -= delta
	if _hotbar_t <= 0.0:
		_hotbar_t = 0.25
		sync_hotbar()
	if held == "torch" and state.torch_time <= 0.0:
		if state.count("torch") <= 0:
			select("hand")
		elif torch_wanted:
			# 들고 있던 횃불이 다 타면 다음 횃불에 옮겨 붙인다
			world.light_torch()


# ── 탈것 ─────────────────────────────────────────────

func enter_vehicle(v: Node) -> void:
	vehicle = v
	vehicle_yaw = v.global_rotation.y
	# 앉으면 탈것의 앞을 보게 한다(그 뒤로는 마우스로 둘러볼 수 있다).
	rotation.y = v.global_rotation.y
	camera.rotation.x = -0.12
	collider.disabled = true
	velocity = Vector3.ZERO
	hands.driving = true
	held = "hand"
	hands.set_held("hand")


func exit_vehicle(at: Vector3) -> void:
	vehicle = null
	collider.disabled = false
	belt.position = BELT
	head.transform = Transform3D(Basis.IDENTITY, Vector3(0, EYE, 0))
	hands.driving = false
	global_position = at
	velocity = Vector3.ZERO


func _ride(delta: float) -> void:
	var yaw: float = vehicle.global_rotation.y
	rotate_y(wrapf(yaw - vehicle_yaw, -PI, PI))
	vehicle_yaw = yaw
	global_position = vehicle.seat_position()
	# 시선은 차체와 함께 기운다: 언덕을 오르면 하늘이, 비행기가 선회하면 지평선이 기운다.
	# 차체 기울기를 내 몸 방향(마우스로 둘러본 만큼) 기준으로 옮겨 머리에 준다.
	var look := Basis(Vector3.UP, wrapf(rotation.y - yaw, -PI, PI))
	var lean: Basis = look.inverse() * vehicle.tilt() * look
	head.transform = Transform3D(lean, lean * Vector3(0, EYE * 0.72, 0))
	# 앉으면 허리띠도 함께 내려가 등불이 무릎 옆에 온다.
	belt.position = BELT - Vector3(0, EYE * 0.28, 0)
	camera.fov = lerpf(camera.fov, base_fov + clampf(vehicle.speed() * 0.25, 0.0, 12.0), minf(1.0, delta * 3.0))
	shake = maxf(shake, vehicle.rumble())
	shake = maxf(0.0, shake - delta * 2.2)
	camera.h_offset = sin(t * 47.0) * 0.02 * shake
	camera.v_offset = sin(t * 53.0) * 0.02 * shake
	hands.step = 0.0
	hands.bob = 0.0


# ── 조준 ─────────────────────────────────────────────

## 조준한 물체(나무, 동물, 모닥불, 봉화대, 제단, 작업대, 탈것). 없으면 null.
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


func aim_origin() -> Vector3:
	return camera.global_position


func aim_dir() -> Vector3:
	return -camera.global_transform.basis.z


## 시선이 닿는 수면 위의 점. 낚시할 수 있는 곳이 없으면 null.
func water_point() -> Variant:
	var origin := camera.global_position
	var dir := -camera.global_transform.basis.z
	if dir.y > -0.02:
		dir.y = -0.02
		dir = dir.normalized()
	var k := (TerrainField.WATER_Y - origin.y) / dir.y
	if k <= 0.0 or k > 12.0:
		return null
	var p := origin + dir * k
	if not world.terrain.is_water(p.x, p.z) or world.terrain.height_at(p.x, p.z) > TerrainField.WATER_Y - 0.4:
		return null
	if ray.is_colliding() and target_distance() < k:
		return null
	return p


## 바닥에 모닥불을 놓을 위치. 몸 앞 1.6m.
func fire_spot() -> Vector3:
	var fwd := -transform.basis.z
	fwd.y = 0
	var p := global_position + fwd.normalized() * 1.6
	p.y = world.ground_at(p)
	return p


## 낚싯대 끝(미니게임 줄 그리기용). 오른손 앞쪽.
func rod_tip() -> Vector3:
	if hands != null and hands.fishing:
		return hands.rod_tip()
	return camera.global_transform * Vector3(0.25, 0.35, -1.6)
