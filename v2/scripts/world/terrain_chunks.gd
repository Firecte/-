extends Node3D
## 지형 그리기. 64m 덩어리마다 먼 거리용 거친 메시(8m 간격)를 처음에 모두 만들고,
## 플레이어 가까운 덩어리는 고운 메시(2m 간격)를 일꾼 스레드에서 만들어 바꿔 끼운다.
## 비행기로 빠르게 날아도 앞쪽 덩어리가 미리 고와지도록 반경을 넉넉히 둔다.

const NEAR_RADIUS := 260.0
const DROP_RADIUS := 360.0
const APPLY_PER_FRAME := 3

var terrain: TerrainField
var material: ShaderMaterial
var far := {}
var near := {}
var pending := {}
var results := {}
var mutex := Mutex.new()
var focus := Vector3.ZERO
var check_timer := 0.0


func setup(field: TerrainField) -> void:
	terrain = field
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader")


func set_wet(w: float) -> void:
	material.set_shader_parameter("wet", w)


func build_far() -> void:
	for cz in TerrainField.CHUNKS:
		for cx in TerrainField.CHUNKS:
			var mi := _instance(terrain.chunk_arrays(cx, cz, 8, true))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			far[Vector2i(cx, cz)] = mi


## 시작할 때 가까운 덩어리를 바로 만든다. (일꾼을 기다리지 않음)
func build_near_now(at: Vector3, radius: float) -> void:
	focus = at
	for key in _wanted(radius):
		if not near.has(key):
			_apply(key, terrain.chunk_arrays(key.x, key.y, 32))


func _instance(arrays: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


func _center(key: Vector2i) -> Vector3:
	return Vector3((key.x + 0.5) * TerrainField.CHUNK - TerrainField.HALF, 0, (key.y + 0.5) * TerrainField.CHUNK - TerrainField.HALF)


func _wanted(radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cz in TerrainField.CHUNKS:
		for cx in TerrainField.CHUNKS:
			var key := Vector2i(cx, cz)
			var c := _center(key)
			if Vector2(c.x - focus.x, c.z - focus.z).length() < radius:
				out.append(key)
	out.sort_custom(func(a, b): return _center(a).distance_squared_to(focus) < _center(b).distance_squared_to(focus))
	return out


func _process(delta: float) -> void:
	check_timer -= delta
	if check_timer <= 0.0:
		check_timer = 0.25
		for key in _wanted(NEAR_RADIUS):
			if not near.has(key) and not pending.has(key):
				pending[key] = WorkerThreadPool.add_task(_build_task.bind(key), false, "terrain chunk")
		for key in near.keys():
			var c := _center(key)
			if Vector2(c.x - focus.x, c.z - focus.z).length() > DROP_RADIUS:
				near[key].queue_free()
				near.erase(key)
				far[key].visible = true
	var applied := 0
	mutex.lock()
	var ready_keys := results.keys()
	mutex.unlock()
	for key in ready_keys:
		if applied >= APPLY_PER_FRAME:
			break
		mutex.lock()
		var arrays: Array = results[key]
		results.erase(key)
		mutex.unlock()
		WorkerThreadPool.wait_for_task_completion(pending[key])
		pending.erase(key)
		_apply(key, arrays)
		applied += 1


func _build_task(key: Vector2i) -> void:
	var arrays := terrain.chunk_arrays(key.x, key.y, 32)
	mutex.lock()
	results[key] = arrays
	mutex.unlock()


func _apply(key: Vector2i, arrays: Array) -> void:
	if near.has(key):
		return
	var c := _center(key)
	if Vector2(c.x - focus.x, c.z - focus.z).length() > DROP_RADIUS:
		return
	var mi := _instance(arrays)
	add_child(mi)
	near[key] = mi
	if far.has(key):
		far[key].visible = false


func _exit_tree() -> void:
	for key in pending:
		WorkerThreadPool.wait_for_task_completion(pending[key])
	pending.clear()
