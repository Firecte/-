extends Node3D
## 서리귀. 밤에 어둠 속에서 다가와 체온을 빼앗는다.
## 등불 빛의 안쪽과 모닥불 주변에는 들어오지 못한다. 불씨가 약할수록 가까이 온다.

const SPEED := 2.4
const TOUCH := 1.8
const LIGHT_RESPECT := 0.55
const CHILL_RADIUS := 4.0
const CHILL_MAX := 9.0

var world: Node
var mat: ShaderMaterial
var fade := 0.0
var t := 0.0
var body: MeshInstance3D
var eyes: Array[MeshInstance3D] = []
var whisper: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("frost")
	body = MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.18
	shape.bottom_radius = 0.55
	shape.height = 2.1
	shape.radial_segments = 10
	shape.rings = 6
	body.mesh = shape
	body.position.y = 1.25
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/wraith.gdshader")
	mat.set_shader_parameter("height", 2.1)
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	var hood := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.6
	hood.mesh = sphere
	hood.position.y = 2.35
	hood.material_override = mat
	add_child(hood)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.75, 0.95, 1.0)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.045
		em.height = 0.09
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.11, 2.36, -0.27)
		add_child(eye)
		eyes.append(eye)
	var frost := Fx.sparks(0.6)
	var fm := frost.process_material.duplicate() as ParticleProcessMaterial
	fm.color_ramp = Fx.gradient([[0.0, Color(0.7, 0.9, 1.0, 0.9)], [1.0, Color(0.4, 0.6, 1.0, 0.0)]])
	fm.gravity = Vector3(0, -0.3, 0)
	frost.process_material = fm
	frost.position.y = 1.2
	add_child(frost)
	if world != null and world.sound != null:
		whisper = world.sound.loop_3d(self, "whisper", -10.0, 14.0)


## 빛과 불을 피해 플레이어에게 다가갈 다음 위치를 계산한다. 테스트에서도 쓴다.
## fires의 각 원소는 Vector4(x, y, z, 반경)이다.
static func step_toward(pos: Vector3, target: Vector3, light_radius: float, fires: Array, dt: float) -> Vector3:
	var to := target - pos
	to.y = 0
	var dist := to.length()
	var hold := light_radius * LIGHT_RESPECT
	var move := Vector3.ZERO
	if dist > 0.01:
		var dir := to / dist
		if dist > hold:
			move = dir * minf(SPEED * dt, dist - hold)
		else:
			move = -dir * SPEED * 0.8 * dt
		# 정면으로만 오지 않고 둘레를 맴돈다.
		move += Vector3(-dir.z, 0, dir.x) * SPEED * 0.25 * dt
	for f in fires:
		var away := pos - Vector3(f.x, f.y, f.z)
		away.y = 0
		var d := away.length()
		var keep: float = f.w * 1.6
		if d < keep and d > 0.01:
			move += away / d * SPEED * 2.0 * dt * (1.0 - d / keep + 0.3)
	return pos + move


## 서리귀가 이 거리에 있을 때 초당 빼앗는 체온.
static func chill_at(dist: float) -> float:
	if dist >= CHILL_RADIUS:
		return 0.0
	return CHILL_MAX * (1.0 - dist / CHILL_RADIUS)


func _process(delta: float) -> void:
	t += delta
	var night: bool = world.state.is_night()
	fade = clampf(fade + (delta if night else -delta) * 0.5, 0.0, 1.0)
	mat.set_shader_parameter("fade", fade)
	if whisper != null:
		whisper.volume_db = lerpf(-40.0, -8.0, fade)
	if fade <= 0.0 and not night:
		queue_free()
		return
	var p := step_toward(global_position, world.player_position(), world.state.light_radius(), world.fire_sources(), delta)
	p.y = world.terrain.height_at(p.x, p.z) + sin(t * 1.7) * 0.12
	global_position = p
	var look: Vector3 = world.player_position()
	look.y = global_position.y
	if global_position.distance_to(look) > 0.1:
		look_at(look, Vector3.UP)
	for e in eyes:
		e.visible = fade > 0.3


func chill() -> float:
	if fade < 0.4:
		return 0.0
	return chill_at(global_position.distance_to(world.player_position())) * fade
