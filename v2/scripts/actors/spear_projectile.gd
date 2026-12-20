extends Node3D
## 던진 돌창. 포물선으로 날아가 짐승·새·그림자를 맞히거나 땅에 꽂힌다. 꽂힌 창은 다시 주울 수 있다.

const GRAVITY := 9.0
const DAMAGE := 3

var world: Node
var vel := Vector3.ZERO
var age := 0.0
var done := false
var last := Vector3.ZERO


func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = ItemMeshes.mesh("spear")
	m.material_override = ItemMeshes.material()
	m.rotation.y = PI * 0.5
	add_child(m)
	last = global_position


func _physics_process(delta: float) -> void:
	if done:
		return
	age += delta
	vel.y -= GRAVITY * delta
	var from := global_position
	var to := from + vel * delta
	# 나무·바위 같은 단단한 것
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [world.player.get_rid()]
	var hit := space.intersect_ray(q)
	global_position = to
	if vel.length() > 0.5:
		look_at(to + vel, Vector3.UP)
	# 짐승
	for a in get_tree().get_nodes_in_group("animal"):
		var box: Vector3 = a.KINDS[a.kind]["box"]
		var c: Vector3 = a.global_position + Vector3(0, box.y * 0.5, 0)
		if c.distance_to(to) < maxf(box.x, box.z) * 0.6 + 0.2:
			world.hit_animal(a, DAMAGE, world.player_position())
			world.sound.play_at(world, to, "spear_hit", 2.0, 30.0)
			_land(to, false)
			return
	# 2.17 서로 공격: 던진 창이 동료에게 꽂힌다(방장이 확인)
	var net: Node = world.net
	if net != null and net.is_online() and net.pvp:
		for id in net.mates:
			var mate: Node3D = net.mates[id]
			if is_instance_valid(mate) and not mate.dead and not mate.riding and Pvp.point_in_body(to, mate.global_position):
				mate.flinch()
				world.sound.play_at(world, to, "spear_hit", 2.0, 30.0)
				net.try_hit(int(id), "spear_throw")
				_land(to, false)
				return
	for f in get_tree().get_nodes_in_group("flock"):
		var i: int = f.hit_sphere(to, 0.25)
		if i >= 0:
			f.kill(i)
			_land(to, false)
			return
	for w in get_tree().get_nodes_in_group("wraith"):
		var wc: Vector3 = w.global_position + Vector3(0, 1.4, 0)
		if Vector2(wc.x - to.x, wc.z - to.z).length() < 0.6 and absf(wc.y - to.y) < 1.3:
			w.hurt(world.player_position(), 2.0)
			_land(to, false)
			return
	if not hit.is_empty():
		world.sound.play_at(world, hit.position, "spear_thunk", 0.0, 30.0)
		_land(hit.position - vel.normalized() * 0.3, false)
		return
	var ground: float = world.terrain.height_at(to.x, to.z)
	if world.terrain.is_water(to.x, to.z) and to.y < TerrainField.WATER_Y:
		world.sound.play_at(world, to, "plop", -2.0, 25.0)
		_land(Vector3(to.x, TerrainField.WATER_Y, to.z), false)
		return
	if to.y <= ground + 0.05:
		world.sound.play_at(world, to, "spear_stick", 0.0, 30.0)
		_land(Vector3(to.x, ground, to.z), true)
		return
	if age > 8.0:
		_land(to, false)


func _land(at: Vector3, stuck: bool) -> void:
	done = true
	var p: Node3D = world.spawn_pickup("spear", 1, at + Vector3(0, 0.05, 0), Vector3.ZERO if stuck else Vector3(0, 1.0, 0), false)
	if stuck and p != null:
		p.resting = true
		p.rotation = Vector3(0, rotation.y + PI * 0.5, -0.9)
	queue_free()
