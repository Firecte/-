extends CharacterBody3D
## 토끼와 사슴. 평소에는 풀을 뜯다가 가까이 오면 달아난다.
## 사냥하면 고기(먹거리)와 기름(불씨 연료)을 준다. 둘 중 무엇에 쓸지가 선택이다.

const KINDS := {
	"rabbit": {"name": "토끼", "health": 2, "speed": 5.5, "hop": 0.22, "box": Vector3(0.4, 0.45, 0.6),
		"loot": {"meat": 1, "tallow": 1}},
	"deer": {"name": "사슴", "health": 3, "speed": 6.8, "hop": 0.0, "box": Vector3(0.6, 1.5, 1.4),
		"loot": {"meat": 2, "tallow": 2}},
}
const FLEE_CHANCE := 0.45

var kind := "rabbit"
var health := 2
var world: Node
var rng := RandomNumberGenerator.new()
var heading := Vector3.FORWARD
var wander_timer := 0.0
var flee_timer := 0.0
var flinch := 0.0
var t := 0.0
var dying := 0.0
var rig: Node3D
var legs: Array[Node3D] = []
var flash_mats: Array[StandardMaterial3D] = []
var flash := 0.0


func setup(kind_name: String, world_node: Node, seed_value: int) -> void:
	kind = kind_name
	world = world_node
	rng.seed = seed_value
	health = KINDS[kind]["health"]


func _ready() -> void:
	add_to_group("animal")
	rig = Node3D.new()
	add_child(rig)
	if kind == "rabbit":
		_build_rabbit()
	else:
		_build_deer()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = KINDS[kind]["box"]
	col.shape = shape
	col.position.y = shape.size.y * 0.5
	add_child(col)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	flash_mats.append(m)
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	(parent if parent != null else rig).add_child(m)
	return m


func _sphere(r: float, h: float = -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = 10
	s.rings = 6
	return s


func _build_rabbit() -> void:
	var fur := _mat(Color(0.64, 0.55, 0.44).lerp(Color(0.5, 0.45, 0.4), rng.randf()))
	var pale := _mat(Color(0.93, 0.9, 0.84))
	var dark := _mat(Color(0.08, 0.06, 0.05))
	var body := _part(_sphere(0.2, 0.36), fur, Vector3(0, 0.22, 0.04))
	body.scale = Vector3(1.0, 1.0, 1.35)
	_part(_sphere(0.13), fur, Vector3(0, 0.36, -0.2))
	for side in [-1.0, 1.0]:
		var ear := _part(_sphere(0.045, 0.26), fur, Vector3(side * 0.05, 0.53, -0.17), Vector3(-0.25, 0, side * 0.18))
		ear.scale = Vector3(1, 1, 0.5)
		_part(_sphere(0.022), dark, Vector3(side * 0.085, 0.39, -0.3))
		var foot := _part(_sphere(0.06, 0.1), fur, Vector3(side * 0.1, 0.06, 0.16))
		foot.scale = Vector3(1, 1, 1.8)
		legs.append(foot)
	_part(_sphere(0.06), pale, Vector3(0, 0.27, 0.3))
	_part(_sphere(0.025), _mat(Color(0.85, 0.55, 0.55)), Vector3(0, 0.34, -0.33))


func _build_deer() -> void:
	var coat := _mat(Color(0.55, 0.36, 0.22).lerp(Color(0.48, 0.32, 0.2), rng.randf()))
	var pale := _mat(Color(0.9, 0.84, 0.74))
	var horn := _mat(Color(0.78, 0.7, 0.58))
	var dark := _mat(Color(0.07, 0.05, 0.04))
	var body := _part(_sphere(0.34, 0.6), coat, Vector3(0, 0.95, 0.05))
	body.scale = Vector3(0.95, 1.0, 1.9)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.09
	neck.bottom_radius = 0.15
	neck.height = 0.6
	_part(neck, coat, Vector3(0, 1.28, -0.52), Vector3(-0.6, 0, 0))
	var head := _part(_sphere(0.14, 0.24), coat, Vector3(0, 1.55, -0.72))
	head.scale = Vector3(0.9, 1.0, 1.6)
	_part(_sphere(0.05), dark, Vector3(0, 1.52, -0.93))
	for side in [-1.0, 1.0]:
		_part(_sphere(0.025), dark, Vector3(side * 0.1, 1.6, -0.76))
		var ear := _part(_sphere(0.05, 0.18), coat, Vector3(side * 0.13, 1.68, -0.62), Vector3(0, 0, side * 0.9))
		ear.scale = Vector3(1, 1, 0.5)
		var antler := CylinderMesh.new()
		antler.top_radius = 0.012
		antler.bottom_radius = 0.025
		antler.height = 0.45
		_part(antler, horn, Vector3(side * 0.09, 1.85, -0.66), Vector3(-0.3, 0, side * 0.45))
		_part(antler, horn, Vector3(side * 0.18, 1.92, -0.6), Vector3(0.4, 0, side * 0.9))
	var leg_mesh := CylinderMesh.new()
	leg_mesh.top_radius = 0.06
	leg_mesh.bottom_radius = 0.035
	leg_mesh.height = 0.75
	for z in [-0.45, 0.5]:
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.17, 0.78, z)
			rig.add_child(pivot)
			_part(leg_mesh, coat, Vector3(0, -0.38, 0), Vector3.ZERO, pivot)
			legs.append(pivot)
	_part(_sphere(0.08), pale, Vector3(0, 1.1, 0.68))


func describe() -> String:
	return "%s  %d / %d" % [KINDS[kind]["name"], health, KINDS[kind]["health"]]


func actions() -> Array[String]:
	return ["좌클릭  사냥"]


func _physics_process(delta: float) -> void:
	t += delta
	if dying > 0.0:
		dying += delta
		rig.rotation.z = minf(PI * 0.5, dying * 4.0)
		rig.scale = Vector3.ONE * maxf(0.01, 1.0 - maxf(0.0, dying - 1.0))
		if dying > 2.0:
			queue_free()
		return
	var info: Dictionary = KINDS[kind]
	var speed := 0.0
	var player_pos: Vector3 = world.player_position()
	var away := global_position - player_pos
	away.y = 0
	var spook := 7.0 if world.state.running else 4.5
	if flee_timer > 0.0:
		flee_timer -= delta
		heading = heading.lerp(away.normalized(), 0.08).normalized()
		speed = info["speed"]
	elif away.length() < spook:
		heading = heading.lerp(away.normalized(), 0.2).normalized()
		speed = info["speed"] * 0.6
	else:
		wander_timer -= delta
		if wander_timer <= 0.0:
			wander_timer = rng.randf_range(2.0, 5.0)
			var a := rng.randf() * TAU
			heading = Vector3(cos(a), 0, sin(a))
		speed = 1.1 if wander_timer > 1.5 else 0.0
	var ahead := global_position + heading * 1.5
	if not world.terrain.inside(ahead.x, ahead.z, 10.0) or world.terrain.height_at(ahead.x, ahead.z) < world.terrain.WATER_Y + 0.2:
		heading = Vector3(-heading.z, 0, heading.x)
	velocity.x = heading.x * speed
	velocity.z = heading.z * speed
	velocity.y = -9.0 if not is_on_floor() else -1.0
	move_and_slide()
	var ground: float = world.terrain.height_at(global_position.x, global_position.z)
	if global_position.y < ground - 0.6:
		global_position.y = ground + 0.1
	if speed > 0.1:
		var cur := -global_transform.basis.z
		var want := Vector3(heading.x, 0, heading.z).normalized()
		var blended := cur.lerp(want, minf(1.0, delta * 8.0))
		if blended.length() > 0.01:
			look_at(global_position + blended, Vector3.UP)
	_animate(delta, speed)


func _animate(delta: float, speed: float) -> void:
	flinch = maxf(0.0, flinch - delta * 4.0)
	flash = maxf(0.0, flash - delta * 5.0)
	var hop: float = KINDS[kind]["hop"]
	if kind == "rabbit":
		var cycle := absf(sin(t * (12.0 if speed > 3.0 else 7.0))) if speed > 0.1 else 0.0
		rig.position.y = cycle * hop + flinch * 0.2
		rig.rotation.x = -cycle * 0.25 if speed > 0.1 else sin(t * 1.3) * 0.03
	else:
		var gait := sin(t * (11.0 if speed > 3.0 else 6.0))
		for i in legs.size():
			var phase := 1.0 if i % 3 == 0 else -1.0
			legs[i].rotation.x = gait * phase * (0.6 if speed > 0.1 else 0.0)
		rig.position.y = absf(gait) * (0.08 if speed > 3.0 else 0.0) + flinch * 0.15
		rig.rotation.x = 0.0 if speed > 0.1 else sin(t * 0.7) * 0.05
	for m in flash_mats:
		m.emission_enabled = flash > 0.0
		m.emission = Color(1.0, 0.9, 0.8) * flash


## 좌클릭 명중. 쓰러뜨리면 전리품을, 아니면 빈 사전을 돌려준다.
func hit() -> Dictionary:
	if dying > 0.0:
		return {}
	health -= 1
	flinch = 1.0
	flash = 1.0
	Fx.burst(world, global_position + Vector3(0, 0.4, 0), "fur")
	if health <= 0:
		dying = 0.01
		remove_from_group("animal")
		return KINDS[kind]["loot"].duplicate()
	if flee_timer <= 0.0:
		flee_timer = 6.0 if rng.randf() < FLEE_CHANCE else 1.2
	return {}
