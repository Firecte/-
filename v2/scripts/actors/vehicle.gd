extends StaticBody3D
## 탈것: 낡은 자동차(땅), 나무 배(물), 수상비행기(물에서 떠올라 하늘로).
## 처음엔 고장 나 있어 재료로 고쳐야 한다. 불씨로 움직이므로 타는 동안 불씨가 더 빨리 준다.
## W/S 속도, A/D 방향, 비행기는 Space로 기수를 들고 Ctrl로 내린다. E로 타고 내린다.

const NAMES := {"car": "낡은 자동차", "boat": "나무 배", "plane": "수상비행기"}
const REPAIR := {
	"car": {"scrap": 6, "log": 2, "hide": 2},
	"boat": {"log": 5, "resin": 3, "fiber": 4},
	"plane": {"scrap": 10, "log": 3, "hide": 3, "fish_oil": 2},
}
const MAX_SPEED := {"car": 17.0, "boat": 9.0, "plane": 34.0}
const CEILING := 74.0

var world: Node
var kind := "car"
var repaired := false
var driver: Node = null
var speed_v := 0.0
var climb := 0.0
var flying := false
var bank := 0.0
var pitch := 0.0
var t := 0.0
var model: Node3D
var wheels: Array[Node3D] = []
var prop: Node3D
var engine: AudioStreamPlayer3D
var lights: Array[SpotLight3D] = []
var glow_mat: StandardMaterial3D
var bump := 0.0
var water_t := 0.0
## LAN 동료가 운전 중일 때 받은 위치와 기울기
var remote_target := Vector3.INF
var remote_rot := Vector3.ZERO


func _ready() -> void:
	add_to_group("vehicle")
	model = Node3D.new()
	add_child(model)
	glow_mat = StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.5, 0.15)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.45, 0.12)
	glow_mat.emission_energy_multiplier = 0.2
	match kind:
		"car":
			_build_car()
		"boat":
			_build_boat()
		"plane":
			_build_plane()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = {"car": Vector3(1.9, 1.5, 3.8), "boat": Vector3(1.6, 0.9, 3.6), "plane": Vector3(2.0, 1.8, 5.0)}[kind]
	col.shape = shape
	col.position.y = shape.size.y * 0.5
	add_child(col)
	if world != null and world.sound != null:
		engine = world.sound.loop_3d(self, "engine_" + kind, -80.0, 50.0)
	_refresh_look()


func _mi(mesh: Mesh, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Shapes.material(0.75, 0.1)
	(parent if parent != null else model).add_child(m)
	return m


## 비쳐 보이는 유리판
func _glass(size: Vector3, pos: Vector3, rot: Vector3) -> void:
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	g.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62, 0.76, 0.8, 0.16)
	mat.roughness = 0.08
	mat.metallic_specular = 0.8
	g.material_override = mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.position = pos
	g.rotation = rot
	model.add_child(g)


func _build_car() -> void:
	var st := Shapes.begin()
	var paint := Color(0.36, 0.42, 0.38)
	var rust := Color(0.45, 0.28, 0.18)
	var dark := Color(0.16, 0.16, 0.17)
	var leather := Color(0.34, 0.22, 0.15)
	# 차체와 앞 덮개
	Shapes.box(st, Vector3(1.8, 0.5, 3.7), Shapes.xf(Vector3(0, 0.7, 0)), paint)
	Shapes.box(st, Vector3(1.7, 0.08, 1.3), Shapes.xf(Vector3(0, 0.98, -1.15)), paint.lightened(0.05))
	Shapes.box(st, Vector3(1.86, 0.18, 0.25), Shapes.xf(Vector3(0, 0.5, -1.9)), Color(0.25, 0.25, 0.26))
	Shapes.box(st, Vector3(1.86, 0.18, 0.25), Shapes.xf(Vector3(0, 0.5, 1.9)), Color(0.25, 0.25, 0.26))
	Shapes.box(st, Vector3(0.6, 0.3, 0.02), Shapes.xf(Vector3(0.5, 0.72, -1.86)), rust)
	# 지붕 없는 운전석: 낮은 문, 계기판, 좌석 둘, 뒤 안전대
	for side in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.07, 0.3, 1.4), Shapes.xf(Vector3(0.87 * side, 1.1, 0.25)), paint.darkened(0.06))
		Shapes.box(st, Vector3(0.6, 0.14, 0.55), Shapes.xf(Vector3(0.4 * side, 1.02, 0.32)), leather)
		Shapes.box(st, Vector3(0.6, 0.6, 0.1), Shapes.xf(Vector3(0.4 * side, 1.3, 0.64), Vector3(0.18, 0, 0)), leather.darkened(0.1))
		Shapes.stick(st, Vector3(0.84 * side, 0.95, 1.0), Vector3(0.84 * side, 1.72, 1.0), 0.035, 0.035, dark, 6)
		# 앞 유리 틀 기둥
		Shapes.stick(st, Vector3(0.82 * side, 1.0, -0.6), Vector3(0.82 * side, 1.86, -0.5), 0.03, 0.03, dark, 6)
	Shapes.stick(st, Vector3(-0.84, 1.72, 1.0), Vector3(0.84, 1.72, 1.0), 0.035, 0.035, dark, 6)
	Shapes.stick(st, Vector3(-0.82, 1.86, -0.5), Vector3(0.82, 1.86, -0.5), 0.025, 0.025, dark, 6)
	Shapes.box(st, Vector3(1.64, 0.22, 0.14), Shapes.xf(Vector3(0, 1.1, -0.46)), paint.darkened(0.25))
	# 뒤 짐칸과 예비 바퀴
	for side in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.07, 0.3, 0.8), Shapes.xf(Vector3(0.87 * side, 1.1, 1.45)), paint.darkened(0.06))
	Shapes.box(st, Vector3(1.8, 0.3, 0.07), Shapes.xf(Vector3(0, 1.1, 1.85)), paint.darkened(0.06))
	Shapes.box(st, Vector3(0.5, 0.02, 0.6), Shapes.xf(Vector3(-0.4, 0.96, 1.4)), rust)
	Shapes.cyl(st, 0.3, 0.3, 0.18, Shapes.xf(Vector3(0, 1.12, 1.98), Vector3(PI * 0.5, 0, 0)), Color(0.1, 0.1, 0.1), 12)
	# 불씨 엔진: 앞 덮개 위의 쇠 화로
	Shapes.cyl(st, 0.16, 0.2, 0.25, Shapes.xf(Vector3(0, 1.1, -1.2)), Color(0.2, 0.2, 0.2), 8)
	# 운전대
	Shapes.stick(st, Vector3(-0.4, 1.05, -0.42), Vector3(-0.4, 1.2, -0.24), 0.025, 0.025, dark, 5)
	Shapes.cyl(st, 0.17, 0.17, 0.03, Shapes.xf(Vector3(-0.4, 1.22, -0.22), Vector3(-1.0, 0, 0)), Color(0.15, 0.15, 0.15), 12)
	_mi(Shapes.finish(st))
	_glass(Vector3(1.6, 0.82, 0.02), Vector3(0, 1.43, -0.55), Vector3(0.12, 0, 0))
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.12
	gm.height = 0.16
	glow.mesh = gm
	glow.material_override = glow_mat
	glow.position = Vector3(0, 1.24, -1.2)
	model.add_child(glow)
	for x in [-0.88, 0.88]:
		for z in [-1.25, 1.25]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.38, z)
			model.add_child(w)
			var ws := Shapes.begin()
			Shapes.cyl(ws, 0.38, 0.38, 0.3, Shapes.xf(Vector3.ZERO, Vector3(0, 0, PI * 0.5)), Color(0.1, 0.1, 0.1), 12)
			Shapes.cyl(ws, 0.2, 0.2, 0.32, Shapes.xf(Vector3.ZERO, Vector3(0, 0, PI * 0.5)), Color(0.5, 0.5, 0.48), 8)
			_mi(Shapes.finish(ws), w)
			wheels.append(w)
	for x in [-0.6, 0.6]:
		var l := SpotLight3D.new()
		l.position = Vector3(x, 0.75, -1.95)
		l.rotation.x = -0.12
		l.spot_range = 30.0
		l.spot_angle = 28.0
		l.light_energy = 2.5
		l.light_color = Color(1.0, 0.85, 0.6)
		l.visible = false
		model.add_child(l)
		lights.append(l)


func _build_boat() -> void:
	var st := Shapes.begin()
	var wood := Color(0.5, 0.35, 0.22)
	for k in 4:
		var y := 0.15 + k * 0.17
		var w := 1.1 + k * 0.12
		Shapes.box(st, Vector3(w, 0.16, 3.0 - k * 0.05), Shapes.xf(Vector3(0, y, 0.15)), wood.darkened(k * 0.05))
	for side in [-1.0, 1.0]:
		Shapes.box(st, Vector3(0.08, 0.6, 1.3), Shapes.xf(Vector3(0.45 * side, 0.45, -1.55), Vector3(0, -0.38 * side, 0)), wood)
	Shapes.box(st, Vector3(1.3, 0.06, 0.3), Shapes.xf(Vector3(0, 0.62, 0.6)), wood.lightened(0.1))
	Shapes.box(st, Vector3(1.3, 0.06, 0.3), Shapes.xf(Vector3(0, 0.62, -0.5)), wood.lightened(0.1))
	Shapes.box(st, Vector3(1.2, 0.05, 2.6), Shapes.xf(Vector3(0, 0.26, 0.2)), wood.darkened(0.2))
	Shapes.cyl(st, 0.14, 0.17, 0.3, Shapes.xf(Vector3(0, 0.6, 1.45)), Color(0.2, 0.2, 0.2), 8)
	_mi(Shapes.finish(st))
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.11
	gm.height = 0.15
	glow.mesh = gm
	glow.material_override = glow_mat
	glow.position = Vector3(0, 0.78, 1.45)
	model.add_child(glow)
	prop = Node3D.new()
	prop.position = Vector3(0, 0.1, 1.75)
	model.add_child(prop)
	var ps := Shapes.begin()
	for k in 3:
		Shapes.box(ps, Vector3(0.05, 0.3, 0.02), Shapes.xf(Vector3.ZERO, Vector3(0, 0, k * TAU / 3.0)), Color(0.5, 0.5, 0.48))
	_mi(Shapes.finish(ps), prop)


func _build_plane() -> void:
	var st := Shapes.begin()
	var body := Color(0.72, 0.62, 0.42)
	var trim := Color(0.62, 0.22, 0.14)
	Shapes.ball(st, 0.55, Shapes.xf(Vector3(0, 1.3, 0.2), Vector3.ZERO, Vector3(1.0, 1.0, 4.4)), body, 10, 6)
	Shapes.box(st, Vector3(8.4, 0.1, 1.3), Shapes.xf(Vector3(0, 1.75, -0.4)), body.lightened(0.05))
	Shapes.box(st, Vector3(8.4, 0.03, 0.2), Shapes.xf(Vector3(0, 1.81, -0.95)), trim)
	Shapes.box(st, Vector3(2.8, 0.08, 0.8), Shapes.xf(Vector3(0, 1.45, 2.3)), body)
	Shapes.box(st, Vector3(0.08, 0.9, 0.8), Shapes.xf(Vector3(0, 1.85, 2.35)), trim)
	Shapes.box(st, Vector3(0.9, 0.35, 0.9), Shapes.xf(Vector3(0, 1.75, 0.0)), Color(0.4, 0.5, 0.55))
	for side in [-1.0, 1.0]:
		Shapes.ball(st, 0.25, Shapes.xf(Vector3(1.1 * side, 0.25, -0.1), Vector3.ZERO, Vector3(0.9, 0.8, 7.5)), Color(0.85, 0.82, 0.75), 8, 5)
		Shapes.stick(st, Vector3(1.1 * side, 0.4, -0.9), Vector3(0.45 * side, 1.05, -0.6), 0.04, 0.04, Color(0.3, 0.3, 0.3), 5)
		Shapes.stick(st, Vector3(1.1 * side, 0.4, 0.8), Vector3(0.45 * side, 1.05, 0.7), 0.04, 0.04, Color(0.3, 0.3, 0.3), 5)
		Shapes.stick(st, Vector3(2.4 * side, 1.72, -0.4), Vector3(1.1 * side, 0.45, -0.2), 0.03, 0.03, Color(0.3, 0.3, 0.3), 5)
	Shapes.cyl(st, 0.3, 0.42, 0.4, Shapes.xf(Vector3(0, 1.3, -2.2), Vector3(PI * 0.5, 0, 0)), Color(0.22, 0.22, 0.24), 10)
	# 날개 앞의 열린 조종석
	Shapes.box(st, Vector3(0.52, 0.06, 0.66), Shapes.xf(Vector3(0, 1.7, -1.35)), Color(0.12, 0.1, 0.09))
	Shapes.box(st, Vector3(0.6, 0.05, 0.08), Shapes.xf(Vector3(0, 1.72, -1.7)), trim)
	_mi(Shapes.finish(st))
	_glass(Vector3(0.56, 0.3, 0.02), Vector3(0, 1.86, -1.8), Vector3(0.5, 0, 0))
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.16
	gm.height = 0.2
	glow.mesh = gm
	glow.material_override = glow_mat
	glow.position = Vector3(0, 1.3, -2.42)
	model.add_child(glow)
	prop = Node3D.new()
	prop.position = Vector3(0, 1.3, -2.5)
	model.add_child(prop)
	var ps := Shapes.begin()
	Shapes.box(ps, Vector3(0.12, 2.0, 0.04), Shapes.xf(Vector3.ZERO), Color(0.35, 0.25, 0.16))
	_mi(Shapes.finish(ps), prop)


func _refresh_look() -> void:
	glow_mat.emission_energy_multiplier = 2.5 if driver != null else (0.6 if repaired else 0.0)
	glow_mat.albedo_color = Color(1.0, 0.5, 0.15) if repaired else Color(0.2, 0.18, 0.17)


# ── 상호작용 ─────────────────────────────────────────

func describe() -> String:
	if not repaired:
		return "%s · 고장 남" % NAMES[kind]
	return NAMES[kind]


func actions() -> Array[String]:
	if not repaired:
		var need: Dictionary = REPAIR[kind]
		var parts: Array[String] = []
		for id in need:
			var have: int = world.state.count(id)
			parts.append("%s %d/%d" % [Items.label(id), mini(have, need[id]), need[id]])
		return [Controls.hint("use", "고치기"), " · ".join(parts)]
	return [Controls.hint("use", "타기 (불씨로 움직여요)")]


func missing() -> Dictionary:
	var out := {}
	var need: Dictionary = REPAIR[kind]
	for id in need:
		if world.state.count(id) < need[id]:
			out[id] = need[id] - world.state.count(id)
	return out


func repair() -> bool:
	if repaired:
		return true
	if not missing().is_empty():
		return false
	var need: Dictionary = REPAIR[kind]
	for id in need:
		world.state.spend(id, need[id])
	repaired = true
	_refresh_look()
	return true


## 앉는 자리. 차체가 비탈이나 선회로 기울면 자리도 함께 기운다
## (예전에는 차체만 기울어 가파른 모래 언덕에서 좌석 등받이가 눈앞을 가렸다).
func seat_position() -> Vector3:
	var local := {"car": Vector3(-0.4, 0.36, 0.3), "boat": Vector3(0, 0.38, 0.55), "plane": Vector3(0, 0.74, -1.35)}[kind] as Vector3
	return model.global_transform * local


## 차체의 기울기(탈것 자신의 방향 기준). 탄 사람의 시선도 이만큼 함께 기운다.
func tilt() -> Basis:
	return model.transform.basis.orthonormalized()


func speed() -> float:
	return absf(speed_v)


func rumble() -> float:
	if driver == null:
		return 0.0
	return clampf(absf(speed_v) / 30.0, 0.0, 0.25) + bump


func is_flying() -> bool:
	return flying


func set_driver(d: Node) -> void:
	driver = d
	if d == null:
		remote_target = Vector3.INF
	_refresh_look()


## 내릴 자리: 옆쪽 마른 땅. 없으면 Vector3.INF
func exit_spot() -> Vector3:
	var terrain: TerrainField = world.terrain
	var right := global_transform.basis.x
	for k in 16:
		var a := float(k) / 16.0 * TAU
		for d: float in [2.2, 3.5, 5.0, 7.0]:
			var off := right.rotated(Vector3.UP, a) * d
			var p := global_position + off
			var h := terrain.height_at(p.x, p.z)
			if h > TerrainField.WATER_Y + 0.15 or not terrain.is_water(p.x, p.z):
				return Vector3(p.x, h + 0.2, p.z)
	return Vector3.INF


# ── 움직임 ───────────────────────────────────────────

func _physics_process(delta: float) -> void:
	t += delta
	bump = maxf(0.0, bump - delta * 2.0)
	if driver != null and driver.is_in_group("mate"):
		_follow_remote(delta)
		return
	var throttle := 0.0
	var steer := 0.0
	var lift := 0.0
	if driver != null and world.playing and not world.menu_open() and not world.chatting() and not world.state.dead:
		throttle = Input.get_axis("move_back", "move_forward")
		steer = Input.get_axis("move_right", "move_left")
		lift = (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("descend") else 0.0)
		if world.state.ember_out():
			throttle = 0.0
	match kind:
		"car":
			_drive_car(delta, throttle, steer)
		"boat":
			_drive_boat(delta, throttle, steer)
		"plane":
			_drive_plane(delta, throttle, steer, lift)
	if prop != null:
		prop.rotation.z += delta * (absf(speed_v) * 2.0 + (8.0 if driver != null else 0.0))
	if engine != null:
		engine.volume_db = lerpf(-26.0, -6.0, clampf(absf(speed_v) / MAX_SPEED[kind], 0.0, 1.0)) if driver != null else -80.0
		engine.pitch_scale = 0.7 + clampf(absf(speed_v) / MAX_SPEED[kind], 0.0, 1.0) * 0.8
	for l in lights:
		l.visible = driver != null and world.state.daylight() < 0.5


## 동료가 모는 탈것은 받은 위치를 부드럽게 따라간다.
func _follow_remote(delta: float) -> void:
	if remote_target == Vector3.INF:
		return
	var before := global_position
	global_position = global_position.lerp(remote_target, minf(1.0, delta * 8.0))
	rotation = Vector3(lerp_angle(rotation.x, remote_rot.x, minf(1.0, delta * 8.0)), lerp_angle(rotation.y, remote_rot.y, minf(1.0, delta * 8.0)), lerp_angle(rotation.z, remote_rot.z, minf(1.0, delta * 8.0)))
	speed_v = (global_position - before).length() / maxf(delta, 0.001)
	if prop != null:
		prop.rotation.z += delta * (speed_v * 2.0 + 8.0)
	if engine != null:
		engine.volume_db = lerpf(-26.0, -6.0, clampf(speed_v / MAX_SPEED[kind], 0.0, 1.0))


func _drive_car(delta: float, throttle: float, steer: float) -> void:
	var terrain: TerrainField = world.terrain
	var maxs: float = MAX_SPEED["car"]
	if throttle > 0.0:
		speed_v = move_toward(speed_v, maxs * throttle, 6.0 * delta)
	elif throttle < 0.0:
		speed_v = move_toward(speed_v, -6.0, (10.0 if speed_v > 0.0 else 4.0) * delta)
	else:
		speed_v = move_toward(speed_v, 0.0, 3.5 * delta)
	var turn := steer * clampf(absf(speed_v) / 5.0, 0.0, 1.0) * 1.2 * signf(speed_v if absf(speed_v) > 0.1 else 1.0)
	rotation.y += turn * delta
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var next := global_position + fwd * speed_v * delta
	var blocked := false
	if terrain.is_water(next.x, next.z) and terrain.height_at(next.x, next.z) < TerrainField.WATER_Y - 0.5:
		blocked = true
	if not terrain.inside(next.x, next.z, 30.0):
		blocked = true
	var n := terrain.normal_at(next.x, next.z)
	if n.y < 0.62 and speed_v * fwd.dot(Vector3(n.x, 0, n.z)) < 0.0:
		blocked = true
	if absf(speed_v) > 0.5:
		for i in world.forest.trees_near(next + fwd * signf(speed_v) * 1.4, 1.6):
			if world.forest.standing(i):
				blocked = true
				break
	if blocked:
		if absf(speed_v) > 4.0:
			world.sound.play_at(world, global_position, "thud", 2.0, 30.0)
			bump = 0.4
		speed_v = -speed_v * 0.25
		return
	global_position = Vector3(next.x, terrain.height_at(next.x, next.z), next.z)
	var up := terrain.normal_at(next.x, next.z)
	var target_basis := Basis(Vector3.UP, rotation.y)
	var axis := Vector3.UP.cross(up)
	if axis.length() > 0.001:
		target_basis = Basis(axis.normalized(), Vector3.UP.angle_to(up)) * target_basis
	model.transform.basis = model.transform.basis.slerp(Basis(Vector3.UP, 0).rotated(Vector3.UP, 0) * (Basis(Vector3.UP, -rotation.y) * target_basis), minf(1.0, delta * 8.0))
	for w in wheels:
		w.rotation.x -= speed_v * delta / 0.38
	if absf(speed_v) > 3.0 and terrain.desert_at(global_position.x, global_position.z) > 0.4 and fmod(t, 0.2) < delta:
		Fx.burst(world, global_position + Vector3(0, 0.3, 0) - fwd * 2.0, "sand")


func _drive_boat(delta: float, throttle: float, steer: float) -> void:
	var terrain: TerrainField = world.terrain
	var maxs: float = MAX_SPEED["boat"]
	speed_v = move_toward(speed_v, maxs * throttle if throttle >= 0.0 else -3.0 * -throttle, 3.0 * delta)
	if throttle == 0.0:
		speed_v = move_toward(speed_v, 0.0, 1.5 * delta)
	rotation.y += steer * clampf(absf(speed_v) / 3.0, 0.2, 1.0) * 0.9 * delta
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var next := global_position + fwd * speed_v * delta
	var probe := next + fwd * signf(speed_v) * 1.8
	if not terrain.is_water(probe.x, probe.z) or terrain.height_at(probe.x, probe.z) > TerrainField.WATER_Y - 0.45:
		if absf(speed_v) > 2.0:
			world.sound.play_at(world, global_position, "thud", -2.0, 30.0)
			bump = 0.25
		speed_v = 0.0
		next = global_position
	water_t += delta
	global_position = Vector3(next.x, TerrainField.WATER_Y - 0.25 + sin(water_t * 1.6) * 0.04, next.z)
	model.rotation = Vector3(sin(water_t * 1.3) * 0.03 + speed_v * 0.006, 0, sin(water_t * 1.1) * 0.04 - steer * speed_v * 0.01)
	if absf(speed_v) > 2.0 and fmod(t, 0.25) < delta:
		Fx.burst(world, global_position - fwd * 1.8 + Vector3(0, 0.1, 0), "splash")


func _drive_plane(delta: float, throttle: float, steer: float, lift: float) -> void:
	var terrain: TerrainField = world.terrain
	var maxs: float = MAX_SPEED["plane"]
	var fwd := -global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	if not flying:
		# 물 위: 배처럼 미끄러지다가 빠르면 떠오른다.
		speed_v = move_toward(speed_v, (maxs * 0.7) * maxf(throttle, 0.0), 4.0 * delta)
		if throttle <= 0.0:
			speed_v = move_toward(speed_v, 0.0, 2.5 * delta)
		rotation.y += steer * 0.8 * delta * clampf(speed_v / 4.0, 0.25, 1.0)
		var here_water := terrain.is_water(global_position.x, global_position.z) and terrain.height_at(global_position.x, global_position.z) < TerrainField.WATER_Y - 0.2
		if not here_water:
			# 땅에 내려앉은 비행기: 천천히 끌고(굴러) 물가로 간다.
			speed_v = clampf(speed_v, -3.0, 5.0)
			var land_next := global_position + fwd * speed_v * delta
			if terrain.normal_at(land_next.x, land_next.z).y > 0.8:
				global_position = Vector3(land_next.x, maxf(terrain.height_at(land_next.x, land_next.z), TerrainField.WATER_Y - 0.2), land_next.z)
			model.rotation = Vector3.ZERO
			return
		var next := global_position + fwd * speed_v * delta
		var probe := next + fwd * 3.0
		var on_water := terrain.is_water(probe.x, probe.z) and terrain.height_at(probe.x, probe.z) < TerrainField.WATER_Y - 0.4
		if not on_water and speed_v < 18.0:
			if speed_v > 3.0:
				world.sound.play_at(world, global_position, "thud", 0.0, 30.0)
				bump = 0.3
			speed_v = 0.0
			next = global_position
		water_t += delta
		global_position = Vector3(next.x, TerrainField.WATER_Y - 0.2 + sin(water_t * 1.4) * 0.04, next.z)
		pitch = lerpf(pitch, 0.0, delta * 3.0)
		if speed_v > 18.0 and lift > 0.0:
			flying = true
			climb = 3.0
			world.state.note("이륙했습니다! 오르기 {jump} · 내리기 {descend}. 물 위에서 천천히 내려앉으세요")
			world.sound.play("whoosh", -6.0)
		model.rotation = Vector3(-pitch, 0, sin(water_t) * 0.02)
		if speed_v > 6.0 and fmod(t, 0.2) < delta:
			Fx.burst(world, global_position - fwd * 2.5, "splash")
		return
	# 하늘
	speed_v = move_toward(speed_v, lerpf(20.0, maxs, maxf(throttle, 0.0)) if throttle >= 0.0 else 16.0, 5.0 * delta)
	bank = lerpf(bank, steer * 0.6, delta * 2.5)
	rotation.y += bank * 1.1 * delta
	climb = move_toward(climb, lift * 7.0 - (2.0 if speed_v < 20.0 else 0.0), 6.0 * delta)
	pitch = lerpf(pitch, climb * 0.04, delta * 3.0)
	var pos := global_position + fwd * speed_v * delta + Vector3(0, climb * delta, 0)
	var ground := terrain.height_at(pos.x, pos.z)
	var water := terrain.is_water(pos.x, pos.z) and ground < TerrainField.WATER_Y
	var floor_y := TerrainField.WATER_Y if water else ground
	pos.y = minf(pos.y, ground + CEILING)
	pos.x = clampf(pos.x, -TerrainField.HALF + 30.0, TerrainField.HALF - 30.0)
	pos.z = clampf(pos.z, -TerrainField.HALF + 30.0, TerrainField.HALF - 30.0)
	if pos.y <= floor_y + 0.2:
		flying = false
		if water and climb > -5.5:
			pos.y = TerrainField.WATER_Y - 0.2
			speed_v *= 0.5
			world.sound.play_at(world, pos, "splash", 4.0, 40.0)
			world.state.note("물 위에 내려앉았습니다")
		else:
			pos.y = ground
			speed_v = 0.0
			world.sound.play_at(world, pos, "thud", 6.0, 50.0)
			world.player_struck(pos + fwd * 3.0, 15.0, "거칠게 내려앉았습니다")
			world.state.note("땅에 거칠게 내려앉았습니다. 물 위로 끌고 가야 다시 뜰 수 있어요")
	global_position = pos
	model.rotation = Vector3(-pitch, 0, -bank)


func to_dict() -> Dictionary:
	return {"kind": kind, "x": global_position.x, "y": global_position.y, "z": global_position.z, "yaw": rotation.y, "repaired": repaired}
