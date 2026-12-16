extends Node3D
## 서리귀. 밤에 어둠 속에서 다가와 체온을 빼앗는다.
## 등불의 빛 반경과 모닥불 주변에는 들어오지 못한다. 불씨가 약할수록 가까이 온다.

const SPEED := 2.4
const TOUCH := 1.8
const CHILL := 12.0

var world: Node
var mat: StandardMaterial3D
var fade := 0.0


func _ready() -> void:
	add_to_group("frost")
	var mesh := MeshInstance3D.new()
	var shape := PrismMesh.new()
	shape.size = Vector3(0.9, 2.0, 0.9)
	mesh.mesh = shape
	mesh.position.y = 1.2
	mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.7, 0.9, 1.0, 0.0)
	mesh.material_override = mat
	add_child(mesh)


## 빛과 모닥불을 피해 플레이어에게 다가갈 다음 위치를 계산한다. 테스트에서도 쓴다.
static func step_toward(pos: Vector3, target: Vector3, light_radius: float, fires: Array, dt: float) -> Vector3:
	var to := target - pos
	to.y = 0
	var dist := to.length()
	var move := Vector3.ZERO
	if dist > 0.01:
		var dir := to / dist
		if dist > light_radius:
			move = dir * minf(SPEED * dt, dist - light_radius)
		else:
			move = -dir * SPEED * dt
	for f in fires:
		var away: Vector3 = pos - f
		away.y = 0
		var d := away.length()
		if d < CampfireState.WARM_RADIUS * 2.0 and d > 0.01:
			move += away / d * SPEED * dt
	return pos + move


func _process(delta: float) -> void:
	var night: bool = world.state.is_night()
	fade = clampf(fade + (delta if night else -delta) * 0.5, 0.0, 1.0)
	mat.albedo_color.a = 0.55 * fade
	if fade <= 0.0 and not night:
		queue_free()
		return
	var p := step_toward(global_position, world.player_position(), world.state.light_radius() * 0.9,
		world.lit_fire_positions(), delta)
	p.y = world.terrain.height_at(p.x, p.z)
	global_position = p


func chilling() -> bool:
	return fade > 0.5 and global_position.distance_to(world.player_position()) < TOUCH
