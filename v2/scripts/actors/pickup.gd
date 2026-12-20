extends Node3D
## 땅에 떨어진 물건. 튀어 올랐다가 구르고 멈춘다. 가까이 걸어가거나 바라보고 E(좌클릭)로 줍는다.

const GRAVITY := 14.0
const LIFETIME := 1200.0
const MAGNET := 1.15

var world: Node
var id := "branch"
var amount := 1
var uid := 0
var vel := Vector3.ZERO
var spin := Vector3.ZERO
var resting := false
var floating := false
var age := 0.0
var radius := 0.1
var bob_t := 0.0
var taken := false
## 2.18: 남아 있는 시간(초). 쓰러질 때 떨군 가방 물건은 더 오래 남는다.
var lifetime := LIFETIME


func _ready() -> void:
	add_to_group("pickup")
	radius = ItemMeshes.radius(id)
	var copies := clampi(amount, 1, 4)
	for k in copies:
		var m := MeshInstance3D.new()
		m.mesh = ItemMeshes.mesh(id)
		var glow := ItemMeshes.glow_material(id)
		m.material_override = glow if glow != null else ItemMeshes.material()
		# 2.18: 떨군 도구는 손에 드는 모양 그대로 눕혀 놓는다
		if Items.TOOLS.has(id) and ToolMeshes.HELD.has(id):
			m.mesh = ToolMeshes.mesh(id)
			m.material_override = Shapes.material(0.8)
			m.rotation = Vector3(0, 0, PI * 0.5) if id != "gun" else Vector3.ZERO
		if k > 0:
			var a := float(k) / copies * TAU + 0.4
			m.position = Vector3(cos(a), 0.0, sin(a)) * radius * 1.4
			m.rotation.y = a * 1.7
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if radius < 0.07 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(m)
	if spin == Vector3.ZERO and not resting:
		spin = Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))


func describe() -> String:
	return "%s ×%d" % [Items.label(id), amount] if amount > 1 else Items.label(id)


func actions() -> Array[String]:
	return ["E  줍기"]


func can_take() -> bool:
	return not taken and age > 0.35


func _process(delta: float) -> void:
	age += delta
	if world == null:
		return
	if age > lifetime and world.player_position().distance_to(global_position) > 40.0:
		queue_free()
		return
	var terrain: TerrainField = world.terrain
	if resting:
		if floating:
			bob_t += delta
			position.y = TerrainField.WATER_Y + 0.02 + sin(bob_t * 1.6 + uid) * 0.03
			rotation.z = sin(bob_t * 1.1 + uid) * 0.08
		return
	vel.y -= GRAVITY * delta
	position += vel * delta
	rotation += spin * delta
	# 2.18: 집 바닥 위에 떨군 물건은 바닥에 놓인다
	var ground: float = world.ground_at(position)
	var water := terrain.is_water(position.x, position.z)
	if water and position.y < TerrainField.WATER_Y and ground < TerrainField.WATER_Y - 0.1:
		if id in ItemMeshes.FLOATS:
			vel *= 0.2
			resting = true
			floating = true
			rotation = Vector3(0, rotation.y, 0)
			return
		vel *= 0.85
		vel.y = maxf(vel.y, -2.0)
	if position.y < ground + 0.01:
		position.y = ground + 0.01
		if absf(vel.y) < 1.4 and Vector2(vel.x, vel.z).length() < 1.0:
			resting = true
			vel = Vector3.ZERO
			var n := terrain.normal_at(position.x, position.z)
			var b := Basis(Vector3.UP, rotation.y)
			var axis := Vector3.UP.cross(n)
			if axis.length() > 0.001:
				b = Basis(axis.normalized(), Vector3.UP.angle_to(n)) * b
			basis = b
			return
		vel.y = absf(vel.y) * 0.32
		vel.x *= 0.55
		vel.z *= 0.55
		spin *= 0.5
		var n2 := terrain.normal_at(position.x, position.z)
		vel += Vector3(n2.x, 0, n2.z) * 1.2


## 플레이어 쪽으로 끌려오며 사라지는 짧은 연출.
func fly_to(target: Vector3) -> void:
	taken = true
	var tw := create_tween()
	tw.tween_property(self, "global_position", target, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale", Vector3.ONE * 0.3, 0.18)
	tw.tween_callback(queue_free)
