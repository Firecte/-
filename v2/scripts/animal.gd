extends CharacterBody3D
## 토끼와 사슴. 평소에는 풀을 뜯다가 가까이 오면 달아난다.
## 사냥하면 고기(먹거리)와 기름(불씨 연료)을 준다. 둘 중 무엇에 쓸지가 선택이다.

const KINDS := {
	"rabbit": {"name": "토끼", "health": 2, "speed": 5.5, "size": Vector3(0.35, 0.3, 0.55),
		"color": Color(0.62, 0.55, 0.45), "loot": {"meat": 1, "tallow": 1}},
	"deer": {"name": "사슴", "health": 3, "speed": 6.5, "size": Vector3(0.5, 0.9, 1.3),
		"color": Color(0.50, 0.33, 0.20), "loot": {"meat": 2, "tallow": 2}},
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
var body: MeshInstance3D


func setup(kind_name: String, world_node: Node, seed_value: int) -> void:
	kind = kind_name
	world = world_node
	rng.seed = seed_value
	health = KINDS[kind]["health"]


func _ready() -> void:
	add_to_group("animal")
	var info: Dictionary = KINDS[kind]
	body = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = info["size"]
	body.mesh = box
	body.position.y = info["size"].y * 0.5 + 0.05
	var m := StandardMaterial3D.new()
	m.albedo_color = info["color"]
	body.material_override = m
	add_child(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = info["size"]
	col.shape = shape
	col.position = body.position
	add_child(col)


func describe() -> String:
	return "%s  %d / %d" % [KINDS[kind]["name"], health, KINDS[kind]["health"]]


func _physics_process(delta: float) -> void:
	var info: Dictionary = KINDS[kind]
	var speed := 0.0
	var player_pos: Vector3 = world.player_position()
	var away := global_position - player_pos
	away.y = 0
	if flee_timer > 0.0:
		flee_timer -= delta
		heading = heading.lerp(away.normalized(), 0.08).normalized()
		speed = info["speed"]
	elif away.length() < 5.0:
		heading = away.normalized()
		speed = info["speed"] * 0.6
	else:
		wander_timer -= delta
		if wander_timer <= 0.0:
			wander_timer = rng.randf_range(2.0, 5.0)
			var a := rng.randf() * TAU
			heading = Vector3(cos(a), 0, sin(a))
		speed = 1.0 if wander_timer > 1.5 else 0.0
	var next := global_position + heading * speed * delta
	if not world.terrain.inside(next.x, next.z, 10.0):
		heading = -heading
	velocity.x = heading.x * speed
	velocity.z = heading.z * speed
	velocity.y = -9.0 if not is_on_floor() else -1.0
	move_and_slide()
	if global_position.y < world.terrain.height_at(global_position.x, global_position.z) - 1.0:
		global_position.y = world.terrain.height_at(global_position.x, global_position.z) + 0.2
	if speed > 0.1:
		look_at(global_position + heading, Vector3.UP)
	flinch = maxf(0.0, flinch - delta * 4.0)
	body.position.y = info["size"].y * 0.5 + 0.05 + flinch * 0.25 + (absf(sin(Time.get_ticks_msec() * 0.015)) * 0.12 if flee_timer > 0 else 0.0)


## 좌클릭 명중. 쓰러뜨리면 전리품을, 아니면 빈 사전을 돌려준다.
func hit() -> Dictionary:
	health -= 1
	flinch = 1.0
	if health <= 0:
		queue_free()
		return KINDS[kind]["loot"]
	if flee_timer <= 0.0:
		flee_timer = 6.0 if rng.randf() < FLEE_CHANCE else 1.2
	return {}
